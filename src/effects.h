// Spray, dust, smoke, sparks: small clouds that are born, drift, grow and fade. Plain C++, a few hundred at a time.
#pragma once
#include "renderer.h"
struct Puff { float3 p,v,col; float age,life,s0,s1,a,grav,drag,rot,spin,seed; int kind; };          // kind 0 = cloud, 2 = spark
struct Effects {
    std::vector<Puff> all; uint32_t n=1; std::vector<float> owed; float R(){ n=n*1664525u+1013904223u; return (n>>8)/16777216.f; } float Q(){ return R()*2-1; }
    void add(const Puff&q){ if(all.size()<1500) all.push_back(q); }
    void step(float dt){ size_t k=0; for(auto&q:all){ q.age+=dt; if(q.age>=q.life) continue; q.v.y-=q.grav*dt; q.v*=expf(-q.drag*dt); q.p+=q.v*dt; q.rot+=q.spin*dt; all[k++]=q; } all.resize(k); }
    void draw(std::vector<Sprite>&o,float3 eye) const { for(auto&q:all){ float u=q.age/q.life; if(q.kind==2){ float sp=length(q.v); o.push_back({make_float4(q.p,q.s0),make_float4(q.col*(1-u*u),1),simd_make_float4(atan2f(q.v.y,1e-3f+sp),2,1+std::min(9.f,sp*.35f),q.seed)}); continue; } float in=std::min(1.f,u*7), a=q.a*in*(1-u)*(1-u), d=length(q.p-eye); a*=std::clamp((d-.5f)/1.6f,0.f,1.f); if(a>.004f) o.push_back({make_float4(q.p,q.s0+(q.s1-q.s0)*sqrtf(u)),make_float4(q.col,a),simd_make_float4(q.rot,0,1,q.seed)}); } }
    // light that reaches a cloud at this place: sky and sun by day, the street lamps by night
    static float3 lightAt(const World&w,float3 p){ const TrackDef&d=w.trk.def; if(d.night<.5f){ float3 s=d.sun; return s*.055f+v3(.10f,.115f,.14f)*(d.biome==COAST?.9f:1.5f); } float3 c=v3(.012f,.013f,.017f); for(auto&l:w.props.lamps){ float3 q=l.posR.xyz-p; float r2=dot(q,q),R2=l.posR.w*l.posR.w; if(r2<R2){ float a=1-r2/R2; c+=l.col.xyz*(a*a/(r2+3)*.055f); } } return c; }
    // what the wheels throw up, for every bike near the camera
    void ride(const Race&g,const World&w,float dt,float3 eye){ const Track&T=w.trk; owed.resize(g.b.size(),0); if(dt<=0) return; for(size_t i=0;i<g.b.size();i++){ const Body&b=g.b[i]; float3 at=v3(b.x,b.y,b.z); if(length(at-eye)>120||b.speed<5) continue; float3 f=v3(sinf(b.yaw),0,cosf(b.yaw)), r=v3(f.z,0,-f.x), back=at-f*.80f; float v=b.speed, wet=T.def.biome==CITY&&!T.roofed(b.s)?1.f:0.f, dirt=b.off, burn=std::clamp((b.brake-.75f)*4,0.f,1.f)*(1-wet)*(1-dirt)*std::clamp((v-10)/15,0.f,1.f);
            float rate=wet*std::min(1.f,v/22)*46+dirt*std::min(1.f,v/12)*42+burn*26; owed[i]+=rate*dt; int k=int(owed[i]); owed[i]-=k; if(!k) continue; float3 L=lightAt(w,back+v3(0,.7f,0)); float3 soil=T.def.biome==DESERT?v3(.62f,.36f,.18f):T.def.biome==ALPINE?v3(.40f,.38f,.34f):T.def.biome==CITY?v3(.4f,.4f,.4f):v3(.46f,.36f,.24f); for(int j=0;j<k;j++){ float u=R(); Puff q={}; q.p=back+r*(Q()*.09f)+f*(u*v*dt)+v3(0,.10f,0); q.rot=R()*6.3f; q.spin=Q()*1.5f; q.seed=R()*9;
                if(wet>0&&R()<.8f){ q.v=f*(v*(.50f+.25f*R()))+r*(Q()*(.6f+v*.030f))+v3(0,1.0f+v*.045f*R(),0); q.life=.38f+.30f*R(); q.s0=.10f; q.s1=.55f+v*.020f; q.a=.085f+.07f*std::min(1.f,v/45); q.grav=3.5f; q.drag=2.6f; q.col=L*1.25f; }
                else if(dirt>0){ q.v=f*(v*(.35f+.25f*R()))+r*(Q()*1.6f)+v3(0,.7f+1.2f*R(),0); q.life=.9f+.9f*R(); q.s0=.18f; q.s1=1.5f+1.4f*R(); q.a=.20f*dirt; q.grav=.2f; q.drag=1.9f; q.col=L*soil*2.0f; }
                else if(burn>0){ q.v=f*(v*(.30f+.2f*R()))+r*(Q()*.8f)+v3(0,.7f+.6f*R(),0); q.life=.8f+.6f*R(); q.s0=.14f; q.s1=1.2f+R(); q.a=.16f*burn; q.grav=-.3f; q.drag=2.2f; q.col=L*.9f; } else continue; add(q); } } }
    void sparks(float3 p,float3 v,int n){ for(int i=0;i<n;i++){ Puff q={}; q.kind=2; q.p=p+v3(Q()*.15f,R()*.2f,Q()*.15f); q.v=v*(.4f+.5f*R())+v3(Q()*3.2f,1.0f+3.5f*R(),Q()*3.2f); q.life=.25f+.55f*R(); q.s0=.014f+.012f*R(); q.grav=9.8f; q.drag=.6f; q.col=v3(1,.52f+.2f*R(),.16f)*(22+20*R()); q.seed=R(); add(q); } }
};
// everything loose in the air for one camera: clouds, sparks, rain. Used by the game and by the recorder
struct Show { Effects fx; std::vector<Sprite> spr; float rain=0;
    void step(const Race&g,const World&w,float dt,float3 eye,bool cut){ if(cut) fx.all.clear(); fx.ride(g,w,dt,eye); fx.step(dt); spr.clear(); fx.draw(spr,eye); float in=w.trk.def.biome==CITY&&!w.trk.roofed(g.b[0].s); rain=cut?in:rain+(in-rain)*(1-expf(-dt*5)); } };
