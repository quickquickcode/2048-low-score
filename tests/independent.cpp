// Standalone cross-check. No engine headers or model files. Represent a line
// by four base-8 digits, rank boards by counting valid row prefixes,
// and keep just the next two sums. Optionally compare the two outer rows
// to omit one of each pair of mirrored boards with unequal outer rows.
#include <algorithm>
#include <atomic>
#include <cstring>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>

constexpr int N=4096, D=65536;
constexpr int place[4]={1,8,64,512};
int cap, mass[N], digit[N][4], counts[5][81], start[5][81][N];
struct Shift { int target, gain; bool changed; };
Shift moves[N][2];
std::vector<int> byMass[81];
std::vector<uint32_t> layer[3];

// Lower values need no extra compression. The upper solve rounds upwards in units of
// 1/65536 point below 32768 points, and 1/256 above that threshold.
bool upper, fold;
bool before(int a,int b) {
    return mass[a]!=mass[b]?mass[a]<mass[b]:a<b;
}
constexpr uint64_t boundary=4194304ULL*D;
constexpr uint64_t pivot=2147483648ULL;
uint32_t encode(uint64_t x) {
    if(x<pivot) return x;
    return pivot+x/256+(x%256!=0);
}
uint64_t decode(uint32_t x) {
    return x<pivot?uint64_t(x):256*(x-pivot);
}

