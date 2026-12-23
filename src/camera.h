// Where the camera is: behind the rider, beside, in front, in the rider's eyes, or standing still at the roadside.
#pragma once
#include "renderer.h"
enum CamMode { CHASE, SIDE, FRONT, EYES, ROADSIDE, ORBIT, DRONE, LOW, CRASH, GRID, POSTER, BACKVIEW };
struct CamRig { float yaw=0, fov=60, roll=0, h=0; float3 off=v3(0,0,0); bool fresh=true; float3 post=v3(0,0,0), eye=v3(0,0,0), look=v3(0,0,0), aim=v3(0,0,0); float postS=-1e9f, back=0; bool crash=false; };
inline Camera cameraFor(const Race&r,int who,int mode,CamRig&m,float dt,float t){
    const Track&T=*r.trk; const Body&b=r.b[who]; float3 pos=v3(b.x,b.y,b.z), f=v3(sinf(b.yaw),0,cosf(b.yaw)), rt=v3(cosf(b.yaw),0,-sinf(b.yaw)); Camera c; float v=b.speed; auto k=[&](float rate){ return m.fresh||dt<=0?1.f:1-expf(-dt*rate); };
    if(mode!=CRASH&&m.crash){ m.crash=false; m.back=1; m.off=m.eye-pos; m.yaw=atan2f(m.look.x-m.eye.x,m.look.z-m.eye.z); }
    if(mode==CHASE){
        float ahead=remainderf(atan2f(T.at(b.s+8+v*.55f,0).x-T.at(b.s,0).x,T.at(b.s+8+v*.55f,0).z-T.at(b.s,0).z)-b.yaw,6.2831853f); if(fabsf(ahead)>1.2f) ahead=0;
        m.yaw=m.fresh?b.yaw:remainderf(m.yaw+remainderf(b.yaw+ahead*.10f-m.yaw,6.2831853f)*k(9),6.2831853f); float3 g=v3(sinf(m.yaw),0,cosf(m.yaw)), gr=v3(cosf(m.yaw),0,-sinf(m.yaw)); m.fov+=(56+v*.30f+b.throttle*2+(b.nitro>0?11:0)-m.fov)*k(b.nitro>0?5:3); m.roll+=(-b.lean*.07f-m.roll)*k(6); m.h+=(b.grade-m.h)*k(4);
        float back=3.75f+std::max(v,0.f)*.010f+(b.nitro>0?.45f:0); float3 want=-g*back+v3(0,1.62f+v*.002f-sinf(m.h)*back*.8f,0)-gr*(b.lean*.20f); m.off+=(want-m.off)*k(12); c.eye=pos+m.off; c.at=pos+g*7+v3(0,1.02f+sinf(m.h)*5,0)+gr*(b.lean*.95f); c.fov=m.fov; c.roll=m.roll;
        float sh=(v*v*.0000011f+(b.shake+(b.nitro>0?.35f:0))*.016f); c.eye+=v3(vnoise(t*11,1)-.5f,vnoise(t*13,2)-.5f,vnoise(t*12,3)-.5f)*sh*2; }
    if(mode==SIDE){ c.eye=pos+rt*2.7f+f*.55f+v3(0,.85f,0); c.at=pos+v3(0,.82f,0); c.fov=50; }
    if(mode==FRONT){ c.eye=pos+f*4.4f-rt*1.2f+v3(0,.75f,0); c.at=pos+v3(0,.88f,0); c.fov=46; }
    if(mode==EYES){ m.roll+=(-b.lean*.75f-m.roll)*k(10); const float3 e=eyesOf(b); m.off=m.fresh?e:m.off+(e-m.off)*k(15); const float cl=cosf(b.lean),sl=sinf(b.lean),cg=cosf(b.grade),sg=sinf(b.grade), x=m.off.x*cl+m.off.y*sl, y=m.off.y*cl-m.off.x*sl, z=m.off.z, sh=b.shake*.012f+(b.nitro>0?.004f:0);
        c.eye=pos+rt*x+v3(0,y*cg+z*sg,0)+f*(z*cg-y*sg)+v3(vnoise(t*13,1)-.5f,vnoise(t*15,2)-.5f,vnoise(t*14,3)-.5f)*sh; c.at=c.eye+f*10+rt*(b.lean*1.6f)-v3(0,2.05f-sinf(b.grade)*10,0); m.fov+=(80+v*.12f+(b.nitro>0?9:0)-m.fov)*k(5); c.fov=m.fov; c.roll=m.roll; }
    if(mode==ROADSIDE){ if(b.s>m.postS+34||b.s<m.postS-160||m.fresh){ m.postS=T.wrapS(b.s+95); int i=int(m.postS/40); float sd=h01(i,5)<.5f?-1:1; m.post=T.at(m.postS,sd*(T.def.half+2.6f)); m.post.y=std::max(m.post.y,T.ground(m.post.x,m.post.z))+.55f+1.5f*h01(i,6); } c.eye=m.post; c.at=pos+v3(0,.85f,0); float d=length(c.at-c.eye); c.fov=std::clamp(2*atanf(3.4f/std::max(d,3.f))*57.3f,8.f,58.f); }
    if(mode==ORBIT){ float a=t*.16f+.6f; c.eye=pos+v3(sinf(a)*4.6f,1.15f+.35f*sinf(t*.11f),cosf(a)*4.6f); c.at=pos+v3(0,.72f,0); c.fov=44; }
    if(mode==DRONE){ float a=b.yaw+2.65f+sinf(t*.17f)*.75f, r=9.5f+1.5f*sinf(t*.23f); m.yaw=m.fresh?a:remainderf(m.yaw+remainderf(a-m.yaw,6.2831853f)*k(1.6f),6.2831853f); float3 want=v3(sinf(m.yaw)*r,2.0f+.9f*sinf(t*.19f+1),cosf(m.yaw)*r); m.off=m.fresh?want:m.off+(want-m.off)*k(3); c.eye=pos+m.off; c.at=pos+f*3.5f+v3(0,.9f,0); c.fov=50; }
    // the home page: our rider in the middle of the picture, above the cards, the road running away to a horizon in the upper third
    if(mode==POSTER){ float a=b.yaw+sinf(t*.21f)*.13f; m.yaw=m.fresh?a:remainderf(m.yaw+remainderf(a-m.yaw,6.2831853f)*k(2.4f),6.2831853f); const float r=7.6f+.5f*sinf(t*.16f); m.h=m.fresh?b.grade:m.h+(b.grade-m.h)*k(3); float3 want=v3(-sinf(m.yaw)*r,1.62f+.16f*sinf(t*.13f+1)-sinf(m.h)*r*.8f,-cosf(m.yaw)*r); m.off=m.fresh?want:m.off+(want-m.off)*k(6); c.eye=pos+m.off; c.at=pos+v3(0,.70f,0)-v3(cosf(m.yaw),0,-sinf(m.yaw))*.25f; c.fov=50; }
    // the settings: close behind the rider, who stands on the right of the page, so that one can read his back
    if(mode==BACKVIEW){ m.yaw=m.fresh?b.yaw:remainderf(m.yaw+remainderf(b.yaw-m.yaw,6.2831853f)*k(6),6.2831853f); const float3 g=v3(sinf(m.yaw),0,cosf(m.yaw)), r=v3(g.z,0,-g.x); c.eye=pos-g*3.05f+v3(0,1.42f,0)+r*.10f; c.at=pos+v3(0,.92f,0)-r*1.12f; c.fov=42; }
    if(mode==LOW){ float3 want=f*6.2f+rt*1.9f+v3(0,.42f,0); m.off=m.fresh?want:m.off+(want-m.off)*k(5); c.eye=pos+m.off; c.at=pos+v3(0,.95f,0)-rt*.3f; c.fov=40; }
    // before the start: along the faces of the others, from the leader backwards
    if(mode==GRID){ float s=-1.5f-9.5f*(r.clock+6.6f); c.eye=T.at(s,-T.def.half+1.15f)+v3(0,1.02f,0); c.at=T.at(s-7.2f,.9f)+v3(0,.86f,0); c.fov=47; }
    // a crash: the camera is dragged along behind the rolling rider as if on a rope, and never jumps
    if(mode==CRASH){ float3 p=r.focus(who)+v3(0,.70f,0); if(m.fresh){ m.eye=p-f*5.2f+rt*1.6f+v3(0,1.5f,0); m.aim=p; } if(!m.crash){ m.crash=true; m.aim=m.fresh?p:v3(m.look.x,p.y,m.look.z); if(length(m.aim-p)>9) m.aim=p+normalize(m.aim-p)*9.f; } m.aim+=(p-m.aim)*k(7); float3 e=m.eye, to=v3(e.x-m.aim.x,0,e.z-m.aim.z); float d=std::max(.01f,length(to)), want=std::clamp(d,4.2f,6.4f);
        // on foot: the camera swings round behind him, so that we see where he is going; at the bike it moves to the place it will have while riding
        if((b.state==RUN&&b.stateT>.3f)||b.state==MOUNT){ const float3 w=v3(b.x-p.x,0,b.z-p.z); const float l=length(w), near_=b.state==MOUNT?1:sstep(7,2.2f,l); float3 u=l>.3f?w/l:f; u=u*(1-near_)+f*near_; u=length(u)>.05f?normalize(u):f; const float goal=atan2f(-u.x,-u.z)+(b.tip>0?-.55f:.55f)*(b.state==MOUNT?1-sstep(.9f,1.7f,b.stateT)*.8f:.6f), now_=atan2f(to.x,to.z), turn=std::clamp(remainderf(goal-now_,6.2831853f)*(1-expf(-dt*2.4f)),-2.6f*dt,2.6f*dt); to=v3(sinf(now_+turn),0,cosf(now_+turn))*d; e.x=m.aim.x+to.x; e.z=m.aim.z+to.z; want=std::clamp(d,3.7f,b.state==MOUNT?3.9f:4.4f); }
        float3 g=m.aim+to/d*want; g.y=m.aim.y+1.05f; float q=k(d>6.4f?14:3.5f); e.x+=(g.x-e.x)*q; e.z+=(g.z-e.z)*q; e.y+=(g.y-e.y)*k(3); m.eye=e; c.eye=e; c.at=m.aim; m.fov+=(54-m.fov)*k(3); c.fov=m.fov; c.roll=0; }
    else if(m.back>0){ m.back=std::max(0.f,m.back-dt/.8f); float u=m.back*m.back*(3-2*m.back); c.at+=(m.look-c.at)*u; }
    if(mode!=ROADSIDE){ float gh=std::max(T.map(c.eye.x,c.eye.z),T.roadDist(c.eye.x,c.eye.z)<T.def.half+3?T.ground(c.eye.x,c.eye.z):-99.f)+.40f; if(c.eye.y<gh) c.eye.y=gh; }
    if(T.def.biome==CITY){ auto q=T.project(c.eye.x,c.eye.z,b.hint); float lim=T.def.half+VERGE+3.4f; if(fabsf(q.d)>lim){ float3 a=T.at(q.s,q.d>0?lim:-lim); c.eye.x=a.x; c.eye.z=a.z; } }      // never inside a house
    m.fresh=false; if(mode!=CRASH) m.eye=c.eye; m.look=c.at; return c;
}
// the bike page: from the front left of the first bike in the queue, slowly swinging, with room for the writing on the left of the picture
inline Camera shedCamera(const Track&T,float3 pos,float yaw,float t){ Camera c; const float a=yaw-(.90f-.26f*cosf(t*.23f)), R=4.25f; float3 to=v3(-sinf(a),0,-cosf(a)), side=v3(to.z,0,-to.x); c.eye=pos-to*R+v3(0,.86f+.22f*sinf(t*.17f+.4f),0); c.eye.y=std::max(c.eye.y,T.ground(c.eye.x,c.eye.z)+.35f); c.at=pos+v3(0,.60f,0)-side*.80f; c.fov=38; return c; }
