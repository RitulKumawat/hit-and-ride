// Coming off: the rider becomes fifteen joints held together by sticks, the bike slides on alone; then he gets up and runs back to it.
#include "race.h"
#include "math.h"
#include <array>
static float mix(float a,float b,float k){ return a+(b-a)*k; }
static float ease(float rate){ return 1-expf(-DT*rate); }
static float smooth(float x){ x=std::clamp(x,0.f,1.f); return x*x*(3-2*x); }
enum { PEL, NECK, HEAD, SL, SR, EL, ER, WL, WR, HL, HR, KL, KR, AL, AR };
// joints of a person standing straight with arms out (metres, x to the right): only the distances matter
static const float3 STAND[15]={{0,.998f,.03f},{0,1.483f,-.029f},{0,1.645f,.02f},{-.187f,1.432f,-.03f},{.187f,1.432f,-.03f},{-.441f,1.413f,-.045f},{.441f,1.413f,-.045f},{-.675f,1.422f,-.035f},{.675f,1.422f,-.035f},{-.081f,.944f,.025f},{.081f,.944f,.025f},{-.118f,.518f,-.002f},{.118f,.518f,-.002f},{-.152f,.099f,-.031f},{.152f,.099f,-.031f}};
static const int STICK[][2]={{PEL,NECK},{NECK,HEAD},{NECK,SL},{NECK,SR},{SL,SR},{SL,EL},{EL,WL},{SR,ER},{ER,WR},{PEL,HL},{PEL,HR},{HL,HR},{HL,KL},{KL,AL},{HR,KR},{KR,AR},{SL,HR},{SR,HL},{SL,HL},{SR,HR},{PEL,SL},{PEL,SR},{NECK,HL},{NECK,HR},{HEAD,SL},{HEAD,SR}};
struct Gap { int a,b; float least; }; static const Gap APART[]={{HEAD,PEL,.52f},{SL,WL,.20f},{SR,WR,.20f},{HL,AL,.34f},{HR,AR,.34f},{KL,KR,.15f},{AL,AR,.13f},{NECK,KL,.36f},{NECK,KR,.36f},{NECK,EL,.24f},{NECK,ER,.24f},{PEL,WL,.17f},{PEL,WR,.17f},{HEAD,WL,.17f},{HEAD,WR,.17f}};
static const float THICK[15]={.13f,.12f,.135f,.10f,.10f,.06f,.06f,.055f,.055f,.11f,.11f,.075f,.075f,.07f,.07f};
static float3 bend(float3 S,float3 T,float a,float c,float3 pole){ float3 d=T-S; float L=std::max(1e-4f,length(d)), m=(a+c)*.999f; if(L>m){ d*=m/L; L=m; } float3 u=d/L; float k=(a*a+L*L-c*c)/(2*L), h=sqrtf(std::max(0.f,a*a-k*k)); float3 p=pole-u*dot(pole,u); return S+u*k+normalize(p)*h; }

// the joints on the bike, in the bike's own space
static const std::array<float3,15>& seatOf(int bike){ static const std::vector<std::array<float3,15>> SEATS=[]{ std::vector<std::array<float3,15>> v(bikeList().size()); for(size_t i=0;i<v.size();i++) seatJoints(bikeList()[i].seat,v[i].data()); return v; }(); return SEATS[bike]; }
static float3 onBike(const Body&k,float3 p){ float cl=cosf(k.lean),sl=sinf(k.lean),cg=cosf(k.grade),sg=sinf(k.grade),cy=cosf(k.yaw),sy=sinf(k.yaw),x=p.x*cl+p.y*sl,y=p.y*cl-p.x*sl,z=p.z,y2=y*cg+z*sg,z2=z*cg-y*sg; return v3(k.x+cy*x+sy*z2,k.y+y2,k.z-sy*x+cy*z2); }
void Race::seated(const Body&k,float3*o) const { const auto&S=seatOf(k.bike); for(int i=0;i<15;i++) o[i]=onBike(k,S[i]); }

