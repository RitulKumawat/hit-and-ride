// Controllers. The first half, what a PlayStation controller says and understands, is the author's Windows version unchanged; the second half is how Linux reaches it.
#include "pad.h"
#ifdef __ANDROID__
#include "../android/android.h"
#endif
#include <SDL3/SDL.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <sys/eventfd.h>
#include <time.h>
#include <unistd.h>
#include <atomic>
#include <map>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
static float stick(float x,float y,float&oy){ const float l=sqrtf(x*x+y*y), dead=.11f; if(l<=dead){ oy=0; return 0; } const float k=powf(std::min(1.f,(l-dead)/(.97f-dead)),1.30f)/l; oy=y*k; return x*k; }          // a little play in the middle, and fine near it
static float trigger(float v){ return std::clamp((v-.04f)/.92f,0.f,1.f); }

// ================================================================ what a PlayStation controller says
// The first bytes differ with the model and with cable or Bluetooth; after them come sticks, triggers and buttons in one of two orders.
bool padParse(int kind,const uint8_t*r,int n,PadState&o){
    const uint8_t*p=nullptr; bool late=false; if(n<10) return false;          // late = the triggers come before the buttons (DualSense by cable, which always sends 64 bytes, or its long report over Bluetooth)
    if(r[0]==0x01){ p=r+1; late=kind==DUALSENSE&&n==64; } else if(kind==DUALSHOCK&&r[0]>=0x11&&r[0]<=0x19&&n>=13) p=r+3; else if(kind==DUALSENSE&&r[0]==0x31&&n>=13){ p=r+2; late=true; } if(!p) return false;
    const uint8_t face=late?p[7]:p[4], side=late?p[8]:p[5], l=late?p[4]:p[7], q=late?p[5]:p[8]; o.kind=kind; o.x=stick((p[0]-127.5f)/127.5f,(127.5f-p[1])/127.5f,o.y); o.l2=trigger(l/255.f); o.r2=trigger(q/255.f); uint32_t d=0;
    if(face&0x20) d|=PAD_A; if(face&0x40) d|=PAD_B; if(face&0x10) d|=PAD_X; if(face&0x80) d|=PAD_Y; if(side&1) d|=PAD_L1; if(side&2) d|=PAD_R1; if(side&0x10) d|=PAD_BACK; if(side&0x20) d|=PAD_START;
    static const uint32_t WAY[9]={PAD_UP,PAD_UP|PAD_RIGHT,PAD_RIGHT,PAD_RIGHT|PAD_DOWN,PAD_DOWN,PAD_DOWN|PAD_LEFT,PAD_LEFT,PAD_LEFT|PAD_UP,0}; d|=WAY[std::min(face&15,8)]; o.down=d; return true; }
static uint32_t crc(const uint8_t*p,int n){ uint32_t c=~0u; auto eat=[&](uint8_t b){ c^=b; for(int i=0;i<8;i++) c=c>>1^(0xEDB88320u&(0u-(c&1))); }; eat(0xA2); for(int i=0;i<n;i++) eat(p[i]); return ~c; }          // over Bluetooth every order carries a checksum
int padReport(int kind,bool wireless,float big,float small,int count,uint8_t*o){
    const uint8_t b=uint8_t(std::clamp(big,0.f,1.f)*255), s=uint8_t(std::clamp(small,0.f,1.f)*255); memset(o,0,78); if(!wireless){ if(kind==DUALSHOCK){ o[0]=0x05; o[1]=0x01; o[4]=s; o[5]=b; return 32; } o[0]=0x02; o[1]=0x03; o[3]=s; o[4]=b; return 48; }
    if(kind==DUALSHOCK){ o[0]=0x11; o[1]=0xC0; o[3]=0x01; o[6]=s; o[7]=b; } else { o[0]=0x31; o[1]=uint8_t((count&15)<<4); o[2]=0x10; o[3]=0x03; o[5]=s; o[6]=b; } const uint32_t c=crc(o,74); memcpy(o+74,&c,4); return 78; }

