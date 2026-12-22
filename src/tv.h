// After the race: its best moments once more, filmed like a sports broadcast. The cameras know beforehand where a crash will end, because they have seen the recording.
#pragma once
#include "camera.h"
#include "ride.h"
#include <memory>
#include <atomic>
struct Moment { int f=0, kind=0, who=0, by=-1; float worth=0, clock=0; std::string text; };          // f = which picture of the recording (60 a second); who = the one it happened to
struct Take { Moment m; int from=0, to=0, cam=0; float side=1; float3 post=v3(0,0,0); };             // one moment, one camera; post = where a camera on a tripod stands
enum { TV_FRONT, TV_POST, TV_SIDE, TV_HIGH, TV_LINE, TV_NEXT };          // TV_NEXT = like TV_FRONT, but in the next lane: for crashes into a car, which would otherwise be where the camera is
struct Reel {
    std::vector<Take> takes; Race view; int k=-1; bool fresh=false; std::atomic<int> state{0};       // state: 0 nothing, 1 being cut in the background, 2 ready
    void cut(std::shared_ptr<Tape> t,std::shared_ptr<World> w,int most,bool now=false);              // finds the moments and places the cameras
    void show(int take); bool step(float dt,std::vector<Event>&heard);                               // true when another take has begun
    float left() const, pace() const, since() const; Camera camera(float dt); void clear();
private:
    std::shared_ptr<Tape> tape; std::unique_ptr<RideReader> rd; std::shared_ptr<World> world; const Track*trk=nullptr; Race a,b; int f=0; float u=0; float3 eye,vel,aim,mark,drift; float fov=40; bool snap=true; std::atomic<int> job{0};
};
