#include "race.h"
static float mix(float a,float b,float k){ return a+(b-a)*k; }
static float ease(float rate){ return 1-expf(-DT*rate); }
const std::vector<BikeSpec>& bikeList(){
    static const std::vector<BikeSpec> L={ {"naked","VANDAL 900","Street triple",9.5f,452,.00160f,10.5f,.93f} };
    return L;
}
void Race::place(Body&k,float s,float d,float speed) const {
    float3 p=trk->at(s,d); int g=k.gear,bk=k.bike; float pr=k.prog,w=k.wheel; int lap=k.lap; k={}; k.bike=bk; k.gear=g; k.lap=lap; k.wheel=w;
    k.x=p.x; k.z=p.z; k.y=p.y; k.s=trk->wrapS(s); k.d=d; k.hint=trk->wrap(int(k.s/trk->ds)); k.yaw=trk->dir(k.hint); k.speed=speed; k.prog=pr;
}
void Race::start(const Track&tr,int riders){
    trk=&tr; t=0; events.clear(); b.assign(riders,{});
    for(int i=0;i<riders;i++){ float back=8+6.5f*(i/2); b[i].bike=0; place(b[i],-back,i%2?-1.9f:1.9f,0); b[i].prog=-back; }
}
void Race::move(int i,const Input&in){
    Body&k=b[i]; const Track&T=*trk; const BikeSpec&B=bikeList()[k.bike]; const float H=T.def.half, v=k.speed;
    auto q=T.project(k.x,k.z,k.hint); float th=atan2f(lerpf(T.t[q.i].x,T.t[T.wrap(q.i+1)].x,.5f),lerpf(T.t[q.i].y,T.t[T.wrap(q.i+1)].y,.5f)), e=remainderf(k.yaw-th,6.2831853f), a=fabsf(q.d); k.off=sstep(H+.1f,H+2.2f,a);
    // engine, gears, brakes, air, hills
    const float top=B.top(); static const float gear[7]={0,.36f,.52f,.66f,.79f,.91f,1.06f}; float r=v/(top*gear[k.gear]); if(r>.97f&&k.gear<6&&in.throttle>.3f) k.gear++; else if(k.gear>1&&v<top*gear[k.gear-1]*.80f) k.gear--; r=v/(top*gear[k.gear]);
    k.rpm=mix(k.rpm,std::clamp(std::max(r,.14f+.55f*in.throttle*std::max(0.f,1-v/9)),.12f,1.02f),ease(14));
    k.throttle=mix(k.throttle,in.throttle,ease(8)); k.brake=mix(k.brake,in.brake,ease(10));
    float acc=k.throttle*std::min(B.pull,B.power/std::max(v,8.f))*(1-.45f*k.off)-k.brake*B.brake*(1-.5f*k.off)-B.drag*v*v-.25f-(1-k.throttle)*.9f*std::min(1.f,v/6)-sinf(k.grade)*G-k.off*(.20f*v+.5f);
    k.speed=std::max(0.f,v+acc*DT);
    // steering: a key press asks for an angle across the road, and the bike leans to get it. In a bend it follows the road most
    // of the way by itself; the rest is up to the rider. That is what makes it rideable at 200 km/h on a keyboard.
    float up=fabsf(in.steer)>fabsf(k.steer)&&in.steer*k.steer>=0?3.4f:7.5f; k.steer+=std::clamp(in.steer-k.steer,-up*DT,up*DT);
    float cv=T.val(T.curv,q.s+v*.10f), follow=cv*v*cosf(e)/std::max(.3f,1-cv*q.d), eMax=lerpf(.44f,.16f,sstep(8,60,v)), turn; bool road=a<H+2.5f&&fabsf(e)<1.1f;
    turn=road?follow*.80f+2.5f*(k.steer*eMax-e):k.steer*std::min(1.5f,11/std::max(v,1.f));
    float most=B.lean*std::min(1.f,v/8)*(1-.35f*k.off), want=std::clamp(atanf(turn*v/G),-most,most); k.lean=mix(k.lean,want,ease(lerpf(8,5,sstep(10,60,v))));
    float slow=std::max(0.f,1-v/8)*(v>.4f), rate=G*tanf(k.lean)/std::max(v,5.f)*(1-slow)+std::clamp(turn,-1.4f,1.4f)*slow; k.yaw=remainderf(k.yaw+rate*DT,6.2831853f);
    k.x+=sinf(k.yaw)*k.speed*DT; k.z+=cosf(k.yaw)*k.speed*DT;
    k.pitch=mix(k.pitch,-(k.throttle*std::min(1.f,18/std::max(v,9.f))*.055f-k.brake*std::min(1.f,v/10)*.055f),ease(7)); k.shake=mix(k.shake,k.off*std::min(1.f,v/20),ease(9));
    // the crash barrier is solid
    auto n=T.project(k.x,k.z,q.i); float bar=T.bar()-.40f; int side=n.d>0; if(fabsf(n.d)>bar&&fabsf(n.d)<bar+2&&(T.rail[n.i]>>side&1)){
        float sg=side?1:-1, push=fabsf(n.d)-bar, in_=std::max(0.f,sg*sinf(e))*v; float2 rt=simd_make_float2(T.t[n.i].y,-T.t[n.i].x); k.x-=rt.x*sg*push; k.z-=rt.y*sg*push; n.d=sg*bar;
        if(sg*e>0) k.yaw=th-e*.15f; k.speed*=1-std::min(.4f,in_*.022f); k.speed=std::max(0.f,k.speed-3.5f*DT); k.steer*=.6f; if(in_>1.2f) events.push_back({HIT_RAIL,i,std::min(1.f,in_/14)}); }
    // progress round the lap
    float step=n.s-k.s; if(step<-T.len/2) step+=T.len; if(step>T.len/2) step-=T.len; k.prog+=step; k.s=n.s; k.d=n.d; k.hint=n.i; k.lap=std::max(0,int(floorf(k.prog/T.len)));
    // wheels on the ground
    float sx=sinf(k.yaw)*.73f, sz=cosf(k.yaw)*.73f, hf=T.ground(k.x+sx,k.z+sz,T.project(k.x+sx,k.z+sz,n.i)), hr=T.ground(k.x-sx,k.z-sz,T.project(k.x-sx,k.z-sz,n.i)), g=(hf+hr)/2;
    k.grade=mix(k.grade,atan2f(hf-hr,1.46f),ease(14)); k.vy+=((g-k.y)*900-k.vy*46)*DT; k.y+=k.vy*DT; if(k.y<g-.06f){ k.y=g-.06f; k.vy=std::max(k.vy,0.f); } if(k.y>g+1.5f) k.y=g+1.5f;
    k.wheel=fmodf(k.wheel+k.speed*DT/.31f,6.2831853f);
    // lost in a field, facing the wrong way, or in the sea: put the bike back on the road
    bool lost=(fabsf(n.d)>H+2.5f&&k.speed<9)||fabsf(e)>1.9f; k.stuck=lost?k.stuck+DT:0; if(k.stuck>1.8f||fabsf(n.d)>55||k.y<.4f||in.reset){ place(k,k.s,std::clamp(k.d,-2.f,2.f),12); events.push_back({RESET,i,1}); }
}
void Race::step(const Input&p){ t+=DT; for(size_t i=0;i<b.size();i++) move(int(i),i?autopilot(int(i),99,99):p); }
Input Race::autopilot(int i,float lane,float vmax) const {
    const Body&k=b[i]; const Track&T=*trk; float v=std::max(k.speed,5.f), look=6+v*.42f, tgt=lane>50?T.val(T.line,k.s+look):lane, eMax=lerpf(.44f,.16f,sstep(8,60,v));
    float cv=T.val(T.curv,k.s+v*.10f), want=atanf((tgt-k.d)/look)+cv*v*.20f/2.5f; Input in; in.steer=std::clamp(want/eMax,-1.f,1.f);
    float lim=std::min(vmax,T.val(T.vmax,k.s+v*.06f)*.97f); in.throttle=k.speed<lim?1:.15f; in.brake=std::clamp((k.speed-lim-.6f)*.35f,0.f,1.f); if(in.brake>.05f) in.throttle=0; return in;
}