// The wireless DualSense takes touch as sound: 3000 numbers a second for each hand, 32 of each in a packet. Found out by Sdore, see CREDITS.md
static constexpr uint8_t BUFFER=32;          // how much the controller keeps in hand before it plays. Measured with its own motion sensor: 255 = 200 ms late, 64 = 75, 32 = 42, 16 = 25 with gaps, 2 = silence
int padTouch(const float*l,const float*r,uint8_t count,uint8_t seq,uint8_t*o){
    memset(o,0,142); o[0]=0x32; o[1]=uint8_t(seq<<4); o[2]=0x11|0x80; o[3]=7; o[4]=0xFE; o[9]=BUFFER; o[10]=count; o[11]=0x12|0x80; o[12]=64; for(int i=0;i<32;i++){ o[13+i*2]=uint8_t(int8_t(std::clamp(l[i],-1.f,1.f)*127)); o[14+i*2]=uint8_t(int8_t(std::clamp(r[i],-1.f,1.f)*127)); } const uint32_t c=crc(o,138); memcpy(o+138,&c,4); return 142; }
int padState(int kind,bool wireless,int count,const Triggers&t,uint32_t light,float big,float small,bool first,uint8_t*o){
    const bool motors=big>0||small>0; const uint8_t R=uint8_t(light>>16),G=uint8_t(light>>8),B=uint8_t(light); int n=padReport(kind,wireless,big,small,count,o); uint8_t*p=o+(wireless?3:1);
    if(kind==DUALSHOCK){ p[0]|=0x02; p[5]=R; p[6]=G; p[7]=B; } else { p[0]=uint8_t(0x0C|(motors?0x03:0)); p[1]=0x04; memcpy(p+10,t.r,11); memcpy(p+21,t.l,11); if(first){ p[38]=0x02; p[41]=0x02; } p[44]=R; p[45]=G; p[46]=B; }
    if(wireless){ const uint32_t c=crc(o,74); memcpy(o+74,&c,4); } return n; }

// ================================================================ listening to a PlayStation controller, in a thread of its own. It is spoken to directly (/dev/hidraw*), because no other way knows about touch
static std::mutex lock_; static PadState sony_, other_; static double sonyAt=-9, otherAt=-9; static std::atomic<bool> live{false}, direct_{false}; static std::atomic<float> big_{0}, small_{0}; static std::thread ear; static int wake=-1; static int16_t accel_[3]; static bool moved_=false;
static std::mutex feelLock; static Hands feel_; static std::vector<Thump> blows_; static float shifted_=9; static double feltAt=-9;
static double clock_(){ timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return double(t.tv_sec)+double(t.tv_nsec)*1e-9; }
static bool loud(){ static const bool l=getenv("LOG")!=nullptr; return l; }
void padFeel(const Hands&f,const std::vector<Thump>&b,float shifted){ std::lock_guard<std::mutex> l(feelLock); feel_=f; shifted_=shifted; feltAt=clock_(); for(auto&t:b) if(blows_.size()<24) blows_.push_back(t); }
bool padMotion(int16_t*a){ std::lock_guard<std::mutex> l(lock_); memcpy(a,accel_,6); return moved_; }
// the next moments of touch; false: there is nothing to feel
static Touch touch_; static bool feeling(float*l,float*r,int n,float rate){ Hands f; { std::lock_guard<std::mutex> g(feelLock); if(clock_()-feltAt>.5){ blows_.clear(); f.on=false; f.strength=feel_.strength; } else f=feel_; if(f.strength>0) for(auto&t:blows_) touch_.hit(t); blows_.clear(); } touch_.render(f,l,r,n,rate); return f.strength>0&&(f.on||!touch_.quiet()); }
static bool find(PadLine&s){
    DIR*d=opendir("/dev"); if(!d) return false; static bool told=false; bool got=false; while(auto*e=got?nullptr:readdir(d)){ if(strncmp(e->d_name,"hidraw",6)) continue; const std::string sys=std::string("/sys/class/hidraw/")+e->d_name+"/device/uevent"; std::ifstream in(sys); std::string l; unsigned bus=0,vendor=0,product=0; while(std::getline(in,l)) if(sscanf(l.c_str(),"HID_ID=%x:%x:%x",&bus,&vendor,&product)==3) break;
        const int kind=vendor!=0x054C?0:product==0x05C4||product==0x09CC||product==0x0BA0?DUALSHOCK:product==0x0CE6||product==0x0DF2?DUALSENSE:0; if(!kind) continue; const int f=open((std::string("/dev/")+e->d_name).c_str(),O_RDWR|O_NONBLOCK|O_CLOEXEC);
        if(f<0){ if(!told){ told=true; fprintf(stderr,"controller: /dev/%s cannot be opened (%s). It steers, but the triggers and the touch in the grips stay off. The package steam-devices has the rule that allows it.\n",e->d_name,strerror(errno)); } continue; } s={f,kind,bus==5}; got=true; }          // bus 5 = Bluetooth
    closedir(d); return got; }
