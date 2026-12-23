#include "pad.h"
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <hidsdi.h>
#include <setupapi.h>
#include <xinput.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <propsys.h>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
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

// ================================================================ listening to them, in a thread of its own
struct Sony { HANDLE file=INVALID_HANDLE_VALUE; int kind=0, in=0, out=0; bool wireless=false; std::wstring path; };
static std::mutex lock_; static PadState sony_, xbox_; static double sonyAt=-9, xboxAt=-9; static std::atomic<bool> live{false}; static std::atomic<float> big_{0}, small_{0}; static std::thread ear; static HANDLE wake=nullptr; static int16_t accel_[3]; static bool moved_=false;
static std::mutex feelLock; static Hands feel_; static std::vector<Thump> blows_; static float shifted_=9; static double feltAt=-9;
static double clock_(){ static LARGE_INTEGER f={}; LARGE_INTEGER t; if(!f.QuadPart) QueryPerformanceFrequency(&f); QueryPerformanceCounter(&t); return double(t.QuadPart)/double(f.QuadPart); }
void padFeel(const Hands&f,const std::vector<Thump>&b,float shifted){ std::lock_guard<std::mutex> l(feelLock); feel_=f; shifted_=shifted; feltAt=clock_(); for(auto&t:b) if(blows_.size()<24) blows_.push_back(t); }
bool padMotion(int16_t*a){ std::lock_guard<std::mutex> l(lock_); memcpy(a,accel_,6); return moved_; }
// the next moments of touch; false: there is nothing to feel
static Touch touch_; static bool feeling(float*l,float*r,int n,float rate){ Hands f; { std::lock_guard<std::mutex> g(feelLock); if(clock_()-feltAt>.5){ blows_.clear(); f.on=false; f.strength=feel_.strength; } else f=feel_; if(f.strength>0) for(auto&t:blows_) touch_.hit(t); blows_.clear(); } touch_.render(f,l,r,n,rate); return f.strength>0&&(f.on||!touch_.quiet()); }
static bool find(Sony&s){
    GUID g; HidD_GetHidGuid(&g); HDEVINFO set=SetupDiGetClassDevsW(&g,nullptr,nullptr,DIGCF_PRESENT|DIGCF_DEVICEINTERFACE); if(set==INVALID_HANDLE_VALUE) return false; bool got=false; SP_DEVICE_INTERFACE_DATA d={}; d.cbSize=sizeof d;
    for(DWORD i=0;!got&&SetupDiEnumDeviceInterfaces(set,nullptr,&g,i,&d);i++){ DWORD n=0; SetupDiGetDeviceInterfaceDetailW(set,&d,nullptr,0,&n,nullptr); if(!n) continue; std::vector<uint8_t> m(n); auto*q=(SP_DEVICE_INTERFACE_DETAIL_DATA_W*)m.data(); q->cbSize=sizeof(SP_DEVICE_INTERFACE_DETAIL_DATA_W); if(!SetupDiGetDeviceInterfaceDetailW(set,&d,q,n,nullptr,nullptr)) continue;
        std::wstring p=q->DevicePath; for(auto&c:p) c=towlower(c); if(p.find(L"054c")==std::wstring::npos) continue;          // Sony
        HANDLE f=CreateFileW(q->DevicePath,GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,nullptr,OPEN_EXISTING,FILE_FLAG_OVERLAPPED,nullptr); if(f==INVALID_HANDLE_VALUE) continue; HIDD_ATTRIBUTES a={}; a.Size=sizeof a; PHIDP_PREPARSED_DATA pp=nullptr; HIDP_CAPS c={}; int kind=0;
        if(HidD_GetAttributes(f,&a)&&a.VendorID==0x054C) kind=a.ProductID==0x05C4||a.ProductID==0x09CC||a.ProductID==0x0BA0?DUALSHOCK:a.ProductID==0x0CE6||a.ProductID==0x0DF2?DUALSENSE:0; if(kind&&HidD_GetPreparsedData(f,&pp)){ HidP_GetCaps(pp,&c); HidD_FreePreparsedData(pp); }
        if(kind&&c.UsagePage==1&&(c.Usage==5||c.Usage==4)&&c.InputReportByteLength>=10){ s={f,kind,c.InputReportByteLength,c.OutputReportByteLength,c.InputReportByteLength!=64,q->DevicePath}; got=true; } else CloseHandle(f); }
    SetupDiDestroyDeviceInfoList(set); return got; }
