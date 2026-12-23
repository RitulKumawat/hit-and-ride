// Riding, touching, hitting. Falls are in crash.cpp, the minds of the others in rivals.cpp.
#include "race.h"
static float mix(float a,float b,float k){ return a+(b-a)*k; }
static float ease(float rate){ return 1-expf(-DT*rate); }
Feel FEEL; Pack PACK; Arcade ARC;

void Race::place(Body&k,float s,float d,float speed) const {
    float3 p=trk->at(s,d); const Body o=k; k={}; k.bike=o.bike; k.gear=o.gear; k.wheel=o.wheel; k.lap=o.lap; k.sect=o.sect; k.place=o.place; k.lapT0=o.lapT0; k.last=o.last; k.best=o.best; k.done=o.done; k.who=o.who; k.weapon=o.weapon; k.falls=o.falls; k.kos=o.kos; k.tanks=o.tanks; k.shield=o.shield; k.hp=std::max(o.hp,.6f); k.safe=2;
    float hf=trk->at(s+.73f,d).y, hr=trk->at(s-.73f,d).y; k.x=p.x; k.z=p.z; k.y=(hf+hr)/2; k.grade=atan2f(hf-hr,1.46f); k.s=trk->wrapS(s); k.d=d; k.hint=trk->wrap(int(k.s/trk->ds)); k.yaw=trk->dir(k.hint); k.speed=speed; k.prog=o.prog;
}
void Race::start(const Track&tr,int riders,float wait,int cars,uint32_t sd){
    trk=&tr; t=copAt=copT=slow=caught=0; tick=0; clock=-wait; laps=tr.def.laps; busted=false; seed=sd?sd:1; events.clear(); b.assign(riders,{}); mind.assign(riders,{}); doll.assign(riders,{}); const int cop=riders>COP()?COP():-1, grid=cop>0?cop:riders;
    // the player starts at the back: more to overtake
    for(int i=0;i<riders;i++){ int slot=i==0?grid-1:i-1; float back=8+4.6f*slot; b[i].who=i; b[i].bike=i?riderList()[i].bike:mine; if(i==cop){ b[i].state=AWAY; b[i].weapon=BATON; continue; } place(b[i],-back,slot%2?-1.9f:1.9f,0); b[i].prog=-back; b[i].hp=1; b[i].safe=0; b[i].weapon=riderList()[i].weapon; Mind&m=mind[i]; m.habit=rnd()*2-1; m.late=.08f+.45f*rnd()*(1.2f-riderList()[i].skill); m.rest=9+16*rnd(); m.lane=b[i].d; }
    car.assign(cars,{}); const auto&CL=carList(); auto fits=[&](int m){ return CL[m].where>>tr.def.biome&1?CL[m].share:0; }; int kinds=0; for(int m=0;m<int(CL.size());m++) kinds+=fits(m); for(int i=0;i<cars;i++){ Car&c=car[i]; c.way=i%2?-1:1; c.want=c.v=13+7*rnd(); int r=int(rnd()*kinds); while(r>=fits(c.model)) r-=fits(c.model++); c.tint=int(rnd()*97); c.hint=-1; c.s=-1; } for(auto&c:car) enter(c,c.way>0?230:250,AHEAD);
    copAt=cop>0?PACK.first+40*rnd():0; item.clear(); if(cop>0||roam){ strew(); b[0].tanks=1; }          // one to try it out
}
float3 Race::focus(int i) const { const Body&k=b[i]; if(k.state==RIDING||k.state==MOUNT||k.state==AWAY||doll.empty()) return v3(k.x,k.y,k.z); return doll[i].p[0]-v3(0,.45f,0); }

// laps, thirds of a lap, the finish
void Race::count(int i,float s){
    Body&k=b[i]; const Track&T=*trk; k.prog+=gap(s,k.s); k.s=s; if(k.done||clock<0||i==COP()) return;
    if(k.sect<2&&k.prog>=(k.lap+(k.sect+1)/3.f)*T.len){ k.sect++; events.push_back({SPLIT,i,clock-k.lapT0}); }
    if(k.prog>=(k.lap+1)*T.len){ float at=clock-(k.prog-(k.lap+1)*T.len)/std::max(1.f,k.speed); k.last=at-k.lapT0; k.best=k.best>0?std::min(k.best,k.last):k.last; k.lapT0=at; k.lap++; k.sect=0; events.push_back({LAP,i,k.last}); if(laps>0&&k.lap>=laps){ k.done=at; events.push_back({FINISH,i,at}); } }
}
static void sideways(const Track&T,Body&k,float m){ float2 r=simd_make_float2(T.t[k.hint].y,-T.t[k.hint].x); k.x+=r.x*m; k.z+=r.y*m; k.d+=m; }

