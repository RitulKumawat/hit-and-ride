// Shrubs and trees by the ten thousand. The graphics chip decides every frame where they stand and how detailed each one is:
// close ones are real models, the rest are "impostors", flat pictures of the same model taken from eight sides when the track loads.
#pragma once
#include "assets.h"
#include "track.h"
#include <map>
struct Plant { Mesh wood[2], leaf[2]; ImpInfo info; };                                   // two levels of detail
struct FloraSet {
    static constexpr int VIEWS=8, LISTS=6, DRAWS=9, CAP[LISTS]={400,2600,36000,400,5000,26000}, ALL=400+2600+36000+400+5000+26000;      // near, middle, picture, and the same three for shadows
    std::vector<Plant> kind; FloraU shrub, tree; id<MTLTexture> impA, impN; bool any=false; void save(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&dir) const;      // the flat pictures as files
    void load(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root,int biome,id<MTLRenderPipelineState> bake,id<MTLDepthStencilState> ds);
    static int offset(int k,int list){ int o=k*ALL; for(int i=0;i<list;i++) o+=CAP[i]; return o; }
};