// By cable the controller is also a sound card with four channels; the last two are the loudspeakers for the fingers
struct Grips { std::atomic<bool> stop{false}, works{false}; std::thread t;
    void start(){ stop=false; works=false; t=std::thread([this]{ CoInitializeEx(nullptr,COINIT_MULTITHREADED); run(); works=false; CoUninitialize(); }); } void end(){ if(t.joinable()){ stop=true; t.join(); } }
    void run(){
        static const GUID kEn={0xBCDE0395,0xE52F,0x467C,{0x8E,0x3D,0xC4,0x57,0x92,0x91,0x69,0x2E}}, iEn={0xA95664D2,0x9614,0x4F35,{0xA7,0x46,0xDE,0x8D,0xB6,0x36,0x17,0xE6}}, iCl={0x1CB9AD4C,0xDBFA,0x4C32,{0xB1,0x78,0xC2,0xF5,0x68,0xA7,0x03,0xB2}}, iRe={0xF294ACFC,0x3146,0x4483,{0xA7,0xBF,0xAD,0xDC,0xA7,0xC2,0x60,0xE2}}, FLOATS={3,0,0x10,{0x80,0,0,0xAA,0,0x38,0x9B,0x71}}; static const PROPERTYKEY NAME={{0xA45C254E,0xDF1C,0x4EFD,{0x80,0x20,0x67,0xD1,0x46,0xA8,0x50,0xE0}},14};
        IMMDeviceEnumerator*en=nullptr; IMMDeviceCollection*all=nullptr; IMMDevice*d=nullptr; IAudioClient*c=nullptr; IAudioRenderClient*r=nullptr; HANDLE ev=CreateEventW(nullptr,FALSE,FALSE,nullptr); UINT n=0; if(SUCCEEDED(CoCreateInstance(kEn,nullptr,CLSCTX_ALL,iEn,(void**)&en))&&SUCCEEDED(en->EnumAudioEndpoints(eRender,DEVICE_STATE_ACTIVE,&all))) all->GetCount(&n);
        for(UINT i=0;i<n&&!d;i++){ IMMDevice*q=nullptr; IPropertyStore*ps=nullptr; if(FAILED(all->Item(i,&q))) continue; PROPVARIANT v; PropVariantInit(&v); if(SUCCEEDED(q->OpenPropertyStore(STGM_READ,&ps))&&SUCCEEDED(ps->GetValue(NAME,&v))&&v.vt==VT_LPWSTR&&(wcsstr(v.pwszVal,L"DualSense")||wcsstr(v.pwszVal,L"Wireless Controller"))) d=q; PropVariantClear(&v); if(ps) ps->Release(); if(d!=q) q->Release(); }
        WAVEFORMATEXTENSIBLE f={}; f.Format.wFormatTag=0xFFFE; f.Format.nChannels=4; f.Format.nSamplesPerSec=48000; f.Format.wBitsPerSample=32; f.Format.nBlockAlign=16; f.Format.nAvgBytesPerSec=48000*16; f.Format.cbSize=22; f.Samples.wValidBitsPerSample=32; f.dwChannelMask=0x33; f.SubFormat=FLOATS; UINT32 room=0; WAVEFORMATEX*own=nullptr;
        if(d&&SUCCEEDED(d->Activate(iCl,CLSCTX_ALL,nullptr,(void**)&c))&&SUCCEEDED(c->GetMixFormat(&own))&&own->nChannels>=4&&SUCCEEDED(c->Initialize(AUDCLNT_SHAREMODE_SHARED,AUDCLNT_STREAMFLAGS_EVENTCALLBACK|0x80000000u,200000,0,&f.Format,nullptr))&&SUCCEEDED(c->SetEventHandle(ev))&&SUCCEEDED(c->GetBufferSize(&room))&&SUCCEEDED(c->GetService(iRe,(void**)&r))&&SUCCEEDED(c->Start())) works=true; if(getenv("LOG")){ fprintf(stderr,"controller: touch over the cable %s\n",works?"works":"is not there, using the motors"); fflush(stderr); }
        std::vector<float> L(4096),R(4096); while(works&&!stop){ if(WaitForSingleObject(ev,400)!=WAIT_OBJECT_0) break; UINT32 used=0; if(FAILED(c->GetCurrentPadding(&used))) break; const UINT32 m=std::min<UINT32>(room-used,4096); if(!m) continue; BYTE*p=nullptr; if(FAILED(r->GetBuffer(m,&p))) break; feeling(L.data(),R.data(),int(m),48000); float*q=(float*)p; for(UINT32 i=0;i<m;i++){ q[i*4]=q[i*4+1]=0; q[i*4+2]=L[i]; q[i*4+3]=R[i]; } if(FAILED(r->ReleaseBuffer(m,0))) break; }
        if(c&&works) c->Stop(); if(own) CoTaskMemFree(own); if(r) r->Release(); if(c) c->Release(); if(d) d->Release(); if(all) all->Release(); if(en) en->Release(); CloseHandle(ev); } };
