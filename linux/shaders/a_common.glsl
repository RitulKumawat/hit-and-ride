// The shaders of src/shaders for Vulkan. They come from the author's HLSL translation on the branch `windows`, written in GLSL.
// game.glsl includes these files one after the other. Every shader is compiled on its own when the game is built (E_name is defined for the one that is wanted).
#extension GL_EXT_buffer_reference : require
#extension GL_EXT_buffer_reference_uvec2 : require
#extension GL_EXT_scalar_block_layout : require
#extension GL_EXT_samplerless_texture_functions : require
#extension GL_EXT_nonuniform_qualifier : require
#define float2 vec2
#define float3 vec3
#define float4 vec4
#define int2 ivec2
#define int4 ivec4
#define uint2 uvec2
#define uint3 uvec3
#define uint4 uvec4
#define float3x3 mat3
#define float4x4 mat4
#define dfdx dFdx
#define dfdy dFdy
#define fabs abs
#define reverse_bits bitfieldReverse
#define rsqrt inversesqrt
#define atan2(y,x) atan(y,x)
#define mul(a,b) ((a)*(b))
#define max3 greatest          // max3 is taken in some GLSL compilers
float fmod(float a,float b){ return a-b*trunc(a/b); }
float saturate(float x){ return clamp(x,0.f,1.f); }
float2 saturate(float2 x){ return clamp(x,0.f,1.f); }
float3 saturate(float3 x){ return clamp(x,0.f,1.f); }
// GLSL does not say what smoothstep does when the first edge is the larger one. The game does that all the time ("fades out from here to there"), so it brings its own
float ramp(float a,float b,float x){ const float t=clamp((x-a)/(b-a),0.f,1.f); return t*t*(3-2*t); }
float2 ramp(float a,float b,float2 x){ const float2 t=clamp((x-a)/(b-a),0.f,1.f); return t*t*(3-2*t); }
#define smoothstep ramp
#include "../../src/shared.h"

// ---- where things are. All pictures live in one big table, and a draw says by number which ones it means. Buffers and small numbers are found by their address.
layout(set=0,binding=0) uniform texture2D T2[];
layout(set=0,binding=0) uniform texture2DArray T2A[];
layout(set=0,binding=1) writeonly uniform image2D I2[];
layout(set=0,binding=2) uniform sampler smpR;           // these six are made in linux/metal.cpp
layout(set=0,binding=3) uniform sampler smpG;
layout(set=0,binding=4) uniform sampler smpT;
layout(set=0,binding=5) uniform sampler smpC;
layout(set=0,binding=6) uniform sampler smpSky;
layout(set=0,binding=7) uniform samplerShadow smpSh;
layout(push_constant,scalar) uniform Bound { uvec2 vb[6]; uvec2 fb[5]; uint vt[2]; uint ft[14]; } bound_;          // the same as struct Bound in linux/metal.cpp
#if defined(STAGE_VS)
#define SB(n) bound_.vb[n]
#define TEX(n) T2[bound_.vt[n]]
#define TEXA(n) T2A[bound_.vt[n]]
#elif defined(STAGE_FS)
#define SB(n) bound_.fb[n]
#define TEX(n) T2[bound_.ft[n]]
#define TEXA(n) T2A[bound_.ft[n]]
#else
#define SB(n) bound_.vb[n]
#define TEX(n) T2[bound_.ft[n]]
#define TEXA(n) T2A[bound_.ft[n]]
#define IMG(n) I2[bound_.ft[n]]
#endif
#define READS(name,type) layout(buffer_reference,scalar,buffer_reference_align=4) restrict readonly buffer name { type v[]; }
#define WRITES(name,type) layout(buffer_reference,scalar,buffer_reference_align=4) restrict buffer name { type v[]; }
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer FrameR { Frame f; };
#define FRAME (FrameR(SB(0)).f)          // every shader that looks at it has it in place 0
READS(VtxR,Vtx); READS(InstR,Inst); READS(LightR,Light); READS(SpriteR,Sprite); READS(UivR,UIV); READS(F4R,float4); READS(BoneR,float4x4); READS(WordR,uint);
WRITES(InstW,Inst); WRITES(F4W,float4); WRITES(WordW,uint);
#define PI 3.14159265f
#ifdef LEAFY_ON
#define LEAFY true
#else
#define LEAFY false
#endif
struct VtxU { float3 p,n; float2 uv; uint4 col,mr,jn,wt; };
uint4 bytes4(uint x){ return uint4(x&255,(x>>8)&255,(x>>16)&255,x>>24); }
VtxU vtx(Vtx v){ VtxU o; o.p=v.p; o.n=v.n; o.uv=v.uv; o.col=bytes4(v.col); o.mr=bytes4(v.mr); o.jn=bytes4(v.jn); o.wt=bytes4(v.wt); return o; }
float max3(float a,float b,float c){ return max(a,max(b,c)); }
bool anyBelow(float2 a,float b){ return any(lessThan(a,float2(b))); }
bool anyAbove(float2 a,float b){ return any(greaterThan(a,float2(b))); }
bool anyAboveEq(float2 a,float b){ return any(greaterThanEqual(a,float2(b))); }
bool allBelow(float2 a,float b){ return all(lessThan(a,float2(b))); }
bool allAbove(float2 a,float b){ return all(greaterThan(a,float2(b))); }
bool allBelow(int2 a,int b){ return all(lessThan(a,int2(b))); }
bool allAboveEq(int2 a,int b){ return all(greaterThanEqual(a,int2(b))); }
float2 dimT(texture2D t){ return float2(textureSize(t,0)); }
// one look into a shadow picture: 1 = the sun gets here
float shadowTap(texture2DArray t,float3 at,float z){ return textureGrad(sampler2DArrayShadow(t,smpSh),float4(at,z),vec2(0),vec2(0)); }          // gradients of nothing: the finest level, and every glslc knows it

