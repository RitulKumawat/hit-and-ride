#pragma once
#import <Metal/Metal.h>
#include "shared.h"
#include <string>
#include <vector>
#include <functional>
struct Geo { std::vector<Vtx> v; std::vector<uint32_t> i; };
struct Mesh { id<MTLBuffer> vb, ib; int count=0; id<MTLTexture> base, nor, arm; };
struct Skin { std::vector<int> parent; std::vector<float3> bind; std::vector<std::string> name; int find(const char*)const; };
struct Part { std::string node, mat; Geo g; int base=-1, nor=-1, arm=-1; bool alpha=false; };      // texture numbers index Model::img
struct Model { std::vector<Part> parts; std::vector<std::string> imgFile; std::vector<std::vector<uint8_t>> imgData; Skin skin; };
Model loadModel(const std::string&path);
id<MTLTexture> loadTex(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&file,bool srgb);
id<MTLTexture> modelTex(id<MTLDevice> d,id<MTLCommandQueue> q,const Model&m,int i,bool srgb);
Mesh upload(id<MTLDevice> d,const Geo&g);
void append(Geo&a,const Geo&b);
Geo decimate(const Geo&g,float cell);
