// The engine synth. Small explosions, pipes that echo them, a box that muffles them. Change the firing order and it is another bike.
#include "sound.h"
using namespace snd;
const EngineSpec& engineSpec(int b){ static const EngineSpec L[]={
    {3,{0,1/3.f,2/3.f,0},1350,11400,.62f,.46f,.60f,.80f,.50f,.55f},        // triple: evenly spaced, but in threes, hence the growl
    {4,{0,.25f,.5f,.75f},1450,14200,.52f,.40f,.85f,.60f,.42f,.30f},        // four cylinders: smooth, a scream at the top
    {2,{0,.4375f,0,0},880,5900,.95f,.34f,.55f,.22f,.12f,1.0f},             // V-twin: two beats close together, then a gap
    {2,{0,.375f,0,0},1100,8300,.78f,.38f,.55f,.40f,.22f,.80f},             // twin with a 270-degree crank
    {1,{0,0,0,0},1500,9400,.66f,.30f,.80f,.45f,.25f,.70f} }; return L[std::clamp(b,0,4)]; }
void Engine::set(int bike,uint32_t seed){ e=engineSpec(bike); r=Dice(seed); smooth.set(8500); soft.set(5200); body.set(95+60*(1-e.depth),1.1f); intake.set(240+130*(1-e.depth),2.2f); edge.set(2600,1.0f); al.set(1800); tl.set(3800); for(int c=0;c<4;c++) hl[c].set(3200+r.n()*300); for(auto&b:bl) b.set(2500); gust.set(900); }
float Engine::tick(float revs,float gas){
    load+=(gas-load)*.0022f; turn+=revs/120/SR; if(turn>=1) turn-=1; const float hi=std::clamp((revs-e.idle)/(e.redline-e.idle),0.f,1.05f); float sum=0, breath=0, hiss=r.n();
    for(int c=0;c<e.cyl;c++){ float p=float(turn)-e.fire[c]; if(p<0) p+=1; int k=p<.5f; if(k&&!last[c]){            // this cylinder fires now; no two explosions are quite the same
            float uneven=.05f+.16f*(1-load)*(1-hi*.6f); strength[c]=1+uneven*r.n()+(c==1?-.07f:c==2?.05f:0); hot[c]=0; if(load<.12f&&hi>.28f&&r.u()<.075f){ strength[c]*=2.0f; hot[c]=1; } if(hi>1.0f&&r.u()<.45f) strength[c]=.1f; } last[c]=k;
        float x=p*720, open=x/(13+7*hi), blow=x<240?open*expf(1-open):0, push=x<205?sinf(x/205*3.14159f):0; float puff=strength[c]*(blow*(.36f+.64f*load)+push*(.16f+.12f*load)); puff+=hiss*(blow+push*.5f)*(.06f+.07f*load+.45f*hot[c])*strength[c];
        float L=2*(e.pipe*(1+.035f*(c-1)))/560*SR; float y=puff-hl[c](head[c].at(L))*.46f; head[c].put(y); sum+=y; float q=p+.5f; if(q>=1) q-=1; breath+=q*720<230?sinf(q*720/230*3.14159f):0; }
    sum*=1.15f/sqrtf(float(e.cyl)); sum+=out1; float y=0; static const float LEN[3]={.19f,.31f,.47f}; for(int i=0;i<3;i++){ float b=sum*.5f-bl[i](box[i].at(LEN[i]*(.6f+e.muffler)*2/440*SR))*.44f; box[i].put(b); y+=b*(i==1?-.8f:1); }      // the muffler: three chambers of different length
    float t=tl(tail.at(.42f/440*2*SR)); tail.put(y-t*.38f); y-=t*.38f; y=dc(y); body(y); edge(y);
    float drive=.8f+1.7f*load*(.5f+hi); y=y*.75f+body.bp*(.55f+.9f*e.depth)*(1-.45f*hi)+edge.bp*(.25f+e.bark*1.3f*load*(.35f+hi)); y=tanhf(y*drive)/sqrtf(drive);
    float howl=breath*(.35f+.65f*load)+al(hiss)*.55f*breath; intake(howl); float in=intake.bp*e.howl*load*(.25f+1.0f*hi);                                     // the air rushing in
    float mesh=sinf(TURN*float(fmod(turn*2*23,1.)))*.5f+sinf(TURN*float(fmod(turn*2*31,1.)))*.35f; float gear=mesh*e.whine*.030f*(.25f+hi*hi*1.3f)+hiss*breath*.012f*(.4f+hi);      // straight-cut gears and rattling valves
    return soft(smooth(y*(.50f+.32f*load+.28f*hi)+in*.55f))+gear; }