// what every surface writes down before any light is worked out
struct GB { float4 albedo; float4 normal; float4 mat; float2 vel; };   // colour + occlusion; normal + roughness; metal, coat, see-through, type (.5 water, 1 lamp)
struct VO { float4 pos; float3 w; float3 pw; float3 n; float3 b; float2 uv; float4 col; float4 mr; };
struct TO { float4 pos; float3 w; };
struct ShO { float4 pos; float2 uv; };
struct FS { float4 pos; float2 uv; };

float2 motion(float3 w,float3 pw){ float4 a=mul(FRAME.viewProjNJ,float4(w,1)), b=mul(FRAME.prevViewProjNJ,float4(pw,1)); return (a.xy/a.w-b.xy/b.w)*float2(.5,-.5); }   // how far this point moved since the last frame
float ign(float2 p,float n){ return fract(52.9829189f*fract(dot(p+5.588238f*fmod(n,64.f),float2(.06711056f,.00583715f)))); }
float2 dirUV(float3 d,float rot){ return float2(fract((atan2(d.x,d.z)+rot)/(2*PI)+.5f),acos(clamp(d.y,-1.f,1.f))/PI); }
float3 uvDir(float2 uv){ float p=(uv.x-.5f)*2*PI,t=uv.y*PI; return float3(sin(p)*sin(t),cos(t),cos(p)*sin(t)); }
float2 mapUV(float2 xz){ return (xz-FRAME.map.xy)*FRAME.map.z; }
float landH(texture2D H,float2 xz,float lod){ return textureLod(sampler2D(H,smpC),mapUV(xz),lod).r*H_RANGE+H_MIN; }
#ifdef STAGE_FS
float3 landN(texture2D Nm,float2 uv){ float2 n=texture(sampler2D(Nm,smpT),uv).xy; return float3(n.x,sqrt(max(.03f,1-dot(n,n))),n.y); }
#endif
float3 landN0(texture2D Nm,float2 uv){ float2 n=textureLod(sampler2D(Nm,smpT),uv,0).xy; return float3(n.x,sqrt(max(.03f,1-dot(n,n))),n.y); }
float lum(float3 c){ return dot(c,float3(.2126f,.7152f,.0722f)); }
#ifdef E_full_vs
FS full_vs(uint id){ float2 q=float2((id<<1)&2,id&2); return FS(float4(q*float2(2,-2)+float2(-1,1),0,1),q); }
layout(location=0) out float2 o_uv;
void main(){ FS o=full_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_uv=o.uv; }
#endif

