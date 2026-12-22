// Included by both the C++ game and the Metal shaders, so the ground under the
// physics and the ground on the screen are the same function.
#ifndef SHARED_H
#define SHARED_H
#ifdef __METAL_VERSION__
#include <metal_stdlib>
using namespace metal;
#define FN static inline
typedef packed_float3 pf3; typedef packed_float2 pf2; typedef uchar4 u8x4;
#else
#include <simd/simd.h>
#include <cmath>
#include <cstdint>
using namespace simd;
#define FN static inline
struct pf3{ float x,y,z; }; struct pf2{ float x,y; }; struct u8x4{ uint8_t x,y,z,w; };
#endif

// ---- noise that gives identical results on CPU and GPU
FN float h01(int x,int y){ uint32_t h=uint32_t(x)*374761393u+uint32_t(y)*668265263u; h=(h^(h>>13))*1274126177u; h^=h>>16; return float(h&0xffffffu)/16777216.0f; }
FN float sstep(float a,float b,float x){ float t=(x-a)/(b-a); t=t<0?0.0f:(t>1?1.0f:t); return t*t*(3-2*t); }
FN float lerpf(float a,float b,float t){ return a+(b-a)*t; }
FN float vnoise(float x,float y){
    float fx=floor(x), fy=floor(y); int ix=int(fx), iy=int(fy); float u=x-fx, v=y-fy;
    u=u*u*u*(u*(u*6-15)+10); v=v*v*v*(v*(v*6-15)+10);
    return lerpf(lerpf(h01(ix,iy),h01(ix+1,iy),u),lerpf(h01(ix,iy+1),h01(ix+1,iy+1),u),v);
}
FN float fbm(float x,float y,int oct){ float s=0,a=.5f; for(int i=0;i<oct;i++){ s+=a*(vnoise(x,y)-.5f); float t=x*1.6f-y*1.2f; y=x*1.2f+y*1.6f+7.3f; x=t+3.1f; a*=.5f; } return s; }
FN float ridge(float x,float y,int oct){ float s=0,a=.5f,w=1; for(int i=0;i<oct;i++){ float n=1-fabs(vnoise(x,y)*2-1); n*=n; s+=a*n*w; w=n; float t=x*1.6f-y*1.2f; y=x*1.2f+y*1.6f+7.3f; x=t+3.1f; a*=.5f; } return s; }

// ---- the road, as functions of z
FN float road_x(float z)  { return 90*sin(z/410) + 38*sin(z/173+1.3f) + 14*sin(z/97+0.4f); }
FN float road_dx(float z) { return 90/410.f*cos(z/410) + 38/173.f*cos(z/173+1.3f) + 14/97.f*cos(z/97+0.4f); }
FN float road_y(float z)  { return 25 + 7.5f*sin(z/290+0.7f) + 3.2f*sin(z/127+2.0f); }
FN float road_d(float x,float z){ float g=road_dx(z); return (x-road_x(z))/sqrt(1+g*g); }   // metres right of the centre line
#define ROAD_HALF 5.5f

FN float terrain(float x,float z,int oct){
    float d=road_d(x,z), a=fabs(d), ry=road_y(z), h;
    float n=fbm(x*.013f,z*.013f,oct);
    if(d<0){                                   // inland: a cut bank, then hills
        float cut=vnoise(z*.011f,7.7f);
        h=ry + sstep(6.5f,17+8*cut,a)*(1.0f+9*cut*cut) + sstep(18,430,a)*(38+190*ridge(x*.0016f,z*.0016f,oct<5?oct:5)) + sstep(7,40,a)*n*(13+30*sstep(60,400,a));
    } else {                                   // seaward: a verge, then down to the beach
        float D=48+70*vnoise(z*.0055f,3.1f), t=sstep(8,D,a);
        h=lerpf(ry,-7,t) + sstep(7,24,a)*n*(12-6*t);
    }
    return h - .16f*sstep(5.4f,7.0f,a);
}

FN bool has_rail(int chunk){ return h01(chunk,3)>.35f; }                      // crash barrier on the sea side of this 100 m

struct Vtx { pf3 p, n; pf2 uv; u8x4 col, mr, jn, wt; };       // mr = metal, rough, clear coat, kind
struct Frame {
    float4x4 viewProj, viewProjNJ, prevViewProjNJ, invViewProj, shadow[3];
    float4 eye, prevEye;           // w = time
    float4 sun, sunCol;            // sun.w = sky rotation
    float4 right, up, fwd;
    float4 res;                    // width, height, 1/width, 1/height
    float4 jitter;                 // xy jitter in ndc, z frame number, w speed
};
struct Obj { float4x4 model, prev; float4 tint; int32_t tex, kind, skinned, pad; };
struct Inst { float4 posScale; float4 rot; };                 // yaw in rot.x, tilt in y,z, random in w
#endif