typedef DWORD(WINAPI*XGet)(DWORD,XINPUT_STATE*); typedef DWORD(WINAPI*XSet)(DWORD,XINPUT_VIBRATION*); static XGet xget=nullptr; static XSet xset=nullptr; static std::atomic<int> xpad{-1};
// reports on their way out: nobody waits for them. If the controller is slow, the oldest news is simply left out
struct Outbox { struct Slot{ OVERLAPPED o={}; uint8_t b[600]; bool busy=false; } s[6]; bool told=false; Outbox(){ for(auto&x:s) x.o.hEvent=CreateEventW(nullptr,TRUE,FALSE,nullptr); } ~Outbox(){ for(auto&x:s) CloseHandle(x.o.hEvent); }
    bool send(const Sony&p,const uint8_t*r,int n){ for(auto&x:s){ DWORD k; if(x.busy&&(GetOverlappedResult(p.file,&x.o,&k,FALSE)||GetLastError()!=ERROR_IO_INCOMPLETE)) x.busy=false; if(x.busy) continue; memset(x.b,0,sizeof x.b); memcpy(x.b,r,size_t(n)); ResetEvent(x.o.hEvent); static bool exact=true; for(int go=0;go<2;go++){ const DWORD len=exact?DWORD(n):DWORD(std::clamp(p.out,n,600)); if(WriteFile(p.file,x.b,len,nullptr,&x.o)||GetLastError()==ERROR_IO_PENDING){ x.busy=true; if(!told&&getenv("LOG")){ told=true; fprintf(stderr,"controller: report %02x sent, %lu bytes\n",r[0],len); fflush(stderr); } return true; } if(!exact) break; exact=false; } return false; } return false; }          // some drivers want every report as long as the longest
    void flush(const Sony&p,DWORD ms){ for(auto&x:s) if(x.busy){ DWORD k; if(WaitForSingleObject(x.o.hEvent,ms)!=WAIT_OBJECT_0) CancelIoEx(p.file,&x.o); GetOverlappedResult(p.file,&x.o,&k,TRUE); x.busy=false; } } };
