#pragma once
// Backwards induction on half the sum of the tiles. A spawn adds 1 or 2.
// Only the CPU solver needs the dense tables, never the browser.
#include "model.hpp"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
#include <thread>
#include <vector>

namespace {
constexpr unsigned STRIDE=1280, UNIT=65536;
constexpr Board CELLS=0x1111111111111111ULL;
struct Row {
    unsigned short id[2];
    unsigned short gain;
    unsigned char legal[2];
};
Row moveRow[65536];
unsigned rowId[65536];
struct Half {
    unsigned board, reverse;
    int mass, code;
    unsigned base;
};
unsigned pairId[STRIDE*STRIDE];
std::vector<Half> halves;
int first[82], limit;
std::vector<unsigned> v;

int mass(Board u) {
    int s=0;
    while (u) {
        int r=u&15;
        if(r) s+=1<<(r-1);
        u>>=4;
    }
    return s;
}
unsigned reverseRow(unsigned r) {
    return ((r & 15)<<12) | ((r & 240)<<4) | ((r>>4)&240) | (r>>12);
}
// A valid afterstate has rows aligned on the side of the last slide.
// For up/down, first transpose. For right/down, reverse each row. Finally
// identify reflected boards by sorting the outside-in pair of half-boards.
size_t initIndex(int cutoff,bool layersOnly=false) {
    initLines();
    limit=cutoff;
    std::vector<unsigned> rows;
    bool seen[65536]={};
    for(int i=0;i<65536;i++) if(mass(i)<=limit) seen[lines[i].left]=true;
    for(unsigned i=0;i<65536;i++) if(seen[i]) {
        rowId[i]=rows.size();
        rows.push_back(i);
    }
    if(rows.size()>STRIDE) throw std::runtime_error("row index overflow");
    for(int i=0;i<65536;i++) {
        auto& a=lines[i];
        auto& t=moveRow[i];
        t.id[0]=rowId[a.left]; t.id[1]=rowId[reverseRow(a.right)];
        t.gain=a.gain;
        t.legal[0]=(a.left!=i); t.legal[1]=(a.right!=i);
    }
    for(unsigned i:rows) for(unsigned j:rows) {
        unsigned b=i|(j<<16);
        int m=mass(b);
        if(m<=limit) halves.push_back({b,j|(i<<16),m,int(rowId[i]*STRIDE+rowId[j]),0});
    }
    std::sort(halves.begin(),halves.end(),[](const Half& a,const Half& b){
        return a.mass!=b.mass?a.mass<b.mass:a.code<b.code;
    });
    size_t n=0;
    for(int m=0;m<=limit+1;m++) {
        while(n<halves.size() && halves[n].mass<m) ++n;
        first[m]=n;
    }
    size_t count=0;
    for(unsigned i=0;i<n;i++) {
        auto& a=halves[i];
        pairId[a.code]=i;
        if(layersOnly) continue;
        a.base=count;
        count+=std::min(i+1,unsigned(first[limit-a.mass+1]));
    }
    if(count>=0xffffffffULL) throw std::runtime_error("board index overflow");
    return count;
}

inline unsigned indexOf(unsigned a,unsigned b) {
    return halves[std::max(a,b)].base + std::min(a,b);
}

inline unsigned axisCost(Board u,unsigned best) {
    const Row& a=moveRow[uint16_t(u)];
    const Row& b=moveRow[uint16_t(u>>16)];
    const Row& c=moveRow[uint16_t(u>>32)];
    const Row& d=moveRow[u>>48];
    unsigned reward=(a.gain+b.gain+c.gain+d.gain)*UNIT;
    if(reward>=best) return best;
    for(int k=0;k<2;k++) if(a.legal[k]|b.legal[k]|c.legal[k]|d.legal[k]) {
        unsigned i=pairId[a.id[k]*STRIDE+b.id[k]];
        unsigned j=pairId[d.id[k]*STRIDE+c.id[k]];
        best=std::min(best,reward+v[indexOf(i,j)]);
    }
    return best;
}
inline unsigned optimal(Board u) {
    unsigned best=axisCost(transpose(u),axisCost(u,~0u));
    return best==~0u?0:best;
}
inline unsigned backup(Board u,bool includeFour) {
    Board x=u|(u>>2);
    Board empty=~(x|(x>>1))&CELLS;
    if(!empty) return 0; // full boards are never afterstates of legal moves
    int n=__builtin_popcountll(empty);
    uint64_t sum=0;
    while(empty) {
        Board bit=empty & -empty; empty^=bit;
        sum+=9ULL*optimal(u|bit);
        if(includeFour) sum+=optimal(u|(bit<<1));
    }
    return sum/(10*n); // always round down
}
inline void solveLayer(int m,int workers,bool boot) {
    std::atomic<int> next(first[(m+1)/2]);
    auto work=[&]{
        for(;;) {
            int i=next.fetch_add(1,std::memory_order_relaxed);
            if(i>=first[m+1]) break;
            const Half& a=halves[i];
            int r=m-a.mass;
            for(int j=first[r];j<std::min(i+1,first[r+1]);++j) {
                Board u=a.board|(Board(halves[j].reverse)<<32);
                v[a.base+j]=boot ? unsigned(std::max(0.f,value(u))*UNIT) : backup(u,m+2<=limit);
            }
        }
    };
    std::vector<std::thread> threads;
    for(int i=1;i<workers;i++) threads.emplace_back(work);
    work();
    for(auto& t:threads) t.join();
}
inline double opening() {
    uint64_t sum=0;
    for(int i=0;i<16;i++) for(int j=0;j<16;j++) if(i!=j)
        for(Board a=1;a<=2;a++) for(Board b=1;b<=2;b++)
            sum+=(a==1?9:1)*(b==1?9:1)*uint64_t(optimal((a<<(4*i))|(b<<(4*j))));
    printf("opening numerator %llu / %llu\n",(unsigned long long)sum,24000ULL*UNIT);
    return double(sum)/(24000ULL*UNIT);
}
} // namespace
