// Compare two frozen policies. The optional control variate only uses values
// for pre-move states and their exact conditional expectation before spawning.
// Neither policy receives any information from the evaluator.
#include "../src/dense.hpp"
#include "../src/player.cpp"
#include <array>
#include <cmath>

struct RNG {
    uint32_t seed;
    uint32_t draw() {
        uint32_t x=seed+=0x6D2B79F5;
        x=(x^(x>>15))*(x|1u);
        x^=x+(x^(x>>7))*(x|61u);
        return x^(x>>14);
    }
    Board spawn(Board u) {
        int gaps[16],n=0;
        for(int x=0;x<4;++x) for(int y=0;y<4;++y) {
            int pos=4*(x+4*y);
            if(!((u>>pos)&15)) gaps[n++]=pos;
        }
        if(!n) std::abort();
        Board r=draw()<3865470567u?1:2;
        return u|(r<<gaps[(uint64_t(draw())*n)>>32]);
    }
};

// Mean of a deterministic state statistic over all possible tile draws.
// No rounding of the conditional average, even though the statistic is fixed-point.
static double expected(Board u) {
    uint64_t total=0;
    int n=0;
    for(int k=0;k<64;k+=4) if(!((u>>k)&15)) {
        total+=9ULL*optimal(u|(Board(1)<<k))+optimal(u|(Board(2)<<k));
        n++;
    }
    return double(total)/(10*n*UNIT);
}

struct Game {int score=0,moves=0; double adjusted=0;};
static Game play(uint32_t seed,bool usePolicy,double start) {
    RNG rng{seed};
    Board u=rng.spawn(rng.spawn(0));
    double noise=double(optimal(u))/UNIT-start;
    Game g;
    for(;;) {
        int d=usePolicy?decide(u):choose(u,120);
        Options opts(u);
        if(d<0) {
            for(Board a:opts.after) if(a!=u) std::abort();
            break;
        }
        if(u==opts.after[d] || ++g.moves>10000) std::abort();
        g.score+=opts.gain[d&1];
        Board after=opts.after[d];
        u=rng.spawn(after);
        if(mass(after)<=limit-2)
            noise+=double(optimal(u))/UNIT-expected(after);
    }
    g.adjusted=g.score-noise;
    return g;
}

int main(int argc,char** argv) {
    if(argc!=6) {
        fprintf(stderr,"paired DENSE.bin WORKERS START GAMES OUT.csv\n");return 1;
    }
    int jobs=atoi(argv[2]),start=atoi(argv[3]),n=atoi(argv[4]);
    if(jobs<1 || jobs>32 || n<1) return 2;
    v.resize(initIndex(48));
    auto load=[](const char* path,void* dest,size_t count) {
        auto f=fopen(path,"rb");
        if(!f || fread(dest,1,count,f)!=count || fgetc(f)!=EOF || fclose(f)) std::abort();
    };
    load(argv[1],v.data(),v.size()*sizeof(unsigned));
    load("models/td.bin",weights,sizeof weights);
    params.count=POLICY_SIZE;
    load("models/policy.bin",params.items,sizeof params.items);
    double initial=opening();
    std::atomic<int> next(0);
    std::vector<std::array<Game,2>> results(n);
    auto run=[&] {
        for(;;) {
            int i=next.fetch_add(1);
            if(i>=n) return;
            for(int p=0;p<2;p++) results[i][p]=play(start+i,p,initial);
        }
    };
    std::vector<std::thread> threads;
    for(int i=1;i<jobs;i++) threads.emplace_back(run);
    run();
    for(auto& t:threads)t.join();
    auto f=fopen(argv[5],"w");
    if(!f) return 3;
    fprintf(f,"seed,old_score,old_moves,old_adjusted,new_score,new_moves,new_adjusted\n");
    for(int i=0;i<n;++i) {
        fprintf(f,"%d",start+i);
        for(Game g:results[i]) fprintf(f,",%d,%d,%.9f",g.score,g.moves,g.adjusted);
        fprintf(f,"\n");
    }
    return fclose(f);
}
