// A race circuit and the landscape around it. Everything here is worked out once, when the track loads.
#pragma once
#include "shared.h"
#include <vector>
#include <string>
#include <functional>
struct TrackDef {
    std::string id, name, place, line;      // line = one sentence for the menu
    int biome, laps, seed; float half;      // half = half the width of the tarmac, metres
    std::string sky; float sunAz, minEl;    // where the sun sits in our world (radians), and the lowest it may be (degrees)
    float3 sun; float exposure, haze, wet, night; float4 grade; float mist, fill, skyCol, fillCol, env;        // env = brings every sky photo to the same brightness; grade = tint of the sky around the sun, brightness of the sky
    std::string ground[4];                  // texture sets: road, soft ground, bare ground, rock
    float key;                              // how bright an ordinary view of this road is: the camera's light meter compares with it
};
const std::vector<TrackDef>& trackList();
struct TrackShape { std::vector<float2> p; float km=0; int corners=0; }; const TrackShape& shapeOf(int i);      // just the outline, for menus
struct Track {
    static constexpr int M=4096; static constexpr float CELL=2, SIZE=M*CELL, ORG=-SIZE/2;   // the map: 8.2 km across, a height every 2 m
    TrackDef def; int n=0; float ds=1, len=0;
    std::vector<float2> p, t;               // centre line every metre, and its direction
    std::vector<float> y, bank, curv;       // height, sideways slope, 1/radius (+ = bends right)
    std::vector<float> line, vmax, brk;     // racing line (metres right of centre), fastest sensible speed on it, braking zones 0..1
    std::vector<uint8_t> rail;              // bit 0 = barrier on the left, bit 1 = on the right
    std::vector<float> h, dist, soil;       // landscape height; signed distance to the road (right is +); soil dropped (+) or washed off (-) by the rain
    void build(const TrackDef&d,const std::string&cache,std::function<void(float,const char*)> progress);
    void outline(const TrackDef&d){ def=d; centreline(route()); }
    struct Proj { int i; float s, d; };
    Proj project(float x,float z,int hint) const;        // hint < 0 searches the whole lap
    float map(float x,float z) const;                    // landscape only
    float roadDist(float x,float z) const;
    float ground(float x,float z,const Proj&q) const;    // what a wheel stands on
    float ground(float x,float z) const { float r=roadDist(x,z); return r<20?ground(x,z,project(x,z,-1)):map(x,z)+detail(x,z,r,def.half+VERGE); }
    int wrap(int i) const { i%=n; return i<0?i+n:i; }
    float wrapS(float s) const { s=fmodf(s,len); return s<0?s+len:s; }
    float val(const std::vector<float>&v,float s) const { float f=wrapS(s)/ds; int i=int(f); return lerpf(v[wrap(i)],v[wrap(i+1)],f-i); }
    float3 at(float s,float d) const;                    // a point beside the road, on the tarmac plane
    float dir(int i) const { return atan2f(t[wrap(i)].x,t[wrap(i)].y); }
    struct Site { float3 p; float yaw, s, r; int kind, side, seed; }; std::vector<Site> sites;      // arch 0, diner 1, chalet 2; r = ground kept free of plants
    float roof0=0, roof1=0; int roofSide=1; bool roofed(float s) const { return s>roof0&&s<roof1; }      // a stretch with a roof: the elevated railway in the city, the avalanche gallery in the mountains
    float bar() const { return def.half+(def.biome==CITY?.95f:.75f); }          // where the barrier stands
private:
    std::vector<float> nearD, nearS; void nearGrid(); float2 near(float x,float z) const;      // rough distance to the road and how far round the lap, before the land exists
    void centreline(const std::vector<float3>&c); void erode(std::vector<float>&g,int N); std::vector<float3> route() const; float base(float x,float z) const; void racingLine();
};