// ================================================================ on foot
// A pose is given by a few points only: hips, how far he bends forward, ankles, hands. Knees and elbows follow from the length of the bones.
constexpr float THIGH=.427f, SHIN=.421f, UPPER=.255f, LOWER=.235f, ANKLE=.090f, BALL=.13f, HEEL=.05f;      // metres; ANKLE = its height over the ground, BALL and HEEL = how far ahead of it and behind it the foot stands on them
constexpr float UP_T=1.14f, LIFT_T=.78f, MOUNT_T=1.62f;            // seconds: to get up, to put the bike on its wheels, to be back in the seat
struct Figure { float3 pel, f, ankle[2], hand[2], elbow[2], toe[2]; float lean=0, side=0, hipTwist=0, twist=0, high=0; bool arms=false; };      // f = where he looks; high = knees point up (1) or forward (0); arms = the elbows are given
static float3 within(float3 from,float3 to,float most){ float3 d=to-from; float l=length(d); return l>most?from+d*(most/l):to; }
static void build(Figure&F,float3*o){
    const float3 up=v3(0,1,0), f=F.f, r=v3(f.z,0,-f.x); auto turned=[&](float a){ return r*cosf(a)+f*sinf(a); }; const float3 rh=turned(F.hipTwist), rs=turned(F.twist), tu=normalize(up*cosf(F.lean)+f*sinf(F.lean)+r*F.side);
    o[PEL]=F.pel; o[NECK]=F.pel+tu*.487f; o[HEAD]=o[NECK]+normalize(tu*.45f+up*.62f+f*.14f)*.168f;
    for(int s=0;s<2;s++){ const float x=s?1:-1; o[SL+s]=o[NECK]+rs*(x*.187f)-tu*.05f; o[HL+s]=F.pel+rh*(x*.081f)-up*.052f; F.ankle[s]=within(o[HL+s],F.ankle[s],THIGH+SHIN-.004f); o[AL+s]=F.ankle[s]; o[KL+s]=bend(o[HL+s],o[AL+s],THIGH,SHIN,f*(1-F.high)+up*F.high+r*(x*.13f));
        F.hand[s]=within(o[SL+s],F.hand[s],UPPER+LOWER-.004f); o[WL+s]=F.hand[s]; o[EL+s]=F.arms?F.elbow[s]:bend(o[SL+s],o[WL+s],UPPER,LOWER,r*(x*.55f)-f*.8f-up*.35f); } }
// One leg while walking or running. The foot that stands on the ground moves back exactly as fast as the body moves forward, so it never slides.
static float strideOf(float v){ return .80f+.55f*v; }              // metres for two steps
struct Leg { float z, y, down; };                                  // the ankle, seen from the body; how far the toes point down (radians)
static Leg legAt(float v,float u){
    const float run=sstep(1.7f,3.8f,v), L=strideOf(v), duty=std::min(lerpf(.62f,.36f,run),.96f/L), len=duty*L, front=len*lerpf(.50f,.40f,run), off=lerpf(.80f,1.05f,run), land=-lerpf(.30f,.06f,run); u-=floorf(u);
    auto on=[&](float q){ float d=q<.20f?land*(1-q/.20f):q>.52f?off*powf((q-.52f)/.48f,1.5f):0, ball=front-q*len, c=cosf(d), s=sinf(d); return d>=0?Leg{ball-BALL*c+ANKLE*s,BALL*s+ANKLE*c,d}:Leg{ball-BALL-HEEL+HEEL*c+ANKLE*s,-HEEL*s+ANKLE*c,d}; };
    if(u<duty) return on(u/duty); const Leg a=on(1), b=on(0); const float t=(u-duty)/(1-duty), t2=t*t, t3=t2*t, m=-.42f*L*(1-duty), lift=lerpf(.045f,.40f,sstep(1.6f,6.2f,v));
    return {(2*t3-3*t2+1)*a.z+(t3-2*t2+t)*m+(3*t2-2*t3)*b.z+(t3-t2)*m,mix(a.y,b.y,smooth(t))+lift*sinf(float(M_PI)*powf(t,.80f)),mix(a.down,b.down,smooth(t))+run*.60f*sinf(float(M_PI)*t)*(1-t)}; }
