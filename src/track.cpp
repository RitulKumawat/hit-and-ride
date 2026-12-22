#include "track.h"
#include <algorithm>
#include <cstdio>
#include <cstring>
#include <dispatch/dispatch.h>
static constexpr int VERSION=13;                         // change this when the landscape code changes
template<class F> static void par(int n,F f){ F*q=&f; dispatch_apply(n,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t i){ (*q)(int(i)); }); }
static float2 f2(float x,float y){ return simd_make_float2(x,y); }
static float2 lerp2(float2 a,float2 b,float t){ return a+(b-a)*t; }
static float2 rightOf(float2 t){ return f2(t.y,-t.x); }

const std::vector<TrackDef>& trackList(){
    static const std::vector<TrackDef> L={
        {"coast","LIGHTHOUSE LOOP","Coast road, sunset","Sea on one side, a wall of hills on the other.",COAST,2,11,5.6f,
         "kloppenheim_06_puresky",3.93f,9.5f,{10.2f,5.9f,2.6f},1.12f,1.15f,.62f,0,{1.20f,.80f,.46f,.44f},1,1.35f,.74f,.80f,1,{"asphalt_02","withered_grass","rocky_trail","rock_face_03"},.21f},
        {"desert","RED MESA","Canyon road, midday","Long straights, blind bends, warm rock.",DESERT,2,23,5.8f,
         "kloofendal_48d_partly_cloudy_puresky",2.30f,38,{9.8f,8.8f,7.2f},.92f,.95f,.06f,0,{1,1,1,1.18f},.12f,1.15f,.80f,.85f,1.35f,{"asphalt_02","red_sand","cracked_red_ground","cliff_side"},.36f},
        {"alpine","GLACIER PASS","Mountain pass, morning","Round the lake, up the hairpins, over the snow.",ALPINE,2,5,5.0f,
         "table_mountain_1_puresky",3.95f,24,{9.6f,8.4f,6.9f},.98f,1.0f,.30f,0,{1.0f,1,1.0f,2.3f},.80f,1.20f,.72f,.80f,2.7f,{"asphalt_02","forrest_ground_01","forest_ground_04","rock_08"},.23f},
        {"city","NEON HARBOUR","City streets, night","Wet asphalt, neon light and no room for mistakes.",CITY,2,8,6.2f,
         "qwantani_moon_noon_puresky",.6f,30,{.30f,.36f,.50f},1.55f,2.6f,1.0f,1,{1,1,1,.20f},.30f,1.0f,1,.85f,.20f,{"asphalt_02","concrete_pavement","concrete_floor_worn_001","rock_08"},.075f},
    };
    return L;
}

