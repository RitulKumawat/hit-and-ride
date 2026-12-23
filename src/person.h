// A pretend person at the keyboard: sees everything a quarter of a second late, decides 15 times a second, and knows only "key down" and "key up".
// Used to tune the steering (tools/steertest.cpp) and to film the game being played by something as clumsy as a human.
#pragma once
#include "race.h"
#include <deque>
struct Person {
    int late=28, every=8; float sloppy=.12f, dare=.90f; bool fights=false;      // steps of 1/120 s before he sees it; between two decisions; how badly he judges; how much of the sensible speed he dares
    int keys=0;                                                                 // how often he pressed a steering key
    Input press(const Race&g){
        const Track&T=*g.trk; const Body&b=g.b[0]; const float H=T.def.half; in.manual=true; in.hit=in.kick=in.reset=in.nitro=false; seen.push_back({b.s,b.d,remainderf(b.yaw-T.dir(T.wrap(int(b.s/T.ds))),6.2831853f),b.speed,b.lean}); while(int(seen.size())>late) seen.pop_front(); const Seen q=seen.front(); rest-=DT; if(b.state!=RIDING){ key=0; in={}; in.manual=true; lost=0; return in; }
        if(n++%every==0){ float v=std::max(q.v,4.f), look=7+v*.85f, line=T.val(T.line,q.s+look)*.8f, tgt=line; int foe=-1; float best=1e9f, left=0, right=0;
            // cars and people in the way: which side has more room?
            auto dodge=[&](float d,float wide,float w){ if(fabsf(tgt-d)>wide) return; left+=w*(d-wide>-H+.6f?1:.05f)*(tgt<=d?1.4f:1); right+=w*(d+wide<H-.6f?1:.05f)*(tgt>d?1.4f:1); };
            for(auto&c:g.car){ float gp=g.gap(c.s,q.s), rel=v-c.way*c.v; if(gp<-3||rel<=1||gp/rel>3.6f) continue; dodge(c.d,2.4f,4-gp/rel); if(left+right>0) tgt=c.d+(right>left?2.5f:-2.5f); left=right=0; }
            for(int j=1;j<int(g.b.size());j++){ const Body&o=g.b[j]; if(o.state==AWAY) continue; float gp=g.gap(o.s,q.s), rel=v-(o.state==RIDING?o.speed:0); if(gp>1&&rel>1&&gp/rel<1.6f){ dodge(o.d,1.2f,1); if(left+right>0) tgt=o.d+(right>left?1.4f:-1.4f); left=right=0; } if(o.state==RIDING&&fabsf(gp)<7&&fabsf(o.d-q.d)<4&&o.safe<=0&&fabsf(gp)+fabsf(o.d-q.d)<best){ best=fabsf(gp)+fabsf(o.d-q.d); foe=j; } }
            float pace=99; if(fights&&foe>0&&rest<2&&left+right<=0&&T.val(T.vmax,q.s+look*1.5f)>v*.95f){ const Body&o=g.b[foe]; tgt=o.d+(q.d>o.d?1.15f:-1.15f); pace=o.speed+std::clamp(g.gap(o.s,q.s)*1.3f,-6.f,8.f); }
            if(fights&&foe>0&&rest<=0&&fabsf(g.gap(g.b[foe].s,q.s))<1.9f&&fabsf(g.b[foe].d-q.d)<2.2f){ (R()>-.4f?in.hit:in.kick)=true; rest=.45f+.5f*(R()*.5f+.5f); }
            tgt=std::clamp(tgt,-H+.6f,H-.6f); auto P=T.at(q.s+look,tgt), M=T.at(q.s,q.d); float yaw=T.dir(T.wrap(int(q.s/T.ds)))+q.e, dx=P.x-M.x, dz=P.z-M.z, L=std::max(3.f,hypotf(dx,dz)), side=(dx*cosf(yaw)-dz*sinf(yaw))/L, need=2*v*v*side/L/9.81f*(1+sloppy*R())+sloppy*.25f*R(), have=SHARP*bite(q.lean/.50f)*tanf(q.lean), gap=need-have*.55f, on=key!=0&&gap*key>0?.05f:.14f, want=fabsf(gap)>on?(gap>0?1.f:-1.f):0; if(want!=key&&want!=0) keys++; key=want;
            float lim=std::min({70.f,T.val(T.vmax,q.s+v*.55f)*dare,pace}); if(b.tanks>0&&b.nitro<=0&&g.clock>3&&left+right<=0&&T.val(T.vmax,q.s+60)>v*1.2f&&T.val(T.vmax,q.s+150)>v*1.2f) in.nitro=true; in.throttle=v<lim||b.nitro>0?1:0; in.brake=v>lim+2.5f?1:0; }
        lost=fabsf(b.d)>H+4||fabsf(q.e)>1.7f||(b.speed<3&&g.clock>4)?lost+DT:0; if(lost>2.2f){ in.reset=true; lost=0; } in.steer=key; return in; }
private:
    struct Seen{ float s,d,e,v,lean; }; std::deque<Seen> seen; Input in; float key=0, rest=3, lost=0; int n=0; uint32_t rs=77; float R(){ rs^=rs<<13; rs^=rs>>17; rs^=rs<<5; return (rs>>8)/16777216.f*2-1; }
};
