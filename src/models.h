// The bikes and the rider: loading, wheels that turn, simpler copies for far away.
#pragma once
#include "assets.h"
#include "rider.h"
struct BikeModel { Mesh part[3][4]; float3 fw, rw, pivot, axis; float fr=.31f, rr=.31f; int tex=0; bool holes=false; };          // three levels of detail; body, steering, front wheel, rear wheel; wheel sizes; which pictures it wears (1 colour, 2 bumps, 4 surface); holes = brake discs drawn as a picture with holes
struct Models { std::vector<BikeModel> bike; Mesh suit[3], limbs, helmet[3];          /* limbs = only arms and legs: what he sees of himself */ id<MTLTexture> letters; std::vector<Mesh> plate, bracket; Rider rig; void names(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root);          /* writes names and numbers again */ void load(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root); };
Geo simplify(const Geo&g,float keep,bool rough=false);  Geo slim(const Geo&g,float err,bool bold=false);                                // keep = share of the triangles
void outfit(Geo&g,const Rider&r); id<MTLTexture> lettering(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root,const std::vector<std::pair<std::string,std::string>>&row);          // boots, gloves, plates, hump; names and numbers
std::vector<BikeModel> loadBikes(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root); void streetBike(const std::string&file,Geo*part);
void softBox(Geo&g,float3 c,float3 size,float e,u8x4 col,u8x4 mr,int nu=24,int nv=14);