// ================= light from the sky, worked out once from the sky photo
#ifdef E_env_base
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4 gr_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { float4 glow_; };
void env_base(uint3 tid_){ const float4 gr=C0_(SB(0)).gr_; const float4 glow=C1_(SB(1)).glow_; uint2 g=tid_.xy;
    float2 uv=(float2(g)+.5f)/float2(imageSize(IMG(1))); float3 d=uvDir(uv);
    imageStore(IMG(1),int2(g),float4(mix(gr.rgb,min(textureLod(sampler2D(TEX(0),smpSky),float2(uv.x,uv.y/SKYCUT),3).rgb*gr.w,9.f)+glow.rgb*exp(-max(d.y,0.f)*4.5f),smoothstep(-.03f,.03f,d.y)),1));
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ env_base(gl_GlobalInvocationID); }
#endif
float2 hammersley(uint i,uint n){ return float2(float(i)/n,reverse_bits(i)*2.3283064365386963e-10f); }
#ifdef E_env_filter
layout(buffer_reference,scalar,buffer_reference_align=4) restrict readonly buffer C0_ { float rough_; };
void env_filter(uint3 tid_){ const float rough=C0_(SB(0)).rough_; uint2 g=tid_.xy;
    float3 n=uvDir((float2(g)+.5f)/float2(imageSize(IMG(1)))), t=normalize(cross(fabs(n.y)<.99f?float3(0,1,0):float3(1,0,0),n)), b=cross(n,t); float3 s=float3(0); float w=0; bool diff=rough<0; uint N=diff?1024:256; float a=rough*rough;
    for(uint i=0;i<N;i++){ float2 x=hammersley(i,N); float ph=2*PI*x.x; float3 l; float k;
        if(diff){ float r=sqrt(x.y); l=t*r*cos(ph)+b*r*sin(ph)+n*sqrt(1-x.y); k=1; }
        else { float ct=sqrt((1-x.y)/(1+(a*a-1)*x.y)), st=sqrt(1-ct*ct); float3 h=t*st*cos(ph)+b*st*sin(ph)+n*ct; l=reflect(-n,h); k=dot(n,l); }
        if(k>0){ s+=textureLod(sampler2D(TEX(0),smpSky),dirUV(l,0),diff?4.f:rough*4).rgb*k; w+=k; } }
    imageStore(IMG(1),int2(g),float4(s/w,1));
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ env_filter(gl_GlobalInvocationID); }
#endif
// how high above the ground the shadow of the hills reaches, for the whole map
#ifdef E_hill_shadow
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4 L_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { float4 map_; };
void hill_shadow(uint3 tid_){ const float4 L=C0_(SB(0)).L_; const float4 map=C1_(SB(1)).map_; uint2 g=tid_.xy;
    float2 uv=(float2(g)+.5f)/imageSize(IMG(1)).x, d=normalize(L.xz); float tn=L.y/length(L.xz), top=-1e3f, st=3;
    for(float t=4;t*tn<H_RANGE&&t<6000;t+=st,st*=1.045f){ float2 q=uv+d*t*map.z; if(any(lessThan(q,float2(0)))||any(greaterThan(q,float2(1)))) break; top=max(top,textureLod(sampler2D(TEX(0),smpC),q,clamp(log2(st/2),0.f,5.f)).r*H_RANGE+H_MIN-t*tn); }
    imageStore(IMG(1),int2(g),float4(top));
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ hill_shadow(gl_GlobalInvocationID); }
#endif