bool (*padFind)(PadLine&)=find;
// By cable the controller is also a sound card with four channels; the last two are the loudspeakers for the fingers
struct Grips { SDL_AudioStream*s=nullptr; bool works=false;
    static void SDLCALL feed(void*,SDL_AudioStream*s,int more,int){ static float L[1024],R[1024],m[4096]; for(int n=more/16;n>0;){ const int k=std::min(n,1024); feeling(L,R,k,48000); for(int i=0;i<k;i++){ m[i*4]=m[i*4+1]=0; m[i*4+2]=L[i]; m[i*4+3]=R[i]; } SDL_PutAudioStreamData(s,m,k*16); n-=k; } }
    void start(){ int n=0; SDL_AudioDeviceID*all=SDL_GetAudioPlaybackDevices(&n); for(int i=0;i<n&&!s;i++){ const char*name=SDL_GetAudioDeviceName(all[i]); SDL_AudioSpec own; if(!name||(!strstr(name,"DualSense")&&!strstr(name,"Wireless Controller"))||!SDL_GetAudioDeviceFormat(all[i],&own,nullptr)||own.channels<4) continue; const SDL_AudioSpec f={SDL_AUDIO_F32,4,48000}; s=SDL_OpenAudioDeviceStream(all[i],&f,feed,nullptr); } SDL_free(all); works=s&&SDL_ResumeAudioStreamDevice(s); if(loud()) fprintf(stderr,"controller: touch over the cable %s\n",works?"works":"is not there, using the motors"); }
    void end(){ if(s) SDL_DestroyAudioStream(s); s=nullptr; works=false; } };
