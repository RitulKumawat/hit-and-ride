// Coming off: the rider becomes fifteen joints held together by sticks, the bike slides on alone; then he gets up and runs back to it.
#include "race.h"
#include "math.h"
static float mix(float a,float b,float k){ return a+(b-a)*k; }
static float ease(float rate){ return 1-expf(-DT*rate); }
static float smooth(float x){ x=std::clamp(x,0.f,1.f); return x*x*(3-2*x); }
enum { PEL, NECK, HEAD, SL, SR, EL, ER, WL, WR, HL, HR, KL, KR, AL, AR };
// joints of a person standing straight with arms out (metres, x to the right): only the distances matter
static const float3 STAND[15]={{0,.998f,.03f},{0,1.483f,-.029f},{0,1.645f,.02f},{-.187f,1.432f,-.03f},{.187f,1.432f,-.03f},{-.441f,1.413f,-.045f},{.441f,1.413f,-.045f},{-.675f,1.422f,-.035f},{.675f,1.422f,-.035f},{-.081f,.944f,.025f},{.081f,.944f,.025f},{-.118f,.518f,-.002f},{.118f,.518f,-.002f},{-.152f,.099f,-.031f},{.152f,.099f,-.031f}};
// the same joints on the bike, in the bike's own space
static const float3 SEAT[15]={{0,.935f,-.33f},{0,1.335f,-.056f},{0,1.485f,.015f},{-.187f,1.295f,-.075f},{.187f,1.295f,-.075f},{-.345f,1.11f,-.05f},{.345f,1.11f,-.05f},{-.335f,1.139f,.155f},{.335f,1.139f,.155f},{-.081f,.90f,-.32f},{.081f,.90f,-.32f},{-.20f,.72f,.02f},{.20f,.72f,.02f},{-.235f,.405f,-.33f},{.235f,.405f,-.33f}};
static const int STICK[][2]={{PEL,NECK},{NECK,HEAD},{NECK,SL},{NECK,SR},{SL,SR},{SL,EL},{EL,WL},{SR,ER},{ER,WR},{PEL,HL},{PEL,HR},{HL,HR},{HL,KL},{KL,AL},{HR,KR},{KR,AR},{SL,HR},{SR,HL},{SL,HL},{SR,HR},{PEL,SL},{PEL,SR},{NECK,HL},{NECK,HR},{HEAD,SL},{HEAD,SR}};
struct Gap { int a,b; float least; }; static const Gap APART[]={{HEAD,PEL,.52f},{SL,WL,.20f},{SR,WR,.20f},{HL,AL,.34f},{HR,AR,.34f},{KL,KR,.15f},{AL,AR,.13f},{NECK,KL,.36f},{NECK,KR,.36f},{NECK,EL,.24f},{NECK,ER,.24f},{PEL,WL,.17f},{PEL,WR,.17f},{HEAD,WL,.17f},{HEAD,WR,.17f}};
static const float THICK[15]={.13f,.12f,.135f,.10f,.10f,.06f,.06f,.055f,.055f,.11f,.11f,.075f,.075f,.07f,.07f};
static float3 bend(float3 S,float3 T,float a,float c,float3 pole){ float3 d=T-S; float L=std::max(1e-4f,length(d)), m=(a+c)*.999f; if(L>m){ d*=m/L; L=m; } float3 u=d/L; float k=(a*a+L*L-c*c)/(2*L), h=sqrtf(std::max(0.f,a*a-k*k)); float3 p=pole-u*dot(pole,u); return S+u*k+normalize(p)*h; }

void Race::seated(const Body&k,float3*o) const {
    float cl=cosf(k.lean),sl=sinf(k.lean),cg=cosf(k.grade),sg=sinf(k.grade),cy=cosf(k.yaw),sy=sinf(k.yaw); for(int i=0;i<15;i++){ float3 p=SEAT[i]; float x=p.x*cl+p.y*sl, y=p.y*cl-p.x*sl, z=p.z, y2=y*cg+z*sg, z2=z*cg-y*sg; o[i]=v3(k.x+cy*x+sy*z2,k.y+y2,k.z-sy*x+cy*z2); } }
