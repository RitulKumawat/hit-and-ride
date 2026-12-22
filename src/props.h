// Everything that stands beside the road: barriers, signs, poles, the start gantry, landmarks, rocks, plants.
#pragma once
#include "assets.h"
#include "track.h"
struct Strip { Mesh plain, signs; float3 c; float r; };                                  // 100 m of roadside, one mesh
struct PropPart { Mesh m; int kind=0; float4 tint; };
struct Scatter { std::vector<PropPart> lod[3]; float upto[3]={0,0,0}; std::vector<Inst> all; std::vector<int> cell; bool shade=true; };      // many copies of one thing; upto = metres each level of detail is used for
struct Props {
    static constexpr int CELLS=128; std::vector<Strip> strips; std::vector<Scatter> kinds; id<MTLTexture> signs; std::vector<Light> lamps;
    void build(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root,const Track&t);
};