void Race::move(int i,Input in){
    Body&k=b[i]; const Track&T=*trk; const BikeSpec&B=bikeList()[k.bike]; const float H=T.def.half, v=k.speed;
    if(clock<0){ k.throttle=mix(k.throttle,in.throttle,ease(9)); k.rpm=mix(k.rpm,.13f+.70f*in.throttle*(.86f+.14f*sinf(t*19+i)),ease(in.throttle>.1f?7:3)); k.brake=0; return; }          // on the grid: only the engine answers
    for(float*q:{&k.cool,&k.sore,&k.safe,&k.shield,&k.nitro}) *q=std::max(0.f,*q-DT); k.hp=std::min(1.f,k.hp+(i?.013f:.022f)*DT); k.wob*=expf(-1.5f*DT); k.shove*=expf(-4.5f*DT);
    auto q=T.project(k.x,k.z,k.hint); float th=atan2f(lerpf(T.t[q.i].x,T.t[T.wrap(q.i+1)].x,.5f),lerpf(T.t[q.i].y,T.t[T.wrap(q.i+1)].y,.5f)), e=remainderf(k.yaw-th,6.2831853f), a=fabsf(q.d); k.off=sstep(H+.1f,H+2.2f,a); const float soft=std::min(1.2f,k.off*B.dirt);
    // the bike brakes for bends by itself unless the rider wants to do it alone
    if(i==0&&help&&!k.done){ float lim=T.val(T.vmax,k.s+v*.10f)*1.01f, over=v-lim; if(over>0){ in.brake=std::max(in.brake,std::clamp(over*.30f,0.f,1.f)); if(over>.8f) in.throttle=0; else in.throttle=std::min(in.throttle,.4f); } }
    // engine, gears, brakes, air, hills
    float boost=1; if(i&&i!=COP()&&!k.done) boost=1+.30f*std::clamp((b[0].prog-k.prog)/300,0.f,1.f)-.30f*std::clamp((k.prog-b[0].prog-40)/400,0.f,1.f); if(i==COP()) boost=1.35f;
    const float top=B.top(), av=fabsf(v); static const float gear[7]={0,.36f,.52f,.66f,.79f,.91f,1.06f}; float r=av/(top*gear[k.gear]); if(r>.97f&&k.gear<6&&in.throttle>.3f) k.gear++; else if(k.gear>1&&av<top*gear[k.gear-1]*.80f) k.gear--; r=av/(top*gear[k.gear]);
    k.rpm=mix(k.rpm,std::clamp(std::max(r,.14f+.55f*in.throttle*std::max(0.f,1-av/9)),.12f,1.02f),ease(14));
    if(in.nitro&&k.tanks>0&&k.nitro<=.15f&&!k.done){ k.tanks--; k.nitro=NITRO_T; events.push_back({BOOST,i,.7f}); } if(in.brake>.5f) k.nitro=0; const float kick=std::min(1.f,k.nitro*4)*(1-sstep(top*1.10f,top*1.30f,av));
    k.throttle=mix(k.throttle,in.throttle,ease(8)); k.brake=mix(k.brake,in.brake,ease(in.manual?22:10)); const float dir=v>=0?1:-1;
    float push=(k.throttle*std::min(B.pull,boost*B.power/std::max(av,8.f))+8.5f*kick)*(1-.45f*soft), hold_=k.brake*B.brake*(in.manual?ARC.brake:1.f)*(1-.5f*soft)+B.drag*(1-.35f*kick)*v*v+.25f+(1-k.throttle)*(1-kick)*(in.manual?ARC.coast:.9f)*std::min(1.f,av/6)+(in.manual?ARC.scrub*sstep(.25f,1.f,fabsf(k.steer))*sstep(14,42,av):0.f)+soft*(.20f*av+.5f)*(in.manual?.8f:1.f);
    if(in.manual&&in.brake>.5f&&in.throttle<.1f&&v<.35f){ k.stuck+=DT; if(k.stuck>.22f||v<-.05f) k.speed=std::max(-4.2f,v-3.0f*DT); else k.speed=std::max(0.f,v-6*DT); k.brake=mix(k.brake,0,ease(30)); }          // standing still with the brake held: walk the bike backwards
    else { if(in.manual) k.stuck=0; float acc=push-sinf(k.grade)*G*(av>.5f||push>0?1.f:0.f)-dir*hold_; float nv=v+acc*DT; if(push<=.01f&&nv*v<=0) nv=0; k.speed=in.manual?nv:std::max(0.f,nv); if(in.manual&&v<0&&in.throttle>.1f) k.speed=std::min(k.speed+6*DT,v+9*DT); }
    float hold=1-.55f*std::min(1.f,k.wob);
    if(in.manual){
        // a person steers: a key leans the bike to that side, more the longer it is held; letting go brings it upright, and upright means straight ahead. The road does nothing.
        const Feel&f=FEEL; float want=in.steer*hold, rate=(fabsf(want)<.05f?f.back:want*k.steer<0?f.flip:f.up)*B.agile*(in.stick?1.7f:1.f); k.steer+=std::clamp(want-k.steer,-rate*DT,rate*DT); float c=k.steer*(1-f.curve+f.curve*fabsf(k.steer));
        float grip=G*tanf(B.lean)*(1-.40f*soft), a_=std::min(av*av/f.tight,grip)*c, lean=atanf(a_/(G*SHARP))+(sinf(t*9.5f+i)*.085f+sinf(t*13)*.055f)*k.wob*std::min(1.f,av/12); k.lean=mix(k.lean,lean,ease(lerpf(f.roll0,f.roll1,sstep(12,60,av))*(.35f+.65f*B.agile)));
        float rate_=v>=0?std::clamp(G*SHARP*bite(k.steer)*tanf(k.lean)/std::max(av,.6f),-av/2.6f,av/2.6f):-k.steer*av/2.8f; k.yaw=remainderf(k.yaw+rate_*DT,6.2831853f); }
    else {
        // the computer's riders: a wish for an angle across the road; most of a bend they follow by themselves
        float up=fabsf(in.steer)>fabsf(k.steer)&&in.steer*k.steer>=0?3.4f:7.5f; k.steer+=std::clamp(in.steer*hold-k.steer,-up*DT,up*DT);
        float cv=T.val(T.curv,q.s+v*.10f), follow=cv*v*cosf(e)/std::max(.3f,1-cv*q.d), eMax=lerpf(.44f,.16f,sstep(8,60,v)), turn; bool road=a<H+2.5f&&fabsf(e)<1.1f;
        turn=road?follow*.70f+4.2f*(k.steer*eMax-e):k.steer*std::min(1.5f,11/std::max(v,1.f)); turn+=sinf(t*9.5f+i)*k.wob*.16f;
        float most=atanf(tanf(B.lean)/SHARP)*std::min(1.f,v/8)*(1-.35f*k.off), want=std::clamp(atanf(turn*v/(G*SHARP)),-most,most)+sinf(t*13+i*2)*k.wob*.07f*std::min(1.f,v/12); k.lean=mix(k.lean,want,ease(lerpf(8,5,sstep(10,60,v))));
        float slow_=std::max(0.f,1-v/8)*(v>.4f), rate=G*SHARP*tanf(k.lean)/std::max(v,5.f)*(1-slow_)+std::clamp(turn,-1.4f,1.4f)*slow_; k.yaw=remainderf(k.yaw+rate*DT,6.2831853f); }
    float2 rt=simd_make_float2(T.t[q.i].y,-T.t[q.i].x); k.x+=sinf(k.yaw)*k.speed*DT+rt.x*k.shove*DT; k.z+=cosf(k.yaw)*k.speed*DT+rt.y*k.shove*DT; k.lat=sinf(e)*k.speed+k.shove;
    k.pitch=mix(k.pitch,-(k.throttle*std::min(1.f,18/std::max(av,9.f))*.055f-k.brake*std::min(1.f,av/10)*.055f),ease(7)); k.shake=mix(k.shake,k.off*std::min(1.f,av/20)+.5f*std::min(1.f,k.wob),ease(9));
    // the crash barrier is solid: brushing it costs speed, hitting it squarely throws the rider off
    auto n=T.project(k.x,k.z,q.i); float bar=T.bar()-.40f; int side=n.d>0; if(fabsf(n.d)>bar&&fabsf(n.d)<bar+2&&(T.rail[n.i]>>side&1)){
        float sg=side?1:-1, push=fabsf(n.d)-bar, in_=std::max(0.f,sg*k.lat); rt=simd_make_float2(T.t[n.i].y,-T.t[n.i].x); k.x-=rt.x*sg*push; k.z-=rt.y*sg*push; n.d=sg*bar;
        if(in_>(in.manual?ARC.rail:9.5f)&&k.safe<=0&&!k.done){ k.d=n.d; k.hint=n.i; count(i,n.s); events.push_back({HIT_RAIL,i,1}); fall(i,-1,v3(-rt.x*sg*in_*1.25f,2.2f,-rt.y*sg*in_*1.25f)-v3(sinf(k.yaw),0,cosf(k.yaw))*(in_*.5f),.62f,.72f); return; }
        if(sg*e>0) k.yaw=th-e*.15f; k.shove=std::min(k.shove*sg,0.f)*sg-sg*std::min(1.6f,in_*.22f); k.speed*=1-std::min(.5f,in_*.045f); if(k.speed>0) k.speed=std::max(0.f,k.speed-(k.speed>9?9.f:3.f)*DT); if(!in.manual) k.steer*=.6f; else if(k.steer*sg>0) k.lean*=.90f; k.wob=std::min(1.f,k.wob+in_*.045f); if(in_>1.2f) events.push_back({HIT_RAIL,i,std::min(1.f,in_/9)}); }
    k.d=n.d; k.hint=n.i; count(i,n.s);
    // wheels on the ground
    float sx=sinf(k.yaw)*.73f, sz=cosf(k.yaw)*.73f, hf=T.ground(k.x+sx,k.z+sz,T.project(k.x+sx,k.z+sz,n.i)), hr=T.ground(k.x-sx,k.z-sz,T.project(k.x-sx,k.z-sz,n.i)), g=(hf+hr)/2;
    // the tyres stand on the road exactly; only where it falls away faster than gravity pulls does the bike leave it
    float slope=(hf-hr)/1.46f, climb=k.speed*slope; k.grade=mix(k.grade,atanf(slope),ease(k.air?3:26)); k.vy-=2.0f*G*DT; k.y+=k.vy*DT; if(k.y<=g+.012f){ float down=climb-k.vy; if(k.air&&down>2.2f){ events.push_back({LAND,i,std::min(1.f,down/8)}); k.wob=std::min(1.f,k.wob+down*.04f); } k.y=g; k.vy=climb; k.air=0; } else if(k.y>g+.10f) k.air=1;
    k.wheel=fmodf(k.wheel+k.speed*DT/.31f,6.2831853f);
    // blows
    if(k.act){ k.actT+=DT; if(k.actT>(k.act==2?.62f:k.weapon?.62f:.50f)){ k.act=0; k.cool=.16f; } } else if(in.hit||in.kick) strike(i,in.kick?2:1);
    // lost in a field, facing the wrong way, or in the sea: put the bike back on the road
    if(!in.manual){ bool lost=(fabsf(n.d)>H+2.5f&&k.speed<9)||fabsf(e)>1.9f; k.stuck=lost?k.stuck+DT:0; } if((!in.manual&&k.stuck>1.8f)||fabsf(n.d)>58||k.y<.4f||in.reset){ place(k,k.s,std::clamp(k.d,-2.f,2.f),in.manual?0:12); events.push_back({RESET,i,1}); }
}

