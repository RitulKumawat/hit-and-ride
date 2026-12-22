#include "track.h"
#include <algorithm>
#include <cstdio>
#include <cstring>
#include <dispatch/dispatch.h>
static constexpr int VERSION=11;                         // change this when the landscape code changes
template<class F> static void par(int n,F f){ F*q=&f; dispatch_apply(n,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t i){ (*q)(int(i)); }); }
static float2 f2(float x,float y){ return simd_make_float2(x,y); }
static float2 lerp2(float2 a,float2 b,float t){ return a+(b-a)*t; }
static float2 rightOf(float2 t){ return f2(t.y,-t.x); }

const std::vector<TrackDef>& trackList(){
    static const std::vector<TrackDef> L={
        {"coast","LIGHTHOUSE LOOP","Coast road, sunset","Sea on one side, a wall of hills on the other.",COAST,2,11,5.6f,
         "kloppenheim_06_puresky",3.93f,9.5f,{10.2f,5.9f,2.6f},1.12f,1.15f,.62f,0,{1.20f,.80f,.46f,.44f},1,1.35f,.74f,.80f,{"asphalt_02","withered_grass","rocky_trail","rock_face_03"}},
    };
    return L;
}

// ================================================================ the shape of the land before any rain falls
static float islandInland(float x,float z){              // metres inland from the waterline
    float wx=x+fbm(x*.0016f+3,z*.0016f,4)*300, wz=z+fbm(x*.0016f+9,z*.0016f+5,4)*300, r=sqrtf(wx*wx+wz*wz), th=atan2f(wx,wz);
    return 940+130*sinf(th*2+.7f)+80*sinf(th*3+2.1f)+45*sinf(th*5+.3f)-r;
}
float Track::base(float x,float z) const {
    float sx=x+def.seed*131.7f, sz=z-def.seed*71.3f;
    float t=islandInland(x,z); if(t<0) return -15*(1-expf(t/80));
    float cliff=vnoise(sx*.004f,sz*.004f), h=(16+16*cliff)*sstep(0,28+80*(1-cliff),t)+.03f*std::min(t,400.f);
    float wx=sx+fbm(sx*.003f,sz*.003f,4)*170, wz=sz+fbm(sx*.003f+17,sz*.003f+4,4)*170, m=sstep(150,900,t);
    return h+m*(60+300*ridge(wx*.0017f,wz*.0017f,9))+fbm(sx*.008f,sz*.008f,7)*30*sstep(20,200,t);
}

// corners of the circuit: x, z and the radius of the bend there
std::vector<float3> Track::route() const {
    std::vector<float3> c;
    // degrees round the island, metres in from the waterline, radius: along the sea, twice up into the hills
    const float in[][3]={{352,92,260},{12,88,240},{30,98,170},{45,92,140},{59,112,60},{62,300,36},{48,350,34},{51,500,90},{70,545,170},{91,470,110},{99,300,70},{111,112,85},
        {134,90,220},{154,95,120},{167,185,60},{179,95,70},{200,90,200},{222,92,260},{239,102,110},{249,270,52},{262,345,60},{276,235,48},{286,100,75},{310,92,220},{331,96,240}};
    for(auto&q:in){ float a=q[0]*.0174533f, lo=0,hi=1700; for(int i=0;i<40;i++){ float r=(lo+hi)/2; (islandInland(sinf(a)*r,cosf(a)*r)>q[1]?lo:hi)=r; } c.push_back(simd_make_float3(sinf(a)*lo,cosf(a)*lo,q[2])); }
    std::reverse(c.begin(),c.end()); return c;                      // anticlockwise, so the sea is on the right
}

