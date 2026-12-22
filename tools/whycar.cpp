// why do rivals ride into cars? looks 2.5 s back from every hit
#include "person.h"
#include <cstdlib>
#include <deque>
struct Snap{ float s,d,lane,mood,gap,v,shove,wob; };
int main(int c,char**v){ int which=atoi(v[1]); Track T; { FILE*o=freopen("/dev/null","w",stderr); (void)o; } T.build(trackList()[which],"assets/cache",nullptr); int fight=0,shoved=0,plain=0,same=0,onc=0,side=0,late=0,n=0,behindcar=0; float mins=0;
 for(int seed=1;seed<=atoi(v[2]);seed++){ static Race r; r=Race(); r.mine=0; r.start(T,COP()+1,4,carsOn(T.def),seed); Person hu; hu.fights=true; hu.late=34; hu.every=12; hu.sloppy=.30f; hu.dare=.85f; std::vector<std::deque<Snap>> h(COP()+1);
  for(int i=0;i<6*60*120;i++){ Input in=hu.press(r); r.events.clear(); if(i%12==0) for(int k=1;k<COP();k++){ auto&b=r.b[k]; h[k].push_back({b.s,b.d,r.mind[k].lane,r.mind[k].mood,r.mind[k].gap,b.speed,b.shove,b.wob}); if(h[k].size()>25) h[k].pop_front(); }
   std::vector<float> yaw; r.step(in); for(auto&e:r.events) if(e.kind==HIT_CAR&&e.rider>0&&e.rider<COP()){ int k=e.rider; auto&q=h[k]; if(q.empty()) continue; n++; int L=int(q.size()); bool f=false,s=false; for(int j=std::max(0,L-12);j<L;j++){ f|=q[j].mood>0; s|=fabsf(q[j].shove)>1.5f||q[j].wob>.5f; }
      // which car?
      const Car*w=nullptr; float bd=1e9f; for(auto&o:r.car){ float g=fabsf(r.gap(o.s,q.back().s)); if(g<bd){ bd=g; w=&o; } } bool on=w&&w->way<0; on?onc++:same++;
      if(s) shoved++; else if(f) fight++; else { plain++; if(plain<=6){ printf("  %s road %d seed %d t %.0f %s: v %.0f | ",riderList()[r.b[k].who].name.c_str(),which,seed,r.clock,on?"oncoming":"same way",q.back().v*3.6f); for(int j=std::max(0,L-22);j<L;j+=3) printf("d%.1f>%.1f g%.1f, ",q[j].d,q[j].lane,q[j].gap); printf("car d %.1f v %.0f\n",w?w->d:0,w?w->v*3.6f:0); } } }
   if(r.b[0].done) break; } mins+=r.t/60; }
 printf("%s: %d hits in %.0f min | while fighting %d, after a shove %d, neither %d | oncoming %d, same way %d\n",T.def.name.c_str(),n,mins,fight,shoved,plain,onc,same); }
