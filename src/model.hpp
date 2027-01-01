#pragma once
#include <stdint.h>

// Ranks packed in reading order, starting at the low nibble. The model uses
// ranks 0..4 (4 means >=16). Moves and rewards use the full ranks.
using Board = uint64_t;
struct Line {
    uint16_t left, right;
    int gain;
    uint16_t four, revFour;
    uint8_t three, revThree, two, revTwo, holes, ones;
};
static Line lines[65536];

static void initLines() {
    for (int r = 0; r < 65536; ++r) {
        Line& t = lines[r];
        t = {};
        int n = 0, last = 0;
        for (int i = 0; i < 4; ++i) {
            int v = (r >> (4*i)) & 15;
            int x = v < 4 ? v : 4;
            t.four = 5 * t.four + x;
            if (!v) { ++t.holes; continue; }
            t.ones += v == 1;
            if (v == last) {
                ++v;
                t.gain += 1 << v;
                t.left += 1 << (4*(n-1));
                last = 0;
            } else {
                t.left |= v << (4*n++);
                last = v;
            }
        }
        for (int i = 3; i >= 0; --i) {
            int x = (r >> (4*i)) & 15;
            t.revFour = 5 * t.revFour + (x < 4 ? x : 4);
        }
        t.three = t.four / 5; t.revThree = t.revFour / 5;
        t.two = t.three / 5; t.revTwo = t.revThree / 5;
        // Right slide may merge the opposite pair of a triple.
        n = last = 0;
        for (int i = 3; i >= 0; --i) {
            int v = (r >> (4*i)) & 15;
            if (!v) continue;
            if (v == last) {
                t.right += 1 << (4*(4-n));
                last = 0;
            } else {
                t.right |= v << (4*(3-n++));
                last = v;
            }
        }
    }
}

inline Board transpose(Board b) {
    Board x = (b ^ (b >> 12)) & 0x0000f0f00000f0f0ULL;
    b ^= x ^ (x << 12);
    x = (b ^ (b >> 24)) & 0x00000000ff00ff00ULL;
    return b ^ x ^ (x << 24);
}

struct Axis {
    const Line &a, &b, &c, &d;
    explicit Axis(Board u): a(lines[uint16_t(u)]), b(lines[uint16_t(u >> 16)]),
        c(lines[uint16_t(u >> 32)]), d(lines[u >> 48]) {}
    Board left() const {
        return Board(a.left) | (Board(b.left)<<16) | (Board(c.left)<<32) | (Board(d.left)<<48);
    }
    Board right() const {
        return Board(a.right) | (Board(b.right)<<16) | (Board(c.right)<<32) | (Board(d.right)<<48);
    }
    int gain() const { return a.gain + b.gain + c.gain + d.gain; }
};

struct Options {
    Board after[4];
    int gain[2];
    explicit Options(Board u) {
        Axis h(u), v(transpose(u));
        after[0] = transpose(v.left()); after[1] = h.right();
        after[2] = transpose(v.right()); after[3] = h.left();
        gain[0] = v.gain(); gain[1] = h.gain();
    }
};

// Four six-cell patterns with all eight square symmetries, plus whole-board
// interactions between empty cells, the number of 2s and available merges.
constexpr int span = 15625;
constexpr int nWeights = 4*span + 17*17 + 17*16*16;
#ifdef POLICY_SIZE
struct Parameters {
    float td[nWeights];
    uint32_t count;
    Board items[POLICY_SIZE];
};
static Parameters params;
static auto& weights=params.td;
#else
static float weights[nWeights];
#endif
inline int bucket(int v) { return v < 15 ? v : 15; }

template<bool train> inline void feature(int k, float& sum, float step) {
    if constexpr (train) weights[k] += step;
    else sum += weights[k];
}

template<bool train> inline void pairFeatures(const Line& a, const Line& b,
                                             float& sum, float step) {
    feature<train>(a.three * 125 + b.three, sum, step);
    feature<train>(a.revThree * 125 + b.revThree, sum, step);
    feature<train>(span + a.four * 25 + b.two, sum, step);
    feature<train>(span + a.revFour * 25 + b.revTwo, sum, step);
    feature<train>(2*span + b.four * 25 + a.two, sum, step);
    feature<train>(2*span + b.revFour * 25 + a.revTwo, sum, step);
}

template<bool train> inline void axisFeatures(const Axis& x, float& sum, float step) {
    pairFeatures<train>(x.a, x.b, sum, step);
    pairFeatures<train>(x.d, x.c, sum, step);
    feature<train>(3*span + x.b.three * 125 + x.c.three, sum, step);
    feature<train>(3*span + x.c.three * 125 + x.b.three, sum, step);
    feature<train>(3*span + x.b.revThree * 125 + x.c.revThree, sum, step);
    feature<train>(3*span + x.c.revThree * 125 + x.b.revThree, sum, step);
}

template<bool train=false> inline float value(Board u, float step=0) {
    Axis h(u), v(transpose(u));
    float sum = 0;
    axisFeatures<train>(h, sum, step);
    axisFeatures<train>(v, sum, step);
    int holes = h.a.holes + h.b.holes + h.c.holes + h.d.holes;
    int ones = h.a.ones + h.b.ones + h.c.ones + h.d.ones;
    int a = bucket(h.gain() / 4), b = bucket(v.gain() / 4);
    if (a > b) { int t = a; a = b; b = t; }
    feature<train>(4*span + holes*17 + ones, sum, 4*step);
    feature<train>(4*span + 17*17 + holes*256 + a*16 + b, sum, 8*step);
    return sum;
}
