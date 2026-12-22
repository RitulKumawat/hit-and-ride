// Traffic: ordinary cars, vans and buses, cut into a few simple pieces each: paint, glass, lamps, wheels that turn.
#pragma once
#include "models.h"
struct CarPiece { Mesh m[3]; bool lamp=false; uint64_t pic[2]={0,0}; };
struct CarWheel { std::vector<CarPiece> p; float3 at; float r=.32f; };
struct CarModel { std::vector<CarPiece> body; std::vector<CarWheel> wheel; Mesh far; float3 head=v3(.6f,.7f,2.3f), tail=v3(.6f,.75f,-2.3f); float len=4.5f,wid=1.8f,high=1.4f; };      // lamps: half their distance from each other, height, place along the car
struct CarModels { std::vector<CarModel> all; void load(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root); };
float3 carPaint(int model,int tint);
