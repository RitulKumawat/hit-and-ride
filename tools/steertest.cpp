// Tunes the steering without feeling it: a pretend person with a keyboard. Sees everything 0.2 s late, decides 20 times a second,
// knows only "key down" and "key up". Tries many settings and keeps the ones with which this person stays on the road best.
//   steertest [seconds] [most]      most = how much of the sensible speed this person dares (0.9)
#include "race.h"
#include <deque>
#include <thread>
#include <atomic>
struct Result { float off=0, miss=0, walls=0, km=0, keys=0, falls=0; };
struct Person { int late=24, every=6; float sloppy=0; };          // steps of 1/120 s before he sees it, between decisions; how badly he judges
Result ride(const Track&T,Feel f,float secs,float dare,uint32_t seed,Person who={}){
    FEEL=f; uint32_t rs=seed*77+5; auto R1=[&]{ rs^=rs<<13; rs^=rs>>17; rs^=rs<<5; return (rs>>8)/16777216.f*2-1; }; Race g; g.start(T,1,0,0,seed); g.clock=0; struct Seen{ float s,d,e,v,lean; }; std::deque<Seen> late; Input in; in.manual=true; Result r; int n=0; float key=0; const float H=T.def.half;
    for(int i=0;i<int(secs*120);i++){ const Body&b=g.b[0]; g.events.clear(); int j=T.wrap(int(b.s/T.ds)); late.push_back({b.s,b.d,remainderf(b.yaw-T.dir(j),6.2831853f),b.speed,b.lean}); if(int(late.size())>who.late) late.pop_front(); const Seen&q=late.front();
        if(i%who.every==0){ float v=std::max(q.v,4.f), look=7+v*.85f, tgt=T.val(T.line,q.s+look)*.8f; auto P=T.at(q.s+look,tgt), M=T.at(q.s,q.d); int k=T.wrap(int(q.s/T.ds)); float yaw=T.dir(k)+q.e, dx=P.x-M.x, dz=P.z-M.z, L=std::max(3.f,hypotf(dx,dz)), side=(dx*cosf(yaw)-dz*sinf(yaw))/L, need=2*v*v*side/L/9.81f*(1+who.sloppy*R1())+who.sloppy*.25f*R1(), have=tanf(q.lean), gap=need-have*.55f, on=key!=0&&gap*key>0?.05f:.14f; float want=fabsf(gap)>on?(gap>0?1.f:-1.f):0; if(want!=key&&want!=0) r.keys++; key=want;
            float lim=std::min(66.f,T.val(T.vmax,q.s+v*.55f)*dare); in.throttle=v<lim?1:0; in.brake=v>lim+2.5f?1:0; }
        in.steer=key; g.step(in); for(auto&e:g.events){ if(e.kind==HIT_RAIL) r.walls++; if(e.kind==FELL) r.falls++; } n++; r.off+=fabsf(b.d)>H; r.miss+=fabsf(b.d-T.val(T.line,b.s)*.8f); }
    r.off*=100.f/n; r.miss/=n; r.km=g.b[0].prog/1000; return r; }
int main(int c,char**a){ float secs=c>1?atof(a[1]):150, dare=c>2?atof(a[2]):.90f; std::vector<Track> T(trackList().size()); for(size_t i=0;i<T.size();i++) T[i].build(trackList()[i],"assets/cache",[](float,const char*){});
    Person sharp, normal{34,12,.30f}, tired{44,15,.55f}; auto score=[&](Feel f,Person w,float d){ Result a; for(auto&t:T){ Result r=ride(t,f,secs,d,3,w); a.off+=r.off/4; a.miss+=r.miss/4; a.walls+=r.walls/4; a.falls+=r.falls/4; a.km+=r.km/4; a.keys+=r.keys/secs/4; } return a; };
    auto show=[&](const char*n,Feel f){ printf("%-8s up %.1f back %.1f flip %.1f curve %.2f roll %.0f-%.1f |",n,f.up,f.back,f.flip,f.curve,f.roll0,f.roll1); int k=0; for(auto w:{sharp,normal,tired}){ Result r=score(f,w,dare); printf(" %s: off %.1f%% miss %.2f m walls %.1f falls %.1f %.2f km %.1f keys/s |",k==0?"sharp":k==1?"normal":"tired",r.off,r.miss,r.walls,r.falls,r.km,r.keys); k++; } puts(""); };
    show("now",FEEL); if(c<4) return 0; Feel best=FEEL; float bs=1e9f; uint32_t rs=99; auto U=[&](float a,float b){ rs^=rs<<13; rs^=rs>>17; rs^=rs<<5; return a+(b-a)*(rs>>8)/16777216.f; };
    std::vector<std::pair<float,Feel>> all; for(int k=0;k<atoi(a[3]);k++){ Feel f; f.up=U(1.8f,7); f.back=U(2,9); f.flip=U(4,14); f.curve=U(0,.8f); f.roll0=U(7,15); f.roll1=U(4.5f,12); Result n=score(f,normal,dare), t=score(f,tired,dare); float v=n.off+n.miss*4+n.walls*2+t.off*.5f+t.miss*2+t.walls; all.push_back({v,f}); } std::sort(all.begin(),all.end(),[](auto&a,auto&b){ return a.first<b.first; }); for(int k=0;k<5&&k<int(all.size());k++) show("best",all[k].second); show("worst",all.back().second); return 0; }