// on foot: standing, crouching (crouch = 1), running (from k.frun and the stride k.fph)
void Race::stand(Body&k,float crouch,float3*o) const {
    const Track&T=*trk; float g=T.ground(k.fx,k.fz,T.project(k.fx,k.fz,k.hint)), run=std::clamp(k.frun/5.f,0.f,1.f), ph=k.fph; const float3 up=v3(0,1,0), f=v3(sinf(k.fyaw),0,cosf(k.fyaw)), r=v3(cosf(k.fyaw),0,-sinf(k.fyaw)), at=v3(k.fx,g,k.fz);
    float hip=.955f-.44f*crouch-.05f*run+.05f*run*fabsf(sinf(ph)), over=.08f+.27f*run+.95f*crouch, tw=.20f*run*sinf(ph); float3 tu=up*cosf(over)+f*sinf(over), rs=r*cosf(tw)+f*sinf(tw), rh=r*cosf(tw)-f*sinf(tw);
    o[PEL]=at+up*hip-f*(.12f*crouch); o[NECK]=o[PEL]+tu*.485f; o[HEAD]=o[NECK]+normalize(tu*.5f+up*.6f+f*.1f)*.168f;
    for(int s=0;s<2;s++){ float x=s?1:-1, p=ph+(s?float(M_PI):0), arm=-sinf(p)*run; o[SL+s]=o[NECK]+rs*(x*.187f)-tu*.05f; o[HL+s]=o[PEL]+rh*(x*.081f)-up*.05f;
        float3 foot=at+r*(x*(.10f+.05f*crouch))+f*(.52f*run*sinf(p)+crouch*(s?.24f:-.26f))+up*(.10f+run*.40f*std::max(0.f,cosf(p))); o[KL+s]=bend(o[HL+s],foot,.427f,.421f,f+r*(x*.15f)); o[AL+s]=foot;
        float3 hand=o[SL+s]-up*(.44f-.22f*run+.06f*crouch)+f*(.08f+.34f*arm+.12f*run+.24f*crouch)+r*(x*(.09f-.05f*run)); o[EL+s]=bend(o[SL+s],hand,.255f,.235f,r*(x*.45f)-f*.9f-up*.2f); o[WL+s]=hand; } }

void Race::fall(int i,int by,float3 push,float keepBike,float keepRider){
    Body&k=b[i]; if(k.state!=RIDING||k.done||clock<=0) return; float v=k.speed; float3 f=v3(sinf(k.yaw),0,cosf(k.yaw)), r=v3(cosf(k.yaw),0,-sinf(k.yaw));
    Doll&D=doll[i]; seated(k,D.p); D.quiet=0; float3 vel=f*(v*keepRider)+push+v3(0,.9f+.9f*rnd(),0), spin=r*(1.2f+3.4f*rnd()+v*.03f)+f*((rnd()-.5f)*5)+v3(0,(rnd()-.5f)*4,0), c=D.p[PEL]; for(int j=0;j<15;j++){ float3 u=vel+cross(spin,D.p[j]-c)+v3(rnd()-.5f,rnd()-.5f,rnd()-.5f)*.8f; D.q[j]=D.p[j]-u*DT; }
    float sd=dot(push,r); k.tip=fabsf(k.lean)>.25f?(k.lean>0?1:-1):fabsf(sd)>.4f?(sd>0?1:-1):rnd()<.5f?-1:1; k.bvx=f.x*v*keepBike+push.x*.35f; k.bvz=f.z*v*keepBike+push.z*.35f; k.bspin=(rnd()-.5f)*5+k.tip*1.2f;
    k.state=FALL; k.stateT=0; k.act=0; k.weapon=k.weapon==BATON?BATON:FIST; k.hp=0; k.wob=k.shove=0; k.falls++; k.throttle=0; events.push_back({FELL,i,v/60,by}); if(i==0) slow=1; }

