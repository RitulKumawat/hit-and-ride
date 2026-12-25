// The part of Apple's <simd/simd.h> the game uses, written with clang's own vector types (Apple's are the same underneath).
#pragma once
#include <cmath>
typedef float simd_float2 __attribute__((ext_vector_type(2)));
typedef float simd_float3 __attribute__((ext_vector_type(3)));
typedef float simd_float4 __attribute__((ext_vector_type(4)));
struct alignas(16) simd_float4x4 { simd_float4 columns[4]; };
struct alignas(16) simd_float3x3 { simd_float3 columns[3]; };
struct alignas(16) simd_quatf { simd_float4 vector; };                                   // x y z = axis * sin(half angle), w = cos(half angle)
static const simd_float4x4 matrix_identity_float4x4={{{1,0,0,0},{0,1,0,0},{0,0,1,0},{0,0,0,1}}};

static inline simd_float2 simd_make_float2(float x,float y){ return simd_float2{x,y}; }
static inline simd_float3 simd_make_float3(float x,float y,float z){ return simd_float3{x,y,z}; }
static inline simd_float4 simd_make_float4(float x,float y,float z,float w){ return simd_float4{x,y,z,w}; }
static inline simd_float4 simd_make_float4(simd_float3 v,float w){ return simd_float4{v.x,v.y,v.z,w}; }

static inline float simd_dot(simd_float2 a,simd_float2 b){ return a.x*b.x+a.y*b.y; }
static inline float simd_dot(simd_float3 a,simd_float3 b){ return a.x*b.x+a.y*b.y+a.z*b.z; }
static inline float simd_dot(simd_float4 a,simd_float4 b){ return a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w; }
template<class V> static inline float simd_length(V a){ return sqrtf(simd_dot(a,a)); }
template<class V> static inline float simd_distance(V a,V b){ return simd_length(a-b); }
template<class V> static inline float simd_distance_squared(V a,V b){ V d=a-b; return simd_dot(d,d); }
template<class V> static inline V simd_normalize(V a){ return a*(1/simd_length(a)); }
static inline simd_float3 simd_cross(simd_float3 a,simd_float3 b){ return simd_float3{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x}; }
static inline float simd_min(float a,float b){ return a<b?a:b; }
static inline float simd_max(float a,float b){ return a>b?a:b; }
static inline simd_float2 simd_min(simd_float2 a,simd_float2 b){ return simd_float2{simd_min(a.x,b.x),simd_min(a.y,b.y)}; }
static inline simd_float2 simd_max(simd_float2 a,simd_float2 b){ return simd_float2{simd_max(a.x,b.x),simd_max(a.y,b.y)}; }
static inline simd_float3 simd_min(simd_float3 a,simd_float3 b){ return simd_float3{simd_min(a.x,b.x),simd_min(a.y,b.y),simd_min(a.z,b.z)}; }
static inline simd_float3 simd_max(simd_float3 a,simd_float3 b){ return simd_float3{simd_max(a.x,b.x),simd_max(a.y,b.y),simd_max(a.z,b.z)}; }

// ---- matrices, column by column
static inline simd_float4x4 simd_matrix(simd_float4 a,simd_float4 b,simd_float4 c,simd_float4 d){ return simd_float4x4{{a,b,c,d}}; }
static inline simd_float3x3 simd_matrix(simd_float3 a,simd_float3 b,simd_float3 c){ return simd_float3x3{{a,b,c}}; }
static inline simd_float4 simd_mul(const simd_float4x4&m,simd_float4 v){ return m.columns[0]*v.x+m.columns[1]*v.y+m.columns[2]*v.z+m.columns[3]*v.w; }
static inline simd_float3 simd_mul(const simd_float3x3&m,simd_float3 v){ return m.columns[0]*v.x+m.columns[1]*v.y+m.columns[2]*v.z; }
static inline simd_float4x4 simd_mul(const simd_float4x4&a,const simd_float4x4&b){ simd_float4x4 r; for(int i=0;i<4;i++) r.columns[i]=simd_mul(a,b.columns[i]); return r; }
static inline simd_float3x3 simd_mul(const simd_float3x3&a,const simd_float3x3&b){ simd_float3x3 r; for(int i=0;i<3;i++) r.columns[i]=simd_mul(a,b.columns[i]); return r; }
static inline simd_float3x3 simd_transpose(const simd_float3x3&m){ simd_float3x3 r; for(int i=0;i<3;i++) r.columns[i]=simd_float3{m.columns[0][i],m.columns[1][i],m.columns[2][i]}; return r; }
static inline simd_float4x4 simd_transpose(const simd_float4x4&m){ simd_float4x4 r; for(int i=0;i<4;i++) r.columns[i]=simd_float4{m.columns[0][i],m.columns[1][i],m.columns[2][i],m.columns[3][i]}; return r; }
static inline simd_float4x4 simd_inverse(const simd_float4x4&M){                       // in double precision: the camera looks from far away at small things
    double a[4][8]; for(int r=0;r<4;r++) for(int c=0;c<4;c++){ a[r][c]=M.columns[c][r]; a[r][c+4]=r==c; }
    for(int c=0;c<4;c++){ int p=c; for(int r=c+1;r<4;r++) if(fabs(a[r][c])>fabs(a[p][c])) p=r; if(p!=c) for(int k=0;k<8;k++){ double t=a[c][k]; a[c][k]=a[p][k]; a[p][k]=t; } const double d=1/a[c][c]; for(int k=0;k<8;k++) a[c][k]*=d; for(int r=0;r<4;r++) if(r!=c){ const double f=a[r][c]; if(f!=0) for(int k=0;k<8;k++) a[r][k]-=f*a[c][k]; } }
    simd_float4x4 o; for(int c=0;c<4;c++) for(int r=0;r<4;r++) o.columns[c][r]=float(a[r][c+4]); return o; }