// ================================================================ fists, feet, and things picked up on the way
static float reachOf(const Body&k,int kind){ return kind==2?2.05f:k.weapon==CHAIN?2.35f:k.weapon?2.05f:1.65f; }
bool Race::strike(int i,int kind){
    Body&k=b[i]; if(k.state!=RIDING||k.act||k.cool>0||clock<0) return false; int best=-1; float bd=9; for(int j=0;j<int(b.size());j++) if(j!=i&&b[j].state==RIDING){ float g=gap(b[j].s,k.s), d=fabsf(b[j].d-k.d); if(fabsf(g)<2.6f&&d<2.9f&&d+fabsf(g)*.3f<bd){ bd=d+fabsf(g)*.3f; best=j; } }
    if(best>=0){ float dd=b[best].d-k.d; k.side=dd>=0?1:-1; if(kind==1&&!k.weapon&&fabsf(dd)>1.5f) kind=2; } else if(fabsf(k.steer)>.2f) k.side=k.steer>0?1:-1;      // too far for a fist: use the boot
    k.act=kind; k.actT=0; k.landed=0; events.push_back({SWING,i,float(kind==2?0:k.weapon)}); return true;
}
void Race::fights(){
    const int n=int(b.size()); for(int i=0;i<n;i++){ Body&k=b[i]; if(k.state!=RIDING||!k.act) continue; float at=k.act==2?.21f:k.weapon?.24f:.17f; if(k.landed||k.actT<at-(i?0:.06f)||k.actT-DT>=at+(i?0:.15f)) continue;          // the fist travels: ours may connect at any moment of the swing
        int j=-1; float bd=9; for(int q=0;q<n;q++) if(q!=i&&b[q].state==RIDING&&b[q].safe<=0){ float g=gap(b[q].s,k.s), dd=(b[q].d-k.d)*k.side; if(dd<.15f||dd>reachOf(k,k.act)+(i?0:.25f)||fabsf(g)>(i?1.7f:2.1f)) continue; float c=dd+fabsf(g); if(c<bd){ bd=c; j=q; } } if(j<0) continue;
        Body&o=b[j]; k.landed=1; const int w=k.act==2?FIST:k.weapon; float hurt=k.act==2?.13f:w==BAT?.36f:w==CHAIN?.30f:w==CROWBAR?.33f:w==HAMMER?.54f:w==BATON?.27f:.19f, push=k.act==2?4.6f:w==HAMMER?4.2f:w?2.6f:1.9f; const bool own=i&&j; if(!i) hurt*=1.85f; else hurt*=j==0?.62f:1.1f; const float firm=bikeList()[o.bike].tough; hurt/=firm; push/=.5f+.5f*firm; if(o.shield>0){ hurt*=.25f; push*=.45f; }      // our blows count more than theirs: three punches, two with the chain or the bat. Among themselves they fight rarely, and then it is over quickly
        if(k.act==1&&!k.weapon&&o.weapon&&o.weapon!=BATON&&(o.act||rnd()<.45f)){ k.weapon=o.weapon; o.weapon=FIST; events.push_back({GRAB,i,float(k.weapon),j}); }
        o.hp-=hurt; o.shove+=k.side*push; o.wob=std::min(1.7f,o.wob+(own?.9f:1.f)*(k.act==2?.55f:w?.70f:.42f)/(.4f+.6f*firm)); o.sore=.45f; o.speed*=.975f; events.push_back({BLOW,j,k.act==2?.6f:w?1.f:.45f,i}); mind[j].grudge=i; if(!own||rnd()<.4f){ mind[j].mood=std::max(mind[j].mood,own?1.6f:6.5f); mind[j].rest=std::min(mind[j].rest,.7f); }          // whoever is hit by us stays for a duel
        if(o.hp<=0||o.wob>=1.65f){ const Track&T=*trk; float2 rt=simd_make_float2(T.t[o.hint].y,-T.t[o.hint].x)*float(k.side); k.kos++; fall(j,i,v3(rt.x*2.6f,1.6f,rt.y*2.6f)); } }
}
// handlebars and elbows: nobody rides through anybody
void Race::contact(){
    const Track&T=*trk; const int n=int(b.size()); for(int i=0;i<n;i++)for(int j=i+1;j<n;j++){ Body&p=b[i],&q=b[j]; if(p.state==AWAY||q.state==AWAY) continue; float g=gap(q.s,p.s); if(fabsf(g)>2.2f) continue; float dd=q.d-p.d;
        if(p.state==RIDING&&q.state==RIDING){ if(fabsf(dd)>=.78f) continue; float sg=dd>=0?1:-1;
            if(fabsf(g)>1.3f&&fabsf(dd)<.45f){ Body&back=g>0?p:q,&front=g>0?q:p; float c=back.speed-front.speed; if(c<=0) continue; if(c>15&&back.safe<=0&&front.safe<=0){ fall(g>0?i:j,-1,v3(0,3,0),.5f,.85f); continue; } back.speed-=c*.75f; front.speed+=c*.12f; back.wob=std::min(1.f,back.wob+c*.03f); front.wob=std::min(1.f,front.wob+c*.03f); if(c>2) events.push_back({BUMP,g>0?i:j,std::min(1.f,c/10)}); }
            else if(fabsf(g)<=1.75f){ float m=(.78f-fabsf(dd))/2, rel=(p.lat-q.lat)*sg; sideways(T,p,-sg*m); sideways(T,q,sg*m); if(rel>.4f){ const float mp=bikeList()[p.bike].tough, mq=bikeList()[q.bike].tough, u=mq/(mp+mq); p.shove-=sg*rel*1.10f*u; q.shove+=sg*rel*1.10f*(1-u); p.wob=std::min(1.f,p.wob+rel*.03f); q.wob=std::min(1.f,q.wob+rel*.03f); events.push_back({BUMP,i,std::min(1.f,rel/6)}); } } continue; }
        // a bike lying on the road
        for(int s=0;s<2;s++){ Body&r=s?q:p,&o=s?p:q; int ri=s?j:i; if(r.state!=RIDING||o.state==RIDING||r.safe>0||fabsf(g)>1.2f||fabsf(dd)>.72f||r.speed<6) continue; float c=r.speed; r.safe=.8f; events.push_back({BUMP,ri,1}); if(c>24&&rnd()<.6f) fall(ri,-1,v3(0,2.6f,0)); else { r.speed*=.72f; r.wob=std::min(1.2f,r.wob+.7f); r.vy+=1.6f; } } }
}
void Race::step(const Input&p){
    float was=clock; t+=DT; clock+=DT; tick++; for(int k=1;k<=3;k++) if(was<-k&&clock>=-k) events.push_back({COUNT,-1,float(k)}); if(was<0&&clock>=0){ clock=0; events.push_back({GO,-1,1}); }
    traffic(); const int cop=COP(); for(int i=0;i<int(b.size());i++){ Body&k=b[i]; if(k.state==AWAY) continue; if(k.state!=RIDING){ tumble(i); continue; } move(i,i==0&&!k.done&&!busted?p:i==0?autopilot(0,99,busted?0:24):k.done?autopilot(i,99,24):rival(i)); }
    if(clock>0){ contact(); fights(); pickups(); } if(int(b.size())>cop) police(); rank(); }