static float3 toeDir(float3 f,float down){ return f*cosf(down)-v3(0,1,0)*sinf(down); }
static float soilAt(const Track&T,float x,float z,int hint){ return T.ground(x,z,T.project(x,z,hint)); }
static Figure striding(const Track&T,const Body&k){
    const float v=std::max(k.frun,0.f), go=sstep(.12f,.85f,v), run=sstep(1.7f,3.8f,v), L=strideOf(v), duty=std::min(lerpf(.62f,.36f,run),.96f/L), u0=k.fph/6.2831853f; const float3 up=v3(0,1,0), f=v3(sinf(k.fyaw),0,cosf(k.fyaw)), r=v3(f.z,0,-f.x), at=v3(k.fx,soilAt(T,k.fx,k.fz,k.hint),k.fz); Figure F; F.f=f;
    const float bob=cosf(2*(k.fph-6.2831853f*duty*.5f)), sway=cosf(k.fph-6.2831853f*duty*.5f); float hip=lerpf(.985f,lerpf(.960f,.915f,run),go)+go*bob*lerpf(.014f,-.034f,run); F.lean=.03f+.036f*v; F.hipTwist=-go*lerpf(.10f,.17f,run)*cosf(k.fph); F.twist=go*lerpf(.12f,.26f,run)*cosf(k.fph); F.side=-go*.018f*sway;
    for(int s=0;s<2;s++){ const float x=s?1:-1; Leg q=legAt(v,u0+s*.5f); q.z*=go; q.y=mix(ANKLE,q.y,go); q.down*=go; float3 a=at+f*(q.z+.02f)+r*(x*lerpf(.105f,.062f,run)); a.y=soilAt(T,a.x,a.z,k.hint)+q.y; F.ankle[s]=a; F.toe[s]=toeDir(normalize(f+r*(x*.12f)),q.down); }
    F.pel=at+up*hip-r*(go*lerpf(.022f,.010f,run)*sway)+f*(.015f*v); for(int s=0;s<2;s++){ const float3 a=F.ankle[s]; const float flat=hypotf(a.x-F.pel.x,a.z-F.pel.z), u=u0+s*.5f; if(u-floorf(u)<duty) F.pel.y=std::min(F.pel.y,a.y+.052f+sqrtf(std::max(.05f,.838f*.838f-flat*flat))); }      // no leg is longer than it is
    // the arms swing against the legs; the faster he goes, the more the elbows bend
    const float3 rs=r*cosf(F.twist)+f*sinf(F.twist), tu=normalize(up*cosf(F.lean)+f*sinf(F.lean)+r*F.side); F.arms=true; for(int s=0;s<2;s++){ const float x=s?1:-1, c=-cosf(k.fph+s*float(M_PI)), a=go*(lerpf(.34f,.72f,run)*c-.16f*run)+.05f, e=lerpf(.24f,1.50f,run*go)+.28f*run*c; const float3 sh=F.pel+tu*.487f+rs*(x*.187f)-tu*.05f, d1=normalize(f*sinf(a)-up*cosf(a)+r*(x*lerpf(.16f,.26f,run))), d2=normalize(f*sinf(a+e)-up*cosf(a+e)-r*(x*lerpf(.02f,.34f,run))); F.elbow[s]=sh+d1*UPPER; F.hand[s]=F.elbow[s]+d2*LOWER; }
    return F; }
