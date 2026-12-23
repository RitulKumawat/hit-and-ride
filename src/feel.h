// What the hands feel. A DualSense has a loudspeaker for the fingers in each grip instead of motors, so touch is calculated here like sound: left and right, a few thousand numbers a second.
// Its two triggers can push back; how hard, and when they rattle, is decided here as well.
#pragma once
#include "sound.h"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>
struct Thump { float l=0,r=0,hz=60,secs=.2f; };              // one blow: how hard on the left and on the right, how deep, how long
struct Hands {                                                // told 60 times a second
    bool on=false, triggers=true; int bike=0; float strength=.75f;                          // on = somebody is riding
    float revs=0,gas=0,speed=0,rough=0,abs=0,nitro=0,wobble=0,rain=0,limit=0,brake=0,slide=0; uint32_t light=0; };        // revs a minute; rough = beside the road; abs, limit, slide 0..1; light = colour of the light bar

struct Touch {
    void render(const Hands&f,float*l,float*r,int n,float rate){
        const EngineSpec&e=engineSpec(std::min(f.bike,4)); const float go=f.on?1.f:0.f, k=1-expf(-1/(rate*.03f)), hz=e.cyl>3?118:e.cyl==3?92:e.cyl==2?58+20*(1-e.depth):74, tau=e.cyl>3?.008f:e.cyl==3?.012f:.024f, damp=expf(-1/(tau*rate)), c1=2*damp*cosf(T*hz/rate), c2=-damp*damp, in=T*hz/rate;          // one explosion rings like a bell that is held: deep and long in a big twin, short and high in a four
        for(int i=0;i<n;i++){
            auto to=[&](float&x,float y){ x+=(y-x)*k; }; to(revs,f.revs); to(gas,f.gas*go); to(speed,f.speed*go); to(rough,f.rough*go); to(abs_,f.abs*go); to(nitro,f.nitro*go); to(wob,f.wobble*go); to(rain,f.rain*go); to(limit,f.limit*go); to(slide,f.slide); to(live,go); time+=1/rate; if(time>1000) time=0;
            float kick=0; const float was=turn; turn+=revs/120/rate; for(int c=0;c<e.cyl;c++) if((was<=e.fire[c]&&turn>e.fire[c])||(was<=e.fire[c]+1&&turn>e.fire[c]+1)) kick+=(.45f+.75f*gas)*(1+.12f*noise()); if(turn>=1) turn-=1; const float b=c1*b1+c2*b2+kick*in; b2=b1; b1=b; const float engine=b*(.55f+.45f*e.depth)*.50f*live;
            const float fall=1-expf(-T*(34+speed*1.6f)/rate), deep=1-expf(-T*(16+speed*.7f)/rate); for(int s=0;s<2;s++){ grain[s]+=(noise()-grain[s])*fall; bump[s]+=(noise()-bump[s])*deep; }
            const float road=.26f*std::min(1.f,speed/45), soil=4.2f*std::min(1.f,rough)*std::min(1.f,speed/13), beat=abs_*(fmodf(time*15,1)<.45f?.42f:-.10f), stutter=limit*(fmodf(time*24,1)<.5f?.24f:-.08f), fire=nitro*(.30f*sinf(T*46*time)+.16f*sinf(T*71*time+2*sinf(T*3*time)));
            float o[2]; for(int s=0;s<2;s++){ if(noise()>1-2*rain*8/rate) drop[s]=.55f; drop[s]*=expf(-1/(rate*.0045f)); o[s]=engine+grain[s]*road+bump[s]*(soil+3.6f*slide+1.2f*wob*(.6f+.4f*sinf(T*7*time+s*3.f)))+beat+stutter+fire*(s?1:.86f)+drop[s]*sinf(T*170*time)*.35f; }
            for(auto&h:blows){ h.t+=1/rate; const float u=h.t/h.b.secs, a=expf(-u*2.9f)*std::min(1.f,h.t/.002f); h.ph+=h.b.hz*(1+.7f*expf(-h.t/.022f))/rate; const float x=a*(sinf(T*h.ph)+.22f*noise()*expf(-h.t/.02f)); o[0]+=x*h.b.l; o[1]+=x*h.b.r; }
            for(int s=0;s<2;s++) (s?r:l)[i]=tanhf(o[s]*1.25f)*f.strength; }
        blows.erase(std::remove_if(blows.begin(),blows.end(),[](const Blow&h){ return h.t>h.b.secs*1.6f; }),blows.end()); }
    void hit(const Thump&t){ if(blows.size()<12) blows.push_back({t,0,0}); }
    bool quiet() const { return blows.empty()&&live<.01f&&slide<.01f; }
private:
    static constexpr float T=6.2831853f; struct Blow{ Thump b; float t,ph; }; std::vector<Blow> blows; float revs=0,gas=0,speed=0,rough=0,abs_=0,nitro=0,wob=0,rain=0,limit=0,slide=0,live=0,time=0,turn=0,b1=0,b2=0,grain[2]={},bump[2]={},drop[2]={}; uint32_t seed=9; float noise(){ seed^=seed<<13; seed^=seed>>17; seed^=seed<<5; return float(seed>>8)/8388608.f-1; } };

