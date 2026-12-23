// What the player sees and does: loading, home screen, riding, pause, result. The window and the recorder both drive this. The dials are drawn in hud.mm.
#pragma once
#include "camera.h"
#include "tv.h"
#include "sound.h"
#include "feel.h"
#include "effects.h"
#include "person.h"
#include <atomic>
#include <set>
#include "name.h"
struct Keys { std::set<int> down; std::vector<int> pressed; float2 mouse=simd_make_float2(-1,-1); bool click=false; std::string typed; float steer=0, gas=0, brake=0; int pad=0; };      // typed = letters for a name, 8 = delete; steer, gas, brake, pad: from a controller; pad = what was used last: 0 keyboard, 1 Xbox, 2 DualShock 4, 3 DualSense. Key numbers are the Mac's own; mouse in menu units
enum { K_LEFT=123, K_RIGHT=124, K_DOWN=125, K_UP=126, K_ENTER=36, K_ESC=53, K_SPACE=49, K_R=15, K_C=8, K_M=46, K_X=7, K_J=38, K_K=40, K_V=9, K_N=45, K_Z=6 };
struct Save { std::string file; std::map<std::string,float> n; std::map<std::string,std::string> s; void load(const std::string&f); void store(); float get(const std::string&k,float d=0) const { auto i=n.find(k); return i==n.end()?d:i->second; } };          // best laps and settings
std::map<std::string,float> countRides(const std::string&folder); std::map<std::string,float> countRides(const std::vector<std::string>&files);
struct Game {
    enum Page { LOADING, HOME, SHED, RIDE, PAUSED, RESULT }; enum { ME, COMPUTER, PERSON };
    Renderer&R; std::string root, home; float keepRides=1; bool wait=false, quit=false; int demo=ME;      // home = where save.txt and rides live; keepRides = what the setting starts with (an installed game does not fill the disk); wait = build worlds without a background thread (recorder); demo = who rides our bike
    Page page=LOADING; Race race; Save save; Sound sound; std::function<void(const std::vector<Event>&)> onStep;             // onStep: called 60 times for every second of racing, to save the ride, with what has happened since the last call
    float spot=-1; bool spotBack=false;                                         // tests: another place for the bike page
    std::function<bool(Race&)> replay;                                          // a saved ride instead of a live one: fills in the next 1/60 s
    Reel tv; bool tvFull=false; bool reel(const std::string&file,int most);       // the replay after the race; reel() = only that, from a saved ride (filming)
    bool taping() const { return page==RIDE||page==PAUSED||tail>0; }             // the ride is still being written down, a few seconds longer than the race
    bool plain=false;       // no writing at all (filming)
    Hands feel(float dt); std::vector<Thump> thumps; float shifted=9;              // for a DualSense: what the hands feel now, blows since the last picture, seconds since the last change of gear
    float shake[2]={0,0}; int pad=0;                                             // how hard a controller should shake: the heavy motor, the light one; pad = whose buttons the writing on the screen names
    enum Panel { NOTHING, SETTINGS, STATS, LEAVE }; int panel=NOTHING;            // what lies over the home page (LEAVE: also over the pause page)
    bool typing=false, roam=false; std::string myName="RITUL", myNumber="11";    // typing = letters are a name, not commands; roam = free ride instead of a race
    void close(); float setting(const char*k,float d) const { return save.get(k,d); }          // close = the window goes away
    int cam=CHASE, shown=CHASE, first=-1, bike=-1, colour=-1; float t=0, pageT=0; uint32_t seed=0;               // first = the track to open with; bike = the one the player rides, colour = paint it (tests); seed 0 = a different race every time
    Game(Renderer&r,const std::string&rt):R(r),root(rt),home(rt){}
    void start(); void jump(float s); void showRide(std::function<bool(Race&)> f,int laps,int paint){ ride(); replay=f; race.laps=laps?laps:race.laps; const Paint&p=paintList()[std::clamp(paint,0,int(paintList().size())-1)]; looks[0]={p.paint,p.suit,p.trim}; }      // for tests and filming
    void resume(){ cut=true; }                                                  // some pictures were left out
    int paintNow(int b);                                                        // the colour of a bike
    void update(float dt,const Keys&k); void draw(id<MTLTexture> out,id<MTLCommandBuffer> cb);
private:
    Race was, view; std::shared_ptr<Tape> tape; int tail=0; float tvT=9;          // the race one step ago, the moment between two steps that is on the screen, the recording
    bool onTv() const { return page==RESULT&&tv.k>=0; } const Race& seen() const { return onTv()?tv.view:page==SHED?race:view; }
    CamRig rig; Camera shot; std::vector<Look> looks; bool cut=true; float acc=0, wipe=-1, dim=1, slowT=0; int pick=0, loaded=-1, asked=-1, item=0, lastShot=-1, steps=0; std::vector<Event> unsaved; bool wantHit=false, wantKick=false, wantReset=false, wantNitro=false; float toastT=0, toastLen=1, deltaT=0, delta=0, split[2]={0,0}, best0=0; bool haveDelta=false, record=false, loud=false; std::string toast; std::vector<float> lapList; std::vector<Sprite> glow; Show show; std::vector<Light> lamps; std::function<void()> then; float2 mouse; bool click=false, hot=false; Person person;
    // the bikes in a queue: which one is wanted (counts on and on), how far the queue has rolled, engine, bars that glide
    int want=0; float rolled=0, revs=0, blip=0, since=9, bar[6]={}; std::vector<Look> shedLooks;
    std::shared_ptr<World> next; std::atomic<bool> ready{false}; std::atomic<float> prog{0}; std::atomic<const char*> step{""};
    // for the dials: values that glide, how long a number has been new
    float bustAt=0, hpMe=1, hpYou=1, placeT=9, lostT=0, wrongT=0, bendT=0, copGap=999, faced=0; int foe=-1, placeWas=0, bend=0, cop=0; bool hard=false;
    void ask(int track,bool models=false); void go(std::function<void()> f); void attract(float from=-1); void ride(); void homePage(const Keys&k,float dt); void shed(); void shedPage(const Keys&k,float dt,bool busy); void shedLamps(float3 at,float yaw); void dress(); void happened(const Event&e); void hear(const Race&g,const Event&e); void watch(float dt); void startLamps(const Race&g); bool over(float x,float y,float w,float h); void setHelp(bool on); void setCam(int c); int vehicles() const; void open(int p); void panelKeys(const Keys&k); void menuBar(int n); void change(int row,int dir); void rename(); void spell(const Keys&k); void tally(const char*k,float v=1); void gone(); struct Option{ const char*name; std::string value; const char*note; }; std::vector<Option> options() const; void drawBar(UI&u,float in); void drawSettings(UI&u); void drawStats(UI&u); void drawLeave(UI&u); bool top=false, behind=false, closed=false; int nav=0, row=0, gearWas=1; std::vector<float> carWas; std::string draft; int caret=0;
    void say(const std::string&s,float secs=2.4f,bool big=false){ toast=s; toastT=toastLen=secs; loud=big; } bool ours() const { return page==RIDE||page==PAUSED; } int field() const { return std::min(int(race.b.size()),COP()); }
    bool onScreen(float3 p,float W,float2&at,float&far) const;                  // where a point of the world is on the page
    void drawHome(UI&u); void drawShed(UI&u); void drawLoading(UI&u); void drawHud(UI&u); void drawTags(UI&u); void drawList(UI&u,float a); void drawFight(UI&u,float a); void drawAhead(UI&u); void drawKeys(UI&u,float a); void drawPause(UI&u); void drawWipe(UI&u); void drawSong(UI&u,float x,float y,float a); void drawResult(UI&u); void drawTv(UI&u); void drawMap(UI&u,float cx,float cy,float r); void drawToast(UI&u);
};
