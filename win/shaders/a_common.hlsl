// The shaders of src/shaders, translated from Metal to HLSL for Direct3D 11. src/shared.h comes first, then these files in the order of their letters.
// Every shader is compiled on its own (E_name is defined for the one that is wanted), because they reuse the same places for their pictures and numbers.
#define fract frac
#define mix lerp
#define dfdx ddx
#define dfdy ddy
#define fabs abs
#define reverse_bits reversebits
SamplerState smpR:register(s0); SamplerState smpG:register(s1); SamplerState smpT:register(s2); SamplerState smpC:register(s3); SamplerState smpSky:register(s4); SamplerComparisonState smpSh:register(s5);          // made in win/metal.cpp
#define PI 3.14159265f
#ifdef LEAFY_ON
#define LEAFY true
#else
#define LEAFY false
#endif
#if defined(E_full_vs)||defined(E_env_base)||defined(E_env_filter)||defined(E_hill_shadow)||defined(E_grass_args)||defined(E_mesh_sh)||defined(E_inst_sh)||defined(E_sh_fs)||defined(E_rain_fs)||defined(E_flora_sh)||defined(E_imp_sh)||defined(E_imp_shf)||defined(E_bake_vs)||defined(E_bake_fs)||defined(E_flora_args)||defined(E_bloom_down)||defined(E_bloom_up)||defined(E_meter)||defined(E_ui_vs)||defined(E_ui_fs)
cbuffer FrameB:register(b12){ Frame f; }
#else
cbuffer FrameB:register(b0){ Frame f; }
#endif
#if defined(E_terrain_fs)||defined(E_road_fs)||defined(E_wall_fs)
Texture2D<float4> GT[8]:register(t0);
#else
Texture2D<float4> GT[8]:register(t100);
#endif
cbuffer BaseB:register(b13){ uint4 base_[2]; }          // where in a big buffer this draw begins, in records
#define BASE(n) (base_[(n)>>2][(n)&3])
struct M44 { float4 c[4]; };
struct VtxU { float3 p,n; float2 uv; uint4 col,mr,jn,wt; };
uint4 bytes4(uint x){ return uint4(x&255,(x>>8)&255,(x>>16)&255,x>>24); }
VtxU vtx(Vtx v){ VtxU o; o.p=v.p; o.n=v.n; o.uv=v.uv; o.col=bytes4(v.col); o.mr=bytes4(v.mr); o.jn=bytes4(v.jn); o.wt=bytes4(v.wt); return o; }
float max3(float a,float b,float c){ return max(a,max(b,c)); }
float2 dimW(RWTexture2D<float4> t){ uint w,h; t.GetDimensions(w,h); return float2(w,h); }
float2 dimT(Texture2D<float4> t){ uint w,h; t.GetDimensions(w,h); return float2(w,h); }

// what every surface writes down before any light is worked out
struct GB { float4 albedo:SV_Target0; float4 normal:SV_Target1; float4 mat:SV_Target2; float2 vel:SV_Target3; };   // colour + occlusion; normal + roughness; metal, coat, see-through, type (.5 water, 1 lamp)
struct VO { float4 pos:SV_Position; float3 w:TEXCOORD0; float3 pw:TEXCOORD1; float3 n:TEXCOORD2; float3 b:TEXCOORD3; float2 uv:TEXCOORD4; float4 col:TEXCOORD5; float4 mr:TEXCOORD6; };
struct TO { float4 pos:SV_Position; float3 w:TEXCOORD0; };
struct ShO { float4 pos:SV_Position; float2 uv:TEXCOORD0; };
struct FS { float4 pos:SV_Position; float2 uv:TEXCOORD0; };