// Getting up: four pictures, and a smooth way through them. Whoever lies on his belly pushes himself up on hands and knees, whoever lies on his back sits up first.
struct Shot_ { float t; float3 pel; float lean; float3 ankle[2], hand[2]; float down[2], high; };
static const Shot_ BELLY[4]={ {.44f,{0,.47f,-.20f},1.36f,{{-.13f,.13f,-.62f},{.13f,.13f,-.62f}},{{-.21f,.05f,.33f},{.21f,.05f,.33f}},{1.35f,1.35f},0}, {.74f,{0,.55f,-.10f},.72f,{{-.12f,.13f,-.50f},{.12f,.09f,.18f}},{{-.24f,.30f,.30f},{.16f,.56f,.22f}},{1.25f,0},0}, {1.00f,{.02f,.80f,-.04f},.52f,{{-.11f,.11f,-.30f},{.11f,.09f,.12f}},{{-.25f,.62f,.16f},{.20f,.66f,.20f}},{.75f,0},0}, {1.30f,{0,.96f,0},.08f,{{-.105f,.09f,-.02f},{.105f,.09f,.05f}},{{-.27f,.80f,.06f},{.27f,.80f,.06f}},{0,0},0} };
static const Shot_ BACK_[4]={ {.44f,{0,.15f,-.28f},-.12f,{{-.15f,.09f,.27f},{.15f,.09f,.24f}},{{-.30f,.05f,-.46f},{.30f,.05f,-.46f}},{0,0},.75f}, {.74f,{0,.32f,-.14f},.72f,{{-.14f,.09f,.10f},{.14f,.09f,.04f}},{{-.30f,.12f,-.10f},{.24f,.34f,.30f}},{0,0},.35f}, {1.00f,{0,.70f,-.07f},.66f,{{-.12f,.09f,.06f},{.12f,.09f,.02f}},{{-.18f,.52f,.22f},{.18f,.52f,.22f}},{0,0},0}, {1.30f,{0,.96f,0},.08f,{{-.105f,.09f,.04f},{.105f,.09f,.0f}},{{-.27f,.80f,.06f},{.27f,.80f,.06f}},{0,0},0} };
static Figure rising(const Track&T,const Body&k){
    const Shot_*S=k.landed?BACK_:BELLY; const float t=std::clamp(k.stateT*(1.30f/UP_T),S[0].t,S[3].t); int i=0; while(i<2&&t>S[i+1].t) i++; const float h=S[i+1].t-S[i].t, u=(t-S[i].t)/h, u2=u*u, u3=u2*u; auto way=[&](auto get){ auto a=get(S[i]), b=get(S[i+1]); auto slope=[&](int n){ int p=std::max(0,n-1), q=std::min(3,n+1); return n==0||n==3?(b-b):(get(S[q])-get(S[p]))*(1/(S[q].t-S[p].t)); }; return a*(2*u3-3*u2+1)+slope(i)*(h*(u3-2*u2+u))+b*(3*u2-2*u3)+slope(i+1)*(h*(u3-u2)); };
    const float3 f=v3(sinf(k.fyaw),0,cosf(k.fyaw)), r=v3(f.z,0,-f.x); auto spot=[&](float3 p){ float3 w=v3(k.fx,0,k.fz)+r*p.x+f*p.z; w.y=soilAt(T,w.x,w.z,k.hint)+p.y; return w; };
    Figure F; F.f=f; F.pel=spot(way([](const Shot_&q){ return q.pel; })); F.lean=way([](const Shot_&q){ return q.lean; }); F.high=std::clamp(way([](const Shot_&q){ return q.high; }),0.f,1.f); for(int s=0;s<2;s++){ F.ankle[s]=spot(way([s](const Shot_&q){ return q.ankle[s]; })); F.hand[s]=spot(way([s](const Shot_&q){ return q.hand[s]; })); F.toe[s]=toeDir(f,way([s](const Shot_&q){ return q.down[s]; })); } return F; }
