#pragma once
#include <string>
std::string cacheOf(const std::string&root);          // the folder for everything that is worked out once: assets/cache, or, for a Mac app that came without it, a folder of the user (an app must not write into itself)
#import <Metal/Metal.h>
#include "shared.h"
#ifdef __APPLE__
#define POOL @autoreleasepool          // throws away what macOS leaves behind in a worker thread
#else
#define POOL
#endif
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
id<MTLTexture> loadPacked(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&nor,const std::string&arm);      // normal xy, roughness, occlusion in one picture
id<MTLTexture> modelTex(id<MTLDevice> d,id<MTLCommandQueue> q,const Model&m,int i,bool srgb);
Mesh upload(id<MTLDevice> d,const Geo&g);
void append(Geo&a,const Geo&b);
bool readGeo(const std::string&file,Geo&g); void writeGeo(const std::string&file,const Geo&g);
Geo decimate(const Geo&g,float cell);
Geo prune(const Geo&g,float keep,float most=2.6f,float big=.12f);                    // fewer but bigger leaves
Geo needles(const Geo&g,float keep,float grow);
void box(Geo&o,float3 c,float3 s,float yaw,u8x4 col,u8x4 mr);
void tube(Geo&o,const std::vector<float3>&p,float r0,float r1,int seg,u8x4 col,u8x4 mr);