void Race::dollStep(int i,bool pull){
    Doll&D=doll[i]; const Track&T=*trk; const Body&k=b[i]; auto q0=T.project(D.p[PEL].x,D.p[PEL].z,k.hint); float sum=0, grip=1+std::clamp((hypotf(D.p[PEL].x-k.x,D.p[PEL].z-k.z)-6)*.09f,0.f,2.f);      // never far from his bike
    for(int j=0;j<15;j++){ float3 v=(D.p[j]-D.q[j])*.9992f; float l=length(v); if(l>.75f) v*=.75f/l; D.q[j]=D.p[j]; D.p[j]+=v+v3(0,-G*DT*DT,0); }
    float3 rt=D.p[HR]-D.p[HL], up=D.p[NECK]-D.p[PEL], face=cross(rt,up); face=length(face)>1e-5f?normalize(face):v3(0,0,1);      // which way the belly points
    for(int s=0;s<2;s++){ float3 kn=D.p[KL+s], m=(D.p[HL+s]+D.p[AL+s])*.5f; if(dot(kn-m,face)<.03f) D.p[KL+s]+=face*.004f; float3 el=D.p[EL+s]; m=(D.p[SL+s]+D.p[WL+s])*.5f; if(dot(el-m,face)>-.01f) D.p[EL+s]-=face*.003f; }      // knees bend forward, elbows backward
    for(int it=0;it<7;it++){ for(auto&s:STICK){ float3 d=D.p[s[1]]-D.p[s[0]]; float l=std::max(1e-4f,length(d)), L=length(STAND[s[1]]-STAND[s[0]]); d*=(l-L)/l*.5f; D.p[s[0]]+=d; D.p[s[1]]-=d; } for(auto&g:APART){ float3 d=D.p[g.b]-D.p[g.a]; float l=std::max(1e-4f,length(d)); if(l>=g.least) continue; d*=(l-g.least)/l*.5f; D.p[g.a]+=d; D.p[g.b]-=d; } }
    for(int j=0;j<15;j++){ float3&p=D.p[j],&o=D.q[j]; auto q=T.project(p.x,p.z,q0.i); float g=T.ground(p.x,p.z,q)+THICK[j]; bool soft=fabsf(q.d)>T.def.half+.8f; if(p.y<g){ float vy=p.y-o.y; p.y=g; o.y=p.y+std::min(0.f,vy)*(soft?.10f:.24f); float3 v=p-o; float l=hypotf(v.x,v.z), cut=(soft?19.f:14.5f)*grip*DT*DT; float keep=l>1e-6f?std::max(0.f,l-cut)/l:0; o.x=p.x-v.x*keep; o.z=p.z-v.z*keep; }
        float bar=T.bar()-.12f; int side=q.d>0; if(fabsf(q.d)>bar&&fabsf(q.d)<bar+1.1f&&(T.rail[q.i]>>side&1)&&p.y<g+(T.def.biome==CITY?1.1f:.80f)){ float sg=side?1:-1; float3 n=v3(T.t[q.i].y,0,-T.t[q.i].x)*sg; float pen=fabsf(q.d)-bar, vn=dot(p-o,n); p-=n*pen; if(vn>0) o=p-((p-o)-n*(vn*1.30f+dot(p-o,n)-vn)); }
        sum+=length(D.p[j]-D.q[j]); }
    D.quiet=sum/15/DT<1.15f?D.quiet+DT:0; }