template<class A,class B> static inline auto matrix_multiply(const A&a,const B&b){ return simd_mul(a,b); }

// ---- turns
static inline simd_quatf simd_quaternion(float angle,simd_float3 axis){ const float s=sinf(angle*.5f); return {simd_float4{axis.x*s,axis.y*s,axis.z*s,cosf(angle*.5f)}}; }
static inline simd_quatf simd_quaternion(const simd_float3x3&m){
    const float a=m.columns[0].x,b=m.columns[1].y,c=m.columns[2].z,t=a+b+c; const simd_float3 x=m.columns[0],y=m.columns[1],z=m.columns[2];
    if(t>=0){ const float r=2*sqrtf(1+t),i=1/r; return {simd_float4{i*(y.z-z.y),i*(z.x-x.z),i*(x.y-y.x),r*.25f}}; }
    if(a>=b&&a>=c){ const float r=2*sqrtf(1-b-c+a),i=1/r; return {simd_float4{r*.25f,i*(x.y+y.x),i*(z.x+x.z),i*(y.z-z.y)}}; }
    if(b>=c){ const float r=2*sqrtf(1-a-c+b),i=1/r; return {simd_float4{i*(x.y+y.x),r*.25f,i*(y.z+z.y),i*(z.x-x.z)}}; }
    const float r=2*sqrtf(1-a-b+c),i=1/r; return {simd_float4{i*(z.x+x.z),i*(y.z+z.y),r*.25f,i*(x.y-y.x)}}; }
static inline simd_quatf simd_mul(simd_quatf p,simd_quatf q){ const simd_float4 a=p.vector,b=q.vector; return {simd_float4{a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y, a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x, a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w, a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z}}; }
static inline simd_float3 simd_act(simd_quatf q,simd_float3 v){ const simd_float3 u=q.vector.xyz, t=simd_cross(u,v)*2; return v+t*q.vector.w+simd_cross(u,t); }
static inline simd_float4x4 simd_matrix4x4(simd_quatf q){ const simd_float3 x=simd_act(q,simd_float3{1,0,0}),y=simd_act(q,simd_float3{0,1,0}),z=simd_act(q,simd_float3{0,0,1}); return simd_matrix(simd_make_float4(x,0),simd_make_float4(y,0),simd_make_float4(z,0),simd_float4{0,0,0,1}); }
static inline simd_quatf simd_slerp(simd_quatf a,simd_quatf b,float t){          // the short way round
    simd_float4 p=a.vector,q=b.vector; float d=simd_dot(p,q); if(d<0){ q=-q; d=-d; } if(d>.9995f) return {simd_normalize(p+(q-p)*t)}; const float w=acosf(d),s=1/sinf(w); return {p*(sinf((1-t)*w)*s)+q*(sinf(t*w)*s)}; }

namespace simd {
    using float2=simd_float2; using float3=simd_float3; using float4=simd_float4; using float4x4=simd_float4x4; using float3x3=simd_float3x3; using quatf=simd_quatf;
    static inline float4 make_float4(float x,float y,float z,float w){ return simd_make_float4(x,y,z,w); } static inline float4 make_float4(float3 v,float w){ return simd_make_float4(v,w); }
    static inline float dot(float2 a,float2 b){ return simd_dot(a,b); } static inline float dot(float3 a,float3 b){ return simd_dot(a,b); } static inline float dot(float4 a,float4 b){ return simd_dot(a,b); }
    static inline float length(float2 a){ return simd_length(a); } static inline float length(float3 a){ return simd_length(a); } static inline float length(float4 a){ return simd_length(a); }
    static inline float2 normalize(float2 a){ return simd_normalize(a); } static inline float3 normalize(float3 a){ return simd_normalize(a); } static inline float4 normalize(float4 a){ return simd_normalize(a); }
    static inline float distance(float2 a,float2 b){ return simd_distance(a,b); } static inline float distance(float3 a,float3 b){ return simd_distance(a,b); }
    static inline float3 cross(float3 a,float3 b){ return simd_cross(a,b); }
}
