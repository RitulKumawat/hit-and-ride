// Do the tyres touch the road? A picture does not show it when a bike floats, so it is measured: from the very triangles that are drawn, wheel by wheel.
#pragma once
#include "../src/renderer.h"
#include <map>
#include <vector>
struct Contact { bool on=false; std::vector<float> gap; std::map<const MTLBuffer*,std::vector<Vtx>> kept;          // gap: metres between the lowest point of a wheel and the road right under it; above 0 = in the air
    const std::vector<Vtx>&read(const id<MTLBuffer>&b){ auto&v=kept[b.get()]; if(v.empty()){ v.resize(b->length/sizeof(Vtx)); b->readBack(v.data(),v.size()*sizeof(Vtx)); } return v; }
    void wheel(const World&w,const float4x4&at,const Mesh&m,float s){
        if(!on||!m.count) return; const auto&V=read(m.vb); const auto&road=read(w.roadVB); std::vector<float3> p; float low=1e9f; for(auto&v:V){ const float3 q=simd_mul(at,simd_make_float4(v.p.x,v.p.y,v.p.z,1)).xyz; p.push_back(q); low=std::min(low,q.y); }
        const int X=17,n=w.trk.n,row=int(s/w.trk.ds); float best=1e9f; for(auto&q:p) if(q.y<low+.06f) for(int i=row-4;i<=row+4;i++) for(int j=1;j<X-2;j++) for(int half=0;half<2;half++){ const int k=(i%n+n)%n; const Vtx&a=road[size_t(k)*X+size_t(j+half)],&b=road[size_t(k+1)*X+size_t(j)],&c=road[size_t(k+half)*X+size_t(j+1)];
            const float d=(b.p.z-c.p.z)*(a.p.x-c.p.x)+(c.p.x-b.p.x)*(a.p.z-c.p.z); if(fabsf(d)<1e-9f) continue; const float u=((b.p.z-c.p.z)*(q.x-c.p.x)+(c.p.x-b.p.x)*(q.z-c.p.z))/d, v=((c.p.z-a.p.z)*(q.x-c.p.x)+(a.p.x-c.p.x)*(q.z-c.p.z))/d; if(u<0||v<0||u+v>1) continue; best=std::min(best,q.y-(u*a.p.y+v*b.p.y+(1-u-v)*c.p.y)); }
        if(best<1e8f) gap.push_back(best); } };          // no road under it: he rides on the grass
extern Contact contact;
// Do they point where they go? The place and the direction every car and every bike was drawn with in the last picture.
struct Pointing { bool on=false; std::vector<float4x4> car,bike; }; extern Pointing pointing;
