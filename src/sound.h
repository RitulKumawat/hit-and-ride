// Everything the player hears: engines, wind, tyres, crashes, surroundings, music. Calculated 48,000 times a second.
#pragma once
#include "dsp.h"
#include "music.h"
#include "race.h"
#include <atomic>
#include <memory>

// An engine is a row of small explosions pushed through pipes. Which bike you hear depends mostly on when each cylinder fires.
struct EngineSpec { int cyl; float fire[4]; float idle,redline; float pipe,muffler,bark,howl,whine,depth; };      // firing moments (0..1 of two turns), revs a minute, metres of pipe, tone
const EngineSpec& engineSpec(int bike);

struct Engine {
    void set(int bike,uint32_t seed); float tick(float revs,float gas);      // revs a minute, how far the throttle is open (0..1)
private:
    EngineSpec e{}; snd::Dice r{1}; double turn=0; float strength[4]={1,1,1,1}, hot[4]={}, pop=0, load=0, out1=0; int last[4]={-1,-1,-1,-1};
    snd::Delay head[4]={snd::Delay(1024),snd::Delay(1024),snd::Delay(1024),snd::Delay(1024)}, tail{2048}, box[3]={snd::Delay(1024),snd::Delay(1024),snd::Delay(1024)}, air{1024};
    snd::Low1 hl[4],tl,bl[3],soft,gust,al; snd::Filter body,intake,edge; snd::High1 dc{28}; snd::Low1 smooth{9000};
};

struct Heard { float revs=0,gas=0,gain=0,pan=0,far=0; int bike=0; };          // one engine as heard from the camera
struct Scene {                                                               // what the picture tells the sound, 60 times a second
    Heard bike[6]; struct Pass { float gain=0,pan=0,rate=1,size=0; } car[3]; float siren=0,sirenPan=0,sirenRate=1;      // cars and the police, rate = pitch change because they move
    float wind=0,gravel=0,skid=0,roll=0,sea=0,hum=0,insects=0,rain=0,scrape=0,world=1,music=1,muffle=0; };
struct Sound {
    enum { HIT=1, CLUNK, THUD, PUNCH, BEEP, GO, CLICK, CHIME, WHOOSH, HORN, SIREN, CLUB, CHAINHIT, CRASH, SWISH, PICK, BLAST };
    void start(); void stop();                                                // live through the loudspeakers
    void render(float*l,float*r,float*fxL,float*fxR,int n);                   // the next n samples; fx = the same without music
    void listen(const Race&g,simd_float3 eye,simd_float3 at,float dt,float world,float muffle,float music,bool cut,int only=-1);      // where the ear is, how loud the world is, how far away the music sounds; only = every other engine is off
    void play(int what,float power=1,float pan=0); void song(std::shared_ptr<Tune> t); void rewind(){ back=true; }
    std::atomic<float> musicOn{1}, fxOn{1}, beat{0};
private:
    void*live=nullptr; Scene slot[4]; std::atomic<int> newest{0}; struct Shot{ int what; float power,pan; int age; uint32_t seed; }; Shot queue[32]; std::atomic<uint32_t> put{0}; uint32_t got=0; std::vector<Shot> playing;
    std::atomic<std::shared_ptr<Tune>*> coming{nullptr}; std::shared_ptr<Tune> tune,old; std::atomic<bool> back{false}; int at=0; float fade=0;
    Engine eng[6]; Heard ear[6]; bool have[6]={}; Scene s; snd::Dice r{7}; snd::Filter wind1,wind2,gravel1,gravel2,sea1,skid1,skid2,mufL,mufR,ins,rain1,rain2; float dropE=0; snd::Low1 gusts{.7f},waves{.13f},roll1{260},farL[6]; float gustV=0,waveV=0,phIns=0,limit=1; snd::Hall room{.55f,.9f,4200}; std::vector<float> lastDist,cutT; std::vector<int> lastGear; int who[6]={-1,-1,-1,-1,-1,-1}, cwho[3]={-1,-1,-1}; std::vector<float> lastCar; float lastCop=-1; Scene::Pass carS[3]; snd::Filter tyre[3],hum_[3],scr1,scr2,scr3; float carPh[3]={},sirPh=0,sirLfo=0,scrE=0; simd_float3 lastEye{}; bool ready=false; float musG=0,worG=0;
    float oneShot(Shot&h);
};