// ================================================================ centre line: straights joined by arcs, then a point every metre
static float respace(std::vector<float2>&q,float step){
    int D=int(q.size()); std::vector<float> l(D+1,0); for(int i=0;i<D;i++) l[i+1]=l[i]+simd_distance(q[i],q[(i+1)%D]);
    int m=int(roundf(l[D]/step)), j=0; std::vector<float2> o(m);
    for(int i=0;i<m;i++){ float s=i*l[D]/m; while(l[j+1]<s) j++; o[i]=lerp2(q[j],q[(j+1)%D],(s-l[j])/std::max(l[j+1]-l[j],1e-6f)); }
    q.swap(o); return l[D];
}
void Track::centreline(const std::vector<float3>&c){
    int K=int(c.size()); std::vector<float2> d; std::vector<float> T(K),ph(K); auto P=[&](int k){ return c[((k%K)+K)%K].xy; };
    for(int k=0;k<K;k++){ float2 a=simd_normalize(P(k)-P(k-1)),b=simd_normalize(P(k+1)-P(k)); ph[k]=acosf(std::clamp(simd_dot(a,b),-1.f,1.f)); T[k]=c[k].z*tanf(ph[k]/2); }
    for(int it=0;it<60;it++) for(int k=0;k<K;k++){ int j=(k+1)%K; float l=simd_distance(P(k),P(j))-12, e=T[k]+T[j]; if(e>l){ T[k]*=l/e; T[j]*=l/e; } }
    for(int k=0;k<K;k++){
        float2 a=simd_normalize(P(k)-P(k-1)),b=simd_normalize(P(k+1)-P(k)); float r=T[k]/std::max(tanf(ph[k]/2),1e-4f), sg=a.x*b.y-a.y*b.x>0?1:-1; float2 s0=P(k)-a*T[k], ce=s0+f2(-a.y,a.x)*sg*r, v=s0-ce;
        if(r<c[k].z*.8f) printf("  bend %d: wanted %.0f m, only room for %.0f m\n",k,c[k].z,r);
        int q=std::max(2,int(ph[k]*r/2)); for(int i=0;i<=q;i++){ float g=ph[k]*i/q*sg; d.push_back(ce+f2(v.x*cosf(g)-v.y*sinf(g),v.x*sinf(g)+v.y*cosf(g))); } }
    respace(d,1);
    for(int k=0;k<3;k++){ int D=int(d.size()); std::vector<float2> o(D); for(int i=0;i<D;i++){ float2 a=f2(0,0); for(int q=-9;q<=9;q++) a+=d[((i+q)%D+D)%D]; o[i]=a/19; } d.swap(o); }      // ease in and out of every bend
    respace(d,1); len=respace(d,1); p=d; n=int(p.size()); ds=len/n; t.resize(n); curv.resize(n);
    for(int i=0;i<n;i++) t[i]=simd_normalize(p[wrap(i+1)]-p[wrap(i-1)]);
    for(int i=0;i<n;i++){ float2 a=t[wrap(i-3)],b=t[wrap(i+3)]; curv[i]=asinf(std::clamp(b.x*a.y-b.y*a.x,-1.f,1.f))/(6*ds); }
}
static void smooth(std::vector<float>&v,int r,int times){
    int n=int(v.size()); std::vector<float> o(n); auto W=[&](int i){ return ((i%n)+n)%n; };
    while(times--){ double s=0; for(int q=-r;q<=r;q++) s+=v[W(q)]; for(int i=0;i<n;i++){ o[i]=float(s/(2*r+1)); s+=v[W(i+r+1)]-v[W(i-r)]; } v.swap(o); }
}