float2 motion(float3 w,float3 pw){ float4 a=mul(f.viewProjNJ,float4(w,1)), b=mul(f.prevViewProjNJ,float4(pw,1)); return (a.xy/a.w-b.xy/b.w)*float2(.5,-.5); }   // how far this point moved since the last frame
float ign(float2 p,float n){ return fract(52.9829189f*fract(dot(p+5.588238f*fmod(n,64.f),float2(.06711056f,.00583715f)))); }
float2 dirUV(float3 d,float rot){ return float2(fract((atan2(d.x,d.z)+rot)/(2*PI)+.5f),acos(clamp(d.y,-1.f,1.f))/PI); }
float3 uvDir(float2 uv){ float p=(uv.x-.5f)*2*PI,t=uv.y*PI; return float3(sin(p)*sin(t),cos(t),cos(p)*sin(t)); }
float2 mapUV(float2 xz){ return (xz-f.map.xy)*f.map.z; }
float landH(Texture2D<float4> H,float2 xz,float lod){ return H.SampleLevel(smpC,mapUV(xz),lod).r*H_RANGE+H_MIN; }
float3 landN(Texture2D<float4> Nm,float2 uv){ float2 n=Nm.Sample(smpT,uv).xy; return float3(n.x,sqrt(max(.03f,1-dot(n,n))),n.y); }
float3 landN0(Texture2D<float4> Nm,float2 uv){ float2 n=Nm.SampleLevel(smpT,uv,0).xy; return float3(n.x,sqrt(max(.03f,1-dot(n,n))),n.y); }
float lum(float3 c){ return dot(c,float3(.2126f,.7152f,.0722f)); }
#ifdef E_full_vs
FS full_vs(uint id:SV_VertexID){  float2 q=float2((id<<1)&2,id&2); { FS o_={float4(q*float2(2,-2)+float2(-1,1),0,1),q}; return o_; } }
#endif

// ================= light from the sky, worked out once from the sky photo
#ifdef E_env_base
Texture2D<float4> sky:register(t0);
RWTexture2D<float4> o:register(u1);
cbuffer cb0:register(b0){ float4 gr; }
cbuffer cb1:register(b1){ float4 glow; }
[numthreads(8,8,1)]
void env_base(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy; 
    float2 uv=(((float2)(g))+.5)/dimW(o); float3 d=uvDir(uv);
    o[g]=float4(mix(gr.rgb,min(sky.SampleLevel(smpSky,float2(uv.x,uv.y/SKYCUT),3).rgb*gr.w,9.f)+glow.rgb*exp(-max(d.y,0.f)*4.5f),smoothstep(-.03f,.03f,d.y)),1);
}
#endif
float2 hammersley(uint i,uint n){ return float2(float(i)/n,reverse_bits(i)*2.3283064365386963e-10f); }
#ifdef E_env_filter
Texture2D<float4> src:register(t0);
RWTexture2D<float4> o:register(u1);
cbuffer cb0:register(b0){ float rough; }
[numthreads(8,8,1)]
void env_filter(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy; 
    float3 n=uvDir((((float2)(g))+.5)/dimW(o)), t=normalize(cross(fabs(n.y)<.99?float3(0,1,0):float3(1,0,0),n)), b=cross(n,t); float3 s=0; float w=0; bool diff=rough<0; uint N=diff?1024:256; float a=rough*rough;
    for(uint i=0;i<N;i++){ float2 x=hammersley(i,N); float ph=2*PI*x.x; float3 l; float k;
        if(diff){ float r=sqrt(x.y); l=t*r*cos(ph)+b*r*sin(ph)+n*sqrt(1-x.y); k=1; }
        else { float ct=sqrt((1-x.y)/(1+(a*a-1)*x.y)), st=sqrt(1-ct*ct); float3 h=t*st*cos(ph)+b*st*sin(ph)+n*ct; l=reflect(-n,h); k=dot(n,l); }
        if(k>0){ s+=src.SampleLevel(smpSky,dirUV(l,0),diff?4:rough*4).rgb*k; w+=k; } }
    o[g]=float4(s/w,1);
}
#endif
// how high above the ground the shadow of the hills reaches, for the whole map
#ifdef E_hill_shadow
Texture2D<float4> H:register(t0);
RWTexture2D<float4> o:register(u1);
cbuffer cb0:register(b0){ float4 L; }
cbuffer cb1:register(b1){ float4 map; }
[numthreads(8,8,1)]
void hill_shadow(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy; 
    float2 uv=(((float2)(g))+.5)/dimW(o).x, d=normalize(L.xz); float tn=L.y/length(L.xz), top=-1e3, st=3;
    for(float t=4;t*tn<H_RANGE&&t<6000;t+=st,st*=1.045f){ float2 q=uv+d*t*map.z; if(any(q<0)||any(q>1)) break; top=max(top,H.SampleLevel(smpC,q,clamp(log2(st/2),0.f,5.f)).r*H_RANGE+H_MIN-t*tn); }
    o[g]=top;
}
#endif