// Back on the bike: squat beside it, pull it up by the bar and the tail while stepping closer, take both grips, swing a leg over the seat, feet on the pegs.
static float3 path(const float*t,const float3*p,int n,float x){ if(x<=t[0]) return p[0]; for(int i=1;i<n;i++) if(x<t[i]) return p[i-1]+(p[i]-p[i-1])*smooth((x-t[i-1])/(t[i]-t[i-1])); return p[n-1]; }
static Figure mounting(const Track&T,const Body&k){
    const float t=k.stateT, tip=k.tip, p=1-fabsf(k.lean)/1.44f, v=std::clamp((t-LIFT_T)/(MOUNT_T-.36f-LIFT_T),0.f,1.f); const float3 up=v3(0,1,0), f=v3(sinf(k.yaw),0,cosf(k.yaw)), a=v3(f.z,0,-f.x)*tip; const auto&S=seatOf(k.bike); const int out=tip>0?1:0, in=1-out;      // a = from the bike to the side it fell on, where he stands; out = his leg and hand away from the bike once he looks ahead
    auto ground=[&](float lat,float z,float h){ float3 w=v3(k.x,0,k.z)+a*lat+f*z; w.y=soilAt(T,w.x,w.z,k.hint)+h; return w; }; auto step=[&](float x,float from,float to){ return smooth((x-from)/(to-from)); }; auto hop=[&](float x,float from,float to){ float u=(x-from)/(to-from); return u>0&&u<1?sinf(float(M_PI)*u):0.f; };
    Figure F; const float down=smooth(t/.24f), face0=k.fyaw, face1=atan2f(-a.x,-a.z), look=face0+remainderf(face1-face0,6.2831853f)*smooth(t/.26f), ahead=look+remainderf(k.yaw-look,6.2831853f)*smooth(v/.42f); F.f=v3(sinf(ahead),0,cosf(ahead));
    // hips: down into the squat, up with the bike, over the seat
    { const float squat=down*(1-p); float3 h=ground(lerpf(1.50f,.62f,p),-.06f,lerpf(lerpf(.955f,.925f,p),.43f,squat)); const float ts[4]={0,.36f,.70f,1}; const float3 seat=onBike(k,S[PEL]), ps[4]={h,ground(.47f,-.20f,.945f),ground(.20f,-.32f,1.03f),seat}; F.pel=v>0?path(ts,ps,4,v):h; F.lean=lerpf(lerpf(.10f,1.22f,squat),bikeList()[k.bike].seat.fwd+.12f,smooth(v)); F.side=-tip*.16f*sinf(float(M_PI)*v); }
    // feet: two steps each towards the bike while it comes up; then the inner one goes over the tail, the outer one follows onto its peg
    { const float lo=1.40f-.45f*step(p,.10f,.38f)-.45f*step(p,.66f,.90f), li=1.40f-.62f*step(p,.36f,.64f)-.20f*step(p,.86f,1), ho=.07f*(hop(p,.10f,.38f)+hop(p,.66f,.90f)), hi=.07f*(hop(p,.36f,.64f)+hop(p,.86f,1)); const float back=step(v,.02f,.24f);
      const float3 stand=ground(lerpf(lo,.44f,back),lerpf(.18f,-.10f,back),ANKLE+ho+.06f*hop(v,.02f,.24f)), pegO=onBike(k,S[AL+out]), pegI=onBike(k,S[AL+in]); const float last=smooth((t-(MOUNT_T-.42f))/.34f); F.ankle[out]=stand+(pegO-stand)*last+up*(.05f*sinf(float(M_PI)*last)); F.toe[out]=toeDir(last>0?f:F.f,.15f*last+.9f*hop(last,0,1)*.5f);
      const float ts[5]={.22f,.44f,.62f,.80f,1}; const float3 low=ground(li,-.26f,ANKLE+hi), ps[5]={low,ground(.34f,-.78f,.66f),ground(.02f,-.98f,1.14f),ground(-.30f,-.62f,.84f),pegI}; F.ankle[in]=path(ts,ps,5,v); F.toe[in]=toeDir(v>.22f?f:F.f,v>.22f?.75f*hop(v,.22f,1):0); }
    // hands: the near grip and the tail, later both grips
    { const float3 gripO=onBike(k,S[WL+out]), gripI=onBike(k,S[WL+in]), rail=onBike(k,v3(tip*.13f,.80f,-.60f)), rest=F.pel+v3(0,-.12f,0); const float take=smooth((t-.05f)/.19f), over=smooth(v/.34f); float3 r=v3(F.f.z,0,-F.f.x); F.hand[out]=rest+r*((out?1:-1)*.27f)+(gripO-rest-r*((out?1:-1)*.27f))*take; float3 h=rest+r*((in?1:-1)*.27f); h+=(rail-h)*take; F.hand[in]=h+(gripI-h)*over+up*(.10f*sinf(float(M_PI)*over)); }
    return F; }
