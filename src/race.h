// The race: physics for every rider, laps, places. Pure C++, a fixed 120 steps a second, no graphics.
#pragma once
#include "track.h"
#include <algorithm>
constexpr float DT=1.f/120, G=9.81f;

struct Input { float throttle=0, brake=0, steer=0; bool reset=false; };

struct BikeSpec {                // what makes one bike ride differently from another
    std::string id, name, kind;
    float pull, power, drag, brake, lean;      // hardest push off the line (m/s2), power per kilo, air drag, brakes (m/s2), deepest lean (radians)
    float top() const { return cbrtf(power/drag); }
};
const std::vector<BikeSpec>& bikeList();

struct Body {                    // one bike and its rider: plain data, so a ride can be saved and played back
    float x=0,z=0,y=0;           // where the tyres touch the ground
    float yaw=0,lean=0,pitch=0,speed=0,steer=0,wheel=0,throttle=0,brake=0;
    float grade=0,vy=0;          // slope under the wheels, suspension
    float s=0,d=0,prog=0;        // metres round the lap, metres right of the centre line, metres ridden since the start line
    float rpm=0,off=0,stuck=0,shake=0;
    float lapT0=0,last=0,best=0,done=0;                     // race clock when this lap began, last lap, best lap, finishing time (0 = still racing)
    int32_t hint=-1,gear=1,lap=0,bike=0,sect=0,place=1;     // sect = which third of the lap
};
struct Event { int kind, rider; float power; };          // things to hear and see
enum { HIT_RAIL=1, RESET, LAP, SPLIT, FINISH, COUNT, GO };         // for LAP, SPLIT and FINISH power is a time in seconds

struct Race {
    const Track*trk=nullptr; std::vector<Body> b; std::vector<Event> events; float t=0, clock=0; int laps=2;      // clock < 0: the lamps are still red
    void start(const Track&t,int riders,float wait=0);
    void step(const Input&player);
    Input autopilot(int i,float lane,float vmax) const;      // lane > 50 means: use the racing line
    void place(Body&k,float s,float d,float speed) const;
    void move(int i,const Input&in); void rank();
};
