// The race: physics for every rider, fights, falls, traffic, police, laps, places. Pure C++, a fixed 120 steps a second, no graphics.
#pragma once
#include "track.h"
#include "math.h"
#include <algorithm>
#include <cstdio>
constexpr float DT=1.f/120, G=9.81f; constexpr float ARREST=3.8f;          // ARREST = seconds on foot next to a policeman

struct Input { float throttle=0, brake=0, steer=0; bool reset=false, hit=false, kick=false, manual=false; };      // manual = a person is steering: nothing helps along
struct Feel { float up=4.8f, back=7.6f, flip=12.5f, curve=.36f, roll0=13, roll1=8.0f, tight=4.0f; }; extern Feel FEEL;                // how the bars answer to a key: how fast they turn, come back, change sides

struct BikeSpec {                // what makes one bike ride differently from another
    std::string id, name, kind;
    float pull, power, drag, brake, lean;      // hardest push off the line (m/s2), power per kilo, air drag, brakes (m/s2), deepest lean (radians)
    float top() const { return cbrtf(power/drag); }
};
const std::vector<BikeSpec>& bikeList();
struct Who { std::string name; float skill, anger; int weapon; float3 paint, suit, trim; };                 // the people in the race: 0 is the player, the last one is the police
const std::vector<Who>& riderList(); inline int COP(){ return int(riderList().size())-1; }
struct CarSpec { std::string id; float len, wid, high; int share, where; }; const std::vector<CarSpec>& carList(); int carsOn(const TrackDef&d);             // traffic, and how much of it; share = how often it appears, where = on which kinds of road (1 coast, 2 desert, 4 mountains, 8 city)

enum { RIDING, FALL, LIE, RUN, MOUNT, AWAY };                      // what a rider is doing; AWAY = not here yet (police)
enum { FIST, BAT, CHAIN, BATON };                                  // in the hand
struct Body {                    // one bike and its rider: plain data, so a ride can be saved and played back
    float x=0,z=0,y=0;           // where the tyres touch the ground
    float yaw=0,lean=0,pitch=0,speed=0,steer=0,wheel=0,throttle=0,brake=0;
    float grade=0,vy=0;          // slope under the wheels, suspension
    float s=0,d=0,prog=0;        // metres round the lap, metres right of the centre line, metres ridden since the start line
    float rpm=0,off=0,stuck=0,shake=0;
    float lapT0=0,last=0,best=0,done=0;                     // race clock when this lap began, last lap, best lap, finishing time (0 = still racing)
    float hp=1,wob=0,shove=0,cool=0,sore=0,safe=0;          // strength left, wobble after a blow, sideways push (m/s), pause before the next blow, fresh pain, seconds nobody can hurt him
    float actT=0,stateT=0,lat=0;                            // seconds into the blow, seconds in this state, speed across the road
    float bvx=0,bvz=0,bspin=0,tip=1;                        // the bike sliding along on its own
    float fx=0,fz=0,fyaw=0,frun=0,fph=0;                    // the rider on foot: place, direction, speed, stride
    int32_t hint=-1,gear=1,lap=0,bike=0,sect=0,place=1;     // sect = which third of the lap
    int32_t who=0,state=0,act=0,side=1,weapon=0,falls=0,kos=0,air=0,landed=0;      // landed = this blow has already hit somebody; act: 0 nothing, 1 punch or swing, 2 kick; side: -1 left, 1 right; kos = riders he has knocked off
};
struct Doll { float3 p[15], q[15]; float quiet=0; };       // a falling rider: joints now and one step ago. pelvis, neck, head, shoulders l r, elbows, wrists, hips, knees, ankles
struct Car { float x=0,y=0,z=0,yaw=0,s=0,d=0,v=0,want=0,brake=0,stop=0,wheel=0,grade=0,roll=0,hurt=0; int32_t model=0,tint=0,way=1,hint=-1; };
struct Mind { float lane=0,habit=0,rest=2,mood=0,late=0,gap=0; int grudge=-1; };
struct Event { int kind, rider; float power; int by=-1; };          // things to hear and see
enum { HIT_RAIL=1, RESET, LAP, SPLIT, FINISH, COUNT, GO, SWING, BLOW, GRAB, FELL, HIT_CAR, CLIP, BACK, SIREN, BUSTED, BUMP, HORN, LAND };      // for LAP, SPLIT and FINISH power is a time in seconds

struct Race {
    const Track*trk=nullptr; std::vector<Body> b; std::vector<Doll> doll; std::vector<Car> car; std::vector<Mind> mind; std::vector<Event> events; float t=0, clock=0; int laps=2; uint32_t seed=1, tick=0;      // clock < 0: the lamps are still red
    bool help=false, busted=false; float copAt=0, copT=0, slow=0, caught=0;            // help = the bike brakes for bends by itself
    void start(const Track&t,int riders,float wait=0,int cars=0,uint32_t seed=1);
    void step(const Input&player);
    Input autopilot(int i,float lane,float vmax,float keen=.97f) const;      // lane > 50 means: use the racing line; keen = how close to the limit
    void place(Body&k,float s,float d,float speed) const; float3 focus(int i) const;
    float gap(float a,float b) const { float g=a-b, L=trk->len; if(g>L/2) g-=L; if(g<-L/2) g+=L; return g; }      // how far a is ahead of b round the lap
    void fall(int i,int by,float3 push,float keepBike=.72f,float keepRider=.78f); bool strike(int i,int kind);
    Input rival(int i);                                                // what the computer would do with this bike: also used when it plays for us
    void write(FILE*f,const std::vector<Event>&ev) const; bool read(FILE*f);              // one moment of the race, to and from disk
private:
    float rnd(){ seed^=seed<<13; seed^=seed>>17; seed^=seed<<5; return float(seed>>8)/16777216.f; }
    void move(int i,Input in); void tumble(int i); void count(int i,float s); void rank(); void fights(); void contact(); void traffic(); void police(); void dollStep(int i,bool pull); void stand(Body&k,float crouch,float3*out) const; void seated(const Body&k,float3*out) const;
};
