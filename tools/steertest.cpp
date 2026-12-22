// Tunes the steering without being able to feel it: a pretend person at the keyboard (src/person.h) rides all roads with many settings,
// and the settings with which this person stays on the road best win.
//   steertest [seconds] [dare] [settings to try]
#include "person.h"
struct Result { float off=0, miss=0, walls=0, km=0, keys=0, falls=0; };
Result ride(const Track&T,Feel f,float secs,float dare,uint32_t seed,Person who){
    FEEL=f; who.dare=dare; Race g; g.start(T,1,0,0,seed); g.clock=0; Result r; int n=0; for(int i=0;i<int(secs*120);i++){ g.events.clear(); g.step(who.press(g)); const Body&b=g.b[0]; for(auto&e:g.events){ if(e.kind==HIT_RAIL) r.walls++; if(e.kind==FELL) r.falls++; } n++; r.off+=fabsf(b.d)>T.def.half; r.miss+=fabsf(b.d-T.val(T.line,b.s)*.8f); }
    r.off*=100.f/n; r.miss/=n; r.km=g.b[0].prog/1000; r.keys=who.keys/secs; return r; }
int main(int c,char**a){ float secs=c>1?atof(a[1]):150, dare=c>2?atof(a[2]):.90f; std::vector<Track> T(trackList().size()); for(size_t i=0;i<T.size();i++) T[i].build(trackList()[i],"assets/cache",[](float,const char*){});
    auto who=[](int late,int every,float sloppy){ Person p; p.late=late; p.every=every; p.sloppy=sloppy; return p; }; Person sharp=who(24,6,0), normal=who(34,12,.30f), tired=who(44,15,.55f); auto score=[&](Feel f,Person w){ Result a; for(auto&t:T){ Result r=ride(t,f,secs,dare,3,w); a.off+=r.off/4; a.miss+=r.miss/4; a.walls+=r.walls/4; a.falls+=r.falls/4; a.km+=r.km/4; a.keys+=r.keys/4; } return a; };
    auto show=[&](const char*n,Feel f){ printf("%-8s up %.1f back %.1f flip %.1f curve %.2f roll %.0f-%.1f |",n,f.up,f.back,f.flip,f.curve,f.roll0,f.roll1); int k=0; for(auto w:{sharp,normal,tired}){ Result r=score(f,w); printf(" %s: off %.1f%% miss %.2f m walls %.1f falls %.1f %.2f km %.1f keys/s |",k==0?"sharp":k==1?"normal":"tired",r.off,r.miss,r.walls,r.falls,r.km,r.keys); k++; } puts(""); };
    show("now",FEEL); if(c<4) return 0; uint32_t rs=99; auto U=[&](float a,float b){ rs^=rs<<13; rs^=rs>>17; rs^=rs<<5; return a+(b-a)*(rs>>8)/16777216.f; };
    std::vector<std::pair<float,Feel>> all; for(int k=0;k<atoi(a[3]);k++){ Feel f; f.up=U(1.8f,7); f.back=U(2,9); f.flip=U(4,14); f.curve=U(0,.8f); f.roll0=U(7,15); f.roll1=U(4.5f,12); Result n=score(f,normal), t=score(f,tired); float v=n.off+n.miss*4+n.walls*2+t.off*.5f+t.miss*2+t.walls; all.push_back({v,f}); } std::sort(all.begin(),all.end(),[](auto&a,auto&b){ return a.first<b.first; }); for(int k=0;k<5&&k<int(all.size());k++) show("best",all[k].second); show("worst",all.back().second); return 0; }