static void listen(){
    PadLine s; Grips grips; uint8_t buf[128]; bool first=true; double look=-9, stated=-9, due=0; int count=0, form=-1; uint8_t seq=0, packet=0; Triggers t0; uint32_t light0=1; bool had=false; float m0=0,m1=0;
    auto lose=[&]{ grips.end(); close(s.file); s={}; direct_=false; if(loud()) fprintf(stderr,"controller: gone\n"); std::lock_guard<std::mutex> l(lock_); sony_={}; moved_=false; };
    auto send=[&](const uint8_t*r,int n){ const ssize_t k=write(s.file,r,size_t(n)); if(k<0&&errno!=EAGAIN&&errno!=EINTR&&loud()) fprintf(stderr,"controller: report %02x not taken (%s)\n",r[0],strerror(errno)); return k==n; };          // if the controller is slow, this news is simply left out
    while(live){ const double now=clock_(); if(s.file<0){ if(now-look>1.5){ look=now; if(padFind(s)){ direct_=true; first=true; stated=-9; form=-1; due=now; had=false; if(loud()) fprintf(stderr,"controller: %s, %s\n",s.kind==DUALSENSE?"DualSense":"DualShock 4",s.wireless?"Bluetooth":"cable"); if(s.kind==DUALSENSE&&!s.wireless) grips.start(); } } if(s.file<0){ pollfd w={wake,POLLIN,0}; poll(&w,1,200); continue; } }
        // triggers, light bar, motors: whenever something has changed
        if(now-stated>.024){ Hands f; float sh; { std::lock_guard<std::mutex> l(feelLock); f=feel_; sh=shifted_; if(now-feltAt>.5) f.on=false; } const Triggers t=s.kind==DUALSENSE?triggersFor(f,sh):Triggers{}; const bool motors=s.kind==DUALSHOCK||(!s.wireless&&!grips.works); const float k=motors?std::min(1.f,f.strength*1.34f):0, mb=big_*k, mw=small_*k; const uint32_t light=f.light?f.light:0x202020;
            if(first||memcmp(&t,&t0,sizeof t)||light!=light0||fabsf(mb-m0)>.02f||fabsf(mw-m1)>.02f||(mb==0&&mw==0&&(m0>0||m1>0))||now-stated>2){ uint8_t r[78]; const int n=padState(s.kind,s.wireless,count++,t,light,mb,mw,first,r); if(send(r,n)){ first=false; t0=t; light0=light; m0=mb; m1=mw; } stated=now; } }
        // touch over the air: a packet every 10.7 thousandths of a second
        if(s.kind==DUALSENSE&&s.wireless&&now>=due){ if(now-due>.05) due=now; due+=32/3000.; float l[32],r[32]; const bool some=feeling(l,r,32,3000); if(some||had){ uint8_t p[142]; const int n=padTouch(l,r,packet++,seq++&15,p); send(p,n); } had=some; }
        const double sleep=std::clamp(s.kind==DUALSENSE&&s.wireless?due-clock_():.02,.0002,.02); const timespec ts={0,long(sleep*1e9)}; pollfd w[2]={{s.file,POLLIN,0},{wake,POLLIN,0}}; if(ppoll(w,2,&ts,nullptr)<=0||!w[0].revents) continue;
        for(;;){ const ssize_t n=read(s.file,buf,sizeof buf); if(n<0&&(errno==EAGAIN||errno==EINTR)) break; if(n<=0){ lose(); break; } if(form!=buf[0]&&loud()) fprintf(stderr,"controller: report %02x, %zd bytes\n",buf[0],n); form=buf[0]; PadState o; if(padParse(s.kind,buf,int(n),o)){ std::lock_guard<std::mutex> l(lock_); sony_=o; if(s.kind==DUALSENSE&&(buf[0]==0x31||(buf[0]==1&&n==64))){ memcpy(accel_,buf+(buf[0]==0x31?23:22),6); moved_=true; } if(o.down||fabsf(o.x)>.2f||fabsf(o.y)>.2f||o.l2>.1f||o.r2>.1f) sonyAt=clock_(); } } }
    if(s.file>=0){ grips.end(); uint8_t r[78]; const int n=padState(s.kind,s.wireless,count++,Triggers{},0x101010,0,0,false,r); send(r,n); close(s.file); } }          // the triggers must not stay stiff when the game is gone

// ================================================================ every other controller, through SDL, in the window's thread. A PlayStation controller too, if it may not be spoken to directly
static std::map<SDL_JoystickID,SDL_Gamepad*> pads; static bool sdl_=false; static float shook[2]={}; static double shookAt=-9;
static PadState ask(SDL_Gamepad*g,SDL_GamepadType t){
    PadState o; o.kind=t==SDL_GAMEPAD_TYPE_PS5?DUALSENSE:t==SDL_GAMEPAD_TYPE_PS4||t==SDL_GAMEPAD_TYPE_PS3?DUALSHOCK:XBOX; auto ax=[&](SDL_GamepadAxis a){ return std::max(-1.f,SDL_GetGamepadAxis(g,a)/32767.f); }; o.x=stick(ax(SDL_GAMEPAD_AXIS_LEFTX),-ax(SDL_GAMEPAD_AXIS_LEFTY),o.y); o.l2=trigger(ax(SDL_GAMEPAD_AXIS_LEFT_TRIGGER)); o.r2=trigger(ax(SDL_GAMEPAD_AXIS_RIGHT_TRIGGER));
    static const struct{ SDL_GamepadButton b; uint32_t to; } M[]={{SDL_GAMEPAD_BUTTON_SOUTH,PAD_A},{SDL_GAMEPAD_BUTTON_EAST,PAD_B},{SDL_GAMEPAD_BUTTON_WEST,PAD_X},{SDL_GAMEPAD_BUTTON_NORTH,PAD_Y},{SDL_GAMEPAD_BUTTON_LEFT_SHOULDER,PAD_L1},{SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER,PAD_R1},{SDL_GAMEPAD_BUTTON_BACK,PAD_BACK},{SDL_GAMEPAD_BUTTON_START,PAD_START},{SDL_GAMEPAD_BUTTON_DPAD_UP,PAD_UP},{SDL_GAMEPAD_BUTTON_DPAD_DOWN,PAD_DOWN},{SDL_GAMEPAD_BUTTON_DPAD_LEFT,PAD_LEFT},{SDL_GAMEPAD_BUTTON_DPAD_RIGHT,PAD_RIGHT}}; for(auto&m:M) if(SDL_GetGamepadButton(g,m.b)) o.down|=m.to; return o; }
