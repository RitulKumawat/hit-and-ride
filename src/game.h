// What the player sees and does: loading, home screen, riding, pause. The window and the recorder both drive this.
#pragma once
#include "camera.h"
#include "sound.h"
#include "effects.h"
#include <atomic>
#include <set>
#define GAME_NAME_1 "KNUCKLE"
#define GAME_NAME_2 "MILE"
struct Keys { std::set<int> down; std::vector<int> pressed; float2 mouse=simd_make_float2(-1,-1); bool click=false; };      // key numbers are the Mac's own; mouse in menu units
enum { K_LEFT=123, K_RIGHT=124, K_DOWN=125, K_UP=126, K_ENTER=36, K_ESC=53, K_SPACE=49, K_R=15, K_C=8, K_M=46 };
struct Save { std::string file; std::map<std::string,float> n; void load(const std::string&f); void store(); };          // best laps and settings
struct Game {
    enum Page { LOADING, HOME, RIDE, PAUSED, RESULT };
    Renderer&R; std::string root; bool wait=false, demo=false, quit=false;      // wait = build worlds without a background thread (recorder); demo = the computer rides
    Page page=LOADING; Race race; Save save; Sound sound; std::function<void(const Event*,int)> onStep;      // onStep: called 60 times for every second of racing, to save the ride
    int cam=CHASE, first=-1; float t=0, pageT=0;                // first = the track to open with
    Game(Renderer&r,const std::string&rt):R(r),root(rt){}
    void start(); void jump(float s){ race.clock=std::max(race.clock,0.f); Body&b=race.b[0]; b.prog=s; b.lap=int(s/R.w->trk.len); b.sect=std::clamp(int((s/R.w->trk.len-b.lap)*3),0,2); b.gear=4; race.place(b,s,0,40); cut=true; }      // for tests and filming
    void update(float dt,const Keys&k); void draw(id<MTLTexture> out,id<MTLCommandBuffer> cb);
private:
    CamRig rig; Camera shot; std::vector<Look> looks; bool cut=true; float acc=0, wipe=-1, dim=1; int pick=0, loaded=-1, asked=-1, item=0, lastShot=-1, steps=0, told=0; float toastT=0, deltaT=0, delta=0, split[2]={0,0}, best0=0; bool haveDelta=false, record=false; std::string toast; std::vector<float> lapList; std::vector<Sprite> glow; Show show; std::vector<Light> lamps; std::function<void()> then; float2 mouse; bool click=false, hot=false;
    std::shared_ptr<World> next; std::atomic<bool> ready{false}; std::atomic<float> prog{0}; std::atomic<const char*> step{""};
    void ask(int track,bool models=false); void go(std::function<void()> f); void attract(); void ride(); void homePage(const Keys&k,float dt); void drawHome(UI&u); void drawLoading(UI&u); void drawHud(UI&u); void drawPause(UI&u); void drawWipe(UI&u); void drawSong(UI&u,float x,float y,float a); void drawResult(UI&u); void drawMap(UI&u,float cx,float cy,float r); void say(const std::string&s,float secs=2.4f){ toast=s; toastT=secs; } void happened(const Event&e); void startLamps(); bool over(float x,float y,float w,float h);
};
