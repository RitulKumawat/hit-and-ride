// The minds of the others: where to ride, whom to hit; the cars; the police.
#include "race.h"
static float mix(float a,float b,float k){ return a+(b-a)*k; }
static float ease(float rate){ return 1-expf(-DT*rate); }

Input Race::rival(int i){
    Body&k=b[i]; Mind&m=mind[i]; const Who&w=riderList()[k.who]; const Track&T=*trk; const float H=T.def.half, v=k.speed; const bool cop=i==COP();
    if(clock<m.late&&!cop) return {}; m.rest-=DT; m.mood-=DT; if(m.mood<=0&&m.mood+DT>0) m.rest=std::max(m.rest,5+9*rnd());          // after a fight: ride for a while
    // ten times a second: which part of the road is free?
    if((tick+i*5)%12==0){ float want=std::clamp(T.val(T.line,k.s+8+v*.50f)*.88f+m.habit*.8f,-H+.8f,H-.8f), best=1e9f, pick=k.d; m.gap=9;
        for(int c=0;c<=12;c++){ float d=-H+.75f+(2*H-1.5f)*c/12, cost=fabsf(d-want)*.30f+fabsf(d-k.d)*.20f, block=9;
            for(int j=0;j<int(b.size());j++) if(j!=i&&b[j].state!=AWAY){ const Body&o=b[j]; float g=gap(o.s,k.s); if(g<.8f||g>70) continue; bool down=o.state!=RIDING; float c_=v-(down?0:o.speed), near=down?1.7f:1.25f; if(!down&&g>5+c_*2.2f) continue; float q=fabsf(d-o.d); if(q<near) cost+=(near-q)*(down?9:5)*(1-g/80); if(down){ float q2=fabsf(d-T.project(doll[j].p[0].x,doll[j].p[0].z,o.hint).d); if(q2<near) cost+=(near-q2)*9*(1-g/80); } }
            for(auto&o:car){ float g=gap(o.s,k.s), rel=v-o.way*o.v; if(g<-5||rel<=0) continue; float tt=std::max(0.f,g-4)/rel; if(tt>3.6f) continue; float q=fabsf(d-o.d); if(q<2.5f){ cost+=(2.8f-q)*11*(1-tt/3.9f); if(q<1.6f) block=std::min(block,tt); } }
            if(cost<best){ best=cost; pick=d; m.gap=block; } } m.lane=pick; }
    // the pace: his own skill, and a hand from the organisers so that the field stays together
    float dp=b[0].prog-k.prog, f=PACK.base+.105f*w.skill+PACK.ahead*std::clamp(dp/200,0.f,1.f)+.09f*std::clamp((dp-250)/500,0.f,1.f)-PACK.near*std::clamp((-dp-4)/115,0.f,1.f)-PACK.far*std::clamp((-dp-119)/420,0.f,1.f), cap=99, lane=m.lane; if(b[0].done) f=.93f; if(cop) f=1.02f;
    // seconds until I meet a car, if I ride at this distance from the middle
    auto meet=[&](float d){ float t=9; for(auto&o:car){ float g=gap(o.s,k.s), rel=v-o.way*o.v; if(g<0||rel<=.5f||fabsf(d-o.d)>1.65f) continue; t=std::min(t,std::max(0.f,g-4)/rel); } return t; };
    // somebody beside me?
    int foe=-1; float bd=1e9f; if(clock>4&&m.gap>1.6f) for(int j=0;j<int(b.size());j++) if(j!=i&&b[j].state==RIDING&&b[j].safe<=0&&!b[j].done&&(!cop||j==0)){ float g=gap(b[j].s,k.s), d=fabsf(b[j].d-k.d); if(fabsf(g)>(cop?26:9)||d>7) continue; float c=fabsf(g)+d*1.2f-(j==m.grudge?5:0)-(j==0?2.5f:0); if(c<bd){ bd=c; foe=j; } }
    if(foe==0&&m.mood<=0) m.rest=std::min(m.rest,2.2f);          // but never too tired for us
    if(foe>=0){ if(m.mood<=0&&m.rest<=0){ if(rnd()<(foe?.12f+.45f*w.anger:.40f+.65f*w.anger)||cop) m.mood=2+2.5f*rnd(); else m.rest=1+2*rnd(); }
        if(m.mood>0){ const Body&o=b[foe]; float dd=o.d-k.d, g=gap(o.s,k.s), sd=dd>=0?1:-1; if(o.d+(-sd)*1.2f>H-.5f||o.d+(-sd)*1.2f<-H+.5f) sd=-sd; lane=std::clamp(o.d-sd*(k.weapon?1.45f:1.12f),-H+.4f,H-.4f); if(!cop&&std::min(meet(lane),meet((lane+k.d)/2))<2.4f) lane=m.lane; cap=std::max(8.f,o.speed+std::clamp(g*1.1f,-7.f,9.f)); f=std::max(f,.99f);
            if(fabsf(g)<1.25f&&fabsf(dd)<(k.weapon?1.9f:1.5f)&&k.cool<=0&&!k.act&&m.rest<=0){ if(strike(i,!k.weapon&&rnd()<.30f?2:1)) m.rest=(cop?1.5f:.9f)+(cop?1.f:2.2f)*(1.25f-w.anger)*rnd(); } } }
    if(m.grudge>=0&&m.mood<-6) m.grudge=-1;
    Input in=autopilot(i,lane,cap,f); if(i==0&&k.tanks>0&&k.nitro<=0&&m.gap>3&&k.throttle>.8f){ float free=99; for(float q=10;q<190;q+=20) free=std::min(free,T.val(T.vmax,k.s+q)); for(int j=1;j<int(b.size());j++) if(b[j].state!=AWAY){ const float g=gap(b[j].s,k.s); if(g>-1&&g<30&&fabsf(b[j].d-k.d)<1.6f) free=0; } in.nitro=clock>5&&free>v*1.25f; }          // when the computer plays for us: nitro where the road is straight and empty
    float hit=std::min(m.gap,meet(k.d)+(fabsf(lane-k.d)>.5f?.35f:0)); if(hit<1.1f){ in.brake=std::max(in.brake,.9f*(1.1f-hit)+.25f); in.throttle=0; } return in;
}