// what he does on foot right now: fifteen joints, and where the toes point. from = how he lay (or stood) when it began
void Race::onFoot(const Body&k,const float3*from,float3*o,float3*toe) const {
    const Track&T=*trk; Figure F; float w=1; if(k.state==MOUNT){ F=mounting(T,k); build(F,o); w=smooth(k.stateT/.20f); if(k.stateT>MOUNT_T-.34f){ float3 to[15]; seated(k,to); const float e=smooth((k.stateT-(MOUNT_T-.34f))/.34f); for(int j=0;j<15;j++) o[j]+=(to[j]-o[j])*e; } }
    else if(k.stateT<UP_T){ F=rising(T,k); build(F,o); const float e=smooth((k.stateT-UP_T*.78f)/(UP_T*.22f)); if(e>0){ Figure G=striding(T,k); float3 to[15]; build(G,to); for(int j=0;j<15;j++) o[j]+=(to[j]-o[j])*e; for(int s=0;s<2;s++) F.toe[s]=normalize(F.toe[s]+(G.toe[s]-F.toe[s])*e); } w=smooth(k.stateT/(UP_T*.34f)); }
    else { F=striding(T,k); build(F,o); }
    if(toe) for(int s=0;s<2;s++) toe[s]=F.toe[s];
    if(w<1){ for(int j=0;j<15;j++) o[j]=from[j]+(o[j]-from[j])*w; for(int it=0;it<10;it++){ for(auto&s:STICK){ float3 d=o[s[1]]-o[s[0]]; float l=std::max(1e-4f,length(d)), L=length(STAND[s[1]]-STAND[s[0]]); d*=(l-L)/l*.5f; o[s[0]]+=d; o[s[1]]-=d; } } if(k.state==RUN) for(int j=0;j<15;j++) o[j].y=std::max(o[j].y,soilAt(T,o[j].x,o[j].z,k.hint)+THICK[j]*.6f); } }          // on the way from one pose to the next the bones keep their length
bool Race::soles(int i,float3*toe) const { const Body&k=b[i]; if((k.state!=RUN&&k.state!=MOUNT)||i>=int(doll.size())||!trk) return false; if(k.state==RUN&&k.stateT<UP_T*.17f) return false; float3 o[15]; onFoot(k,doll[i].p,o,toe); return true; }