// ================================================================ the fast way round: use the whole width to open up every bend
void Track::racingLine(){
    const int G=6; int m=n/G; std::vector<float> o(m,0); const float W=def.half-1.1f; auto M_=[&](int k){ return ((k%m)+m)%m; };
    auto P=[&](int k){ k=M_(k); int i=k*G; return p[i]+rightOf(t[i])*o[k]; };
    for(int it=0;it<900;it++) for(int k=0;k<m;k++){ int i=k*G; float2 mid=(P(k-1)+P(k+1))*.5f, wide=(P(k-1)+P(k+1))*(4/6.f)-(P(k-2)+P(k+2))*(1/6.f), w=lerp2(wide,mid,.18f); o[k]=std::clamp(o[k]+(simd_dot(w-p[i],rightOf(t[i]))-o[k])*.8f,-W,W); }
    line.resize(n); for(int i=0;i<n;i++){ float f=float(i)/G; int k=int(f); line[i]=lerpf(o[k%m],o[(k+1)%m],f-k); } smooth(line,8,2);
    std::vector<float2> q(n); for(int i=0;i<n;i++) q[i]=p[i]+rightOf(t[i])*line[i];
    vmax.resize(n); for(int i=0;i<n;i++){ float2 a=q[wrap(i-7)],b=q[i],c=q[wrap(i+7)]; float A=fabsf((b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)), k=2*A/std::max(simd_distance(a,b)*simd_distance(b,c)*simd_distance(a,c),1e-3f); vmax[i]=std::min(78.f,sqrtf(11.6f/std::max(k,1e-4f))); }
    std::vector<float> top=vmax; for(int k=0;k<2;k++) for(int i=n-1;i>=0;i--){ float v=vmax[wrap(i+1)]; vmax[i]=std::min(vmax[i],sqrtf(v*v+2*7.2f*ds)); }
    brk.resize(n); for(int i=0;i<n;i++) brk[i]=sstep(1,9,std::min(top[i],70.f)-vmax[i]); smooth(brk,10,2);
}

// ================================================================ rain: each drop runs downhill, picks up soil where it is fast, drops it where it slows
void Track::erode(std::vector<float>&g,int N){
    const float U=300; for(auto&v:g) v/=U;
    const int R=3; std::vector<int> bo; std::vector<float> bw; float ws=0;
    for(int y=-R;y<=R;y++)for(int x=-R;x<=R;x++){ float q=sqrtf(x*x+y*y); if(q<R){ bo.push_back(y*N+x); bw.push_back(1-q/R); ws+=1-q/R; } } for(auto&w:bw) w/=ws;
    const int T=128, C=N/T;
    for(int pass=0;pass<4;pass++) for(int col=0;col<4;col++) par(C*C/4,[&](int q){         // tiles of one colour never touch, so the result is the same every time
        int tx=(q%(C/2))*2+(col&1), ty=(q/(C/2))*2+(col>>1); uint32_t rs=uint32_t(tx*7919+ty*104729+pass*31+def.seed*977+1);
        auto rnd=[&]{ rs^=rs<<13; rs^=rs>>17; rs^=rs<<5; return (rs&0xffffff)/16777216.f; }; auto in=[&](int x,int y){ return x>R&&y>R&&x<N-R-2&&y<N-R-2; };
        for(int k=0;k<T*T/4;k++){ float x=(tx+rnd())*T, y=(ty+rnd())*T, dx=0,dy=0,v=1,w=1,sed=0;
            for(int life=0;life<60;life++){
                int ix=int(x),iy=int(y); if(!in(ix,iy)) break; float u=x-ix,s=y-iy; int o=iy*N+ix; float a=g[o],b=g[o+1],c=g[o+N],d=g[o+N+1], h0=a*(1-u)*(1-s)+b*u*(1-s)+c*(1-u)*s+d*u*s; if(h0<0) break;
                float gx=(b-a)*(1-s)+(d-c)*s, gy=(c-a)*(1-u)+(d-b)*u; dx=dx*.06f-gx*.94f; dy=dy*.06f-gy*.94f; float l=sqrtf(dx*dx+dy*dy); if(l<1e-9f) break; x+=dx/l; y+=dy/l; dx/=l; dy/=l;
                ix=int(x);iy=int(y); if(!in(ix,iy)) break; float u1=x-ix,s1=y-iy; int o1=iy*N+ix; float h1=g[o1]*(1-u1)*(1-s1)+g[o1+1]*u1*(1-s1)+g[o1+N]*(1-u1)*s1+g[o1+N+1]*u1*s1, dh=h1-h0, cap=std::max(-dh*v*w*3.2f,.0004f);
                if(sed>cap||dh>0){ float e=dh>0?std::min(dh,sed):(sed-cap)*.3f; sed-=e; g[o]+=e*(1-u)*(1-s); g[o+1]+=e*u*(1-s); g[o+N]+=e*(1-u)*s; g[o+N+1]+=e*u*s; }
                else { float e=std::min((cap-sed)*.3f,-dh); for(size_t j=0;j<bo.size();j++) g[o+bo[j]]-=e*bw[j]; sed+=e; }
                v=sqrtf(std::max(0.f,v*v-dh*4*60)); w*=.985f; } } });
    for(auto&v:g) v*=U;
}

