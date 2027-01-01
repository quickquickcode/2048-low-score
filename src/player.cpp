#include "canonical.hpp"

#define API extern "C" __attribute__((visibility("default")))
API void initZ() { initLines(); }
API Parameters* weightPtr() { return &params; }
API unsigned weightBytes() { return sizeof params; }

// The search never sees the game's RNG. It averages every legal spawn with
// its actual probability. Less probable paths reach the learned value sooner.
struct Cached {
    Board board;
    unsigned key;
    float cost;
};
#ifdef __wasm__
static Cached table[1 << 16];
#else
static thread_local Cached table[1 << 16];
#endif
API void clearCache() {
    for (auto& slot : table) slot.board = 0;
}
static float afterCost(Board u, unsigned budget, unsigned depth);

static float minimize(Board u, unsigned budget, unsigned depth, int& dir) {
    Options z(u);
    float best = 1e9f;
    dir = -1;
    for (int d=0; d<4; ++d) {
        Board a = z.after[d];
        int gain = z.gain[d&1];
        if (u == a || gain >= best) continue;
        float cost = gain + afterCost(a,budget,depth);
        if (cost < best) { best = cost; dir = d; }
    }
    return dir < 0 ? 0 : best;
}

static float afterCost(Board u, unsigned budget, unsigned depth) {
    if (!depth) budget = 0;
    unsigned key = budget ? (budget << 4) | depth : 0;
    uint64_t h = (u ^ (u >> 29)) * 0x9e3779b97f4a7c15ULL;
    Cached& slot = table[h >> 48];
    if (slot.board == u && slot.key == key) return slot.cost;
    float cost;
    if (!budget) {
        cost = value(u);
        if (cost < 0) cost = 0;
    } else {
        Board occupied = u | (u>>2);
        Board empty = ~(occupied | (occupied>>1)) & 0x1111111111111111ULL;
        unsigned n = __builtin_popcountll(empty);
        unsigned two = 9*budget/(10*n), four = budget/(10*n);
        float sum = 0;
        while (empty) {
            Board cell = empty & -empty;
            empty ^= cell;
            int unused;
            sum += 9 * minimize(u | cell,two,depth-1,unused);
            sum += minimize(u | (cell<<1),four,depth-1,unused);
        }
        cost = sum / (10*n);
    }
    slot = {u, key, cost};
    return cost;
}

API int choose(Board u, unsigned budget) {
    int dir;
    minimize(u,budget,6,dir);
    return dir;
}

// One packed entry per retained afterstate. The key is collision-free for
// ranks <= 7. The suffix estimates the score still to come in units of 1/256.
static unsigned findValue(Board b) {
    Board key=key48(b);
    unsigned lo=0,hi=POLICY_SIZE;
    while(lo<hi) {
        unsigned mid=lo+(hi-lo)/2;
        Board x=params.items[mid];
        if((x>>16)==key) return x&65535;
        if((x>>16)<key) lo=mid+1;
        else hi=mid;
    }
    return ~0u;
}

API int policyMove(Board u) {
    if((u & 0x8888888888888888ULL) || params.count!=POLICY_SIZE) return -1;
    Options z(u);
    unsigned best=~0u;
    int dir=-1;
    Board dest=0;
    for(int d=0;d<4;d++) if(z.after[d]!=u) {
        Board b=canonical(z.after[d],d);
        if(b & 0x8888888888888888ULL) continue;
        unsigned v=findValue(b);
        if(v==~0u) continue;
        unsigned q=z.gain[d&1]*256+v;
        if(q<best || (q==best && b<dest)) {
            best=q;
            dir=d;
            dest=b;
        }
    }
    return dir;
}

API int decide(Board u) {
    int d=policyMove(u);
    return d>=0 ? d : choose(u,120);
}
