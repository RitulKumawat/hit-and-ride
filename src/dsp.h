// Sound building blocks. Everything you hear in this game is calculated from these: there is not one audio file.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>
namespace snd {
constexpr float SR=48000, TURN=6.2831853f;
typedef std::vector<float> Wave;
inline float hz(float note){ return 440*exp2f((note-69)/12); }              // 69 is the A of a tuning fork
inline float dB(float d){ return powf(10,d*.05f); }
struct Dice{ uint32_t s; Dice(uint32_t k=1):s((k*2654435761u+12345u)|1u){} float u(){ s^=s<<13; s^=s>>17; s^=s<<5; return (s>>8)/16777216.f; } float n(){ return u()*2-1; } float in(float a,float b){ return a+(b-a)*u(); } };

// ---------------------------------------------------------------- filters
struct Low1{ float z=0,a=1; Low1(float f=20000){ set(f); } void set(float f){ a=1-expf(-TURN*std::min(f,SR*.49f)/SR); } float operator()(float x){ return z+=a*(x-z); } };
struct High1{ Low1 l; High1(float f=20):l(f){} float operator()(float x){ return x-l(x); } };
struct Filter{ float s1=0,s2=0,g=0,k=1,h=1,lp=0,bp=0,hp=0; Filter(float f=1000,float q=.7f){ set(f,q); }
    void set(float f,float q){ g=tanf(TURN*.5f*std::clamp(f,10.f,SR*.46f)/SR); k=1/q; h=1/(1+g*(g+k)); }
    float operator()(float x){ hp=(x-(g+k)*s1-s2)*h; bp=g*hp+s1; s1=g*hp+bp; lp=g*bp+s2; s2=g*bp+lp; return lp; } };
struct Eq{ float b0=1,b1=0,b2=0,a1=0,a2=0,z1=0,z2=0; enum{BELL,LOW,HIGH,CUTLOW,CUTHIGH}; Eq(){} Eq(int kind,float f,float gain,float q){ set(kind,f,gain,q); }
    void set(int kind,float f,float gain,float q){ float A=powf(10,gain/40), w=TURN*std::min(f,SR*.47f)/SR, c=cosf(w), s=sinf(w), al=s/(2*q), a0, r=2*sqrtf(A)*al;
        if(kind==BELL){ b0=1+al*A; b1=-2*c; b2=1-al*A; a0=1+al/A; a1=-2*c; a2=1-al/A; }
        else if(kind==LOW){ b0=A*((A+1)-(A-1)*c+r); b1=2*A*((A-1)-(A+1)*c); b2=A*((A+1)-(A-1)*c-r); a0=(A+1)+(A-1)*c+r; a1=-2*((A-1)+(A+1)*c); a2=(A+1)+(A-1)*c-r; }
        else if(kind==HIGH){ b0=A*((A+1)+(A-1)*c+r); b1=-2*A*((A-1)+(A+1)*c); b2=A*((A+1)+(A-1)*c-r); a0=(A+1)-(A-1)*c+r; a1=2*((A-1)-(A+1)*c); a2=(A+1)-(A-1)*c-r; }
        else if(kind==CUTLOW){ b0=(1+c)/2; b1=-(1+c); b2=b0; a0=1+al; a1=-2*c; a2=1-al; }
        else { b0=(1-c)/2; b1=1-c; b2=b0; a0=1+al; a1=-2*c; a2=1-al; }
        b0/=a0; b1/=a0; b2/=a0; a1/=a0; a2/=a0; }
    float operator()(float x){ float y=b0*x+z1; z1=b1*x-a1*y+z2; z2=b2*x-a2*y; return y; } };

// ---------------------------------------------------------------- tone generators
inline float corner(float p,float d){ if(p<d){ p/=d; return p+p-p*p-1; } if(p>1-d){ p=(p-1)/d; return p*p+p+p+1; } return 0; }      // rounds the jump of a wave so it does not whistle
struct Osc{ float p=0; float saw(float f){ float d=f/SR; p+=d; p-=floorf(p); return 2*p-1-corner(p,d); }
    float pulse(float f,float w){ float d=f/SR; p+=d; p-=floorf(p); float q=p+1-w; q-=floorf(q); return (p<w?1.f:-1.f)+corner(p,d)-corner(q,d); }
    float sine(float f){ p+=f/SR; p-=floorf(p); return sinf(TURN*p); } };

// a line of sound that comes back later; reading between two samples keeps it in tune
struct Delay{ Wave d; int w=0,m; Delay(int most=4096){ int n=1; while(n<most+4) n*=2; d.assign(n,0); m=n-1; } void put(float x){ d[w&m]=x; w++; }
    float at(float back) const { int i=int(back); float f=back-i; auto g=[&](int k){ return d[(w-1-i-k)&m]; }; float a=g(-1),b=g(0),c=g(1),e=g(2); if(i<1) a=b; return b+.5f*f*(c-a+f*(2*a-5*b+4*c-e+f*(3*(b-c)+e-a))); } };

// a plucked string: a loop exactly one wave long, which loses a little on every trip round
struct String{ Delay d{2400}; float len=200,to=200,slide=1,g=.99f,b=.3f,lp=0,choke=1; Wave ex; size_t e=0; float vib=0,vp=0;
    void tune(float f,float secs,float dull,float glide=1){ to=SR/f; slide=glide; if(glide>=1) len=to; g=powf(.001f,1/(f*secs)); b=dull; }
    void pluck(float vel,float bright,float pos,Dice&r){ int N=std::max(16,int(to)); Wave x(N); Low1 l(500+9000*bright*bright*vel); int pw=std::max(2,int(N*.04f)); float mean=0; for(int i=0;i<N;i++) x[i]=l(r.n()*.55f+(i<pw?2.6f:0)); ex.assign(N,0); int k=std::max(1,int(N*pos)); for(int i=0;i<N;i++){ ex[i]=x[i]-(i>=k?x[i-k]:0); mean+=ex[i]/N; } for(auto&v:ex) v=(v-mean)*vel; e=0; choke=.35f; }
    float tick(){ len+=(to-len)*slide; float L=len; if(vib>0){ vp+=5.4f/SR; vp-=floorf(vp); L*=1-vib*sinf(TURN*vp); } float x=d.at(std::max(2.f,L-1-b/(1-b))); lp+=(1-b)*(x-lp); float y=lp*g; if(e<ex.size()){ y=y*choke+ex[e++]; } d.put(y); return y; } };

// bends a wave the way a loud amplifier does; works at four times the rate so no false tones appear
struct Bend4{ float up[16][4],dn[64],h[16]={},o[64]={}; int i=0,j=0;
    Bend4(){ float s=0; float f[64]; for(int k=0;k<64;k++){ float x=(k-31.5f), w=.42f-.5f*cosf(TURN*(k+.5f)/64)+.08f*cosf(2*TURN*(k+.5f)/64); f[k]=sinf(TURN*.5f*x*.225f)/(x*3.1415927f)*w; s+=f[k]; } for(int k=0;k<64;k++){ dn[k]=f[k]/s; up[k/4][k%4]=f[k]/s*4; } }
    template<class F> float operator()(float x,F f){ h[i&15]=x; for(int p=0;p<4;p++){ float v=0; for(int k=0;k<16;k++) v+=h[(i-k)&15]*up[k][p]; o[j&63]=f(v); j++; } i++; float y=0; for(int k=0;k<64;k++) y+=o[(j-1-k)&63]*dn[k]; return y; } };

// ---------------------------------------------------------------- rooms: eight echoes that keep feeding each other
struct Hall{ Delay d[8]; float len[8],g[8],sm[4]={}; Low1 lp[8]; Delay df[4]; int dl[4]={142,107,379,277}; float ph=0,wob;
    Hall(float size,float secs,float bright,float wobble=6):wob(wobble){ static const float L[8]={1117,1277,1429,1613,1823,2039,2281,2543}; for(int i=0;i<8;i++){ len[i]=L[i]*size; d[i]=Delay(int(len[i])+64); g[i]=powf(.001f,len[i]/SR/secs); lp[i].set(bright); } for(int i=0;i<4;i++){ dl[i]=std::max(7,int(dl[i]*std::min(1.f,size))); df[i]=Delay(512); } }
    void operator()(float x,float&l,float&r){ for(int i=0;i<4;i++){ float y=df[i].at(dl[i]-1), v=x+y*.62f; df[i].put(v); x=y-v*.62f; } ph+=.7f/SR; ph-=floorf(ph); float o[8],s=0; for(int i=0;i<8;i++){ o[i]=lp[i](d[i].at(len[i]+wob*sinf(TURN*(ph+i*.125f))))*g[i]; s+=o[i]; } s*=.25f; for(int i=0;i<8;i++) d[i].put((i&1?-x:x)+o[i]-s); l=(o[0]+o[2]-o[4]+o[6])*.5f; r=(o[1]-o[3]+o[5]+o[7])*.5f; } };
// a steel spring, as in a surf guitar amplifier: high notes travel at another speed than low ones, which makes the "drip"
struct Spring{ enum{N=70}; float x[N][8]={},y[N][8]={}; int i=0,st; Delay loop{4096}; float len,fb,z=0,a=.62f; Low1 l{4300}; High1 h{130}; Spring(int stretch,float ms,float back):st(stretch),len(ms*48),fb(back){}
    float operator()(float in){ float v=l(h(in))+z*fb; for(int k=0;k<N;k++){ int b=(i-st)&7; float o=a*v+x[k][b]-a*y[k][b]; x[k][i&7]=v; y[k][i&7]=o; v=o; } i++; loop.put(v); z=loop.at(len); return v+z*.6f; } };
}
