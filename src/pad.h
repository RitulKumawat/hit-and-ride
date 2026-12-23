// Game controllers: Xbox (and everything that behaves like one), DualShock 4 and DualSense, by cable or Bluetooth. win/pad.cpp and src/pad.mm do the talking.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include "feel.h"
enum PadKind { NO_PAD, XBOX, DUALSHOCK, DUALSENSE };
enum PadButton : uint32_t { PAD_A=1, PAD_B=2, PAD_X=4, PAD_Y=8, PAD_L1=16, PAD_R1=32, PAD_BACK=64, PAD_START=128, PAD_UP=256, PAD_DOWN=512, PAD_LEFT=1024, PAD_RIGHT=2048 };      // on a PlayStation controller A B X Y are cross, circle, square, triangle
struct PadState { int kind=NO_PAD; float x=0,y=0,l2=0,r2=0; uint32_t down=0; };          // left stick: right and up are positive; the two triggers 0..1
void padStart(); void padStop(); PadState padRead();          // all controllers together; kind = the one that was used last
void padShake(float big,float small);                         // 0..1, for controllers with motors: Xbox and DualShock 4
void padFeel(const Hands&f,const std::vector<Thump>&blows,float shifted);      // for a DualSense: touch, triggers, light

// a controller speaks to the game as if somebody pressed keys; only the steering, the throttle and the brake are finer than that. here = our window is in front
template<class Game,class Keys> void padToKeys(Game&G,Keys&k,double now,bool here){
    enum { LEFT=123, RIGHT=124, DOWN=125, UP=126, ENTER=36, ESC=53, HIT=49, KICK=7, NITRO=45, VIEW=8, BACK=15, AGAIN=9 };          // the Mac's key numbers, see game.h
    static uint32_t was=0; static double again=0; static bool held=false; const PadState p=here?padRead():PadState{}; if(p.down||fabsf(p.x)>.3f||fabsf(p.y)>.5f||p.l2>.2f||p.r2>.2f) if(p.kind) k.pad=p.kind;
    const uint32_t hit=p.down&~was; was=p.down; const bool ride=G.page==Game::RIDE; auto key=[&](uint32_t b,int c){ if(hit&b) k.pressed.push_back(c); };
    k.steer=ride?std::clamp(p.x+(p.down&PAD_RIGHT?1.f:0.f)-(p.down&PAD_LEFT?1.f:0.f),-1.f,1.f):0; k.gas=ride?p.r2:0; k.brake=ride?p.l2:0; const float power=std::clamp(G.setting("haptic",3),0.f,4.f)*.333f; padShake(std::min(1.f,G.shake[0]*power),std::min(1.f,G.shake[1]*power));
    if(ride){ key(PAD_X|PAD_R1,HIT); key(PAD_B|PAD_L1,KICK); key(PAD_A,NITRO); key(PAD_Y,VIEW); key(PAD_BACK,BACK); key(PAD_START,ESC); held=true; again=now+.38; return; }
    key(PAD_A,ENTER); key(PAD_Y,AGAIN); key(PAD_B,ESC); if(G.page==Game::PAUSED) key(PAD_START,ESC); else if(G.page==Game::HOME) key(PAD_START,ENTER); if(G.typing&&hit&PAD_X) k.typed+=char(8);
    const int to=p.down&PAD_LEFT||p.x<-.55f?LEFT:p.down&PAD_RIGHT||p.x>.55f?RIGHT:p.down&PAD_UP||p.y>.55f?UP:p.down&PAD_DOWN||p.y<-.55f?DOWN:-1; if(to<0) held=false; else if(!held||now>again){ k.pressed.push_back(to); again=now+(held?.15:.38); held=true; } }          // held: a stick kept to one side walks on through the menu
template<class Game> void padToHands(Game&G,float dt,bool here){ Hands h=G.feel(dt); if(!here){ h.on=false; h.slide=0; G.thumps.clear(); } padFeel(h,G.thumps,G.shifted); G.thumps.clear(); }