// (armour takes one knock-off, and is gone)
void Race::fall(int i,int by,float3 push,float keepBike,float keepRider){
    Body&k=b[i]; if(k.state!=RIDING||k.done||clock<=0) return; if(k.shield>0){ k.shield=0; k.safe=1.6f; k.speed*=.60f; k.wob=std::min(1.f,k.wob+.5f); k.hp=std::max(k.hp,.35f); events.push_back({BUMP,i,1}); return; } float v=k.speed; float3 f=v3(sinf(k.yaw),0,cosf(k.yaw)), r=v3(cosf(k.yaw),0,-sinf(k.yaw));
    Doll&D=doll[i]; seated(k,D.p); D.quiet=0; float3 vel=f*(v*keepRider)+push+v3(0,.9f+.9f*rnd(),0), spin=r*(1.2f+3.4f*rnd()+v*.03f)+f*((rnd()-.5f)*5)+v3(0,(rnd()-.5f)*4,0), c=D.p[PEL]; for(int j=0;j<15;j++){ float3 u=vel+cross(spin,D.p[j]-c)+v3(rnd()-.5f,rnd()-.5f,rnd()-.5f)*.8f; D.q[j]=D.p[j]-u*DT; }
    float sd=dot(push,r); k.tip=fabsf(k.lean)>.25f?(k.lean>0?1:-1):fabsf(sd)>.4f?(sd>0?1:-1):rnd()<.5f?-1:1; k.bvx=f.x*v*keepBike+push.x*.35f; k.bvz=f.z*v*keepBike+push.z*.35f; k.bspin=(rnd()-.5f)*5+k.tip*1.2f;
    k.state=FALL; k.stateT=0; k.act=0; k.weapon=k.weapon==BATON?BATON:FIST; k.hp=0; k.wob=k.shove=0; k.falls++; k.throttle=0; k.nitro=0; events.push_back({FELL,i,v/60,by}); if(i==0) slow=1; }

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
    float sp=hypotf(k.bvx,k.bvz); if(sp>.02f){ float ahead=((k.x-D.p[PEL].x)*k.bvx+(k.z-D.p[PEL].z)*k.bvz)/sp, cut=std::min(sp,(6.f+.30f*sp+(k.off>.5f?4.f:0.f))*std::clamp(1+ahead*.07f,.30f,2.6f)*DT); k.bvx*=1-cut/sp; k.bvz*=1-cut/sp; k.x+=k.bvx*DT; k.z+=k.bvz*DT; k.yaw=remainderf(k.yaw+k.bspin*std::min(1.f,sp/6)*DT,6.2831853f); k.bspin*=expf(-.7f*DT); if(sp<16){ const float e=remainderf(T.dir(std::max(0,k.hint))-k.yaw,6.2831853f); k.bspin+=(e*2.4f-k.bspin)*ease(2.6f*(1-sp/16)); } } k.speed=sp; k.lat=0;
    auto n=T.project(k.x,k.z,k.hint); int side=n.d>0; float bar=T.bar()-((side?1:-1)*k.tip*cosf(k.yaw-T.dir(n.i))>0?1.85f:.55f); if(fabsf(n.d)>bar&&fabsf(n.d)<bar+2.5f&&(T.rail[n.i]>>side&1)){ float sg=side?1:-1; float2 rt=simd_make_float2(T.t[n.i].y,-T.t[n.i].x)*sg; float push=fabsf(n.d)-bar, vn=k.bvx*rt.x+k.bvz*rt.y; k.x-=rt.x*push; k.z-=rt.y*push; n.d=sg*bar; if(vn>0){ k.bvx-=rt.x*vn*1.35f; k.bvz-=rt.y*vn*1.35f; if(vn>1.5f){ k.bspin+=(rnd()-.5f)*vn*.9f; events.push_back({HIT_RAIL,i,std::min(1.f,vn/10)}); } } }
    k.d=n.d; k.hint=n.i; k.off=sstep(T.def.half+.1f,T.def.half+2.2f,fabsf(n.d)); count(i,n.s);
    if(k.state!=MOUNT) k.lean=mix(k.lean,k.tip*1.44f,ease(6)); { float2 h=simd_make_float2(sinf(k.yaw),cosf(k.yaw))*.7f; float hf=T.ground(k.x+h.x,k.z+h.y,T.project(k.x+h.x,k.z+h.y,n.i)), hr=T.ground(k.x-h.x,k.z-h.y,T.project(k.x-h.x,k.z-h.y,n.i)), sl=sinf(k.lean); k.y=mix(k.y,(hf+hr)/2+.29f*sl*sl*sl*sl*sl*sl,ease(30)); k.grade=mix(k.grade,atan2f(hf-hr,1.4f),ease(14)); }
    const bool gone=k.y<.3f||fabsf(k.d)>60||D.p[PEL].y<.2f;
    if(k.state==FALL){ dollStep(i,true); if((D.quiet>.14f&&k.stateT>.8f&&sp<4)||k.stateT>6.5f){ k.state=LIE; k.stateT=0; } }
    else if(k.state==LIE){ dollStep(i,true); if(k.stateT>.22f){ k.state=RUN; k.stateT=0; for(int j=0;j<15;j++) D.q[j]=D.p[j];
            float3 rt=D.p[HR]-D.p[HL], up=D.p[NECK]-D.p[PEL], belly=normalize(cross(rt,up)); k.landed=belly.y>.25f; if(k.landed) up=-up; k.fyaw=atan2f(up.x,up.z); k.fx=D.p[PEL].x+sinf(k.fyaw)*(k.landed?.28f:.20f); k.fz=D.p[PEL].z+cosf(k.fyaw)*(k.landed?.28f:.20f); k.frun=0; k.fph=0; } }      // landed: 1 = he lies on his back
    else if(k.state==RUN){          // to the side the bike has fallen on, round it if need be
        const float3 f=v3(sinf(k.yaw),0,cosf(k.yaw)), a=v3(f.z,0,-f.x)*k.tip; const float mx=k.fx-k.x, mz=k.fz-k.z, la=mx*a.x+mz*a.z, al=mx*f.x+mz*f.z; float gl=1.45f, gz=-.05f; const bool behind=la<1.18f&&fabsf(al)<6; if(behind){ gz=al>.3f?1.75f:-1.60f; gl=fabsf(al)<1.35f&&la<.5f?std::min(la,-.45f):1.25f; } float dx=k.x+a.x*gl+f.x*gz-k.fx, dz=k.z+a.z*gl+f.z*gz-k.fz; const float d=hypotf(dx,dz);
        if(k.stateT>UP_T*.78f){ const float want=atan2f(dx,dz), e=remainderf(want-k.fyaw,6.2831853f), turn=std::clamp(e*7.f,-lerpf(5.5f,3.6f,sstep(1,5,k.frun)),lerpf(5.5f,3.6f,sstep(1,5,k.frun))); k.fyaw=remainderf(k.fyaw+turn*DT,6.2831853f); const float most=std::min(i?6.4f:6.8f,behind?std::max(3.0f,d*1.8f):.55f+sqrtf(2*3.4f*std::max(0.f,d-.10f)))*std::clamp(1.25f*cosf(e),.05f,1.f); k.frun+=std::clamp(most-k.frun,-9.f*DT,5.2f*DT); k.frun=std::max(k.frun,.12f); k.fx+=sinf(k.fyaw)*k.frun*DT; k.fz+=cosf(k.fyaw)*k.frun*DT; k.fph=fmodf(k.fph+6.2831853f*std::max(k.frun,fabsf(turn)*.16f)/strideOf(k.frun)*DT,6.2831853f); }
        onFoot(k,D.q,D.p,nullptr); if((d<.16f&&!behind&&k.stateT>UP_T)||k.stateT>14){ k.state=MOUNT; k.stateT=0; for(int j=0;j<15;j++) D.q[j]=D.p[j]; k.bvx=k.bvz=0; } }
    else if(k.state==MOUNT){ const float l=smooth((k.stateT-.22f)/(LIFT_T-.24f)); k.lean=k.tip*1.44f*(1-l); k.yaw=remainderf(k.yaw+remainderf(T.dir(n.i)-k.yaw,6.2831853f)*ease(2.6f*l),6.2831853f); onFoot(k,D.q,D.p,nullptr);
        if(k.stateT>=MOUNT_T){ k.state=RIDING; k.stateT=0; k.lean=0; k.speed=2.4f; k.gear=1; k.hp=.65f; k.safe=3; k.cool=.6f; k.steer=0; k.vy=0; k.landed=0; events.push_back({BACK,i,1}); } }
    if(gone){ k.state=RIDING; place(k,k.s,std::clamp(k.d,-2.f,2.f),10); k.safe=3; events.push_back({RESET,i,1}); } }

