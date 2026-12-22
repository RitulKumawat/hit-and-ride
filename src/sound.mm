#import <AVFoundation/AVFoundation.h>
#include "sound.h"
#include "math.h"
using namespace snd;

// ================================================================ from the picture to the ear (60 times a second, game thread)
void Sound::listen(const Race&g,simd_float3 eye,simd_float3 at,float dt,float world,float muffle,float music,bool cut){
    Scene n; n.world=world; n.muffle=muffle; n.music=music; const int R=int(g.b.size()); if(int(lastDist.size())!=R){ lastDist.assign(R,-1); cutT.assign(R,0); lastGear.assign(R,1); for(int&w:who) w=-1; } float3 f=normalize(at-eye), right=normalize(cross(v3(0,1,0),f)); std::vector<std::pair<float,int>> near; std::vector<Heard> h(R);
    for(int i=0;i<R;i++){ const Body&b=g.b[i]; float3 to=v3(b.x,b.y+.6f,b.z)-eye; float d=length(to), vr=cut||lastDist[i]<0||dt<=0?0:std::clamp((d-lastDist[i])/dt,-95.f,95.f); lastDist[i]=d; if(b.gear!=lastGear[i]){ if(b.gear>lastGear[i]) cutT[i]=.075f; play(CLUNK,.5f/(1+d*.25f)); lastGear[i]=b.gear; } cutT[i]-=dt; auto&E=engineSpec(b.bike); Heard&q=h[i]; q.bike=b.bike; q.far=d; q.gain=1.25f/(1+d*.17f)*(d>260?std::max(0.f,1-(d-260)/90):1);
        q.revs=(E.idle+(std::clamp(b.rpm,.12f,1.03f)-.12f)/.88f*(E.redline-E.idle))*343/(343+vr); q.gas=cutT[i]>0?0:b.throttle; q.pan=std::clamp(dot(to,right)/std::max(d,2.f)*std::min(1.f,d/6),-1.f,1.f)*.85f; near.push_back({-q.gain,i}); }
    std::sort(near.begin(),near.end()); int most=std::min(R,6); for(int&w:who){ bool keep=false; for(int k=0;k<most;k++) keep|=near[k].second==w; if(!keep) w=-1; } for(int k=0;k<most;k++){ int i=near[k].second; bool have=false; for(int w:who) have|=w==i; if(!have) for(int&w:who) if(w<0){ w=i; break; } } for(int k=0;k<6;k++) if(who[k]>=0) n.bike[k]=h[who[k]];
    float ve=cut||dt<=0?0:length(eye-lastEye)/dt; lastEye=eye; if(ve>130) ve=0; n.wind=std::clamp(ve/62,0.f,1.35f); if(R){ const Body&b=g.b[0]; float nr=1/(1+lastDist[0]*.12f), v=b.speed; n.roll=std::min(1.2f,v/60)*nr; n.gravel=b.off*std::min(1.f,v/14)*nr*1.5f; n.skid=std::clamp((b.brake-.72f)*3,0.f,1.f)*std::clamp((v-7)/12,0.f,1.f)*nr*(1-b.off); }
    int bio=g.trk?g.trk->def.biome:0; n.sea=bio==0?.7f:0; n.insects=bio==0?.5f:bio==1?.8f:0; n.hum=bio==3?1:0; n.rain=bio==3?(R&&g.trk->roofed(g.b[0].s)?.22f:1):0; int k=(newest.load()+1)&3; slot[k]=n; newest.store(k,std::memory_order_release); }
void Sound::play(int what,float power,float pan){ uint32_t k=put.load(); if(k-got>=30) return; queue[k&31]={what,power,pan,0,k*7919+13}; put.store(k+1,std::memory_order_release); }
void Sound::song(std::shared_ptr<Tune> t){ auto*p=new std::shared_ptr<Tune>(t); if(auto*o=coming.exchange(p)) delete o; }

