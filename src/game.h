// The simulation. Pure C++, fixed 120 Hz step, no graphics.
#pragma once
#include "shared.h"
#include <algorithm>
constexpr float DT = 1.f/120, G = 9.81f;

struct Input { float throttle=0, brake=0, steer=0; };

struct Bike {                 // plain data, so a ride can be saved and replayed
    float x=0, z=0, y=0;      // ground contact point
    float yaw=0, lean=0, pitch=0, speed=0, steer=0, wheel=0, throttle=0, brake=0;
    float grade=0, vy=0;      // slope under the wheels, suspension
};

struct Game {
    Bike p; float t=0;
    void reset(){ p={}; p.z=20; p.x=road_x(p.z)+1.8f; p.yaw=atan(road_dx(p.z)); p.speed=0; p.y=road_y(p.z); t=0; }
    static float mix(float a,float b,float k){ return a+(b-a)*k; }
    void step(Input in){
        t+=DT; Bike&b=p;
        b.throttle=mix(b.throttle,in.throttle,1-exp(-DT*8)); b.brake=mix(b.brake,in.brake,1-exp(-DT*10));
        // engine pull falls with speed, air drag grows with its square: about 235 km/h flat out
        float acc = b.throttle*std::min(9.5f, 420.f/std::max(b.speed,8.f)) - b.brake*10.5f - 0.0016f*b.speed*b.speed - 0.25f;
        b.speed=std::max(0.f,b.speed+acc*DT);
        // a motorbike turns by leaning: turn rate = g tan(lean) / v
        float maxLean = 0.92f*std::min(1.f,b.speed/14.f);
        b.steer=mix(b.steer,in.steer,1-exp(-DT*6));
        b.lean=mix(b.lean,b.steer*maxLean,1-exp(-DT*4.2f));
        float yawRate = G*tan(b.lean)/std::max(b.speed,6.f) + in.steer*0.9f*std::max(0.f,1-b.speed/9.f)*(b.speed>0.3f);
        b.yaw += yawRate*DT;
        b.x += sin(b.yaw)*b.speed*DT; b.z += cos(b.yaw)*b.speed*DT;
        b.pitch=mix(b.pitch,-(b.throttle*std::min(1.f,20/std::max(b.speed,10.f))*0.05f-b.brake*std::min(1.f,b.speed/10)*0.055f),1-exp(-DT*7));
        // wheels on the ground: height and slope come from the same function that draws the hills
        float sx=sin(b.yaw)*.73f, sz=cos(b.yaw)*.73f, hf=ground(b.x+sx,b.z+sz), hr=ground(b.x-sx,b.z-sz), want=(hf+hr)/2;
        b.grade=mix(b.grade,atan2(hf-hr,1.46f),1-exp(-DT*14)); b.vy+=((want-b.y)*900-b.vy*46)*DT; b.y+=b.vy*DT; if(b.y<want-.06f){ b.y=want-.06f; b.vy=std::max(b.vy,0.f); }
        float off=sstep(5.3f,7.f,std::abs(road_d(b.x,b.z))); b.speed-=off*b.speed*.55f*DT; b.speed=std::max(0.f,b.speed-sin(b.grade)*G*DT);
        // the crash barrier is solid; the sea is not
        float d=road_d(b.x,b.z); if(d>5.75f&&d<6.6f&&has_rail(int(floorf(b.z/100)))){ float th=atan(road_dx(b.z)), push=d-5.75f; b.x-=cos(th)*push; b.z+=sin(th)*push; float hit=std::max(0.f,remainder(b.yaw-th,6.2831853f)); b.yaw=th-hit*.25f; b.speed*=1-std::min(.5f,hit*1.2f); b.steer*=.5f; }
        if(b.y<.4f){ float z=b.z; b={}; b.z=z; b.x=road_x(z)+1.8f; b.y=road_y(z); b.yaw=atan(road_dx(z)); }
        b.wheel=fmod(b.wheel+b.speed*DT/0.31f,6.2831853f);
    }
    static float ground(float x,float z){ return terrain(x,z,9); }
    float lateral()const{ return road_d(p.x,p.z); }
    // a rider that follows its lane: used for test shots and later for rivals
    Input autopilot(float lane,float vmax)const{
        float look=std::max(12.f,p.speed*0.75f), z=p.z+look*cos(p.yaw), th=atan(road_dx(z));
        float tx=road_x(z)+lane/cos(th), want=atan2(tx-p.x,z-p.z), e=remainder(want-p.yaw,6.2831853f);
        float rate=2*e*p.speed/look, lean=atan(rate*std::max(p.speed,6.f)/G);
        Input i; i.steer=std::clamp(lean/0.92f,-1.f,1.f); i.throttle=p.speed<vmax?1:0.15f; i.brake=p.speed>vmax+3?0.6f:0; return i;
    }
};
