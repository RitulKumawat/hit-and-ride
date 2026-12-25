// Tests linux/pad.cpp without a controller: a pretend DualSense or DualShock 4 at the other end of a wire sends reports and looks at what comes back.
//   cmake --build build/linux --target tests && ctest --test-dir build/linux --output-on-failure
#include "pad.h"
#include <poll.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>
#include <atomic>
#include <functional>
static int bad=0;
static void check(bool ok,const char*what){ printf("%s  %s\n",ok?"ok   ":"WRONG",what); bad+=!ok; }
static double now(){ timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return double(t.tv_sec)+double(t.tv_nsec)*1e-9; }
static uint32_t sumOf(const uint8_t*p,int n){ uint32_t c=~0u; auto eat=[&](uint8_t b){ c^=b; for(int i=0;i<8;i++) c=c>>1^(0xEDB88320u&(0u-(c&1))); }; eat(0xA2); for(int i=0;i<n;i++) eat(p[i]); return ~c; }          // the controller's own arithmetic, written a second time
static bool sealed(const uint8_t*p,int n){ uint32_t c; memcpy(&c,p+n-4,4); return c==sumOf(p,n-4); }

// one long report of a wireless DualSense. The places are those of the kernel's drivers/hid/hid-playstation.c: sticks 2..5, triggers 6 and 7, buttons 9 and 10
static void report(uint8_t*r,int x,int y,int l2,int r2,int face,int side){ memset(r,0,78); r[0]=0x31; r[2]=uint8_t(x); r[3]=uint8_t(y); r[4]=r[5]=128; r[6]=uint8_t(l2); r[7]=uint8_t(r2); r[9]=uint8_t(face); r[10]=uint8_t(side); }
static void words(){
    uint8_t r[78]; PadState o; report(r,128,128,0,0,8,0); check(padParse(DUALSENSE,r,78,o)&&o.kind==DUALSENSE&&o.x==0&&o.y==0&&o.l2==0&&o.r2==0&&o.down==0,"a DualSense nobody touches presses nothing");
    report(r,255,128,0,255,0x28,0); o={}; check(padParse(DUALSENSE,r,78,o)&&o.x>.99f&&o.r2>.99f&&o.l2==0&&o.down==PAD_A,"stick right, R2 pulled through, cross");
    report(r,0,0,255,0,0x06|0x10,0x01|0x20); o={}; check(padParse(DUALSENSE,r,78,o)&&o.x<-.6f&&o.y>.6f&&o.l2>.99f&&o.down==(PAD_X|PAD_LEFT|PAD_L1|PAD_START),"stick up and left, L2, square, D-pad left, L1, options");
    o={}; check(!padParse(DUALSENSE,r,5,o),"half a report is refused"); r[0]=0x77; check(!padParse(DUALSENSE,r,78,o),"an unknown report is refused"); report(r,128,128,0,0,0x0F,0); o={}; check(padParse(DUALSENSE,r,78,o)&&o.down==0,"a D-pad value that does not exist presses nothing");
    uint8_t s[16]={0x01,128,128,128,128,0x28,0,0,0,200}; o={}; check(padParse(DUALSHOCK,s,10,o)&&o.down==PAD_A&&o.r2>.7f&&o.l2==0,"the short report of a DualShock 4");
    uint8_t out[160]; Triggers t; t.r[0]=0x21; t.l[0]=0x26; int n=padState(DUALSENSE,true,3,t,0x112233,0,0,true,out); check(n==78&&out[0]==0x31&&out[1]==0x30&&sealed(out,78),"orders over Bluetooth carry their number and a right checksum"); check(out[3+10]==0x21&&out[3+21]==0x26&&out[3+44]==0x11&&out[3+45]==0x22&&out[3+46]==0x33,"triggers and light bar are in their places");
    out[20]^=1; check(!sealed(out,78),"(the test notices a damaged order)"); n=padState(DUALSENSE,false,0,t,0x112233,0,0,false,out); check(n==48&&out[0]==0x02&&out[1+10]==0x21&&out[1+44]==0x11,"the same by cable"); float l[32]={},q[32]={}; l[0]=1; q[31]=-1; n=padTouch(l,q,7,5,out); check(n==142&&out[0]==0x32&&int8_t(out[13])==127&&int8_t(out[14+62])==-127&&sealed(out,142),"touch: left and right in turn, sealed"); }

