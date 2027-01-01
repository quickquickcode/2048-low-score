#include "model.hpp"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>

using Random = std::mt19937;
static Board spawn(Board u, Random& rng) {
    int pos[16], n = 0;
    for (int x=0; x<4; ++x) for (int y=0; y<4; ++y) {
        int p = 4*(x+4*y);
        if (!((u>>p)&15)) pos[n++] = p;
    }
    if (!n) std::abort();
    Board rank = rng() < 3865470567u ? 1 : 2;
    return u | (rank << pos[(uint64_t(rng())*n)>>32]);
}

static int play(Random& rng, float rate, float epsilon) {
    Board u = spawn(spawn(0,rng),rng), previous = 0;
    int score = 0;
    for (int moves=0; moves<4096; ++moves) {
        Options z(u);
        int dirs[4], n=0, best=-1;
        float cost = 1e9f;
        for (int d=0; d<4; ++d) {
            Board a = z.after[d];
            if (a == u) continue;
            dirs[n++] = d;
            float c = z.gain[d&1] + std::max(0.f, value(a));
            if (c < cost) { cost = c; best = d; }
        }
        // Off-policy afterstate TD. Death incurs exactly zero further points.
        if (previous && rate) {
            float error = (n ? cost : 0.f) - value(previous);
            value<true>(previous, rate / 44.f * error);
        }
        if (!n) return score;
        if (rate && rng() < epsilon * 4294967296.) best = dirs[rng() % n];
        previous = z.after[best];
        score += z.gain[best&1];
        u = spawn(previous,rng);
    }
    std::abort();
}

int main(int argc, char** argv) {
    if (argc != 3) { std::fprintf(stderr,"usage: train GAMES OUTPUT.bin\n"); return 1; }
    initLines();
    Random rng(20270101);
    int games = std::atoi(argv[1]);
    double best = 1e30;
    for (int i=1; i<=games; ++i) {
        float t = float(i) / games;
        float rate = .085f * std::pow(.075f,t);
        play(rng, rate, .10f*(1-t) + .015f);
        if (i%100000 && i!=games && i!=10000) continue;
        std::vector<int> scores(4096);
        Random dev(5237911);
        double sum = 0;
        for (auto& s:scores) sum += s = play(dev,0,0);
        std::sort(scores.begin(), scores.end());
        std::printf("%d mean=%.3f min=%d p50=%d p90=%d max=%d%s\n",i,sum/scores.size(),
                    scores[0],scores[2048],scores[3686],scores.back(),sum<best?" *":"");
        std::fflush(stdout);
        if (sum < best) {
            best = sum;
            FILE* f = std::fopen(argv[2],"wb");
            if (!f || std::fwrite(weights,1,sizeof weights,f)!=sizeof weights || std::fclose(f)) return 2;
        }
    }
}