// ================================================================ build everything
void Track::build(const TrackDef&d,const std::string&cache,std::function<void(float,const char*)> prog){
    def=d; auto say=[&](float f,const char*s){ if(prog) prog(f,s); }; say(.02f,"Drawing the road"); centreline(route());
    const int N=M/2; const float C2=CELL*2; const size_t NN=size_t(N)*N; std::vector<float> g,dep; std::string file=cache+"/"+d.id+".land"; int head[2]={VERSION,N};
    if(FILE*f=fopen(file.c_str(),"rb")){ int hd[2]={}; std::vector<float> r(NN),e(NN); if(fread(hd,4,2,f)==2&&hd[0]==VERSION&&hd[1]==N&&fread(r.data(),4,NN,f)==NN&&fread(e.data(),4,NN,f)==NN){ g.swap(r); dep.swap(e); } fclose(f); }
    if(g.empty()){
        say(.08f,"Raising the hills"); g.resize(NN); par(N,[&](int j){ for(int i=0;i<N;i++) g[size_t(j)*N+i]=base(ORG+(i+.5f)*C2,ORG+(j+.5f)*C2); });
        say(.3f,"Raining on them"); dep=g; erode(g,N); for(size_t i=0;i<NN;i++) dep[i]=g[i]-dep[i];
        if(FILE*f=fopen(file.c_str(),"wb")){ fwrite(head,4,2,f); fwrite(g.data(),4,NN,f); fwrite(dep.data(),4,NN,f); fclose(f); } }
    say(.6f,"Cutting the road into the land");
    auto G=[&](float x,float z){                          // smooth (cubic) reading of the 4 m landscape
        float u=(x-ORG)/C2-.5f,v=(z-ORG)/C2-.5f; int i=std::clamp(int(floorf(u)),1,N-3),j=std::clamp(int(floorf(v)),1,N-3); u=std::clamp(u-i,0.f,1.f);v=std::clamp(v-j,0.f,1.f);
        auto W=[](float t,float*w){ w[0]=(1-t)*(1-t)*(1-t)/6; w[1]=(3*t*t*t-6*t*t+4)/6; w[2]=(-3*t*t*t+3*t*t+3*t+1)/6; w[3]=t*t*t/6; }; float a[4],b[4]; W(u,a); W(v,b);
        float s=0; for(int q=0;q<4;q++)for(int r=0;r<4;r++) s+=a[r]*b[q]*g[size_t(j+q-1)*N+i+r-1]; return s; };
    // the road's own height: the land underneath, smoothed until a bike can take it flat out
    y.resize(n); for(int i=0;i<n;i++) y[i]=std::max(G(p[i].x,p[i].y),9.f)+1.0f; smooth(y,38,3);
    for(int k=0;k<200;k++){ bool ok=true; for(int i=0;i<n;i++){ float e=y[wrap(i+1)]-y[i],m=.085f*ds; if(fabsf(e)>m){ float c=(fabsf(e)-m)/2*(e>0?1:-1); y[i]+=c; y[wrap(i+1)]-=c; ok=false; } } if(ok) break; } smooth(y,12,2);
    bank.resize(n); for(int i=0;i<n;i++) bank[i]=std::clamp(-curv[i]*4.5f,-.085f,.085f); smooth(bank,14,2);          // corners lean into the bend
    racingLine();
    // how far every point of the map is from the road, and how high the road is there
    const size_t A=size_t(M)*M; dist.assign(A,900.f); std::vector<float> ry(A,1e9f),w0(A,0),w1(A,0); const float RD=84;
    for(int i=0;i<n;i++){
        bool wide=i%5==0; int R=int((wide?RD:26)/CELL)+1, cx=int((p[i].x-ORG)/CELL), cz=int((p[i].y-ORG)/CELL);
        for(int b=std::max(0,cz-R);b<=std::min(M-1,cz+R);b++)for(int a=std::max(0,cx-R);a<=std::min(M-1,cx+R);a++){
            float X=ORG+(a+.5f)*CELL-p[i].x, Z=ORG+(b+.5f)*CELL-p[i].y, q=X*X+Z*Z; if(q>RD*RD) continue; size_t o=size_t(b)*M+a; float side=X*t[i].y-Z*t[i].x, along=X*t[i].x+Z*t[i].y;
            if(wide){ float w=1/((q+30)*(q+30)); w0[o]+=w; w1[o]+=w*y[i]; }
            if(fabsf(along)<=ds*.8f&&fabsf(side)<fabsf(dist[o])){ dist[o]=side; ry[o]=y[i]+(y[wrap(i+1)]-y[i])*along+bank[i]*std::clamp(side,-7.f,7.f); }
            else if(wide){ float D=copysignf(sqrtf(q),side); if(fabsf(D)<fabsf(dist[o])-2){ dist[o]=D; ry[o]=1e9f; } } } }
    h.resize(A); soil.resize(A); const float F=def.half+VERGE;
    par(M,[&](int b){ for(int a=0;a<M;a++){
        size_t o=size_t(b)*M+a; float X=ORG+(a+.5f)*CELL,Z=ORG+(b+.5f)*CELL, v=G(X,Z), e=fabsf(dist[o]); v+=fbm(X*.06f,Z*.06f,4)*2.4f*sstep(2,12,v);
        if(w0[o]>0){ float s=w1[o]/w0[o], r=e<F+6&&ry[o]<1e8f?lerpf(ry[o],s,sstep(F+1,F+6,e)):s, W=12+1.5f*std::min(fabsf(v-r),36.f), k=sstep(F+.8f,F+.8f+W,e); v=lerpf(r,v,k)-.10f*sstep(F-.5f,F+1.5f,e)*(1-k); if(e<F) v=r-.35f; }
        h[o]=v; soil[o]=dep[size_t(b/2)*N+a/2]; } });
    // barriers where the land falls away, and on the outside of the tight bends
    rail.assign(n,0);
    for(int i=0;i<n;i++) for(int s=0;s<2;s++){ float sg=s?1:-1; float2 r=rightOf(t[i])*sg, a=p[i]+r*(F+7),b=p[i]+r*(F+17); float d1=y[i]-map(a.x,a.y), d2=y[i]-map(b.x,b.y); bool bend=curv[i]*sg<-1/170.f; if(d1>1.2f||d2>3.2f||(bend&&d2>-1.0f)) rail[i]|=1<<s; }   // only where a fall would hurt
    for(int s=0;s<2;s++){ uint8_t bit=1<<s; auto has=[&](int i){ return (rail[wrap(i)]&bit)!=0; }; auto runs=[&](bool from,int gap){ for(int i=0;i<n;i++) if(has(i)==from&&has(i+1)!=from){ int k=1; while(k<gap&&has(i+k)!=from) k++; if(k<gap) for(int q=1;q<k;q++){ if(from) rail[wrap(i+q)]|=bit; else rail[wrap(i+q)]&=~bit; } } }; runs(true,36); runs(false,30); }
    float T=0; for(int i=0;i<n;i++) T+=ds/std::min(vmax[i],66.f); float k=0; for(float c:curv) k=std::max(k,fabsf(c));
    say(1,"Ready"); printf("%s: %.2f km, climbs %.0f to %.0f m, tightest bend %.0f m, fast lap about %.0f s, barriers %.0f%%\n",d.name.c_str(),len/1000,*std::min_element(y.begin(),y.end()),*std::max_element(y.begin(),y.end()),1/k,T,100.f*std::count_if(rail.begin(),rail.end(),[](uint8_t r){return r;})/n);
}