// ================================================================ cars: they keep to their lane, brake for trouble, and are very solid
// Traffic is only where the player is: whoever falls far behind him (or drives off ahead) comes back at the other end, out of sight.
bool Race::enter(Car&c,float from,float to){
    const float me=b.empty()?0:b[0].s; for(int k=0;k<12;k++){ const float s=trk->wrapS(me+from+(to-from)*rnd()); bool free=true; for(auto&o:car) if(&o!=&c&&o.s>=0&&o.way==c.way&&fabsf(gap(o.s,s))<12+(carList()[o.model].len+carList()[c.model].len)*.5f) free=false; if(free||k==11){ c.s=s; c.d=c.way*trk->def.half*LANE; c.v=c.want; c.stop=c.brake=c.hurt=0; c.hint=-1; c.yaw=0; return free; } } return false; }
void Race::traffic(){
    const Track&T=*trk; if(car.size()&&b.size()){ bool any=false; for(auto&c:car){ const float g=gap(c.s,b[0].s); any|=g>-BEHIND-60&&g<AHEAD+150; } if(!any){ for(auto&c:car) c.s=-1; for(auto&c:car){ const bool back=rnd()<.22f; enter(c,back?-BEHIND:70,back?-70:AHEAD); } }          // the player has been put somewhere else
        else for(auto&c:car) if(c.stop<1e5f){ const float g=gap(c.s,b[0].s); if(g<-BEHIND) enter(c,AHEAD-260,AHEAD); else if(g>AHEAD+120){ if(c.way>0&&b[0].speed<14) enter(c,-BEHIND+20,-BEHIND+130); else enter(c,AHEAD-120,AHEAD+40); } } }
    for(auto&c:car){ const CarSpec&S=carList()[c.model]; c.stop=std::max(0.f,c.stop-DT); float want=c.stop>0?0:c.want, room=8+c.v*c.v/9; int i0=T.wrap(int(c.s/T.ds)); want=std::min(want,1.02f*sqrtf(3.6f/std::max(fabsf(T.curv[i0]),1e-4f)));
        for(auto&o:car) if(&o!=&c&&o.way==c.way){ float g=gap(o.s,c.s)*c.way; if(g>0&&g<room+S.len) want=std::min(want,g<S.len+3?0:o.v); }
        // somebody on a motorbike is coming at them: they pull over as far as the road allows
        const float lane=c.way*T.def.half*LANE, edge=std::max(T.def.half*LANE,T.def.half-S.wid/2+.30f); float side=lane, rush=.8f; for(size_t j=0;j<b.size();j++){ const Body&o=b[j]; if(o.state!=RIDING) continue; const float g=gap(o.s,c.s), rel=o.speed-c.way*c.v; if(g*rel>=0||fabsf(rel)<4||fabsf(g)>S.len/2+4+fabsf(rel)*2.4f||fabsf(g)<S.len*.3f||fabsf(o.d-c.d)>S.wid/2+1.5f) continue; const float away=c.d>=o.d?1:-1; side=std::clamp(o.d+away*(S.wid/2+1.55f),std::min(c.way*1.5f,c.way*edge),std::max(c.way*1.5f,c.way*edge)); rush=2.6f; if(j==0&&c.way<0) want=std::min(want,c.want*.55f); }
        for(size_t j=0;j<b.size();j++){ const Body&o=b[j]; if(o.state==AWAY) continue; float g=gap(o.s,c.s)*c.way; if(g>0&&g<room+4&&fabsf(o.d-c.d)<1.7f&&(o.state!=RIDING||o.speed<c.v-3)) want=std::min(want,g<8?0:std::max(0.f,(g-8)*.5f)); if(o.state!=RIDING&&!doll.empty()){ auto q=T.project(doll[j].p[0].x,doll[j].p[0].z,o.hint); float g2=gap(q.s,c.s)*c.way; if(g2>0&&g2<room+4&&fabsf(q.d-c.d)<1.7f) want=std::min(want,g2<7?0:std::max(0.f,(g2-7)*.5f)); } }
        float a=std::clamp((want-c.v)*1.6f,-8.f,2.2f); c.v=std::max(0.f,c.v+a*DT); c.brake=mix(c.brake,a<-.8f||c.stop>0?1:0,ease(12)); c.s=T.wrapS(c.s+c.way*c.v*DT); const float d0=c.d; if(c.v>.5f) c.d+=std::clamp(side-c.d,-1.7f*DT,1.7f*DT)*std::min(1.f,fabsf(side-c.d)*rush); c.hurt=std::max(0.f,c.hurt-DT);
        int i=T.wrap(int(c.s/T.ds)); c.hint=i; float3 p=T.at(c.s,c.d); c.x=p.x; c.y=p.y; c.z=p.z; { const float to=T.dir(i)+(c.way<0?float(M_PI):0)+atanf((c.d-d0)/DT*c.way/std::max(c.v,4.f)); c.yaw=c.yaw==0?remainderf(to,6.2831853f):remainderf(c.yaw+remainderf(to-c.yaw,6.2831853f)*ease(9),6.2831853f); } float hl=S.len*.30f, yf=T.at(c.s+hl*c.way,c.d).y, yr=T.at(c.s-hl*c.way,c.d).y; c.y=(yf+yr)/2; c.grade=atan2f(yf-yr,2*hl); c.roll=atan2f(T.at(c.s,c.d+.8f*c.way).y-T.at(c.s,c.d-.8f*c.way).y,1.6f); c.wheel=fmodf(c.wheel+c.v*DT/.33f,6.2831853f); }
    // riders against cars
    if(clock>0) for(int i=0;i<int(b.size());i++){ Body&k=b[i]; if(k.state!=RIDING) continue; for(auto&c:car){ float g=gap(k.s,c.s); if(fabsf(g)>7) { float far=-g; if(i==0&&c.way<0&&far>0&&far<34+k.speed*.5f&&fabsf(k.d-c.d)<1.9f&&c.hurt<=0){ c.hurt=3; events.push_back({HORN,i,1}); } continue; } const CarSpec&S=carList()[c.model]; float al=g*c.way, ac=(k.d-c.d), hl=S.len/2+.85f, hw=S.wid/2+(i?.34f:.20f); if(fabsf(al)>=hl||fabsf(ac)>=hw) continue;
            float pa=hl-fabsf(al), pc=hw-fabsf(ac), rel=k.speed-c.way*c.v; float2 rt=simd_make_float2(T.t[k.hint].y,-T.t[k.hint].x);
            if(pc<pa*.55f||fabsf(rel)<4){ float sg=ac>=0?1:-1, in_=std::max(0.f,-sg*k.lat); k.x+=rt.x*sg*pc; k.z+=rt.y*sg*pc; k.d+=sg*pc; if(in_>8.5f&&k.safe<=0&&!k.done){ events.push_back({HIT_CAR,i,.8f}); fall(i,-1,v3(rt.x*sg*3,2.4f,rt.y*sg*3),.7f,.85f); break; } if(in_>.4f||k.shove*sg<0){ k.shove=sg*std::max(1.2f,in_*.5f); k.wob=std::min(1.3f,k.wob+.22f+in_*.07f); k.speed*=.965f; if(in_>1.6f||tick%24==0) events.push_back({CLIP,i,std::min(1.f,.3f+in_/7)}); } if(pa<.5f&&fabsf(rel)<4) k.speed=std::max(0.f,std::min(k.speed,c.v-.5f)); }
            else { float hit=fabsf(rel); if(hit>(i?8.f:11.f)&&k.safe<=0&&!k.done){ events.push_back({HIT_CAR,i,std::min(1.f,hit/30)}); c.stop=5; float3 f=v3(sinf(k.yaw),0,cosf(k.yaw)); float back=(g>0?1:-1); fall(i,-1,v3(0,3.0f+std::min(4.f,hit*.075f),0)+f*(c.way*c.v*.25f),.16f,.36f); k.x+=sinf(T.dir(k.hint))*back*pa; k.z+=cosf(T.dir(k.hint))*back*pa; break; } float back=g>0?1:-1; k.x+=sinf(T.dir(k.hint))*back*pa; k.z+=cosf(T.dir(k.hint))*back*pa; k.speed=std::max(0.f,std::min(k.speed,c.way*c.v)); } } }
}

