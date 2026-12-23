// How the things to collect look: each one turns slowly inside a glowing ring.
#pragma once
#include "assets.h"
#include "race.h"
struct Shown { Obj o; const Mesh*m; };
struct PickupModels { Mesh thing[P_KINDS], ring[P_KINDS], crowbar, hammer;          // crowbar, hammer: as they lie in the hand (centimetres, from the hand upwards)
    void load(id<MTLDevice> d); void show(const Race&r,float3 eye,float t,float before,std::vector<Shown>&out) const; };      // before = the time of the last picture
float shownAt(const Race&r,const Item&it);                    // 0..1: things shrink away when a car drives over them
