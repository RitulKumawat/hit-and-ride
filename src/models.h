// The bikes and the rider: loading, wheels that turn, simpler copies for far away.
#pragma once
#include "assets.h"
#include "rider.h"
struct BikeModel { Mesh part[3][4]; float3 fw, rw, pivot, axis; Seat seat; };          // three levels of detail; body, steering, front wheel, rear wheel
struct Models { std::vector<BikeModel> bike; Mesh suit[3], helmet[3]; Rider rig; void load(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&root); };
Geo simplify(const Geo&g,float keep,bool rough=false);                                // keep = share of the triangles
