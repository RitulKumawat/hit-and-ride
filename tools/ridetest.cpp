// physics test: many riders with good, bad and mad habits; nothing may ever go wrong
#include "race.h"
#include <cstdio>
#include <cstdlib>
int main(int c,char**v){ int which=c>1?atoi(v[1]):0; float mins=c>2?atof(v[2]):5; Track T; T.build(trackList()[which],"assets/cache",nullptr);
  const char*name[6]={"line rider, flat out","line rider, 150 km/h","holds left lane","random keys","full throttle, never steers","full throttle, always left"};
  for(int who=0;who<6;who++){ Race r; r.start(T,1); Body&b=r.b[0]; int hits=0,resets=0; float worstD=0,maxV=0,maxLean=0,low=1e9,t0=0; std::vector<float> laps; int lap=0; bool bad=false; uint32_t q=7; auto rnd=[&]{ q^=q<<13;q^=q>>17;q^=q<<5; return (q&0xffff)/65535.f; }; Input keys; float airMax=0;
    for(int i=0;i<int(mins*60*120);i++){ Input in; if(who==0) in=r.autopilot(0,99,99); if(who==1) in=r.autopilot(0,99,41); if(who==2) in=r.autopilot(0,-2.5f,99); if(who==3){ if(i%40==0){ keys.steer=rnd()<.33f?-1:rnd()<.5f?0:1; keys.throttle=rnd()<.8f; keys.brake=rnd()<.15f; } in=keys; } if(who>=4){ in.throttle=1; in.steer=who==5?-1:0; }
      r.events.clear(); r.step(in); for(auto&e:r.events){ if(e.kind==HIT_RAIL) hits++; if(e.kind==RESET) resets++; }
      if(!(b.x==b.x&&b.z==b.z&&b.y==b.y&&b.speed==b.speed&&fabsf(b.x)<4200&&fabsf(b.z)<4200)){ printf("  !!! broken number at step %d\n",i); bad=true; break; }
      worstD=std::max(worstD,fabsf(b.d)); maxV=std::max(maxV,b.speed); maxLean=std::max(maxLean,fabsf(b.lean)); low=std::min(low,b.y); airMax=std::max(airMax,b.y-T.ground(b.x,b.z)); int L=int(floorf(b.prog/T.len)); if(L>lap){ laps.push_back(r.t-t0); t0=r.t; lap=L; } }
    printf("%-28s top %3.0f km/h, lean %2.0f deg, widest %4.1f m, lowest %5.1f m, off ground %.2f m, barrier hits %d, put back %d, laps:",name[who],maxV*3.6,maxLean*57.3,worstD,low,airMax,hits,resets); for(float l:laps) printf(" %.1f",l); puts(bad?"  BROKEN":""); } }
