// Included by both the C++ game and the Metal shaders, so the road under the
// physics and the road on the screen are the same function.
#ifndef SHARED_H
#define SHARED_H
#ifdef __METAL_VERSION__
#include <metal_stdlib>
using namespace metal;
#define FN static inline
#else
#include <simd/simd.h>
#include <cmath>
#include <cstdint>
using namespace simd;
#define FN static inline
#endif

FN float road_x(float z)  { return 90*sin(z/410) + 38*sin(z/173+1.3f) + 14*sin(z/97+0.4f); }
FN float road_dx(float z) { return 90/410.f*cos(z/410) + 38/173.f*cos(z/173+1.3f) + 14/97.f*cos(z/97+0.4f); }

struct Frame {
    float4x4 viewProj;
    float4 eye;      // xyz, w = time
    float4 sun;      // direction to the sun
};
struct Draw { float4x4 model; float4 color; };
#endif