static void listen(){
    Sony s; Outbox out; Grips grips; std::vector<uint8_t> buf; OVERLAPPED ov={}; ov.hEvent=CreateEventW(nullptr,TRUE,FALSE,nullptr); HANDLE tick=CreateWaitableTimerExW(nullptr,nullptr,2,TIMER_ALL_ACCESS); if(!tick) tick=CreateWaitableTimerW(nullptr,FALSE,nullptr); SetThreadPriority(GetCurrentThread(),THREAD_PRIORITY_HIGHEST); bool asked=false, first=true; double look=-9, shook=-9, stated=-9, due=0; float b0=0,s0=0; int count=0, form=-1; uint8_t seq=0, packet=0; Triggers t0; uint32_t light0=1; bool had=false;
    auto lose=[&]{ grips.end(); out.flush(s,20); CancelIo(s.file); CloseHandle(s.file); s={}; asked=false; std::lock_guard<std::mutex> l(lock_); sony_={}; moved_=false; };
    while(live){ const double now=clock_(); if(s.file==INVALID_HANDLE_VALUE&&now-look>1.5){ look=now; if(find(s)){ buf.assign(size_t(s.in),0); HidD_SetNumInputBuffers(s.file,4); first=true; stated=-9; form=-1; due=now; if(getenv("LOG")){ fprintf(stderr,"controller: %s, %s, reports of %d and %d bytes\n",s.kind==DUALSENSE?"DualSense":"DualShock 4",s.wireless?"Bluetooth":"cable",s.in,s.out); fflush(stderr); } if(s.kind==DUALSENSE&&!s.wireless) grips.start(); } }
        // Xbox controllers have to be asked. Asking for one that is not there takes long, so that happens rarely
        if(xget){ XINPUT_STATE x; int k=xpad; if(k>=0){ if(xget(k,&x)!=ERROR_SUCCESS){ xpad=-1; std::lock_guard<std::mutex> l(lock_); xbox_={}; } else { const auto&g=x.Gamepad; PadState o; o.kind=XBOX; o.x=stick(g.sThumbLX/32767.f,g.sThumbLY/32767.f,o.y); o.l2=trigger(g.bLeftTrigger/255.f); o.r2=trigger(g.bRightTrigger/255.f); static const struct{ WORD w; uint32_t b; } M[]={{XINPUT_GAMEPAD_A,PAD_A},{XINPUT_GAMEPAD_B,PAD_B},{XINPUT_GAMEPAD_X,PAD_X},{XINPUT_GAMEPAD_Y,PAD_Y},{XINPUT_GAMEPAD_LEFT_SHOULDER,PAD_L1},{XINPUT_GAMEPAD_RIGHT_SHOULDER,PAD_R1},{XINPUT_GAMEPAD_BACK,PAD_BACK},{XINPUT_GAMEPAD_START,PAD_START},{XINPUT_GAMEPAD_DPAD_UP,PAD_UP},{XINPUT_GAMEPAD_DPAD_DOWN,PAD_DOWN},{XINPUT_GAMEPAD_DPAD_LEFT,PAD_LEFT},{XINPUT_GAMEPAD_DPAD_RIGHT,PAD_RIGHT}}; for(auto&m:M) if(g.wButtons&m.w) o.down|=m.b; std::lock_guard<std::mutex> l(lock_); xbox_=o; if(o.down||fabsf(o.x)>.2f||fabsf(o.y)>.2f||o.l2>.1f||o.r2>.1f) xboxAt=now; } }
            else { static double seek=-9; if(now-seek>2){ seek=now; for(int i=0;i<4&&xpad<0;i++) if(xget(DWORD(i),&x)==ERROR_SUCCESS) xpad=i; } } }
        const bool ps=sonyAt>xboxAt||xpad<0; const float b=big_, w=small_; if(xset&&xpad>=0&&now-shook>.03&&(fabsf(b-b0)>.02f||fabsf(w-s0)>.02f||(b==0&&w==0&&(b0>0||s0>0)))){ shook=now; b0=b; s0=w; XINPUT_VIBRATION v={WORD(ps?0:b*65535),WORD(ps?0:w*65535)}; xset(DWORD(int(xpad)),&v); }
        if(s.file==INVALID_HANDLE_VALUE){ WaitForSingleObject(wake,xpad>=0?6:200); continue; }
        // triggers, light bar, motors: whenever something has changed
        if(now-stated>.024){ Hands f; float sh; { std::lock_guard<std::mutex> l(feelLock); f=feel_; sh=shifted_; if(now-feltAt>.5) f.on=false; } const Triggers t=s.kind==DUALSENSE?triggersFor(f,sh):Triggers{}; const bool motors=s.kind==DUALSHOCK||(!s.wireless&&!grips.works); static float m0=0,m1=0; const float mb=motors&&ps?b*std::min(1.f,f.strength*1.34f):0, mw=motors&&ps?w*std::min(1.f,f.strength*1.34f):0; const uint32_t light=f.light?f.light:0x202020;
            if(first||memcmp(&t,&t0,sizeof t)||light!=light0||fabsf(mb-m0)>.02f||fabsf(mw-m1)>.02f||(mb==0&&mw==0&&(m0>0||m1>0))||now-stated>2){ uint8_t r[78]; const int n=padState(s.kind,s.wireless,count++,t,light,mb,mw,first,r); if(out.send(s,r,n)){ first=false; t0=t; light0=light; m0=mb; m1=mw; } stated=now; } }
        // touch over the air: a packet every 10.7 thousandths of a second
        if(s.kind==DUALSENSE&&s.wireless&&now>=due){ if(now-due>.05) due=now; due+=32/3000.; float l[32],r[32]; const bool some=feeling(l,r,32,3000); if(some||had){ uint8_t p[142]; const int n=padTouch(l,r,packet++,seq++&15,p); out.send(s,p,n); } had=some; }
        if(!asked){ ResetEvent(ov.hEvent); if(!ReadFile(s.file,buf.data(),DWORD(buf.size()),nullptr,&ov)&&GetLastError()!=ERROR_IO_PENDING){ lose(); continue; } asked=true; }
        const double sleep=std::clamp(s.kind==DUALSENSE&&s.wireless?due-clock_():.02,.0002,xpad>=0?.006:.02); LARGE_INTEGER rel; rel.QuadPart=-LONGLONG(sleep*1e7); SetWaitableTimer(tick,&rel,0,nullptr,nullptr,FALSE); HANDLE h[2]={ov.hEvent,tick}; if(WaitForMultipleObjects(2,h,FALSE,60)!=WAIT_OBJECT_0) continue; asked=false; DWORD n=0; if(!GetOverlappedResult(s.file,&ov,&n,FALSE)){ lose(); continue; }
        if(form!=buf[0]&&getenv("LOG")){ fprintf(stderr,"controller: report %02x, %lu bytes\n",buf[0],n); fflush(stderr); } form=buf[0]; PadState o; if(padParse(s.kind,buf.data(),int(n),o)){ std::lock_guard<std::mutex> l(lock_); sony_=o; if(s.kind==DUALSENSE&&(buf[0]==0x31||(buf[0]==1&&n==64))){ memcpy(accel_,buf.data()+(buf[0]==0x31?23:22),6); moved_=true; } if(o.down||fabsf(o.x)>.2f||fabsf(o.y)>.2f||o.l2>.1f||o.r2>.1f) sonyAt=now; } }
    if(s.file!=INVALID_HANDLE_VALUE){ grips.end(); out.flush(s,60); uint8_t r[78]; const int n=padState(s.kind,s.wireless,count++,Triggers{},0x101010,0,0,false,r); out.send(s,r,n); out.flush(s,120); if(asked){ DWORD k; CancelIo(s.file); GetOverlappedResult(s.file,&ov,&k,TRUE); } CloseHandle(s.file); } if(xset&&xpad>=0){ XINPUT_VIBRATION v={}; xset(DWORD(int(xpad)),&v); } CloseHandle(tick); }          // the triggers must not stay stiff when the game is gone
void padStart(){ if(live||getenv("NOPAD")) return; for(auto*n:{L"xinput1_4.dll",L"xinput9_1_0.dll"}) if(HMODULE m=xget?nullptr:LoadLibraryExW(n,nullptr,LOAD_LIBRARY_SEARCH_SYSTEM32)){ xget=(XGet)(void*)GetProcAddress(m,"XInputGetState"); xset=(XSet)(void*)GetProcAddress(m,"XInputSetState"); } wake=CreateEventW(nullptr,FALSE,FALSE,nullptr); live=true; ear=std::thread(listen); }
void padStop(){ if(!live) return; live=false; SetEvent(wake); ear.join(); }
void padShake(float b,float s){ big_=b; small_=s; }
PadState padRead(){ std::lock_guard<std::mutex> l(lock_); PadState o=sonyAt>xboxAt?sony_:xbox_; const PadState&q=sonyAt>xboxAt?xbox_:sony_; if(!o.kind) o.kind=q.kind; if(fabsf(q.x)>fabsf(o.x)) o.x=q.x; if(fabsf(q.y)>fabsf(o.y)) o.y=q.y; o.l2=std::max(o.l2,q.l2); o.r2=std::max(o.r2,q.r2); o.down|=q.down; return o; }