// ================================================================ questions the game asks
float Track::map(float x,float z) const { float u=std::clamp((x-ORG)/CELL-.5f,0.f,M-1.01f),v=std::clamp((z-ORG)/CELL-.5f,0.f,M-1.01f); int i=int(u),j=int(v); u-=i;v-=j; const float*q=&h[size_t(j)*M+i]; return lerpf(lerpf(q[0],q[1],u),lerpf(q[M],q[M+1],u),v); }
float Track::roadDist(float x,float z) const { int i=int((x-ORG)/CELL),j=int((z-ORG)/CELL); return i<0||j<0||i>=M||j>=M?900:fabsf(dist[size_t(j)*M+i]); }
Track::Proj Track::project(float x,float z,int hint) const {
    float2 q=f2(x,z); int b=0; float best=1e18f; auto look=[&](int a,int e,int st){ for(int i=a;i<=e;i+=st){ int k=wrap(i); float d=simd_distance_squared(p[k],q); if(d<best){ best=d; b=k; } } };
    if(hint<0){ look(0,n-1,8); int c=b; look(c-10,c+10,1); } else look(hint-30,hint+45,1);
    float2 e=q-p[b]; float al=simd_dot(e,t[b]); int k=al<0?wrap(b-1):b; if(al<0) al+=ds; float u=std::clamp(al/ds,0.f,1.f); int j=wrap(k+1); float2 tn=simd_normalize(lerp2(t[k],t[j],u)); e=q-lerp2(p[k],p[j],u);
    return {k,(k+u)*ds,simd_dot(e,rightOf(tn))};
}
float Track::ground(float x,float z,const Proj&q) const {
    const float F=def.half+VERGE, a=fabsf(q.d), u=q.s/ds-q.i; int j=wrap(q.i+1); float r=lerpf(y[q.i],y[j],u)+lerpf(bank[q.i],bank[j],u)*std::clamp(q.d,-7.f,7.f);
    return a<=F?r:lerpf(r,map(x,z)+detail(x,z,a,F),sstep(F,F+2.2f,a));
}
float3 Track::at(float s,float d) const {
    s=wrapS(s); float f=s/ds; int i=wrap(int(f)),j=wrap(i+1); float u=f-int(f); float2 c=lerp2(p[i],p[j],u), r=rightOf(simd_normalize(lerp2(t[i],t[j],u)));
    return simd_make_float3(c.x+r.x*d,lerpf(y[i],y[j],u)+lerpf(bank[i],bank[j],u)*std::clamp(d,-7.f,7.f),c.y+r.y*d);
}

const TrackShape& shapeOf(int i){ static std::vector<TrackShape> L; if(L.empty()) for(auto&d:trackList()){ Track t; t.outline(d); TrackShape s; s.km=t.len/1000; float2 lo=t.p[0],hi=lo; for(auto&q:t.p){ lo=simd_min(lo,q); hi=simd_max(hi,q); } float2 c=(lo+hi)*.5f; float k=2/std::max(hi.x-lo.x,hi.y-lo.y); for(int j=0;j<t.n;j+=12) s.p.push_back((t.p[j]-c)*k); bool in=false; for(int j=0;j<t.n;j++){ bool b=fabsf(t.curv[j])>1/130.f; if(b&&!in) s.corners++; in=b; } L.push_back(s); } return L[i]; }