// ================================================================ single sounds
float Sound::oneShot(Shot&h){
    float t=h.age++/SR; Dice d(h.seed); float v1=d.in(.92f,1.08f), n=r.n(); auto tone=[&](float f,float tau){ return sinf(TURN*f*t)*expf(-t/tau); }; auto over=[&](float s){ if(t>s) h.what=0; };
    switch(h.what){
        case HIT: { static const float F[8]={310,523,790,1210,1730,2480,3390,4720}, T[8]={.34f,.27f,.21f,.16f,.11f,.08f,.06f,.045f}, A[8]={.5f,.7f,.9f,1,.8f,.6f,.5f,.35f}; float x=0; for(int i=0;i<8;i++) x+=A[i]*tone(F[i]*v1*(1+.03f*i*(v1-1)),T[i]); over(1.4f); return (x*.20f+n*expf(-t/.012f)*.7f+tone(72,.06f)*.9f)*(.25f+.75f*h.power); }
        case CLUNK: over(.12f); return (tone(190*v1,.012f)*.5f+tone(1150*v1,.004f)*.4f+n*expf(-t/.003f)*.25f)*h.power;
        case THUD: over(.6f); return (tone(64*v1*(1+.6f*expf(-t/.03f)),.10f)*1.1f+n*expf(-t/.03f)*.35f+n*expf(-t/.14f)*.10f)*h.power;
        case PUNCH: over(.4f); return (tone(118*v1*(1+1.2f*expf(-t/.012f)),.045f)*1.0f+n*expf(-t/.010f)*.8f+n*expf(-t/.05f)*.18f)*h.power;
        case BEEP: case GO: { float f=h.what==GO?988:659, L=h.what==GO?.55f:.15f; over(L+.3f); float e=t<L?1:expf(-(t-L)/.04f); return (sinf(TURN*f*t)+.35f*sinf(TURN*2*f*t)+.2f*sinf(TURN*3*f*t))*e*.30f*h.power*std::min(1.f,t/.004f); }
        case CLICK: over(.09f); return (tone(1750,.010f)*.35f+tone(880,.018f)*.25f)*h.power;
        case CHIME: { over(2.4f); static const float N[4]={76,79,83,88}; float x=0; for(int i=0;i<4;i++){ float u=t-i*.085f; if(u>0) x+=sinf(TURN*hz(N[i])*u+1.6f*expf(-u/.2f)*sinf(TURN*hz(N[i])*3.5f*u))*expf(-u/.55f)*std::min(1.f,u/.002f); } return x*.16f*h.power; }
        case WHOOSH: over(.6f); { float e=t<.22f?t/.22f:expf(-(t-.22f)/.09f); return (n*.5f+sinf(TURN*(140+900*t)*t)*.05f)*e*e*.30f*h.power; }
        case HORN: over(.75f); { float e=std::min(1.f,t/.02f)*(t<.6f?1:expf(-(t-.6f)/.03f)); return tanhf(sinf(TURN*415*t)*.8f+sinf(TURN*523*t)*.8f+sinf(TURN*1246*t)*.3f)*e*.35f*h.power; }
        case SIREN: over(2.0f); { float f=620+420*(.5f-.5f*cosf(TURN*t*.9f)), ph=620*t+420*(.5f*t-.5f*sinf(TURN*t*.9f)/(TURN*.9f)); (void)f; float e=std::min(1.f,t/.08f)*std::min(1.f,(2-t)/.08f); return tanhf(1.6f*sinf(TURN*ph))*e*.22f*h.power; } }
    h.what=0; return 0; }