// The triggers. Ten zones from "just touched" to "pulled through"; each holds against the finger with a strength of 0..8, or rattles with that strength.
// (The byte order was worked out by John "Nielk1" Klein, see CREDITS.md)
inline void triggerZones(uint8_t*o,const int*zone,int rattle=0){ memset(o,0,11); uint32_t force=0; uint16_t active=0; for(int i=0;i<10;i++) if(zone[i]>0){ force|=uint32_t((zone[i]-1)&7)<<(3*i); active|=uint16_t(1<<i); } if(!active){ o[0]=0x05; return; } o[0]=rattle?0x26:0x21; o[1]=uint8_t(active); o[2]=uint8_t(active>>8); for(int i=0;i<4;i++) o[3+i]=uint8_t(force>>(8*i)); o[9]=uint8_t(rattle); }
struct Press { int zone[10]={}; int rattle=0; };              // how hard each zone holds, 0..8, and how many times a second it shakes (0 = it only holds)
struct Presses { Press r,l; };
inline Presses pressesFor(const Hands&f,float shifted){          // shifted = seconds since the last change of gear
    Presses t; if(!f.on||!f.triggers) return t; auto set=[](Press&p,const int*z,int rattle=0){ memcpy(p.zone,z,sizeof p.zone); p.rattle=rattle; };
    // the throttle: a light spring that gets firmer. It snaps back at a change of gear, rattles at the limit, on loose ground and while the nitro burns
    static const int SPRING[10]={0,1,1,1,2,2,2,3,3,4}, SNAP[10]={6,6,6,7,7,7,7,7,7,7}, SHAKE[10]={0,0,2,2,2,3,3,3,3,3}, FIRE[10]={0,3,4,4,5,5,5,5,5,5}, SOIL[10]={0,0,1,1,2,2,2,2,2,2}; if(shifted<.07f) set(t.r,SNAP); else if(f.nitro>.3f) set(t.r,FIRE,34); else if(f.limit>.5f) set(t.r,SHAKE,24); else if(f.rough>.45f&&f.speed>6) set(t.r,SOIL,18); else set(t.r,SPRING);
    // the brake: hardly anything at first, then a wall. When the wheel is about to lock it pulses
    static const int LEVER[10]={0,1,2,3,4,5,6,7,8,8}, PULSE[10]={0,2,3,4,5,6,6,7,7,7}, SOFT[10]={0,0,1,1,1,2,2,2,3,3}; if(f.abs>.5f) set(t.l,PULSE,15); else set(t.l,f.speed<2?SOFT:LEVER); return t; }
struct Triggers { uint8_t r[11]={0x05}, l[11]={0x05}; };      // the same as the controller wants it
inline Triggers triggersFor(const Hands&f,float shifted){ const Presses p=pressesFor(f,shifted); Triggers t; triggerZones(t.r,p.r.zone,p.r.rattle); triggerZones(t.l,p.l.zone,p.l.rattle); return t; }