void Race::rank(){ const int n=std::min(int(b.size()),COP()); for(int i=0;i<n;i++){ int pl=1; for(int j=0;j<n;j++) if(j!=i){ const Body&x=b[j],&y=b[i]; bool ahead=x.done&&y.done?x.done<y.done:x.done?true:y.done?false:x.prog>y.prog||(x.prog==y.prog&&j<i); pl+=ahead; } b[i].place=pl; } }
Input Race::autopilot(int i,float lane,float cap,float keen) const {
    const Body&k=b[i]; const Track&T=*trk; float v=std::max(k.speed,5.f), look=6+v*.78f, tgt=lane>50?T.val(T.line,k.s+6+v*.60f):lane, eMax=lerpf(.44f,.16f,sstep(8,60,v));
    float cv=T.val(T.curv,k.s+v*.10f), want=atanf((tgt-k.d)/look)+cv*v*.30f/4.2f;          // the angle is corrected quickly, the place on the road calmly: the other way round they swing from side to side
    Input in; in.steer=std::clamp(want/eMax,-1.f,1.f);
    float lim=std::min(cap,T.val(T.vmax,k.s+v*.06f)*keen); in.throttle=k.speed<lim?1:.15f; in.brake=std::clamp((k.speed-lim-.6f)*.35f,0.f,1.f); if(in.brake>.05f) in.throttle=0; return in;
}