// ================================================================ the police: one motorbike, a siren, no patience
void Race::police(){
    const int i=COP(); Body&c=b[i]; Body&me=b[0]; if(clock<copAt||busted) return; if(me.done){ if(c.state==RIDING) c.state=AWAY; return; }
    if(c.state==AWAY){ if(copT<0||me.state!=RIDING||me.speed<15) return; int fl=c.falls; place(c,me.s-95,0,me.speed+6); c.falls=fl; c.weapon=BATON; c.hp=1.25f; c.prog=me.prog-95; c.state=RIDING; copT=0; mind[i]={}; mind[i].rest=1.5f; events.push_back({SIREN,i,1}); return; }
    copT+=DT; float g=gap(me.s,c.s), far=fabsf(g); if(c.falls>0&&c.state!=RIDING&&c.stateT>3){ c.state=AWAY; copT=-1; copAt=1e9f; return; }          // knocked off: he has had enough for today
    if(far>420||copT>PACK.chase){ c.state=AWAY; copT=0; copAt=clock+PACK.every+35*rnd(); return; }
    float3 p=focus(0); float d=hypotf(p.x-c.x,p.z-c.z); if(c.state==RIDING&&me.state!=RIDING&&me.state!=AWAY){ if(g>-12){ float most=sqrtf(2*8.5f*std::max(0.f,g-3)); if(c.speed>most) c.speed=std::max(most,c.speed-17*DT); } if(d<13&&c.speed<9){ caught+=DT; if(caught>PACK.arrest){ busted=true; events.push_back({BUSTED,0,1}); } } else caught=std::max(0.f,caught-DT); }
    if(c.state==RIDING&&me.state==RIDING&&fabsf(me.speed)<3&&d<8&&me.safe<=0){ caught+=DT; if(caught>2.8f){ busted=true; events.push_back({BUSTED,0,1}); } } else if(me.state==RIDING) caught=0; }
