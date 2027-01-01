// Integer Bellman bounds. Store only three consecutive afterstate layers.
// Build the row/half dictionaries independently of the dense V2 value table.
#include "dense.hpp"
#include <cstring>
#include "canonical.hpp"
#include <map>

namespace {
using U = uint64_t;
constexpr U TAIL = (U(1)<<22)*UNIT;
constexpr uint32_t FLAG = 1u<<31;
constexpr unsigned COARSE = 256;
// Include one whole point per layer for outward rounding (actual <1/256).
static_assert(U(80)*160*UNIT < FLAG);
static_assert((TAIL+U(80)*161*UNIT)/COARSE+1 < FLAG);
struct Layer {
    std::vector<uint32_t> data, offset;
    // Larger half first. offset[i] is a bias modulo 2^32. Adding the
    // absolute smaller ID maps its valid interval into the layer.
    size_t prepare(int m) {
        offset.resize(first[m+1]);
        size_t size=0;
        for(int i=first[(m+1)/2];i<first[m+1];i++) {
            int r=m-halves[i].mass;
            offset[i]=uint32_t(size)-uint32_t(first[r]);
            size+=std::min(i+1,first[r+1])-first[r];
        }
        if(size>UINT32_MAX) throw std::overflow_error("layer overflow");
        data.resize(size);
        return size;
    }
    inline uint32_t get(unsigned i,unsigned j) const {
        return data[offset[std::max(i,j)]+std::min(i,j)];
    }
};
Layer ring[3];

template<bool upper>
inline U unpack(uint32_t x) {
    if(upper && x>=FLAG) return U(x-FLAG)*COARSE;
    return x;
}
template<bool upper>
inline uint32_t pack(U x) {
    if(upper && x>=FLAG) return FLAG+uint32_t((x+COARSE-1)/COARSE);
    return uint32_t(x);
}
template<bool upper>
inline U axis(Board u,const Layer& layer,U best) {
    const Row& a=moveRow[uint16_t(u)];
    const Row& b=moveRow[uint16_t(u>>16)];
    const Row& c=moveRow[uint16_t(u>>32)];
    const Row& d=moveRow[u>>48];
    U reward=U(a.gain+b.gain+c.gain+d.gain)*UNIT;
    if(reward>=best) return best;
    for(int k=0;k<2;k++) if(a.legal[k]|b.legal[k]|c.legal[k]|d.legal[k]) {
        unsigned i=pairId[a.id[k]*STRIDE+b.id[k]];
        unsigned j=pairId[d.id[k]*STRIDE+c.id[k]];
        best=std::min(best,reward+unpack<upper>(layer.get(i,j)));
    }
    return best;
}
template<bool upper>
inline U player(Board u,const Layer& layer) {
    U best=axis<upper>(transpose(u),layer,axis<upper>(u,layer,UINT64_MAX));
    return best==UINT64_MAX?0:best;
}
template<bool upper>
inline uint32_t chance(Board u,int m) {
    Board x=u|(u>>2);
    Board empty=~(x|(x>>1))&CELLS;
    if(!empty) return 0;
    unsigned den=10*__builtin_popcountll(empty);
    const Layer& two=ring[(m+1)%3];
    const Layer& four=ring[(m+2)%3];
    U sum=upper?den-1:0;
    while(empty) {
        Board bit=empty & -empty; empty^=bit;
        sum+=9*player<upper>(u|bit,two);
        sum+=m+2<=limit?player<upper>(u|(bit<<1),four):(upper?TAIL:0);
    }
    return pack<upper>(sum/den);
}
// Export continuations for every legal first move in the actual board
// orientation. The Lean specification independently chooses legal moves,
// computes their rewards and optimizes over those continuations.
template<bool upper>
void dumpOpening() {
    std::map<Board,U> table;
    for(int i=0;i<16;i++) for(int j=0;j<i;j++)
        for(Board a=1;a<=2;a++) for(Board b=1;b<=2;b++) {
            Board u=(a<<(4*i))|(b<<(4*j));
            Options opts(u);
            for(int d=0;d<4;d++) if(opts.after[d]!=u) {
                Board board=opts.after[d], x=canonical(board,d);
                unsigned p=pairId[rowId[uint16_t(x)]*STRIDE+rowId[uint16_t(x>>16)]];
                unsigned q=pairId[rowId[x>>48]*STRIDE+rowId[uint16_t(x>>32)]];
                U cost=unpack<upper>(ring[(a+b)%3].get(p,q));
                if(!table.emplace(board,cost).second && table.at(board)!=cost)
                    throw std::logic_error("inconsistent continuation");
            }
        }
    for(auto [board,cost]:table)
        printf("after %016llx %llu\n",(unsigned long long)board,(unsigned long long)cost);
}
template<bool upper>
void run(int workers,bool dump) {
    auto start=std::chrono::steady_clock::now();
    auto &edge=ring[limit%3];
    edge.prepare(limit);
    std::fill(edge.data.begin(),edge.data.end(),pack<upper>(upper?TAIL:0));
    for(int m=limit-1;m>=2;m--) {
        Layer& here=ring[m%3];
        size_t n=here.prepare(m);
        std::atomic<int> next(first[(m+1)/2]);
        auto work=[&]{
            for(;;) {
                int i=next.fetch_add(1,std::memory_order_relaxed);
                if(i>=first[m+1]) break;
                const Half& a=halves[i];
                int r=m-a.mass;
                for(int j=first[r];j<std::min(i+1,first[r+1]);j++) {
                    Board u=a.board|(Board(halves[j].reverse)<<32);
                    here.data[here.offset[i]+unsigned(j)]=chance<upper>(u,m);
                }
            }
        };
        std::vector<std::thread> jobs;
        for(int i=1;i<workers;i++) jobs.emplace_back(work);
        work();
        for(auto& t:jobs) t.join();
        double sec=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
        printf("m=%d slots=%zu elapsed=%.3f\n",m,n,sec);
        fflush(stdout);
    }
    if(dump) dumpOpening<upper>();
    U sum=0;
    for(int i=0;i<16;i++) for(int j=0;j<16;j++) if(i!=j)
        for(Board a=1;a<=2;a++) for(Board b=1;b<=2;b++)
            sum+=(a==1?9:1)*(b==1?9:1)*player<upper>((a<<(4*i))|(b<<(4*j)),ring[(a+b)%3]);
    printf("H=%d %s %llu / %llu = %.12f\n",limit,upper?"upper":"lower",
           (unsigned long long)sum,24000ULL*UNIT,double(sum)/(24000ULL*UNIT));
}
}
int main(int argc,char**argv) {
    if(argc!=4 && !(argc==5 && !strcmp(argv[4],"--opening"))) {
        fprintf(stderr,"usage: interval H WORKERS lower|upper [--opening]\n"); return 1;}
    int h=atoi(argv[1]),workers=atoi(argv[2]);
    if(h<8 || h>80 || workers<1 || workers>32) return 2;
    initIndex(h,true);
    if(!strcmp(argv[3],"lower")) run<false>(workers,argc==5);
    else if(!strcmp(argv[3],"upper")) run<true>(workers,argc==5);
    else return 3;
}
