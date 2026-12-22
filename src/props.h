// Everything that stands beside the road: barriers, signs, poles, the start gantry, landmarks, rocks, plants.
#pragma once
#include "assets.h"
#include "track.h"
#include <map>
struct Strip { Mesh plain, signs, front, neon, wires; float3 c; float r; };              // 100 m of roadside: solid things, painted boards, house fronts, glowing signs, overhead wires
struct Mover { Mesh plain; float3 at, axis; float speed; };                               // turns round a fixed point
struct R4 { float u0,v0,u1,v1; };
struct PropPart { Mesh m; int kind=0; float4 tint; };
struct Scatter { std::vector<PropPart> lod[3]; float upto[3]={0,0,0}; std::vector<Inst> all; std::vector<int> cell; bool shade=true; };      // many copies of one thing; upto = metres each level of detail is used for
struct Props {
    static constexpr int CELLS=128; std::vector<Strip> strips; std::vector<Scatter> kinds; id<MTLTexture> signs; std::vector<Light> lamps; std::vector<Strip> blocks; std::vector<Mover> movers; id<MTLTexture> neon, wall[8];      // blocks = the rest of the city, further back
    void build(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root,const Track&t);
};
void lathe(Geo&o,float3 c,const std::vector<float2>&prof,int seg,std::function<u8x4(int)> col,u8x4 mr);
void board(Geo&o,float3 c,float w,float h,float3 right,float3 up,R4 r,u8x4 mr);
struct CityGeo { std::vector<Geo> plain, signs, front, neon, bPlain, bFront, bNeon; std::vector<Light> lamps; Geo wheel; float3 wheelAt; std::map<std::string,std::vector<Inst>> things; };     // per strip, and per block of the city behind
void buildCity(const Track&T,CityGeo&g); id<MTLTexture> paintNeon(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root); bool cityBend(const Track&T,int i,int side);
