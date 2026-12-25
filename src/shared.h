// Included by the C++ game, the Metal shaders and, on Windows, the HLSL shaders and, on Linux, the GLSL shaders.
#ifndef SHARED_H
#define SHARED_H
#ifdef __METAL_VERSION__
#include <metal_stdlib>
using namespace metal;
#define FN static inline
typedef packed_float3 pf3; typedef packed_float2 pf2; typedef uchar4 u8x4;
#elif defined(HLSL)
#define FN
#define uint32_t uint
#define int32_t int
#define fabs abs
typedef float3 pf3; typedef float2 pf2; typedef uint u8x4;          // u8x4: four bytes in one number, taken apart in the shader
#elif defined(GAME_GLSL)          // on Linux: linux/shaders/a_common.glsl has already given GLSL's types these names
#define FN
#define uint32_t uint
#define int32_t int
#define pf3 float3
#define pf2 float2
#define u8x4 uint
#else
#include <simd/simd.h>
#include <cmath>
#include <cstdint>
using namespace simd;
#define FN static inline
struct pf3{ float x,y,z; }; struct pf2{ float x,y; }; struct u8x4{ uint8_t x,y,z,w; };
#endif

// ---- noise that gives identical results on CPU and GPU
#define SKYCUT .5625f          // the part of a sky picture that is kept, from straight up to ten degrees below the horizon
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

#if defined(HLSL)||defined(GAME_GLSL)
#define COAST 0
#define DESERT 1
#define ALPINE 2
#define CITY 3
#else
enum Biome { COAST=0, DESERT=1, ALPINE=2, CITY=3 };
#endif
#define VERGE 1.3f                     // gravel strip outside the edge line, part of the road mesh
#define H_MIN -20.0f                   // the height map stores 0..1 between these
#define H_RANGE 520.0f
#define RD_MAX 64.0f                   // distance to the road is stored up to here
// small bumps the 2 m height map is too coarse for; none on or beside the road
FN float detail(float x,float z,float roadDist,float edge){ return ((vnoise(x*.45f,z*.45f)-.5f)*.26f+(vnoise(x*1.3f+7,z*1.3f)-.5f)*.09f)*sstep(edge+1.5f,edge+6,roadDist); }

struct Vtx { pf3 p, n; pf2 uv; u8x4 col, mr, jn, wt; };       // mr = metal, rough, clear coat, kind (255 = lamp, 200 = takes the paint colour)
struct Frame {
    float4x4 viewProj, viewProjNJ, prevViewProjNJ, invViewProj, shadow[3];
    float4 eye, prevEye;           // w = time
    float4 sun, sunCol;            // sun.w = sky rotation, sunCol.w = night 0..1
    float4 right, up, fwd;
    float4 res;                    // output width, height, 1/width, 1/height
    float4 inres;                  // the same for the smaller picture we light, before upscaling
    float4 jitter;                 // xy jitter in pixels, z frame number, w speed
    float4 map;                    // world x,z of the map corner, 1/size, metres per texel
    float4 look;                   // wetness, haze, exposure, menu blur
    float4 sunSky;                 // where the sun is in the sky photo (the light itself comes from a little higher), amount of valley mist
    float4 fill;                   // strength of the light from the sky, colour left in the sky, colour left in its light
    float4 grade;                  // colour of the sky round the sun, brightness of the sky
    float4 lampSh;                 // which still lamps cast shadows of the riders (night only)
    float4 roof;                   // the covered stretch of the road: from, to (metres), brightness of the sky under it
    float4 roadc;                  // half width, length of the lap, biome, texture lod bias
    float4 art;                    // for films about how it works: x = 1: only the triangles, as a drawing; x = 2: every flat tree in orange
};
struct Light { float4 posR; float4 col; float4 dir; };         // position + reach, colour, direction + cosine of the cone (-1 = all round)
struct Obj { float4x4 model, prev; float4 tint, tint2; int32_t tex, kind, skinned, pad; };
struct Sprite { float4 pos; float4 col; float4 misc; };         // position + size, colour + opacity, turn, kind (0 smoke, 1 glow, 2 spark, 3 dark patch on the ground: colour = the ground's normal), stretch, seed
struct UIV { float2 pos, uv; float4 col; float4 box; float4 kind; };   // box = half size, radius, softness; kind.x = 0 shape, 1 letters, 2 picture
struct Inst { float4 posScale; float4 rot; };                 // yaw in rot.x, tilt in y,z, random in w
struct ImpInfo { float halfW, y0, height; int32_t layer; float4 tint; };                 // a plant's size, its first picture, its colour
struct FloraU { float2 centre; float cell; int32_t side; int32_t first, kinds; float reach, nearRoad; float lo, hi, lod0, lod1; float slope, zoom; int32_t family, pad; };      // one family of plants on one grid
struct FloraDraw { uint32_t list, count, cap, mesh; };
#endif
