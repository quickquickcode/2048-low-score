// Retain the value function on the support of the teacher's policy.
#include "dense.hpp"
#include "canonical.hpp"
#include <unordered_map>
#include <cmath>

using Flow=std::unordered_map<Board,double>;
static Flow reach[3];
static unsigned at(Board u) {
    unsigned i=pairId[rowId[uint16_t(u)]*STRIDE+rowId[uint16_t(u>>16)]];
    unsigned j=pairId[rowId[u>>48]*STRIDE+rowId[uint16_t(u>>32)]];
    return v[indexOf(i,j)];
}
static void send(Board u,int m,double p) {
    Options opts(u);
    unsigned best=~0u;
    Board dest=0;
    for(int d=0;d<4;d++) if(u!=opts.after[d]) {
        Board b=canonical(opts.after[d],d);
        unsigned q=opts.gain[d&1]*UNIT+at(b);
        if(q<best || (q==best && b<dest)) { dest=b;best=q; }
    }
    if(dest) reach[m%3][dest]+=p;
}
int main(int argc,char**argv) {
    if(argc!=5) {fprintf(stderr,"usage: distill LIMIT DENSE.bin P_MIN VALUES.bin\n");return 1;}
    int cap=atoi(argv[1]);
    if(cap<8 || cap>50) return 2;
    v.resize(initIndex(cap));
    auto f=fopen(argv[2],"rb");
    if(!f || fread(v.data(),sizeof(unsigned),v.size(),f)!=v.size() || fclose(f)) return 3;
    double threshold=atof(argv[3]),drop=0;
    std::vector<Board> out;
    for(int i=0;i<16;i++) for(int j=0;j<16;j++) if(i!=j)
        for(Board a=1;a<=2;a++) for(Board b=1;b<=2;b++)
            send((a<<(4*i))|(b<<(4*j)),int(a+b),double((a==1?9:1)*(b==1?9:1))/24000);
    for(int m=2;m<=cap;m++) {
        auto& front=reach[m%3];
        std::vector<std::pair<Board,double>> list(front.begin(),front.end());
        front.clear();std::sort(list.begin(),list.end());
        double total=0;size_t n=out.size();
        for(auto [u,p]:list) {
            if(p<threshold) {drop+=p;continue;}
            unsigned q=(at(u)+128)/256;
            if(q>65535 || mass(u)!=m) return 4;
            out.push_back((key48(u)<<16)|q);
            total+=p;
            if(m>=cap-1) continue;
            Board x=u|(u>>2);
            Board empty=~(x|(x>>1))&CELLS;
            int holes=__builtin_popcountll(empty);
            if(!holes) return 5;
            while(empty) {
                Board bit=empty & -empty; empty^=bit;
                send(u|bit,m+1,p*.9/holes);
                send(u|(bit<<1),m+2,p*.1/holes);
            }
        }
        printf("%2d %8zu stored=%7zu size=%9zu active=%.8f drop=%.8f\n",m,list.size(),out.size()-n,out.size(),total,drop);
        fflush(stdout);
    }
    std::sort(out.begin(),out.end());
    f=fopen(argv[4],"wb");
    if(!f || fwrite(out.data(),sizeof(Board),out.size(),f)!=out.size() || fclose(f)) return 6;
}
