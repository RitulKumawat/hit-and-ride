// ================= shrubs and trees: the chip plants them, picks the detail, and draws them
struct FlV { float4 pos:SV_Position; float3 w:TEXCOORD0; float3 n:TEXCOORD1; float2 uv:TEXCOORD2; float3 tint:TEXCOORD3; float ao:TEXCOORD4; float cut:SV_ClipDistance0; };          // cut: leaves right in front of the camera are left out, each at its own distance
float3 leafTone(float4 tint,float4 r){ return tint.rgb*(.74f+.52f*r.w)*mix(((float3)(1)),float3(1.18f,1.05f,.80f),r.z*r.z); }       // no two plants the same green
float3 blow(float3 p,float h,float t){ p.xz+=float2(.8f,.35f)*(sin(t*1.9f+p.x*.35f+p.z*.21f)*.018f+sin(t*5.1f+p.x*2.3f+p.y*3)*.005f)*h; return p; }
#ifdef E_flora_vs
cbuffer cb1:register(b1){ ImpInfo k; }
StructuredBuffer<Vtx> V:register(t34);
StructuredBuffer<Inst> I:register(t35);
FlV flora_vs(uint id:SV_VertexID,uint in_:SV_InstanceID){ 
    VtxU v=vtx(V[id]); Inst i=I[in_+BASE(3)]; float3 p=turn(((float3)(v.p))*i.posScale.w,i)+i.posScale.xyz; p=blow(p,max(0.f,float(v.p.y))*i.posScale.w,f.eye.w); FlV o; o.pos=mul(f.viewProj,float4(p,1)); o.w=p; o.n=turn(((float3)(v.n)),i); o.uv=v.uv; o.tint=leafTone(k.tint,i.rot); o.ao=float(v.col.w)/255; o.cut=distance(p,f.eye.xyz)-(1.5f+1.9f*fract(float(in_)*.618f+dot(floor(((float3)(v.p))*3.f),float3(.37f,.61f,.83f)))); return o;
}
#endif
#ifdef E_flora_fs
cbuffer cb1:register(b1){ float leaf; }
Texture2D<float4> B:register(t0);
GB flora_fs(FlV v){ 
    float3 c=B.SampleBias(smpG,v.uv,f.roadc.w-.6f).rgb*v.tint; { GB o_={float4(sqrt(saturate(c)),v.ao),float4(normalize(v.n),leaf>.5f?.58f:.85f),float4(0,0,leaf*.8f,0),motion(v.w,v.w)}; return o_; }
}
#endif
#ifdef E_flora_sh
cbuffer cb0:register(b0){ float4x4 m; }
StructuredBuffer<Vtx> V:register(t34);
StructuredBuffer<Inst> I:register(t35);
cbuffer cb4:register(b4){ float t; }
ShO flora_sh(uint id:SV_VertexID,uint in_:SV_InstanceID){  VtxU v=vtx(V[id]); Inst i=I[in_+BASE(3)]; float3 p=turn(((float3)(v.p))*i.posScale.w,i)+i.posScale.xyz; { ShO o_={mul(m,float4(blow(p,max(0.f,float(v.p.y))*i.posScale.w,t),1)),v.uv}; return o_; } }
#endif
// ---- the flat pictures
struct ImO { float4 pos:SV_Position; float3 w:TEXCOORD0; float3 r:TEXCOORD1; float3 d:TEXCOORD2; float2 uv:TEXCOORD3; float3 tint:TEXCOORD4; nointerpolation uint layer:TEXCOORD5; };
float3 impAt(uint id,Inst i,ImpInfo k,float2 towards,out float2 uv,out uint layer,out float3 R,out float3 D){
    float2 q=float2((0x32>>id)&1,(0x2C>>id)&1); float2 dh=towards/max(length(towards),1e-3f); D=float3(dh.x,0,dh.y); R=cross(float3(0,1,0),-D); float c=cos(i.rot.x),s=sin(i.rot.x); float a=atan2(D.x*c-D.z*s,D.x*s+D.z*c)/(2*PI)*8+8.5f; layer=k.layer+(uint(a)&7); uv=float2(q.x,1-q.y);
    return i.posScale.xyz+R*((q.x*2-1)*k.halfW*i.posScale.w)+float3(0,(k.y0+q.y*k.height)*i.posScale.w,0);
}
#ifdef E_imp_vs
cbuffer cb1:register(b1){ ImpInfo k; }
StructuredBuffer<Inst> I:register(t35);
ImO imp_vs(uint id:SV_VertexID,uint in_:SV_InstanceID){  Inst i=I[in_+BASE(3)]; ImO o; o.w=impAt(id,i,k,f.eye.xz-i.posScale.xz,o.uv,o.layer,o.r,o.d); o.pos=mul(f.viewProj,float4(o.w,1)); o.tint=leafTone(k.tint,i.rot); return o; }
#endif
#ifdef E_imp_fs
Texture2DArray<float4> A:register(t0);
Texture2DArray<float4> Nt:register(t1);
GB imp_fs(ImO v){ 
    float lod=A.CalculateLevelOfDetail(smpC,v.uv); float4 a=A.SampleBias(smpC,float3(v.uv,v.layer),-.35f); if(a.a*(1+.30f*lod)<mix(.22f,.60f,ign(v.pos.xy,f.jitter.z))) discard;
    float4 n=Nt.Sample(smpC,float3(v.uv,v.layer)); float3 t=n.xyz*2-1; if(f.art.x==2) a.rgb=float3(1,.17f,0)/max(v.tint,.05f); { GB o_={float4(sqrt(saturate(a.rgb*v.tint)),n.w),float4(normalize(v.r*t.x+float3(0,t.y,0)+v.d*t.z),.60f),float4(0,0,.8f,0),motion(v.w,v.w)}; return o_; }
}
#endif
struct ImS { float4 pos:SV_Position; float2 uv:TEXCOORD0; nointerpolation uint layer:TEXCOORD1; };
#ifdef E_imp_sh
cbuffer cb0:register(b0){ float4x4 m; }
cbuffer cb1:register(b1){ ImpInfo k; }
StructuredBuffer<Inst> I:register(t35);
cbuffer cb5:register(b5){ float4 sun; }
ImS imp_sh(uint id:SV_VertexID,uint in_:SV_InstanceID){  Inst i=I[in_+BASE(3)]; float3 R,D; ImS o; float3 w=impAt(id,i,k,sun.xz,o.uv,o.layer,R,D); o.pos=mul(m,float4(w,1)); return o; }
#endif
#ifdef E_imp_shf
Texture2DArray<float4> A:register(t0);
void imp_shf(ImS v){  if(A.Sample(smpC,float3(v.uv,v.layer)).a<.42f) discard; }
#endif
// ---- taking the pictures
struct BakeU { float4 dir; float hw,y0,h,pad; }; struct BkO { float4 pos:SV_Position; float3 n:TEXCOORD0; float2 uv:TEXCOORD1; float ao:TEXCOORD2; }; struct BkF { float4 a:SV_Target0; float4 n:SV_Target1; };
#ifdef E_bake_vs
cbuffer cb0:register(b0){ BakeU u; }
StructuredBuffer<Vtx> V:register(t34);
BkO bake_vs(uint id:SV_VertexID){  VtxU v=vtx(V[id]); float3 p=((float3)(v.p)), n=((float3)(v.n)), D=u.dir.xyz, R=cross(float3(0,1,0),-D); { BkO o_={float4(dot(p,R)/u.hw,(p.y-u.y0)/u.h*2-1,.5f+dot(p,D)/(u.hw*2.2f),1),float3(dot(n,R),n.y,dot(n,D)),v.uv,float(v.col.w)/255}; return o_; } }
#endif
#ifdef E_bake_fs
Texture2D<float4> B:register(t0);
BkF bake_fs(BkO v){  { BkF o_={float4(B.Sample(smpG,v.uv).rgb,1),float4(normalize(v.n)*.5f+.5f,v.ao)}; return o_; } }
#endif
// ---- planting. One thread looks after one square of the grid; a plant either stands in it or not.
struct CapU { int4 c[2]; };
#define CAPOF(i) (cap_.c[(i)>>2][(i)&3])
#ifdef E_flora_place
cbuffer cb1:register(b1){ FloraU u; }
cbuffer cb2:register(b2){ ImpInfo K[8]; }
RWStructuredBuffer<Inst> outI:register(u3);
RWByteAddressBuffer cnt:register(u4);
cbuffer cb5:register(b5){ CapU cap_; }
Texture2D<float4> H:register(t0);
Texture2D<float4> Nm:register(t1);
Texture2D<float4> I:register(t2);
Texture2D<float4> Nz:register(t3);
[numthreads(8,8,1)]
void flora_place(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy; 
    int2 c=((int2)(floor(u.centre/u.cell)))+((int2)(g))-u.side/2; int sd=u.family*3571; float r0=h01(c.x+sd,c.y), r1=h01(c.x+7919+sd,c.y), r2=h01(c.x+sd,c.y+104729), r3=h01(c.x+31+sd,c.y+977), r4=h01(c.x+577+sd,c.y+31), r5=h01(c.x+sd,c.y+5501); float2 p=(((float2)(c))+float2(r0,r1))*u.cell; float dc=distance(p,f.eye.xz); if(dc>u.reach||r2>smoothstep(u.reach,u.reach*.72f,dc)+.02f) return;
    float2 uv=mapUV(p); if(any(uv<.002f)||any(uv>.998f)) return; float4 inf=I.SampleLevel(smpC,uv,0); float edge=f.roadc.x+VERGE, rd=inf.r*RD_MAX; if(rd<edge+u.nearRoad) return; float y=landH(H,p,0), sl=1-landN0(Nm,uv).y; if(sl>u.slope) return;
    Cover cv=coverAt(p,y,sl,inf,Nz); float dens=u.family?cv.tree:cv.shrub; if(r3>dens) return;
    int k=u.first+min(int(pow(r4,1.15f)*u.kinds),u.kinds-1); float s=mix(u.lo,u.hi,u.family?r5*r5*.75f+.25f*r5:r5*r5)*(u.family?1.f:mix(.72f,1.f,smoothstep(edge+1.5f,edge+7.f,rd))); y+=detail(p.x,p.y,rd,edge)-.05f*s; float R=max(K[k].halfW,K[k].height)*s, dz=dc/u.zoom; if(!u.family&&rd<edge+u.nearRoad+K[k].halfW*s*.6f) return;
    Inst in_; in_.posScale=float4(p.x,y,p.y,s); in_.rot=float4(r2*6.2831853f,0,r1,r0);
    float4 q=mul(f.viewProjNJ,float4(p.x,y+K[k].height*s*.5f,p.y,1)); float m=R*2.4f; if(q.w>-R&&fabs(q.x)<q.w*1.02f+m&&fabs(q.y)<q.w*1.02f+m) { const int l_=dz<u.lod0?0:dz<u.lod1?1:2; int o_=k*(CAPOF(0)+CAPOF(1)+CAPOF(2)+CAPOF(3)+CAPOF(4)+CAPOF(5)); [loop] for(int i_=0;i_<l_;i_++) o_+=CAPOF(i_); uint n_; cnt.InterlockedAdd((k*6+l_)*4,1,n_); if(n_<uint(CAPOF(l_))) outI[o_+n_]=in_; }
    if(f.sunCol.w<.99f){ const float ex[3]={16,80,520}; for(int i=0;i<3;i++){ if(dc>ex[i]*(i==2?.80f:1.f)||(i==2&&u.pad)) continue; float4 h=mul(f.shadow[i],float4(p.x,y,p.y,1)); float mg=1+R*2/ex[i]; if(all(fabs(h.xy)<mg)) { const int l_=3+i; int o_=k*(CAPOF(0)+CAPOF(1)+CAPOF(2)+CAPOF(3)+CAPOF(4)+CAPOF(5)); [loop] for(int i_=0;i_<l_;i_++) o_+=CAPOF(i_); uint n_; cnt.InterlockedAdd((k*6+l_)*4,1,n_); if(n_<uint(CAPOF(l_))) outI[o_+n_]=in_; } } }
}
#endif
#ifdef E_flora_args
ByteAddressBuffer cnt:register(t32);
RWByteAddressBuffer a:register(u1);
cbuffer cb2:register(b2){ FloraDraw D_[72]; }
[numthreads(16,1,1)]
void flora_args(uint3 tid_:SV_DispatchThreadID){ uint i=tid_.x;  if(i>=72) return; FloraDraw d=D_[i]; uint n=min(cnt.Load(d.list*4),d.cap); a.Store4(i*32,uint4(d.count,n,0,0)); a.Store(i*32+16,0); }
#endif
