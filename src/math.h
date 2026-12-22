#pragma once
#include "shared.h"
inline float3 v3(float x,float y,float z){ return simd_make_float3(x,y,z); }
inline float4x4 translate(float3 t){ auto m=matrix_identity_float4x4; m.columns[3]=make_float4(t,1); return m; }
inline float4x4 scaling(float3 s){ return simd_matrix(float4{s.x,0,0,0},float4{0,s.y,0,0},float4{0,0,s.z,0},float4{0,0,0,1}); }
inline float4x4 rot(float a,float3 ax){ return simd_matrix4x4(simd_quaternion(a,normalize(ax))); }
inline float4x4 lookAt(float3 e,float3 at,float roll){   // +z into the screen
    float3 f=normalize(at-e), r=normalize(cross(float3{0,1,0},f)), u=cross(f,r);
    float3 r2=r*cosf(roll)+u*sinf(roll), u2=u*cosf(roll)-r*sinf(roll);
    return simd_matrix(float4{r2.x,u2.x,f.x,0},float4{r2.y,u2.y,f.y,0},float4{r2.z,u2.z,f.z,0},float4{-dot(r2,e),-dot(u2,e),-dot(f,e),1});
}
inline float4x4 perspective(float fovDeg,float aspect,float n){   // reversed depth, no far plane
    float s=1/tanf(fovDeg*M_PI/360); return simd_matrix(float4{s/aspect,0,0,0},float4{0,s,0,0},float4{0,0,0,1},float4{0,0,n,0});
}
