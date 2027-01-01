#include "dense.hpp"

int main(int argc,char** argv) {
    if(argc!=3 && argc!=5) {
        fprintf(stderr,"usage: solve LIMIT WORKERS [TD.bin DENSE.bin]\n");
        return 1;
    }
    int cap=atoi(argv[1]),workers=atoi(argv[2]);
    if(cap<8 || cap>50 || workers<1 || workers>32) return 2;
    bool train=argc==5;
    if(train) {
        auto f=fopen(argv[3],"rb");
        if(!f || fread(weights,1,sizeof weights,f)!=sizeof weights || fclose(f)) return 3;
    }
    auto t0=std::chrono::steady_clock::now();
    v.resize(initIndex(cap));
    printf("%zu slots, %zu halves\n",v.size(),halves.size());
    for(int m=train?cap:cap-1;m>=2;--m) {
        solveLayer(m,workers,train && m>=cap-1);
        double s=std::chrono::duration<double>(std::chrono::steady_clock::now()-t0).count();
        printf("mass=%d elapsed=%.3f\n",m,s);fflush(stdout);
    }
    double x=opening();
    printf("%s %.9f\n", train?"estimate":"lower bound",x);
    if(train) {
        auto f=fopen(argv[4],"wb");
        if(!f || fwrite(v.data(),sizeof(unsigned),v.size(),f)!=v.size() || fclose(f)) return 4;
    }
}