// ================================================================ the shape of the land before any rain falls
static float islandInland(float x,float z){              // metres inland from the waterline
    float wx=x+fbm(x*.0016f+3,z*.0016f,4)*300, wz=z+fbm(x*.0016f+9,z*.0016f+5,4)*300, r=sqrtf(wx*wx+wz*wz), th=atan2f(wx,wz);
    return 940+130*sinf(th*2+.7f)+80*sinf(th*3+2.1f)+45*sinf(th*5+.3f)-r;
}
// a table mountain seen from the side: a slope of rubble, a cliff, a step, another cliff, a flat top (k = 0 at the foot, 1 inside)
static float mesaShape(float k){ return .30f*sstep(0,.42f,k)*(.45f+.55f*k/.42f*(k<.42f)+.55f*(k>=.42f))+.34f*sstep(.40f,.50f,k)+.07f*sstep(.50f,.72f,k)+.29f*sstep(.72f,.80f,k); }
float Track::base(float x,float z) const {
    float sx=x+def.seed*131.7f, sz=z-def.seed*71.3f;
    if(def.biome==DESERT){                                   // a sandy plain; one big plateau in the middle that the road cuts through; lonely towers of rock all round
        float wx=x+fbm(sx*.0035f,sz*.0035f,5)*230, wz=z+fbm(sx*.0035f+7,sz*.0035f+3,5)*230, r=sqrtf(wx*wx+wz*wz), rd=near(x,z).x; float plain=14+7*vnoise(sx*.0016f,sz*.0016f)+fbm(sx*.010f,sz*.010f,5)*7+.0035f*std::max(0.f,r-1200);
        float room=sstep(0,1,(rd-15-20*vnoise(sx*.010f,sz*.010f)-7*fbm(sx*.05f,sz*.05f,3))/62), k=std::min(sstep(0,1,(1010-r)/150)*1.02f,room), top=74+46*vnoise(sx*.0026f+9,sz*.0026f); float h=mesaShape(k)*top;
        for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){ const float U=760; int cx=int(floorf(wx/U))+i, cz=int(floorf(wz/U))+j; if(h01(cx+def.seed,cz*3+1)>.62f) continue; float px=(cx+.5f+(h01(cx,cz+def.seed*5)-.5f)*.7f)*U, pz=(cz+.5f+(h01(cx+31,cz+def.seed)-.5f)*.7f)*U, c=sqrtf(px*px+pz*pz); if(c<1260) continue; float R=60+230*h01(cx*7+2,cz+def.seed), a=atan2f(wx-px,wz-pz), dd=sqrtf((wx-px)*(wx-px)+(wz-pz)*(wz-pz)), e=R*(1+.24f*sinf(a*2+cx)+.13f*sinf(a*5+cz)); float q=std::min(sstep(0,1,(e+72-dd)/112),sstep(0,1,(rd-30)/70)); h=std::max(h,mesaShape(q)*(70+120*h01(cx+5,cz*11))); }
        return plain+h+(h>4?fbm(sx*.02f,sz*.02f,5)*9:0); }
    if(def.biome==ALPINE){                                   // a lake in a bowl of mountains
        float wx=x+fbm(sx*.0019f,sz*.0019f,4)*320, wz=z+fbm(sx*.0019f+7,sz*.0019f+3,4)*320, a=atan2f(wx,wz), r=sqrtf(wx*wx+wz*wz)/(1+.16f*sinf(a*2+1.2f)+.08f*sinf(a*3+.4f)), shore=r-470; if(shore<0) return -14*(1-expf(shore/60));
        float up=sstep(0,2600,shore), m=sstep(260,1900,shore), rg=ridge((wx+900)*.00105f,(wz-400)*.00105f,9); return 1.2f+.070f*std::min(shore,900.f)+up*150+m*(80+350*rg*rg*1.15f)+fbm(sx*.0062f,sz*.0062f,7)*46*sstep(20,300,shore); }
    if(def.biome==CITY){                                     // a harbour town on one low hill
        float q=z+545; if(q<0) return -9; float hx=(x-264)/350,hz=(z-344)/290; float far=sstep(1300,3000,sqrtf(x*x+(z-300)*(z-300))); return 6.5f+27*expf(-(hx*hx+hz*hz)*.9f)+far*(30+230*ridge(sx*.0011f,sz*.0011f,7)); }
    float t=islandInland(x,z); if(t<0) return -15*(1-expf(t/80));
    float cliff=vnoise(sx*.004f,sz*.004f), h=(16+16*cliff)*sstep(0,28+80*(1-cliff),t)+.03f*std::min(t,400.f);
    float wx=sx+fbm(sx*.003f,sz*.003f,4)*170, wz=sz+fbm(sx*.003f+17,sz*.003f+4,4)*170, m=sstep(150,900,t);
    return h+m*(60+300*ridge(wx*.0017f,wz*.0017f,9))+fbm(sx*.008f,sz*.008f,7)*30*sstep(20,200,t);
}