static void others(){          // who is there, what is pressed
    if(!sdl_) return; for(auto i=pads.begin();i!=pads.end();) if(!SDL_GamepadConnected(i->second)){ SDL_CloseGamepad(i->second); i=pads.erase(i); } else ++i; if(static double look=-9;clock_()-look>1){ look=clock_(); int n=0; SDL_JoystickID*all=SDL_GetGamepads(&n); for(int i=0;i<n;i++) if(!pads.count(all[i])) if(auto*g=SDL_OpenGamepad(all[i])){ pads[all[i]]=g; if(loud()) fprintf(stderr,"controller: %s, through SDL\n",SDL_GetGamepadName(g)); } SDL_free(all); }
    PadState q; double at=otherAt; for(auto&p:pads){ if(direct_&&SDL_GetGamepadVendor(p.second)==0x054C) continue; const PadState o=ask(p.second,SDL_GetGamepadType(p.second)); const bool used=o.down||fabsf(o.x)>.2f||fabsf(o.y)>.2f||o.l2>.1f||o.r2>.1f; if(used||!q.kind){ q=o; if(used) at=clock_(); } } std::lock_guard<std::mutex> l(lock_); other_=q; otherAt=at; }
void padStart(){ if(live||getenv("NOPAD")) return; for(auto*h:{SDL_HINT_JOYSTICK_HIDAPI_PS4,SDL_HINT_JOYSTICK_HIDAPI_PS5}) SDL_SetHint(h,"0"); sdl_=SDL_InitSubSystem(SDL_INIT_GAMEPAD); if(!sdl_) fprintf(stderr,"controllers: %s\n",SDL_GetError()); SDL_InitSubSystem(SDL_INIT_AUDIO); wake=eventfd(0,EFD_NONBLOCK|EFD_CLOEXEC); live=true; ear=std::thread(listen); }          // the hints: SDL must not talk to the PlayStation controllers as well
void padStop(){ if(!live) return; live=false; const uint64_t one=1; if(write(wake,&one,8)!=8) perror("controller"); ear.join(); close(wake); wake=-1; for(auto&p:pads){ SDL_RumbleGamepad(p.second,0,0,0); SDL_CloseGamepad(p.second); } pads.clear(); }
void padShake(float b,float s){ big_=b; small_=s; if(!live) return; const double now=clock_(); if(now-shookAt<.03||(fabsf(b-shook[0])<=.02f&&fabsf(s-shook[1])<=.02f&&!(b==0&&s==0&&(shook[0]>0||shook[1]>0))&&(now-shookAt<.5||(b==0&&s==0)))) return; shookAt=now; shook[0]=b; shook[1]=s; for(auto&p:pads) if(!direct_||SDL_GetGamepadVendor(p.second)!=0x054C) SDL_RumbleGamepad(p.second,Uint16(b*65535),Uint16(s*65535),1000); }          // said again twice a second, because SDL stops by itself after one
PadState padRead(){ others(); std::lock_guard<std::mutex> l(lock_); PadState o=sonyAt>otherAt?sony_:other_; const PadState&q=sonyAt>otherAt?other_:sony_; if(!o.kind) o.kind=q.kind; if(fabsf(q.x)>fabsf(o.x)) o.x=q.x; if(fabsf(q.y)>fabsf(o.y)) o.y=q.y; o.l2=std::max(o.l2,q.l2); o.r2=std::max(o.r2,q.r2); o.down|=q.down;
#ifdef __ANDROID__
    touchRead(o);
#endif
    return o; }