// ================================================================ one moment on disk: everything needed to draw it again
void Race::write(FILE*f,const std::vector<Event>&ev) const {
    float h[4]={t,clock,copT,busted?1.f:0.f}; int32_t c[4]={int32_t(b.size()),int32_t(car.size()),int32_t(ev.size()),int32_t(item.size())}; fwrite(h,sizeof h,1,f); fwrite(c,sizeof c,1,f); fwrite(b.data(),sizeof(Body),b.size(),f); for(size_t i=0;i<b.size();i++) if(b[i].state!=RIDING&&b[i].state!=AWAY) fwrite(doll[i].p,sizeof doll[i].p,1,f); fwrite(car.data(),sizeof(Car),car.size(),f); if(c[2]>0) fwrite(ev.data(),sizeof(Event),c[2],f); if(c[3]>0) fwrite(item.data(),sizeof(Item),c[3],f); }
bool Race::read(FILE*f,int body,bool items){          // body = the size of a Body when this ride was saved
    float h[4]; int32_t c[4]={}; if(fread(h,sizeof h,1,f)!=1||fread(c,items?16:12,1,f)!=1||c[3]<0||c[3]>400||c[0]<1||c[0]>64||c[1]<0||c[1]>400||c[2]<0||c[2]>4000) return false; t=h[0]; clock=h[1]; copT=h[2]; busted=h[3]>.5f; b.resize(c[0]); doll.resize(c[0]); car.resize(c[1]); events.resize(c[2]); item.resize(c[3]);
    for(auto&k:b){ k={}; if(fread((void*)&k,body,1,f)!=1) return false; } for(int i=0;i<c[0];i++) if(b[i].state!=RIDING&&b[i].state!=AWAY&&fread(doll[i].p,sizeof doll[i].p,1,f)!=1) return false; return fread(car.data(),sizeof(Car),c[1],f)==size_t(c[1])&&fread(events.data(),sizeof(Event),c[2],f)==size_t(c[2])&&fread(item.data(),sizeof(Item),c[3],f)==size_t(c[3]); }