// corners of the circuit: x, z and the radius of the bend there
std::vector<float3> Track::route() const {
    std::vector<float3> c;
    if(def.biome==DESERT){ const float in[][3]={{4,1010,420},{20,1060,300},{36,1000,190},{47,800,85},{57,640,62},{70,650,70},{79,860,75},{90,1010,120},{106,1030,300},{120,960,170},{129,740,60},{139,560,46},{153,520,44},{163,700,58},{169,930,90},{184,1060,230},{204,1090,340},{222,980,200},{236,1040,130},{247,900,75},{256,660,58},{270,560,60},{284,650,66},{293,860,80},{306,1010,150},{324,1070,330},{342,1000,420}};
        for(auto&q:in){ float a=q[0]*.0174533f; c.push_back(simd_make_float3(sinf(a)*q[1],cosf(a)*q[1],q[2])); } return c; }
    if(def.biome==ALPINE){ const float in[][3]={{2,640,260},{18,600,200},{33,690,110},{43,900,52},{52,760,30},{57,1010,30},{65,850,28},{70,1130,30},{79,1010,34},{88,1240,70},{104,1290,110},{119,1180,80},{130,1290,60},{141,1120,48},{147,880,32},{157,1010,30},{164,770,40},{177,660,90},{195,640,190},{213,700,130},{228,620,110},{243,690,170},{259,780,75},{272,640,60},{288,620,180},{307,690,140},{322,620,120},{341,650,240}};
        for(auto&q:in){ float a=q[0]*.0174533f; c.push_back(simd_make_float3(sinf(a)*q[1],cosf(a)*q[1],q[2])); } return c; }
    if(def.biome==CITY){ const float in[][3]={{-250,-628,900},{250,-612,900},{690,-628,60},{716,-330,26},{520,-300,26},{498,-60,24},{742,-28,28},{770,300,34},{640,470,70},{690,700,48},{430,768,42},{390,560,24},{160,540,24},{140,300,22},{330,262,24},{310,40,22},{20,60,24},{-30,330,32},{-240,380,30},{-262,640,44},{-560,700,90},{-820,560,70},{-800,250,30},{-560,215,26},{-540,-30,26},{-800,-70,30},{-846,-360,40},{-700,-600,70}}; for(auto&q:in) c.push_back(simd_make_float3(q[0]*.80f,q[1]*.80f,q[2])); return c; }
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
// a coarse picture of "how far is the road from here", needed before the hills are made: canyons follow the road, buildings keep off it
void Track::nearGrid(){ const int S=512; const float U=SIZE/S; nearD.assign(S*S,0); nearS.assign(S*S,0); par(S,[&](int j){ for(int i=0;i<S;i++){ float x=ORG+(i+.5f)*U,z=ORG+(j+.5f)*U,b=1e18f; int k=0; for(int q=0;q<n;q+=8){ float d=simd_distance_squared(p[q],f2(x,z)); if(d<b){ b=d; k=q; } } nearD[size_t(j)*S+i]=sqrtf(b); nearS[size_t(j)*S+i]=float(k)/n; } }); }
float2 Track::near(float x,float z) const { const int S=512; const float U=SIZE/S; float u=std::clamp((x-ORG)/U-.5f,0.f,S-1.01f),v=std::clamp((z-ORG)/U-.5f,0.f,S-1.01f); int i=int(u),j=int(v); u-=i;v-=j; const float*q=&nearD[size_t(j)*S+i]; return f2(lerpf(lerpf(q[0],q[1],u),lerpf(q[S],q[S+1],u),v),nearS[size_t(j)*S+i]); }
void Track::build(const TrackDef&d,const std::string&cache,std::function<void(float,const char*)> prog){
    def=d; auto say=[&](float f,const char*s){ if(prog) prog(f,s); }; say(.02f,"Drawing the road"); centreline(route()); nearGrid();
    const int N=M/2; const float C2=CELL*2; const size_t NN=size_t(N)*N; std::vector<float> g,dep; std::string file=cache+"/"+d.id+".land"; int head[2]={VERSION,N};
    if(FILE*f=fopen(file.c_str(),"rb")){ int hd[2]={}; std::vector<float> r(NN),e(NN); if(fread(hd,4,2,f)==2&&hd[0]==VERSION&&hd[1]==N&&fread(r.data(),4,NN,f)==NN&&fread(e.data(),4,NN,f)==NN){ g.swap(r); dep.swap(e); } fclose(f); }
    if(g.empty()){
        say(.08f,"Raising the hills"); g.resize(NN); par(N,[&](int j){ for(int i=0;i<N;i++) g[size_t(j)*N+i]=base(ORG+(i+.5f)*C2,ORG+(j+.5f)*C2); });
        say(.3f,"Raining on them"); dep=g; if(d.biome!=CITY) erode(g,N); if(d.biome!=CITY&&d.biome!=COAST){       // no slope steeper than real rock can stand: every point may be at most so much higher than its neighbour
            const float st=d.biome==DESERT?3.4f:1.45f, a=C2*st, b=a*1.4142f; auto H=[&](int i,int j)->float&{ return g[size_t(j)*N+i]; }; for(int j=1;j<N-1;j++)for(int i=1;i<N-1;i++) H(i,j)=std::min({H(i,j),H(i-1,j)+a,H(i,j-1)+a,H(i-1,j-1)+b,H(i+1,j-1)+b}); for(int j=N-2;j>0;j--)for(int i=N-2;i>0;i--) H(i,j)=std::min({H(i,j),H(i+1,j)+a,H(i,j+1)+a,H(i+1,j+1)+b,H(i-1,j+1)+b}); } for(size_t i=0;i<NN;i++) dep[i]=g[i]-dep[i];
        if(FILE*f=fopen(file.c_str(),"wb")){ fwrite(head,4,2,f); fwrite(g.data(),4,NN,f); fwrite(dep.data(),4,NN,f); fclose(f); } }
    say(.6f,"Cutting the road into the land");
    auto G=[&](float x,float z){                          // smooth (cubic) reading of the 4 m landscape
        float u=(x-ORG)/C2-.5f,v=(z-ORG)/C2-.5f; int i=std::clamp(int(floorf(u)),1,N-3),j=std::clamp(int(floorf(v)),1,N-3); u=std::clamp(u-i,0.f,1.f);v=std::clamp(v-j,0.f,1.f);
        auto W=[](float t,float*w){ w[0]=(1-t)*(1-t)*(1-t)/6; w[1]=(3*t*t*t-6*t*t+4)/6; w[2]=(-3*t*t*t+3*t*t+3*t+1)/6; w[3]=t*t*t/6; }; float a[4],b[4]; W(u,a); W(v,b);
        float s=0; for(int q=0;q<4;q++)for(int r=0;r<4;r++) s+=a[r]*b[q]*g[size_t(j+q-1)*N+i+r-1]; return s; };
    // the road's own height: the land underneath, smoothed until a bike can take it flat out
    y.resize(n); for(int i=0;i<n;i++) y[i]=std::max(G(p[i].x,p[i].y),d.biome==CITY?5.5f:d.biome==ALPINE?6.f:9.f)+1.0f; smooth(y,38,3);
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
        size_t o=size_t(b)*M+a; float X=ORG+(a+.5f)*CELL,Z=ORG+(b+.5f)*CELL, v=G(X,Z), e=fabsf(dist[o]); v+=fbm(X*.06f,Z*.06f,4)*2.4f*sstep(2,12,v)*(d.biome!=CITY);
        if(w0[o]>0){ float s=w1[o]/w0[o], r=e<F+6&&ry[o]<1e8f?lerpf(ry[o],s,sstep(F+1,F+6,e)):s, W=12+1.5f*std::min(fabsf(v-r),36.f), k=sstep(F+.8f,F+.8f+W,e); v=lerpf(r,v,k)-.10f*sstep(F-.5f,F+1.5f,e)*(1-k); if(e<F) v=r-.35f; }
        h[o]=v; soil[o]=dep[size_t(b/2)*N+a/2]; } });
    // barriers where the land falls away, and on the outside of the tight bends
    rail.assign(n,0); const float LIM[4][4]={{2.3f,5.6f,0,115},{3.2f,8,1.0f,80},{1.6f,4.4f,.4f,90},{0,0,0,100}}; const float*lim=LIM[d.biome];
    for(int i=0;i<n;i++) for(int s=0;s<2;s++){ float sg=s?1:-1; float2 r=rightOf(t[i])*sg, a=p[i]+r*(F+7),b=p[i]+r*(F+17); float d1=y[i]-map(a.x,a.y), d2=y[i]-map(b.x,b.y); bool bend=curv[i]*sg<-1/lim[3]; if(d.biome==CITY||d1>lim[0]||d2>lim[1]||(bend&&d2>lim[2])) rail[i]|=1<<s; }   // only where a fall would hurt
    for(int s=0;s<2;s++){ uint8_t bit=1<<s; auto has=[&](int i){ return (rail[wrap(i)]&bit)!=0; }; auto runs=[&](bool from,int gap){ for(int i=0;i<n;i++) if(has(i)==from&&has(i+1)!=from){ int k=1; while(k<gap&&has(i+k)!=from) k++; if(k<gap) for(int q=1;q<k;q++){ if(from) rail[wrap(i+q)]|=bit; else rail[wrap(i+q)]&=~bit; } } }; runs(true,36); runs(false,30); }
    roof0=roof1=0; if(def.biome==CITY){ roof0=len*.805f; roof1=len*.925f; }
    if(def.biome==ALPINE){ const int L=132; float best=-1e9f; for(int i=300;i<n-L-60;i+=6) for(int s=-1;s<=1;s+=2){ float up=1e9f,cv=0; for(int j=0;j<=L;j+=12){ float3 a=at((i+j)*ds,s*34.f), b=at((i+j)*ds,-s*34.f); up=std::min(up,map(a.x,a.z)-std::max(y[i+j],map(b.x,b.z))); cv=std::max(cv,fabsf(curv[i+j])); } float2 op=rightOf(t[wrap(i+L/2)])*float(-s); float sunny=op.x*sinf(def.sunAz)+op.y*cosf(def.sunAz); float sc=std::min(up,14.f)+.10f*y[i]-(cv>1/70.f?30:0)+(sunny>.35f?9:sunny*8)-(up<4?60:0); if(sc>best){ best=sc; roof0=i*ds; roof1=(i+L)*ds; roofSide=s; } } }
    sites.clear(); const float out=def.half+VERGE;
    if(def.biome==DESERT){ float best=-1e9f; int arch=0; for(int i=300;i<n-200;i+=10){ float cv=0; for(int q=-60;q<=60;q+=10) cv=std::max(cv,fabsf(curv[wrap(i+q)])); if(cv>1/350.f) continue; float3 a=at(i,22),b=at(i,-22); float h=std::min(map(a.x,a.z),map(b.x,b.z))-y[i]; if(h>best){ best=h; arch=i; } } float3 p=at(arch*ds,0); p.y=y[arch]; sites.push_back({p,dir(arch),arch*ds,0,0,1,def.seed});
        best=1e9f; int di=0,sd=1; for(int i=400;i<n-300;i+=20) for(int s=-1;s<=1;s+=2){ if(abs(i-arch)<500) continue; float worst=0; for(int f=-30;f<=30;f+=10)for(int r=8;r<=34;r+=6){ float3 q=at((i+f)*ds,s*(out+r)); worst=std::max(worst,fabsf(map(q.x,q.z)-y[wrap(i+f)]+.6f)); } if(s<0) worst+=2; if(worst<best){ best=worst; di=i; sd=s; } } p=at(di*ds,sd*(out+17)); p.y=map(p.x,p.z); sites.push_back({p,dir(di),di*ds,24,1,sd,0}); }
    if(def.biome==ALPINE) for(int k=0,made=0;k<900&&made<14;k++){ float s=h01(k,71)*len, sd=h01(k,72)<.5f?-1:1, d=out+13+h01(k,73)*22; float3 p=at(s,sd*d); float h=map(p.x,p.z), sl=hypotf(map(p.x+6,p.z)-map(p.x-6,p.z),map(p.x,p.z+6)-map(p.x,p.z-6))/12; if(h<3||sl>.17f||roadDist(p.x,p.z)<def.half+13||h>150||fabsf(h-y[wrap(int(s))])>5||(s>roof0-60&&s<roof1+60)) continue; bool near=false; for(auto&o:sites) near|=hypotf(o.p.x-p.x,o.p.z-p.z)<34; if(near) continue; p.y=h; sites.push_back({p,dir(int(s))+(sd>0?1.57f:-1.57f)+(h01(k,74)-.5f)*.5f,s,8.5f,2,int(sd),k}); made++; }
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