// ================================================================ 48,000 numbers a second
void Sound::render(float*L,float*Rr,float*fl,float*fr,int n){
    if(!ready){ ready=true; playing.reserve(64); for(int k=0;k<6;k++) have[k]=false; wind1.set(420,.45f); wind2.set(1500,.5f); gravel1.set(620,.8f); gravel2.set(2300,.9f); skid1.set(980,7); skid2.set(2050,6); sea1.set(520,.45f); rain1.set(3400,.5f); rain2.set(1500,2.2f); }
    const Scene g=slot[newest.load(std::memory_order_acquire)]; while(got!=put.load(std::memory_order_acquire)){ if(playing.size()<60) playing.push_back(queue[got&31]); got++; } if(auto*p=coming.exchange(nullptr)){ old=nullptr; tune=*p; delete p; at=0; fade=0; } if(back.exchange(false)){ at=0; fade=.9f; }
    for(int i=0;i<n;i++){
        if((i&31)==0){ const float a=.045f; for(int k=0;k<6;k++){ auto&q=ear[k]; auto&w=g.bike[k]; if(w.gain>0&&(!have[k]||q.bike!=w.bike)){ if(!have[k]||q.gain<.004f){ eng[k].set(w.bike,k*7+3); q=w; q.gain=0; have[k]=true; } } bool same=q.bike==w.bike&&w.gain>0; q.revs+=((same?w.revs:q.revs)-q.revs)*a; q.gas+=(w.gas-q.gas)*a*2; q.gain+=((same?w.gain:0)-q.gain)*a; q.pan+=(w.pan-q.pan)*a; if(q.gain<1e-4f&&w.gain<=0) have[k]=false; farL[k].set(15000*expf(-w.far/110)+700); }
            auto go=[&](float&x,float y){ x+=(y-x)*.03f; }; go(s.wind,g.wind); go(s.gravel,g.gravel); go(s.skid,g.skid); go(s.roll,g.roll); go(s.sea,g.sea); go(s.hum,g.hum); go(s.rain,g.rain); go(s.insects,g.insects); go(s.muffle,g.muffle); go(worG,g.world*fxOn); go(musG,g.music*musicOn); wind1.set(200+430*s.wind,.5f); wind2.set(900+1500*s.wind,.55f); float c=17500*powf(.030f,s.muffle); mufL.set(c,.8f); mufR.set(c,.8f); }
        float l=0,rr=0,wet=0; for(int k=0;k<6;k++) if(have[k]){ auto&q=ear[k]; float x=farL[k](eng[k].tick(q.revs,std::clamp(q.gas,0.f,1.f)))*q.gain*.40f, p=(q.pan+1)*TURN/8; l+=x*cosf(p)*1.414f; rr+=x*sinf(p)*1.414f; wet+=x; }
        const float a=r.n(), b=r.n(), gu=gusts(r.n())*60; gustV+=(gu-gustV)*.0002f; float bl=1+.35f*std::clamp(gustV,-1.f,1.f), w=s.wind*s.wind; wind1(a); wind2(b); float wx=wind1.bp*w*.36f*bl+wind2.bp*w*w*.035f; l+=wx+wind2.hp*w*w*.004f; rr+=wx*.9f+wind1.hp*w*.004f;
        l+=roll1(a)*s.roll*.75f; rr+=roll1.z*s.roll*.75f; if(s.gravel>.002f){ float gr=(r.u()<.05f?r.n()*4:0)+a*.35f; gravel1(gr); gravel2(gr); float x=(gravel1.bp+gravel2.bp*.6f)*s.gravel*.32f; l+=x; rr+=x*.85f; } if(s.skid>.002f){ float e=a*.6f; skid1(e); skid2(e); float x=tanhf((skid1.bp+skid2.bp*.5f)*2.2f)*s.skid*.085f; l+=x; rr+=x; }
        if(s.sea>.01f){ waveV+=(waves(r.n())*220-waveV)*.00003f; sea1(b); float x=sea1.lp*(.55f+.45f*std::clamp(waveV,-1.f,1.f))*s.sea*.040f; l+=x; rr+=x*.7f; } if(s.insects>.01f){ phIns+=1/SR; if(phIns>10) phIns-=10; float z=sinf(TURN*4150*phIns)*std::max(0.f,sinf(TURN*31*phIns))*(sinf(TURN*.8f*phIns)>-.2f?1:0)*s.insects*.0030f; rr+=z; l+=z*.4f; } if(s.hum>.01f){ ins(a); l+=ins.lp*s.hum*.012f; rr+=ins.lp*s.hum*.012f; }
        if(s.rain>.01f){ if(r.u()<.0009f) dropE=.35f+.65f*r.u(); dropE*=.9958f; rain1(b); rain2(a*dropE); float x=(rain1.bp*.030f+rain1.hp*.010f)*s.rain, y=rain2.bp*.10f*s.rain; l+=x+y; rr+=x*.8f+rain1.lp*.010f*s.rain+y*.6f; }
        for(auto&h:playing) if(h.what){ float p=(h.pan+1)*TURN/8, x=oneShot(h)*.55f; bool menu=h.what==CLICK||h.what==CHIME||h.what==BEEP||h.what==GO||h.what==WHOOSH; float k=menu?1/std::max(.2f,worG):1; l+=x*cosf(p)*1.414f*k; rr+=x*sinf(p)*1.414f*k; wet+=x*(menu?.1f:.8f); }
        float e1,e2; room(wet,e1,e2); l=(l+e1*.13f)*worG; rr=(rr+e2*.13f)*worG;
        float ml=0,mr=0; if(tune&&tune->len()){ if(at>=tune->len()) at=0; fade=std::min(1.f,fade+1/(SR*.8f)); ml=mufL(tune->l[at])*fade*musG*.42f; mr=mufR(tune->r[at])*fade*musG*.42f; at++; }
        float pk=std::max(fabsf(l+ml),fabsf(rr+mr)); limit+=(std::min(1.f,.80f/std::max(pk,1e-5f))-limit)*(pk*limit>.80f?.05f:.00012f); auto soft=[](float x){ float a=fabsf(x); return a<.8f?x:copysignf(.8f+.16f*tanhf((a-.8f)/.16f),x); }; L[i]=soft((l+ml)*limit); Rr[i]=soft((rr+mr)*limit); if(fl){ fl[i]=soft(l*limit); fr[i]=soft(rr*limit); } }
    playing.erase(std::remove_if(playing.begin(),playing.end(),[](const Shot&h){ return h.what==0; }),playing.end()); if(tune) beat=at/SR*tune->bpm/60; }

void Sound::start(){ if(getenv("MUTE")) return; AVAudioEngine*e=[AVAudioEngine new]; AVAudioFormat*f=[[AVAudioFormat alloc]initStandardFormatWithSampleRate:SR channels:2]; Sound*me=this; AVAudioSourceNode*n=[[AVAudioSourceNode alloc]initWithFormat:f renderBlock:^OSStatus(BOOL*silence,const AudioTimeStamp*t,AVAudioFrameCount c,AudioBufferList*o){ me->render((float*)o->mBuffers[0].mData,(float*)o->mBuffers[1].mData,nullptr,nullptr,int(c)); return noErr; }]; [e attachNode:n]; [e connect:n to:e.mainMixerNode format:f]; NSError*er=nil; if(![e startAndReturnError:&er]) fprintf(stderr,"no sound: %s\n",er.localizedDescription.UTF8String); live=(void*)CFBridgingRetain(@[e,n]); }
void Sound::stop(){ if(live){ NSArray*a=(NSArray*)CFBridgingRelease(live); [(AVAudioEngine*)a[0] stop]; live=nullptr; } }
