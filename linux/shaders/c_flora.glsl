// ================= shrubs and trees: the chip plants them, picks the detail, and draws them
struct FlV { float4 pos; float3 w; float3 n; float2 uv; float3 tint; float ao; float cut; };          // cut: leaves right in front of the camera are left out, each at its own distance
float3 leafTone(float4 tint,float4 r){ return tint.rgb*(.74f+.52f*r.w)*mix((float3(1)),float3(1.18f,1.05f,.80f),r.z*r.z); }       // no two plants the same green
float3 blow(float3 p,float h,float t){ p.xz+=float2(.8f,.35f)*(sin(t*1.9f+p.x*.35f+p.z*.21f)*.018f+sin(t*5.1f+p.x*2.3f+p.y*3)*.005f)*h; return p; }
#ifdef E_flora_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { ImpInfo k_; };
FlV flora_vs(uint id,uint in_){ const ImpInfo k=C1_(SB(1)).k_;
    VtxU v=vtx(VtxR(SB(2)).v[id]); Inst i=InstR(SB(3)).v[in_+0]; float3 p=turn((float3(v.p))*i.posScale.w,i)+i.posScale.xyz; p=blow(p,max(0.f,float(v.p.y))*i.posScale.w,FRAME.eye.w); FlV o; o.pos=mul(FRAME.viewProj,float4(p,1)); o.w=p; o.n=turn((float3(v.n)),i); o.uv=v.uv; o.tint=leafTone(k.tint,i.rot); o.ao=float(v.col.w)/255; o.cut=distance(p,FRAME.eye.xyz)-(1.5f+1.9f*fract(float(in_)*.618f+dot(floor((float3(v.p))*3.f),float3(.37f,.61f,.83f)))); return o;
}
layout(location=0) out float3 o_w; layout(location=1) out float3 o_n; layout(location=2) out float2 o_uv; layout(location=3) out float3 o_tint; layout(location=4) out float o_ao; out float gl_ClipDistance[1];
void main(){ FlV o=flora_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_w=o.w; o_n=o.n; o_uv=o.uv; o_tint=o.tint; o_ao=o.ao; gl_ClipDistance[0]=o.cut; }
#endif
#ifdef E_flora_fs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { float leaf_; };
GB flora_fs(FlV v){ const float leaf=C1_(SB(1)).leaf_;
    float3 c=texture(sampler2D(TEX(0),smpG),v.uv,FRAME.roadc.w-.6f).rgb*v.tint; return GB(float4(sqrt(saturate(c)),v.ao),float4(normalize(v.n),leaf>.5f?.58f:.85f),float4(0,0,leaf*.8f,0),motion(v.w,v.w));
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_n; layout(location=2) in float2 i_uv; layout(location=3) in float3 i_tint; layout(location=4) in float i_ao; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ FlV v; v.pos=gl_FragCoord; v.w=i_w; v.n=i_n; v.uv=i_uv; v.tint=i_tint; v.ao=i_ao; v.cut=0; GB r=flora_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif
#ifdef E_flora_sh
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4x4 m_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C4_ { float t_; };
ShO flora_sh(uint id,uint in_){ const float4x4 m=C0_(SB(0)).m_; const float t=C4_(SB(4)).t_;  VtxU v=vtx(VtxR(SB(2)).v[id]); Inst i=InstR(SB(3)).v[in_+0]; float3 p=turn((float3(v.p))*i.posScale.w,i)+i.posScale.xyz; return ShO(mul(m,float4(blow(p,max(0.f,float(v.p.y))*i.posScale.w,t),1)),v.uv); }
layout(location=0) out float2 o_uv;
void main(){ ShO o=flora_sh(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_uv=o.uv; }
#endif
// ---- the flat pictures
struct ImO { float4 pos; float3 w; float3 r; float3 d; float2 uv; float3 tint; uint layer; };
float3 impAt(uint id,Inst i,ImpInfo k,float2 towards,out float2 uv,out uint layer,out float3 R,out float3 D){
    float2 q=float2((0x32>>id)&1,(0x2C>>id)&1); float2 dh=towards/max(length(towards),1e-3f); D=float3(dh.x,0,dh.y); R=cross(float3(0,1,0),-D); float c=cos(i.rot.x),s=sin(i.rot.x); float a=atan2(D.x*c-D.z*s,D.x*s+D.z*c)/(2*PI)*8+8.5f; layer=k.layer+(uint(a)&7); uv=float2(q.x,1-q.y);
    return i.posScale.xyz+R*((q.x*2-1)*k.halfW*i.posScale.w)+float3(0,(k.y0+q.y*k.height)*i.posScale.w,0);
}
#ifdef E_imp_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { ImpInfo k_; };
ImO imp_vs(uint id,uint in_){ const ImpInfo k=C1_(SB(1)).k_;  Inst i=InstR(SB(3)).v[in_+0]; ImO o; o.w=impAt(id,i,k,FRAME.eye.xz-i.posScale.xz,o.uv,o.layer,o.r,o.d); o.pos=mul(FRAME.viewProj,float4(o.w,1)); o.tint=leafTone(k.tint,i.rot); return o; }
layout(location=0) out float3 o_w; layout(location=1) out float3 o_r; layout(location=2) out float3 o_d; layout(location=3) out float2 o_uv; layout(location=4) out float3 o_tint; layout(location=5) flat out uint o_layer;
void main(){ ImO o=imp_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_w=o.w; o_r=o.r; o_d=o.d; o_uv=o.uv; o_tint=o.tint; o_layer=o.layer; }
#endif
#ifdef E_imp_fs
GB imp_fs(ImO v){
    float lod=textureQueryLod(sampler2DArray(TEXA(0),smpC),v.uv).x; float4 a=texture(sampler2DArray(TEXA(0),smpC),float3(v.uv,v.layer),-.35f); if(a.a*(1+.30f*lod)<mix(.22f,.60f,ign(v.pos.xy,FRAME.jitter.z))) discard;
    float4 n=texture(sampler2DArray(TEXA(1),smpC),float3(v.uv,v.layer)); float3 t=n.xyz*2-1; if(FRAME.art.x==2) a.rgb=float3(1,.17f,0)/max(v.tint,.05f); return GB(float4(sqrt(saturate(a.rgb*v.tint)),n.w),float4(normalize(v.r*t.x+float3(0,t.y,0)+v.d*t.z),.60f),float4(0,0,.8f,0),motion(v.w,v.w));
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_r; layout(location=2) in float3 i_d; layout(location=3) in float2 i_uv; layout(location=4) in float3 i_tint; layout(location=5) flat in uint i_layer; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ ImO v; v.pos=gl_FragCoord; v.w=i_w; v.r=i_r; v.d=i_d; v.uv=i_uv; v.tint=i_tint; v.layer=i_layer; GB r=imp_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif
struct ImS { float4 pos; float2 uv; uint layer; };
#ifdef E_imp_sh
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4x4 m_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { ImpInfo k_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C5_ { float4 sun_; };
ImS imp_sh(uint id,uint in_){ const float4x4 m=C0_(SB(0)).m_; const ImpInfo k=C1_(SB(1)).k_; const float4 sun=C5_(SB(5)).sun_;  Inst i=InstR(SB(3)).v[in_+0]; float3 R,D; ImS o; float3 w=impAt(id,i,k,sun.xz,o.uv,o.layer,R,D); o.pos=mul(m,float4(w,1)); return o; }
layout(location=0) out float2 o_uv; layout(location=1) flat out uint o_layer;
void main(){ ImS o=imp_sh(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_uv=o.uv; o_layer=o.layer; }
#endif
#ifdef E_imp_shf
void imp_shf(ImS v){   if(texture(sampler2DArray(TEXA(0),smpC),float3(v.uv,v.layer)).a<.42f) discard; }
layout(location=0) in float2 i_uv; layout(location=1) flat in uint i_layer;
void main(){ ImS v; v.pos=gl_FragCoord; v.uv=i_uv; v.layer=i_layer; imp_shf(v); }
#endif
// ---- taking the pictures
struct BakeU { float4 dir; float hw,y0,h,pad; }; struct BkO { float4 pos; float3 n; float2 uv; float ao; }; struct BkF { float4 a; float4 n; };
#ifdef E_bake_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { BakeU u_; };
BkO bake_vs(uint id){ const BakeU u=C0_(SB(0)).u_;  VtxU v=vtx(VtxR(SB(2)).v[id]); float3 p=(float3(v.p)), n=(float3(v.n)), D=u.dir.xyz, R=cross(float3(0,1,0),-D); return BkO(float4(dot(p,R)/u.hw,(p.y-u.y0)/u.h*2-1,.5f+dot(p,D)/(u.hw*2.2f),1),float3(dot(n,R),n.y,dot(n,D)),v.uv,float(v.col.w)/255); }
layout(location=0) out float3 o_n; layout(location=1) out float2 o_uv; layout(location=2) out float o_ao;
void main(){ BkO o=bake_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_n=o.n; o_uv=o.uv; o_ao=o.ao; }
#endif
#ifdef E_bake_fs
BkF bake_fs(BkO v){   return BkF(float4(texture(sampler2D(TEX(0),smpG),v.uv).rgb,1),float4(normalize(v.n)*.5f+.5f,v.ao)); }
layout(location=0) in float3 i_n; layout(location=1) in float2 i_uv; layout(location=2) in float i_ao; layout(location=0) out float4 c0; layout(location=1) out float4 c1;
void main(){ BkO v; v.pos=gl_FragCoord; v.n=i_n; v.uv=i_uv; v.ao=i_ao; BkF r=bake_fs(v); c0=r.a; c1=r.n; }
#endif
// ---- planting. One thread looks after one square of the grid; a plant either stands in it or not.

#ifdef E_flora_place
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { FloraU u_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C2_ { ImpInfo K_[8]; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C5_ { int cap_[6]; };
void keep(int kind,int list,Inst p){          // writes the plant down in one of the six lists of its kind, if there is room
    C5_ cap=C5_(SB(5)); int at=0; for(int i=0;i<6;i++) at+=cap.cap_[i]*(i<list?kind+1:kind); const uint n=atomicAdd(WordW(SB(4)).v[kind*6+list],1); if(n<uint(cap.cap_[list])) InstW(SB(3)).v[at+n]=p; }

void flora_place(uint3 tid_){ const FloraU u=C1_(SB(1)).u_; uint2 g=tid_.xy;
    int2 c=(int2(floor(u.centre/u.cell)))+(int2(g))-u.side/2; int sd=u.family*3571; float r0=h01(c.x+sd,c.y), r1=h01(c.x+7919+sd,c.y), r2=h01(c.x+sd,c.y+104729), r3=h01(c.x+31+sd,c.y+977), r4=h01(c.x+577+sd,c.y+31), r5=h01(c.x+sd,c.y+5501); float2 p=((float2(c))+float2(r0,r1))*u.cell; float dc=distance(p,FRAME.eye.xz); if(dc>u.reach||r2>smoothstep(u.reach,u.reach*.72f,dc)+.02f) return;
    float2 uv=mapUV(p); if(anyBelow(uv,.002f)||anyAbove(uv,.998f)) return; float4 inf=textureLod(sampler2D(TEX(2),smpC),uv,0); float edge=FRAME.roadc.x+VERGE, rd=inf.r*RD_MAX; if(rd<edge+u.nearRoad) return; float y=landH(TEX(0),p,0), sl=1-landN0(TEX(1),uv).y; if(sl>u.slope) return;
    Cover cv=coverAt(p,y,sl,inf,TEX(3)); const bool big=u.family!=0; float dens=big?cv.tree:cv.shrub; if(r3>dens) return;
    int k=u.first+min(int(pow(r4,1.15f)*u.kinds),u.kinds-1); float s=mix(u.lo,u.hi,big?r5*r5*.75f+.25f*r5:r5*r5)*(big?1.f:mix(.72f,1.f,smoothstep(edge+1.5f,edge+7.f,rd))); y+=detail(p.x,p.y,rd,edge)-.05f*s; float R=max(C2_(SB(2)).K_[k].halfW,C2_(SB(2)).K_[k].height)*s, dz=dc/u.zoom; if(!big&&rd<edge+u.nearRoad+C2_(SB(2)).K_[k].halfW*s*.6f) return;
    Inst in_; in_.posScale=float4(p.x,y,p.y,s); in_.rot=float4(r2*6.2831853f,0,r1,r0);
    float4 q=mul(FRAME.viewProjNJ,float4(p.x,y+C2_(SB(2)).K_[k].height*s*.5f,p.y,1)); float m=R*2.4f; if(q.w>-R&&fabs(q.x)<q.w*1.02f+m&&fabs(q.y)<q.w*1.02f+m) keep(k,dz<u.lod0?0:dz<u.lod1?1:2,in_);
    if(FRAME.sunCol.w<.99f){ const float ex[3]=float[3](16,80,520); for(int i=0;i<3;i++){ if(dc>ex[i]*(i==2?.80f:1.f)||(i==2&&u.pad!=0)) continue; float4 h=mul(FRAME.shadow[i],float4(p.x,y,p.y,1)); float mg=1+R*2/ex[i]; if(allBelow(fabs(h.xy),mg)) keep(k,3+i,in_); } }
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ flora_place(gl_GlobalInvocationID); }
#endif
#ifdef E_flora_args
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C2_ { FloraDraw Draw_[72]; };

void flora_args(uint3 tid_){  const uint i=tid_.x; const FloraDraw d=C2_(SB(2)).Draw_[i]; const uint n=min(WordR(SB(0)).v[d.list],d.cap); WordW a=WordW(SB(1)); a.v[i*8]=d.count; a.v[i*8+1]=n; a.v[i*8+2]=0; a.v[i*8+3]=0; a.v[i*8+4]=0; }
layout(local_size_x=1,local_size_y=1) in;          // one by one: Vulkan only counts whole groups, and a thread too many would read a draw that is not there
void main(){ flora_args(gl_GlobalInvocationID); }
#endif