// the bike without its rider, and the rider without his bike
void Race::tumble(int i){
    Body&k=b[i]; const Track&T=*trk; Doll&D=doll[i]; k.stateT+=DT; k.sore=std::max(0.f,k.sore-DT); k.throttle=mix(k.throttle,0,ease(6)); k.rpm=mix(k.rpm,k.state==FALL?.30f:.12f,ease(3)); k.brake=0; k.steer=mix(k.steer,k.tip*.6f,ease(3)); k.shake=0; k.pitch=mix(k.pitch,0,ease(4));
    float sp=hypotf(k.bvx,k.bvz); if(sp>.02f){ float ahead=((k.x-D.p[PEL].x)*k.bvx+(k.z-D.p[PEL].z)*k.bvz)/sp, cut=std::min(sp,(6.f+.30f*sp+(k.off>.5f?4.f:0.f))*std::clamp(1+ahead*.07f,.30f,2.6f)*DT); k.bvx*=1-cut/sp; k.bvz*=1-cut/sp; k.x+=k.bvx*DT; k.z+=k.bvz*DT; k.yaw=remainderf(k.yaw+k.bspin*std::min(1.f,sp/6)*DT,6.2831853f); k.bspin*=expf(-.7f*DT); } k.speed=sp; k.lat=0;
    auto n=T.project(k.x,k.z,k.hint); float bar=T.bar()-.55f; int side=n.d>0; if(fabsf(n.d)>bar&&fabsf(n.d)<bar+2.5f&&(T.rail[n.i]>>side&1)){ float sg=side?1:-1; float2 rt=simd_make_float2(T.t[n.i].y,-T.t[n.i].x)*sg; float push=fabsf(n.d)-bar, vn=k.bvx*rt.x+k.bvz*rt.y; k.x-=rt.x*push; k.z-=rt.y*push; n.d=sg*bar; if(vn>0){ k.bvx-=rt.x*vn*1.35f; k.bvz-=rt.y*vn*1.35f; if(vn>1.5f){ k.bspin+=(rnd()-.5f)*vn*.9f; events.push_back({HIT_RAIL,i,std::min(1.f,vn/10)}); } } }
    k.d=n.d; k.hint=n.i; k.off=sstep(T.def.half+.1f,T.def.half+2.2f,fabsf(n.d)); count(i,n.s);
    if(k.state!=MOUNT) k.lean=mix(k.lean,k.tip*1.44f,ease(6)); { float2 h=simd_make_float2(sinf(k.yaw),cosf(k.yaw))*.7f; float hf=T.ground(k.x+h.x,k.z+h.y,T.project(k.x+h.x,k.z+h.y,n.i)), hr=T.ground(k.x-h.x,k.z-h.y,T.project(k.x-h.x,k.z-h.y,n.i)), sl=sinf(k.lean); k.y=mix(k.y,(hf+hr)/2+.29f*sl*sl,ease(30)); k.grade=mix(k.grade,atan2f(hf-hr,1.4f),ease(14)); }
    const bool gone=k.y<.3f||fabsf(k.d)>60||D.p[PEL].y<.2f;
    if(k.state==FALL){ dollStep(i,true); if((D.quiet>.22f&&k.stateT>.8f&&sp<3)||k.stateT>6.5f){ k.state=LIE; k.stateT=0; } }
    else if(k.state==LIE){ dollStep(i,true); if(k.stateT>.45f){ k.state=RUN; k.stateT=0; for(int j=0;j<15;j++) D.q[j]=D.p[j]; k.fx=D.p[PEL].x; k.fz=D.p[PEL].z; k.fyaw=atan2f(k.x-k.fx,k.z-k.fz); k.frun=0; k.fph=0; } }
    else if(k.state==RUN){ const float up=.95f; float3 to[15]; float dx=k.x-k.fx, dz=k.z-k.fz, d=hypotf(dx,dz); if(k.stateT>up*.75f){ float want=atan2f(dx,dz); k.fyaw=remainderf(k.fyaw+remainderf(want-k.fyaw,6.2831853f)*ease(9),6.2831853f); k.frun=mix(k.frun,std::min(i?6.4f:7.0f,1.2f+std::max(0.f,d-.7f)*3),ease(4)); k.fx+=sinf(k.fyaw)*k.frun*DT; k.fz+=cosf(k.fyaw)*k.frun*DT; k.fph=fmodf(k.fph+(4.2f+k.frun*1.02f)*DT,6.2831853f); }
        stand(k,1-smooth((k.stateT-.15f)/(up-.1f)),to); float w=smooth(k.stateT/(up*.55f)); for(int j=0;j<15;j++) D.p[j]=w<1?D.q[j]+(to[j]-D.q[j])*w:to[j];
        if((d<.85f&&k.stateT>up)||k.stateT>14){ k.state=MOUNT; k.stateT=0; for(int j=0;j<15;j++) D.q[j]=D.p[j]; k.bvx=k.bvz=0; } }
    else if(k.state==MOUNT){ const float all=1.15f; float u=k.stateT/all, l=smooth(u/.70f); k.lean=k.tip*1.44f*(1-l); int j0=n.i; float th=T.dir(j0); k.yaw=remainderf(k.yaw+remainderf(th-k.yaw,6.2831853f)*ease(2.6f*l),6.2831853f); float3 to[15]; seated(k,to); float w=smooth((u-.30f)/.62f); for(int j=0;j<15;j++) D.p[j]=D.q[j]+(to[j]-D.q[j])*w+v3(0,.22f*sinf(float(M_PI)*w)*(j==AL||j==KL?1.4f:.4f),0);
        if(u>=1){ k.state=RIDING; k.stateT=0; k.lean=0; k.speed=1.5f; k.gear=1; k.hp=.65f; k.safe=3; k.cool=.6f; k.steer=0; k.vy=0; events.push_back({BACK,i,1}); } }
    if(gone){ k.state=RIDING; place(k,k.s,std::clamp(k.d,-2.f,2.f),10); k.safe=3; events.push_back({RESET,i,1}); } }

// ================================================================ one moment on disk: everything needed to draw it again
void Race::write(FILE*f,const std::vector<Event>&ev) const {
    float h[4]={t,clock,copT,busted?1.f:0.f}; int32_t c[3]={int32_t(b.size()),int32_t(car.size()),int32_t(ev.size())}; fwrite(h,sizeof h,1,f); fwrite(c,sizeof c,1,f); fwrite(b.data(),sizeof(Body),b.size(),f); for(size_t i=0;i<b.size();i++) if(b[i].state!=RIDING&&b[i].state!=AWAY) fwrite(doll[i].p,sizeof doll[i].p,1,f); fwrite(car.data(),sizeof(Car),car.size(),f); if(c[2]>0) fwrite(ev.data(),sizeof(Event),c[2],f); }
bool Race::read(FILE*f){
    float h[4]; int32_t c[3]; if(fread(h,sizeof h,1,f)!=1||fread(c,sizeof c,1,f)!=1||c[0]<1||c[0]>64||c[1]<0||c[1]>400||c[2]<0||c[2]>4000) return false; t=h[0]; clock=h[1]; copT=h[2]; busted=h[3]>.5f; b.resize(c[0]); doll.resize(c[0]); car.resize(c[1]); events.resize(c[2]);
    if(fread(b.data(),sizeof(Body),c[0],f)!=size_t(c[0])) return false; for(int i=0;i<c[0];i++) if(b[i].state!=RIDING&&b[i].state!=AWAY&&fread(doll[i].p,sizeof doll[i].p,1,f)!=1) return false; return fread(car.data(),sizeof(Car),c[1],f)==size_t(c[1])&&fread(events.data(),sizeof(Event),c[2],f)==size_t(c[2]); }
