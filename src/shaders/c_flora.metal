// ================= shrubs and trees: the chip plants them, picks the detail, and draws them
struct FlO { float4 pos [[position]]; float3 w, n; float2 uv; float3 tint; float ao; };
struct FlV { float4 pos [[position]]; float cut [[clip_distance]] [1]; float3 w, n; float2 uv; float3 tint; float ao; };          // cut: leaves right in front of the camera are left out, each at its own distance
static float3 leafTone(float4 tint,float4 r){ return tint.rgb*(.74f+.52f*r.w)*mix(float3(1),float3(1.18f,1.05f,.80f),r.z*r.z); }       // no two plants the same green
static float3 blow(float3 p,float h,float t){ p.xz+=float2(.8f,.35f)*(sin(t*1.9f+p.x*.35f+p.z*.21f)*.018f+sin(t*5.1f+p.x*2.3f+p.y*3)*.005f)*h; return p; }
vertex FlV flora_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], constant ImpInfo&k [[buffer(1)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]]) {
    Vtx v=V[id]; Inst i=I[in]; float3 p=turn(float3(v.p)*i.posScale.w,i)+i.posScale.xyz; p=blow(p,max(0.f,float(v.p.y))*i.posScale.w,f.eye.w); FlV o; o.pos=f.viewProj*float4(p,1); o.w=p; o.n=turn(float3(v.n),i); o.uv=v.uv; o.tint=leafTone(k.tint,i.rot); o.ao=float(v.col.w)/255; o.cut[0]=distance(p,f.eye.xyz)-(1.5f+1.9f*fract(float(in)*.618f+dot(floor(float3(v.p)*3.f),float3(.37f,.61f,.83f)))); return o;
}
fragment GB flora_fs(FlO v [[stage_in]], constant Frame&f [[buffer(0)]], constant float&leaf [[buffer(1)]], texture2d<float> B [[texture(0)]]) {
    float3 c=B.sample(smpG,v.uv,bias(f.roadc.w-.6f)).rgb*v.tint; return {float4(sqrt(saturate(c)),v.ao),float4(normalize(v.n),leaf>.5f?.58f:.85f),float4(0,0,leaf*.8f,0),motion(v.w,v.w,f)};
}
vertex ShO flora_sh(uint id [[vertex_id]], uint in [[instance_id]], constant float4x4&m [[buffer(0)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]], constant float&t [[buffer(4)]]) { Vtx v=V[id]; Inst i=I[in]; float3 p=turn(float3(v.p)*i.posScale.w,i)+i.posScale.xyz; return {m*float4(blow(p,max(0.f,float(v.p.y))*i.posScale.w,t),1),v.uv}; }
// ---- the flat pictures
struct ImO { float4 pos [[position]]; float3 w, r, d; float2 uv; float3 tint; uint layer [[flat]]; };
static float3 impAt(uint id,Inst i,constant ImpInfo&k,float2 towards,thread float2&uv,thread uint&layer,thread float3&R,thread float3&D){
    float2 q=float2((0x32>>id)&1,(0x2C>>id)&1); float2 dh=towards/max(length(towards),1e-3f); D=float3(dh.x,0,dh.y); R=cross(float3(0,1,0),-D); float c=cos(i.rot.x),s=sin(i.rot.x); float a=atan2(D.x*c-D.z*s,D.x*s+D.z*c)/(2*PI)*8+8.5f; layer=k.layer+(uint(a)&7); uv=float2(q.x,1-q.y);
    return i.posScale.xyz+R*((q.x*2-1)*k.halfW*i.posScale.w)+float3(0,(k.y0+q.y*k.height)*i.posScale.w,0);
}
vertex ImO imp_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], constant ImpInfo&k [[buffer(1)]], const device Inst*I [[buffer(3)]]) { Inst i=I[in]; ImO o; o.w=impAt(id,i,k,f.eye.xz-i.posScale.xz,o.uv,o.layer,o.r,o.d); o.pos=f.viewProj*float4(o.w,1); o.tint=leafTone(k.tint,i.rot); return o; }
fragment GB imp_fs(ImO v [[stage_in]], constant Frame&f [[buffer(0)]], texture2d_array<float> A [[texture(0)]], texture2d_array<float> Nt [[texture(1)]]) {
    float lod=A.calculate_clamped_lod(smpC,v.uv); float4 a=A.sample(smpC,v.uv,v.layer,bias(-.35f)); if(a.a*(1+.30f*lod)<mix(.22f,.60f,ign(v.pos.xy,f.jitter.z))) discard_fragment();
    float4 n=Nt.sample(smpC,v.uv,v.layer); float3 t=n.xyz*2-1; if(f.art.x==2) a.rgb=float3(1,.17f,0)/max(v.tint,.05f); return {float4(sqrt(saturate(a.rgb*v.tint)),n.w),float4(normalize(v.r*t.x+float3(0,t.y,0)+v.d*t.z),.60f),float4(0,0,.8f,0),motion(v.w,v.w,f)};
}
struct ImS { float4 pos [[position]]; float2 uv; uint layer [[flat]]; };
vertex ImS imp_sh(uint id [[vertex_id]], uint in [[instance_id]], constant float4x4&m [[buffer(0)]], constant ImpInfo&k [[buffer(1)]], const device Inst*I [[buffer(3)]], constant float4&sun [[buffer(5)]]) { Inst i=I[in]; float3 R,D; ImS o; float3 w=impAt(id,i,k,sun.xz,o.uv,o.layer,R,D); o.pos=m*float4(w,1); return o; }
fragment void imp_shf(ImS v [[stage_in]], texture2d_array<float> A [[texture(0)]]) { if(A.sample(smpC,v.uv,v.layer).a<.42f) discard_fragment(); }
// ---- taking the pictures
struct BakeU { float4 dir; float hw,y0,h,pad; }; struct BkO { float4 pos [[position]]; float3 n; float2 uv; float ao; }; struct BkF { float4 a [[color(0)]]; float4 n [[color(1)]]; };
vertex BkO bake_vs(uint id [[vertex_id]], constant BakeU&u [[buffer(0)]], const device Vtx*V [[buffer(2)]]) { Vtx v=V[id]; float3 p=float3(v.p), n=float3(v.n), D=u.dir.xyz, R=cross(float3(0,1,0),-D); return {float4(dot(p,R)/u.hw,(p.y-u.y0)/u.h*2-1,.5f+dot(p,D)/(u.hw*2.2f),1),float3(dot(n,R),n.y,dot(n,D)),v.uv,float(v.col.w)/255}; }
fragment BkF bake_fs(BkO v [[stage_in]], texture2d<float> B [[texture(0)]]) { return {float4(B.sample(smpG,v.uv).rgb,1),float4(normalize(v.n)*.5f+.5f,v.ao)}; }
// ---- planting. One thread looks after one square of the grid; a plant either stands in it or not.
kernel void flora_place(uint2 g [[thread_position_in_grid]], constant Frame&f [[buffer(0)]], constant FloraU&u [[buffer(1)]], constant ImpInfo*K [[buffer(2)]], device Inst*out [[buffer(3)]], device atomic_uint*cnt [[buffer(4)]], constant int*CAP [[buffer(5)]], texture2d<float> H [[texture(0)]], texture2d<float> Nm [[texture(1)]], texture2d<float> I [[texture(2)]], texture2d<float> Nz [[texture(3)]]) {
    int2 c=int2(floor(u.centre/u.cell))+int2(g)-u.side/2; int sd=u.family*3571; float r0=h01(c.x+sd,c.y), r1=h01(c.x+7919+sd,c.y), r2=h01(c.x+sd,c.y+104729), r3=h01(c.x+31+sd,c.y+977), r4=h01(c.x+577+sd,c.y+31), r5=h01(c.x+sd,c.y+5501); float2 p=(float2(c)+float2(r0,r1))*u.cell; float dc=distance(p,f.eye.xz); if(dc>u.reach||r2>smoothstep(u.reach,u.reach*.72f,dc)+.02f) return;
    float2 uv=mapUV(p,f); if(any(uv<.002f)||any(uv>.998f)) return; float4 inf=I.sample(smpC,uv,level(0)); float edge=f.roadc.x+VERGE, rd=inf.r*RD_MAX; if(rd<edge+u.nearRoad) return; float y=landH(H,p,f,0), sl=1-landN(Nm,uv).y; if(sl>u.slope) return;
    Cover cv=coverAt(p,y,sl,inf,f,Nz); float dens=u.family?cv.tree:cv.shrub; if(r3>dens) return;
    int k=u.first+min(int(pow(r4,1.15f)*u.kinds),u.kinds-1); float s=mix(u.lo,u.hi,u.family?r5*r5*.75f+.25f*r5:r5*r5)*(u.family?1.f:mix(.72f,1.f,smoothstep(edge+1.5f,edge+7.f,rd))); y+=detail(p.x,p.y,rd,edge)-.05f*s; float R=max(K[k].halfW,K[k].height)*s, dz=dc/u.zoom; if(!u.family&&rd<edge+u.nearRoad+K[k].halfW*s*.6f) return;
    Inst in; in.posScale=float4(p.x,y,p.y,s); in.rot=float4(r2*6.2831853f,0,r1,r0);
    auto put=[&](int l){ int o=k*(CAP[0]+CAP[1]+CAP[2]+CAP[3]+CAP[4]+CAP[5]); for(int i=0;i<l;i++) o+=CAP[i]; uint n=atomic_fetch_add_explicit(&cnt[k*6+l],1,memory_order_relaxed); if(n<uint(CAP[l])) out[o+n]=in; };
    float4 q=f.viewProjNJ*float4(p.x,y+K[k].height*s*.5f,p.y,1); float m=R*2.4f; if(q.w>-R&&fabs(q.x)<q.w*1.02f+m&&fabs(q.y)<q.w*1.02f+m) put(dz<u.lod0?0:dz<u.lod1?1:2);
    if(f.sunCol.w<.99f){ const float ex[3]={16,80,520}; for(int i=0;i<3;i++){ if(dc>ex[i]*(i==2?.80f:1.f)||(i==2&&u.pad)) continue; float4 h=f.shadow[i]*float4(p.x,y,p.y,1); float mg=1+R*2/ex[i]; if(all(fabs(h.xy)<mg)) put(3+i); } }
}
kernel void flora_args(const device uint*cnt [[buffer(0)]], device uint*a [[buffer(1)]], constant FloraDraw*D [[buffer(2)]], uint i [[thread_position_in_grid]]) { FloraDraw d=D[i]; a+=i*8; uint n=min(cnt[d.list],d.cap); a[0]=d.count; a[1]=n; a[2]=0; a[3]=0; a[4]=0; }