void init() {
    bool valid[N]={};
    for (int r=0;r<N;r++) {
        for(int k=0;k<4;k++) {
            int a=digit[r][k]=r/place[k]%8;
            if(a) mass[r]+=1<<(a-1);
        }
        if(mass[r]>cap) continue;
        for(int side=0;side<2;side++) {
            int packed[4],len=0;
            for(int j=0;j<4;j++) {
                int x=digit[r][side?3-j:j];
                if(x) packed[len++]=x;
            }
            int dest=0,gain=0,pos=0,physical=0;
            for(int j=0;j<len;j++) {
                int x=packed[j];
                if(j+1<len && x==packed[j+1]) { j++; x++; gain+=1<<x; }
                dest+=x*place[pos];
                physical+=x*place[side?3-pos:pos]; pos++;
            }
            valid[dest]=true;
            moves[r][side]={dest,gain,physical!=r};
        }
    }
    for(int i=0;i<N;i++) if(valid[i]) byMass[mass[i]].push_back(i);
    counts[0][0]=1;
    for(int k=1;k<=4;k++) for(int m=0;m<=cap;m++) {
        for(int x=0;x<=m;x++) for(int r:byMass[x]) {
            start[k][m][r]=counts[k][m];
            if(fold && k==4) {
                // Eligible last rows form an initial segment of the ordinary
                // enumeration for the remaining three rows. Their prefix
                // offsets are therefore unchanged.
                for(int y=0;y<=m-x && y<=x;y++)
                    for(int last:byMass[y])
                        if(!before(r,last)) counts[k][m]+=counts[2][m-x-y];
            } else counts[k][m]+=counts[k-1][m-x];
        }
    }
}
inline uint64_t decision(const int* rows,const int* cols,int m) {
    uint64_t best=UINT64_MAX;
    for(int d=0;d<4;d++) {
        const int* lines=d<2?rows:cols;
        bool legal=false;
        int dst[4],score=0;
        for(int j=0;j<4;j++) {
            Shift a=moves[lines[j]][d%2];
            legal|=a.changed;
            dst[j]=a.target;
            score+=a.gain;
        }
        if(!legal) continue;
        if(fold) {
            if(before(dst[0],dst[3])) std::reverse(dst,dst+4);
            // Prefix order is outer rows first, then the middle rows.
            std::rotate(dst+1,dst+3,dst+4);
        }
        int n=m,idx=0;
        for(int j=0;j<4;j++) {
            idx+=start[4-j][n][dst[j]];
            n-=mass[dst[j]];
        }
        best=std::min(best,score*D+decode(layer[m%3][idx]));
    }
    return best==UINT64_MAX?0:best;
}
inline unsigned chance(int* rows,int m) {
    int cols[4]={};
    for(int x=0;x<4;x++) for(int y=0;y<4;y++) cols[x]+=digit[rows[y]][x]*place[y];
    uint64_t total=0;
    int n=0;
    for(int y=0;y<4;y++) for(int x=0;x<4;x++) if(!digit[rows[y]][x]) {
        ++n;
        for(int a=1;a<=2 && m+a<=cap;a++) {
            rows[y]+=a*place[x];cols[x]+=a*place[y];
            total+=(a==1?9ULL:1ULL)*decision(rows,cols,m+a);
            rows[y]-=a*place[x];cols[x]-=a*place[y];
        }
    }
    if(!n) return 0;
    // At m=cap-1 only the spawn of 4 crosses the cut.
    if(upper && m==cap-1) total+=n*boundary;
    uint64_t den=10*n;
    return encode(total/den+(upper && total%den));
}
void fill(int* rows,int k,int rest,int at,int m) {
    if(k==0) {
        int physical[4]={rows[0],rows[2],rows[3],rows[1]};
        layer[m%3][at]=chance(fold?physical:rows,m);
        return;
    }
    for(int a=(k==1?rest:0);a<=rest;a++) for(int r:byMass[a]) {
        rows[4-k]=r;
        fill(rows,k-1,rest-a,at+start[k][rest][r],m);
    }
}
void run(int m,int threads) {
    layer[m%3].resize(counts[4][m]);
    std::atomic<int> job(0);
    // Split on two rows so even the all-empty first row runs in parallel.
    std::vector<std::pair<int,int>> todo;
    for(int a=0;a<=m;a++) for(int b=0;b<=m-a;b++)
        for(int r:byMass[a]) for(int s:byMass[b])
            if(!fold || !before(r,s)) todo.emplace_back(r,s);
    auto worker=[&](){
        for(;;) {
            int j=job.fetch_add(1,std::memory_order_relaxed);
            if(j>=int(todo.size())) break;
            auto [r,s]=todo[j];
            int rows[4]={r,s};
            fill(rows,2,m-mass[r]-mass[s],start[4][m][r]+start[3][m-mass[r]][s],m);
        }
    };
    std::vector<std::thread> jobs;
    for(int i=1;i<threads;i++) jobs.emplace_back(worker);
    worker();
    for(auto& t:jobs)t.join();
}
int main(int argc,char** argv) {
    if(argc<3 || argc>5) return 1;
    fold=argc==5 && !strcmp(argv[4],"fold");
    if(argc==5 && !fold) return 1;
    upper=argc>=4 && !strcmp(argv[3],"upper");
    if(argc>=4 && !upper && strcmp(argv[3],"lower")) return 1;
    cap=atoi(argv[1]);
    int threads=atoi(argv[2]);
    if(cap<8 || cap>80 || threads<1 || threads>32) return 2;
    init();
    layer[cap%3].resize(counts[4][cap],upper?encode(boundary):0);
    for(int i=cap-1;i>=2;i--) {
        run(i,threads);
        printf("mass=%d %s boards=%d\n",i,fold?"folded":"ordered",counts[4][i]); fflush(stdout);
    }
    uint64_t total=0;
    for(int i=0;i<16;i++) for(int j=0;j<i;j++) for(int a=1;a<=2;a++) for(int b=1;b<=2;b++) {
        int rows[4]={},cols[4]={};
        rows[i/4]+=a*place[i%4];cols[i%4]+=a*place[i/4];
        rows[j/4]+=b*place[j%4];cols[j%4]+=b*place[j/4];
        total+=2ULL*(a==1?9:1)*(b==1?9:1)*decision(rows,cols,a+b);
    }
    printf("opening numerator %llu / %llu\n",(unsigned long long)total,24000ULL*D);
    printf("%s bound %.9f\n",upper?"upper":"lower",double(total)/(24000ULL*D));
}