// ---- the listening thread, with a wire in place of the controller
static std::atomic<int> give{-1}; static bool found(PadLine&s){ const int f=give.exchange(-1); if(f<0) return false; s={f,DUALSENSE,true}; return true; }
static bool until(double secs,const std::function<bool()>&f){ for(const double end=now()+secs;now()<end;usleep(2000)) if(f()) return true; return false; }
static void wire(){
    int w[2]; if(socketpair(AF_UNIX,SOCK_SEQPACKET|SOCK_NONBLOCK,0,w)){ perror("socketpair"); bad++; return; } padFind=found; give=w[0]; padStart(); check(until(3,[]{ return give<0; }),"the thread finds the controller"); const int c=w[1]; uint8_t r[78];
    report(r,255,128,0,255,0x28,0); if(write(c,r,78)!=78) bad++; check(until(1,[]{ const PadState p=padRead(); return p.kind==DUALSENSE&&p.down==PAD_A&&p.x>.99f&&p.r2>.99f; }),"what it sends arrives in the game"); report(r,128,128,0,0,8,0); if(write(c,r,78)!=78) bad++; check(until(1,[]{ return padRead().down==0; }),"and is let go again");
    // half a second of riding: a touch packet every 10.7 ms, and the orders for the triggers
    Hands h; h.on=true; h.revs=6000; h.gas=.7f; h.speed=30; h.light=0xFF0000; int touch=0,state=0,broken=0,felt=0,stiff=0,red=0,order=0,last=-1; double worst=0,before=0; uint8_t b[256]; const double begin=now(); while(now()-begin<.6){ padFeel(h,{},9); pollfd p={c,POLLIN,0}; poll(&p,1,5); for(ssize_t n;(n=read(c,b,sizeof b))>0;){ if(!sealed(b,int(n))) broken++; if(b[0]==0x32){ touch++; const double t=now(); if(before>0) worst=std::max(worst,t-before); before=t; if(last>=0&&b[10]!=uint8_t(last+1)) order++; last=b[10]; bool any=false; for(int i=13;i<77;i++) any|=b[i]!=0; felt+=any; } else if(b[0]==0x31){ state++; stiff|=b[3+10]==0x21; red|=b[3+44]==0xFF&&b[3+45]==0; } } }
    printf("       %d packets of touch in 0.6 s (56 are right), longest gap %.1f ms, %d orders\n",touch,worst*1000,state); check(touch>=50&&touch<=62,"touch keeps its time"); check(worst<.030,"without gaps longer than the controller can bridge"); check(felt>touch*9/10&&!order&&!broken,"all of it is felt, in order, with right checksums"); check(state>0&&stiff&&red,"R2 pulls back and the light bar is red");
    padStop(); int soft=0; for(ssize_t n;(n=read(c,b,sizeof b))>0;) if(b[0]==0x31) soft=b[3+10]==0x05&&b[3+21]==0x05; check(soft,"when the game ends the triggers are loose again"); close(c);
    if(socketpair(AF_UNIX,SOCK_SEQPACKET|SOCK_NONBLOCK,0,w)) return; give=w[0]; padStart(); until(3,[]{ return give<0; }); report(r,0,128,0,0,0x28,0); if(write(w[1],r,78)!=78) bad++; until(1,[]{ return padRead().down!=0; }); close(w[1]); check(until(1,[]{ const PadState p=padRead(); return p.kind==NO_PAD&&p.down==0&&p.x==0; }),"pulled out in the middle of a bend, it does not go on steering"); padStop(); }
int main(){ words(); wire(); printf(bad?"%d WRONG\n":"all right\n",bad); return bad?1:0; }
