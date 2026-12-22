#include "game.h"
#include <fstream>
#include <sstream>
#include <thread>
void Save::load(const std::string&f){ file=f; std::ifstream i(f); std::string k; float v; while(i>>k>>v) n[k]=v; }
void Save::store(){ if(file.empty()) return; std::ofstream o(file); for(auto&k:n) o<<k.first<<" "<<k.second<<"\n"; }
static std::string clockText(float s){ if(s<=0) return "--:--.--"; char b[32]; int m=int(s/60); snprintf(b,sizeof b,"%d:%05.2f",m,s-m*60); return b; }
static float smooth01(float x){ x=std::clamp(x,0.f,1.f); return x*x*(3-2*x); }
static float glide(float&x,float to,float rate,float dt){ return x+=(to-x)*(1-expf(-dt*rate)); }

// ================================================================ worlds are built in the background, the old one stays on screen
void Game::ask(int i,bool models){
    if(asked==i) return; asked=i; ready=false; prog=0; auto job=^{ if(models){ step="Building the bikes"; prog=.05f; R.loadModels(); } std::shared_ptr<Tune> song; std::thread band([&]{ song=std::make_shared<Tune>(tuneFor(trackList()[i].id,root+"/assets/cache")); }); auto w=R.build(trackList()[i],[&](float f,const char*s){ prog=.3f+f*.7f; step=s; }); step="Writing the music"; band.join(); sound.song(song); next=w; ready=true; };
    if(wait) job(); else dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),job); }
void Game::start(){ save.load(root+"/save.txt"); if(wait) save.file="";      // the recorder never touches the player's own records
    sound.musicOn=save.get("music",1); if(!wait) sound.start(); looks.clear(); for(auto&w:riderList()) looks.push_back({w.paint,w.suit,w.trim}); if(wait) for(auto i=save.n.begin();i!=save.n.end();) i=i->first=="bike"||i->first.rfind("paint_",0)==0?save.n.erase(i):std::next(i); if(bike<0) bike=std::clamp(int(save.get("bike")),0,BIKES()-1); if(colour>=0) save.n["paint_"+bikeList()[bike].id]=colour; if(save.n.count("track")) pick=std::clamp(int(save.n["track"]),0,int(trackList().size())-1); if(first>=0) pick=first; for(size_t i=0;i<trackList().size();i++) R.ui.setPic(int(i),root+"/assets/cards/"+trackList()[i].id+".jpg"); ask(pick,true); }
void Game::go(std::function<void()> f){ if(wipe<0){ wipe=0; then=f; sound.play(Sound::WHOOSH,.8f); } }          // a wipe across the screen; f runs while everything is covered
// the home screen: the pack rides past behind the menu, and nobody can hurt us
// the stretch of each road that looks best from behind: the home page shows it again and again
static const float BEST[4]={980,2780,1780,3380};
void Game::attract(float from){ page=HOME; pageT=0; tape=nullptr; tail=0; tv.clear(); tvFull=false; dress(); uint32_t sd=seed?seed:uint32_t(arc4random()|1); race.start(R.w->trk,COP(),0,carsOn(R.w->trk.def),sd); race.laps=0; race.clock=5; float s=from>=0?from:BEST[std::clamp(R.w->trk.def.biome,0,3)]; for(int i=0;i<int(race.b.size());i++){ Body&b=race.b[i]; float q=s+(i?6+i*7.5f:0); b.gear=4; b.prog=q; race.place(b,q,i?(i%2?1.9f:-1.9f):.9f,33); b.hp=1; b.safe=i?1:1e9f; race.mind[i].rest=1+i*.7f; } cam=POSTER; rig={}; lastShot=-1; slowT=0; cut=true; }
void Game::ride(){ page=RIDE; pageT=0; dress(); race.start(R.w->trk,int(riderList().size()),6.6f,carsOn(R.w->trk.def),seed?seed:uint32_t(arc4random()|1)); race.help=save.get("help")>.5f; person={}; person.fights=true; lapList.clear(); record=haveDelta=false; deltaT=toastT=slowT=lostT=wrongT=0; hpMe=hpYou=1; foe=-1; placeWas=0; placeT=9; auto&id=R.w->trk.def.id; best0=save.get("best_"+id); for(int k=0;k<2;k++) split[k]=0; cam=CHASE; rig={}; lastShot=-1; cut=true; save.n["track"]=pick; save.store(); sound.rewind(); tv.clear(); tvFull=false; tail=0; tape=std::make_shared<Tape>(); tape->roll(race,paintNow(bike)); unsaved.clear(); steps=0; }
// only the replay of a saved ride
bool Game::reel(const std::string&file,int most){ auto t=std::make_shared<Tape>(); RideReader r; if(!t->load(file)||!r.open(file)||r.old) return false; ride(); tape=nullptr; const Paint&p=paintList()[std::clamp(r.h.paint-1,0,int(paintList().size())-1)]; looks[0]={p.paint,p.suit,p.trim}; page=RESULT; pageT=9; tvFull=true; tv.cut(t,R.w,most,true); return tv.state==2; }
void Game::jump(float s){ if(page==HOME){ attract(s); return; } race.clock=std::max(race.clock,5.f); for(int i=0;i<field();i++){ Body&b=race.b[i]; float q=s+(i?(i-3)*8.f:0); b.prog=q; b.lap=int(q/R.w->trk.len); b.sect=std::clamp(int((q/R.w->trk.len-b.lap)*3),0,2); b.gear=4; race.place(b,q,i?(i%2?2.f:-2.f):0,i?36:38); b.hp=1; } cut=true; rig={}; lastShot=-1; }
bool Game::over(float x,float y,float w,float h){ bool o=mouse.x>=x&&mouse.x<=x+w&&mouse.y>=y&&mouse.y<=y+h; hot|=o; return o; }
void Game::setHelp(bool on){ race.help=on; save.n["help"]=on; save.store(); }

void Game::update(float dt,const Keys&k){
    t+=dt; pageT+=dt; mouse=k.mouse; click=k.click; hot=false; auto hit=[&](int a,int b=-1){ for(int p:k.pressed) if(p==a||p==b) return true; return false; }; const bool busy=wipe>=0; if(page!=PAUSED){ toastT-=dt; deltaT-=dt; placeT+=dt; slowT=std::max(0.f,slowT-dt); }
    auto music=[&]{ bool on=sound.musicOn<.5f; sound.musicOn=on; save.n["music"]=on; save.store(); return on; }; if(hit(K_M)) say(music()?"MUSIC ON":"MUSIC OFF",1.6f);
    struct Ear{ Game&g; float dt; ~Ear(){ if(g.page==SHED) g.sound.listen(g.race,g.shot.eye,g.shot.at,dt,1,.12f,.55f,g.cut,g.bike); else if(!g.seen().b.empty()) g.sound.listen(g.seen(),g.shot.eye,g.shot.at,dt,g.page==HOME?.32f:g.page==PAUSED?0:1,g.page==HOME?.42f:g.page==PAUSED?.75f:g.slowT>.2f||(g.onTv()&&g.tv.pace()<.6f)?.35f:0,g.page==PAUSED?.6f:1,g.cut); } } ear{*this,dt};      // whatever happens below, the sound follows at the end
    if(ready){ ready=false; R.w=next; next=nullptr; loaded=asked; if(page==LOADING) go([&]{ attract(); }); else attract(); dim=1; }
    if(wipe>=0){ float w0=wipe; wipe+=dt/.75f; if(w0<.5f&&wipe>=.5f&&then){ auto f=then; then=nullptr; f(); } if(wipe>=1) wipe=-1; }
    dim+=((page==HOME&&loaded!=pick?.85f:0.f)-dim)*(1-expf(-dt*7)); if(page==LOADING) return;
    if(page==HOME&&!busy) homePage(k,dt);
    if(page==SHED){ shedPage(k,dt,busy); return; }
    if(page==PAUSED&&!busy){ const int N=5; if(hit(K_UP,13)){ item=(item+N-1)%N; sound.play(Sound::CLICK); } if(hit(K_DOWN,1)){ item=(item+1)%N; sound.play(Sound::CLICK); } if(hit(K_ESC)) page=RIDE; else if(hit(K_ENTER,K_SPACE)||(click&&hot)){ if(item==0) page=RIDE; if(item==1) go([&]{ ride(); }); if(item==2) setHelp(!race.help); if(item==3) music(); if(item==4) go([&]{ attract(); }); } return; }
    if(page==RIDE&&!busy&&hit(K_ESC)){ page=PAUSED; item=0; return; }
    if(page==PAUSED) return;
    // the race itself always moves in steps of 1/120 s, however fast the pictures come. Somebody flying off his bike is shown slowly.
    auto dn=[&](int a,int b){ return k.down.count(a)||k.down.count(b)?1.f:0.f; }; Input in; in.manual=true; in.throttle=dn(K_UP,13); in.brake=dn(K_DOWN,1); in.steer=dn(K_RIGHT,2)-dn(K_LEFT,0); if(page==RIDE&&!busy){ wantReset|=hit(K_R); wantHit|=hit(K_SPACE,K_J); wantKick|=hit(K_X,K_K); if(hit(K_C)){ cam=(cam+1)%4; rig.fresh=true; cut=true; } }
    const float pace=page==RIDE&&slowT>0?lerpf(1,.28f,smooth01(slowT*2.2f)):1; race.events.clear(); acc=std::min(acc+dt*pace,.1f);
    while(acc>=DT*.999f){ acc-=DT; steps++; if(replay&&page==RIDE){ if(steps%2==0) was=race; if(steps%2==0&&!replay(race)){ replay=nullptr; page=RESULT; pageT=0; lastShot=-1; } if(steps%2==0) for(auto&e:race.events){ hear(race,e); happened(e); } if(steps%2==0){ for(size_t i=0;i<race.doll.size()&&i<was.doll.size();i++) for(int j=0;j<15;j++) race.doll[i].q[j]=race.doll[i].p[j]-(race.doll[i].p[j]-was.doll[i].p[j])*.5f; race.events.clear(); } continue; }
        in.reset=wantReset; in.hit=wantHit; in.kick=wantKick; wantReset=wantHit=wantKick=false; const size_t had=race.events.size(); was=race; race.step(page!=RIDE||demo==COMPUTER?race.rival(0):demo==PERSON?person.press(race):in); if(page==HOME) race.b[0].safe=1e9f;
        if(tape&&(page==RIDE||tail>0)){ unsaved.insert(unsaved.end(),race.events.begin()+had,race.events.end()); if(steps%2==0){ tape->add(race,unsaved); if(onStep) onStep(unsaved); unsaved.clear(); if(tail>0&&--tail==0){ tape->stop(); tv.cut(tape,R.w,5,wait&&!getenv("PUMP")); } } } }
    for(auto&e:race.events){ if(!onTv()) hear(race,e); if(e.kind==RESET&&e.rider==0&&!onTv()){ cut=true; rig.fresh=true; } if(page==RIDE) happened(e); }
    if(page==RIDE) watch(dt*pace);
    if(page==HOME){ static const int plan[3]={POSTER,LOW,POSTER}; static const float end[3]={15,21,33}; if(pageT>=end[2]&&loaded==pick){ attract(); dim=1; } int s=0; while(s<2&&pageT>=end[s]) s++; if(s!=lastShot){ lastShot=s; cam=plan[s]; rig.fresh=true; cut=true; } }
    // before the start: along the faces of the others, then our own bike, then the usual place behind it
    int mode=cam; if(page==RIDE&&race.clock<-3.1f){ mode=race.clock<-4.5f?GRID:LOW; if(mode!=lastShot){ rig.fresh=true; cut=true; } lastShot=mode; } else if(page==RIDE&&lastShot>=0){ rig.fresh=true; cut=true; lastShot=-1; }
    if(page==RESULT){ static const int plan[4]={ROADSIDE,DRONE,LOW,ROADSIDE}; int s=int(pageT/6); if(!onTv()&&s!=lastShot){ lastShot=s; cam=plan[s%4]; rig.fresh=true; cut=true; } mode=cam;
        if(pageT>1&&!busy){ if(tvFull){ if(hit(K_ESC,K_V)||hit(K_ENTER,K_SPACE)){ tvFull=false; sound.play(Sound::CLICK); } if(onTv()&&hit(K_RIGHT,2)) tv.show(tv.k+1); if(onTv()&&hit(K_LEFT,0)) tv.show(tv.k-1); } else if(hit(K_V)&&tv.state==2){ tvFull=true; tv.show(0); sound.play(Sound::CLICK); } else if(hit(K_ENTER,K_SPACE)) go([&]{ ride(); }); else if(hit(K_ESC)) go([&]{ attract(); }); }
        if(page==RESULT&&tv.state==2){ std::vector<Event> ev; if(tv.step(dt,ev)||tv.fresh){ tv.fresh=false; cut=true; tvT=0; } tvT+=dt; tv.view.events=ev; const float slow=dt*tv.pace(); shot=tv.camera(dt); show.step(tv.view,*R.w,slow,shot,cut); for(auto&e:ev) hear(tv.view,e); startLamps(tv.view); glow.insert(glow.end(),show.spr.begin(),show.spr.end()); return; } }
    if(race.b[0].state!=RIDING&&page!=HOME) mode=CRASH;
    const float u=std::clamp(replay&&page==RIDE?(steps%2+acc/DT)*.5f:acc/DT,0.f,1.f); if(cut||was.b.size()!=race.b.size()) view=race; else { between(was,race,u,view); view.events=race.events; }
    shot=cameraFor(view,0,mode,rig,dt*pace,t); show.step(view,*R.w,dt*pace,shot,cut); startLamps(race); glow.insert(glow.end(),show.spr.begin(),show.spr.end());
}
// what goes bang, how far away and on which side
void Game::hear(const Race&race,const Event&e){
    float g=1, pan=0; if(e.rider>=0&&e.rider<int(race.b.size())){ const Body&b=race.b[e.rider]; float3 d=v3(b.x,b.y+.8f,b.z)-shot.eye; float l=length(d); g=1/(1+std::max(0.f,l-3)*.10f); float3 r=normalize(cross(v3(0,1,0),normalize(shot.at-shot.eye))); pan=std::clamp(dot(d,r)/std::max(l,2.f)*std::min(1.f,l/6),-1.f,1.f)*.85f; if(page==HOME) g*=.6f; } if(g<.04f) return;
    switch(e.kind){ case HIT_RAIL: sound.play(Sound::HIT,e.power*g,pan); break; case SWING: sound.play(Sound::SWISH,g,pan); break; case BLOW: { int w=e.by>=0&&e.by<int(race.b.size())&&race.b[e.by].act==1?race.b[e.by].weapon:0; sound.play(w==CHAIN?Sound::CHAINHIT:w?Sound::CLUB:Sound::PUNCH,g*(.7f+.4f*e.power),pan); break; } case GRAB: sound.play(Sound::CHAINHIT,.35f*g,pan); break; case FELL: sound.play(Sound::THUD,1.2f*g,pan); sound.play(Sound::HIT,.55f*g,pan); break; case HIT_CAR: sound.play(Sound::CRASH,g*(.5f+.6f*e.power),pan); break; case CLIP: sound.play(Sound::HIT,.6f*e.power*g,pan); break; case BUMP: sound.play(Sound::CLUNK,(.4f+.9f*e.power)*g,pan); break; case HORN: sound.play(Sound::HORN,.8f,0); break; case LAND: sound.play(Sound::THUD,.5f*e.power*g,pan); break; } }
static const char*const NUM[9]={"","1ST","2ND","3RD","4TH","5TH","6TH","7TH","8TH"};
// what the race tells the player
void Game::happened(const Event&e){
    if(e.kind==COUNT) sound.play(Sound::BEEP); if(e.kind==GO) sound.play(Sound::GO); const auto&P=riderList(); auto name=[&](int i){ return P[race.b[i].who].name; };
    if(e.kind==FELL&&e.by==0&&e.rider>0){ slowT=1.05f; say("YOU KNOCKED OFF "+name(e.rider),2.6f,true); }
    if(e.kind==SIREN) say("POLICE",2.2f); if(e.rider!=0) return; auto&id=R.w->trk.def.id;
    static const char*const W[4]={"FIST","BAT","CHAIN","BATON"}; if(e.kind==GRAB) say("YOU GOT THE "+std::string(W[int(e.power)&3]),2.2f,true); if(e.kind==FELL){ slowT=1.5f; if(e.by>0) say(name(e.by)+" KNOCKED YOU OFF",2.6f); } if(e.kind==BUSTED){ page=RESULT; pageT=0; lastShot=-1; slowT=0; toastT=0; if(tape) tail=170; return; }
    if(e.kind==SPLIT){ int k=std::clamp(race.b[0].sect-1,0,1); split[k]=e.power; std::string key="s"+std::to_string(k)+"_"+id; if(save.n.count(key)&&best0>0){ delta=e.power-save.n[key]; haveDelta=true; deltaT=3.5f; } }
    if(e.kind==LAP){ lapList.push_back(e.power); haveDelta=best0>0; delta=e.power-best0; deltaT=4.5f; if(best0<=0||e.power<best0){ bool first=best0<=0; best0=e.power; record=true; save.n["best_"+id]=e.power; for(int k=0;k<2;k++) save.n["s"+std::to_string(k)+"_"+id]=split[k]; save.store(); say((first?"FIRST LAP  ":"NEW BEST LAP  ")+clockText(e.power),3.4f,!first); sound.play(Sound::CHIME); } else if(race.b[0].lap<race.laps) say(race.b[0].lap==race.laps-1?"LAST LAP":"LAP "+std::to_string(race.b[0].lap+1)); }
    if(e.kind==FINISH){ page=RESULT; pageT=0; lastShot=-1; slowT=0; toastT=0; if(tape) tail=170; std::string key="place_"+id; if(!save.n.count(key)||race.b[0].place<save.n[key]) save.n[key]=race.b[0].place; save.store(); } }
// what the dials need to know: who is next to us, which bend is coming, are we lost
void Game::watch(float dt){
    const Body&b=race.b[0]; const Track&T=R.w->trk; const float v=b.speed; glide(hpMe,b.hp,b.hp<hpMe?14:5,dt); if(b.place!=placeWas){ if(placeWas&&race.clock>1) placeT=0; placeWas=b.place; }
    int near_=-1; float bd=22; for(int i=1;i<int(race.b.size());i++){ const Body&o=race.b[i]; if(o.state==AWAY) continue; float g=race.gap(o.s,b.s), d=fabsf(g)+fabsf(o.d-b.d)*1.3f+(g<-4?5:0)-(i==foe?2.5f:0); if(d<bd){ bd=d; near_=i; } } if(near_!=foe){ if(near_>=0) hpYou=race.b[near_].hp; foe=near_; faced=0; } if(foe>=0){ faced+=dt; glide(hpYou,std::clamp(race.b[foe].hp,0.f,1.f),race.b[foe].hp<hpYou?14:5,dt); }
    // the next bend that needs less speed than we have
    float need=0; int dir=0; bool must=false; if(v>14&&b.state==RIDING) for(float m=6;m<v*3.4f+20;m+=4){ float lim=T.val(T.vmax,b.s+m), cv=T.val(T.curv,b.s+m); if(fabsf(cv)<.0045f||lim>v*1.02f) continue; float slow=std::max(0.f,v*v-lim*lim)/(2*7.5f), hurry=slow/std::max(m,1.f); if(hurry>need||!dir){ need=std::max(need,hurry); if(!dir) dir=cv>0?1:-1; } must|=slow>m*.80f&&v>lim*1.10f; } if(dir){ bend=dir; bendT=std::min(1.f,bendT+dt*7); hard=must; } else bendT=std::max(0.f,bendT-dt*4);
    const float e=remainderf(b.yaw-T.dir(T.wrap(int(b.s/T.ds))),6.2831853f); lostT=b.state==RIDING&&fabsf(b.d)>T.def.half+2.5f&&fabsf(v)<7?lostT+dt:0; wrongT=b.state==RIDING&&fabsf(e)>2.1f&&v>3?wrongT+dt:0;
    cop=0; if(int(race.b.size())>COP()&&race.b[COP()].state!=AWAY){ cop=1; copGap=race.gap(b.s,race.b[COP()].s); } }
// five lamps on the start gantry: red one after the other, then green
void Game::startLamps(const Race&race){ glow.clear(); lamps.clear(); if((page!=RIDE&&!onTv())||race.clock>2.5f) return; const Track&T=R.w->trk; float th=T.dir(0); float3 rt=v3(cosf(th),0,-sinf(th)),fw=v3(sinf(th),0,cosf(th)),c=T.at(0,0); bool green=race.clock>=0; int on=green?5:race.clock>=-1?5:race.clock>=-2?3:race.clock>=-3?1:0; static const int order[5]={2,1,3,0,4}; float3 col=green?v3(.10f,1,.25f):v3(1,.06f,.02f); for(int k=0;k<on;k++){ float3 p=v3(c.x,T.y[0],c.z)+rt*(-1.6f+order[k]*.8f)+fw*-.46f+v3(0,5.15f,0); glow.push_back({make_float4(p,.95f),make_float4(col*1.5f,1),simd_make_float4(0,1,0,0)}); glow.push_back({make_float4(p,.24f),make_float4(col*9+v3(.6f,.6f,.6f),1),simd_make_float4(0,1,0,0)}); } if(on) lamps.push_back({make_float4(v3(c.x,T.y[0]+4.9f,c.z)-fw*1.2f,17),make_float4(col*(green?16.f:4.f*on),0),simd_make_float4(0,0,0,-1)}); }
void Game::homePage(const Keys&k,float dt){
    int n=int(trackList().size()); auto hit=[&](int a,int b=-1){ for(int p:k.pressed) if(p==a||p==b) return true; return false; };
    int was=pick; if(hit(K_LEFT,0)) pick=(pick+n-1)%n; if(hit(K_RIGHT,2)) pick=(pick+1)%n; if(pick!=was) sound.play(Sound::CLICK); if(pick!=loaded&&pick!=asked&&(asked==loaded||ready)) ask(pick); if(hit(K_ESC)) quit=true;
    if(hit(K_ENTER,K_SPACE)&&loaded==pick) go([&]{ shed(); });
}
// ================================================================ the bike page: all bikes stand in a queue on the road we picked, and choosing one lets the whole queue roll forward
struct Spot { float s,d; bool back; float3 key,rim; };          // where on each road, which way they face, the colours of two extra lamps
static const Spot SPOT[4]={ {2442,2.4f,false,v3(1,.86f,.70f),v3(1,.55f,.25f)}, {5028,-2.4f,true,v3(1,.95f,.88f),v3(1,.80f,.55f)}, {1980,2.2f,false,v3(1,.96f,.92f),v3(.75f,.88f,1)}, {4404,-2.6f,true,v3(1,.92f,.84f),v3(1,.16f,.55f)} };
int Game::paintNow(int b){ return std::clamp(int(save.get("paint_"+bikeList()[b].id,paintOf(b))),0,int(paintList().size())-1); }
void Game::dress(){ race.mine=bike; const Paint&p=paintList()[paintNow(bike)]; looks[0]={p.paint,p.suit,p.trim}; }          // our bike and our colours
void Game::shed(){ page=SHED; pageT=0; race.start(R.w->trk,BIKES(),0,0,1); race.laps=0; race.clock=1; for(int i=0;i<BIKES();i++) race.b[i].bike=i; want=bike; rolled=want-.55f; since=0; blip=0; revs=.12f; for(float&x:bar) x=0; toastT=0; cut=true; }
void Game::shedPage(const Keys&k,float dt,bool busy){
    const int n=BIKES(); auto hit=[&](int a,int b=-1){ for(int p:k.pressed) if(p==a||p==b) return true; return false; }; const int was=want; since+=dt;
    if(!busy){ if(hit(K_LEFT,0)) want--; if(hit(K_RIGHT,2)) want++; int c=paintNow(bike), c0=c, N=int(paintList().size()); if(hit(K_UP,13)) c=(c+N-1)%N; if(hit(K_DOWN,1)) c=(c+1)%N; if(c!=c0){ save.n["paint_"+bikeList()[bike].id]=c; sound.play(Sound::CLICK); }
        if(hit(K_ESC)) go([&]{ attract(); }); if(hit(K_ENTER,K_SPACE)){ blip=1.5f; save.n["bike"]=bike; save.store(); go([&]{ ride(); }); } }
    if(want!=was){ bike=((want%n)+n)%n; since=0; blip=0; sound.play(Sound::CLICK); }
    // two short turns of the throttle once the new bike has rolled up
    const float b0=since-.42f; if(b0>0&&b0-dt<=0) sound.play(Sound::CLUNK,.5f); const bool gas=blip>0?blip>.55f:(b0>.05f&&b0<.27f)||(b0>.62f&&b0<.95f); blip=std::max(0.f,blip-dt); revs+=((gas?1.f:.12f)-revs)*(1-expf(-dt*(gas?6.5f:3.4f)));
    Spot P=SPOT[std::clamp(R.w->trk.def.biome,0,3)]; if(spot>=0){ P.s=spot; P.back=spotBack; P.d=P.back?-2.4f:2.4f; } const Track&T=R.w->trk; const float gap=2.95f; rolled+=(want-rolled)*(1-expf(-dt*5.5f)); float3 at=T.at(P.s,P.d); float yaw=T.dir(T.wrap(int(P.s/T.ds)))+(P.back?float(M_PI):0);
    shedLooks.resize(n); for(int i=0;i<n;i++){ Body&b=race.b[i]; float q=remainderf(i-rolled-(n*.5f-1.35f),float(n))+(n*.5f-1.35f); if(q<0) q*=2.6f; const float s=P.s-(P.back?-1:1)*q*gap, go_=(P.back?-1:1)*race.gap(s,b.s), w=b.wheel+(fabsf(go_)<4?go_/.31f:0); race.place(b,s,P.d,0);          // whoever has had his turn leaves the picture quickly
        if(P.back){ b.yaw+=float(M_PI); b.grade=-b.grade; } b.wheel=w; b.weapon=FIST; b.lean=-.17f; b.steer=-3.6f*smooth01(1-fabsf(q)*.8f)-.6f; b.rpm=i==bike&&since>.42f?revs:.12f; b.throttle=i==bike&&gas?1:0; b.shake=i==bike?revs*.10f:0; const Paint&p=paintList()[paintNow(i)]; shedLooks[i]={p.paint,p.suit,p.trim}; }
    glow.clear(); lamps.clear(); shedLamps(at,yaw); shot=shedCamera(T,at,yaw,pageT); show.step(race,*R.w,dt,shot,cut); glow.insert(glow.end(),show.spr.begin(),show.spr.end()); }
// a soft lamp over the camera's shoulder and a coloured one behind, like a photographer would put them
void Game::shedLamps(float3 at,float yaw){ const Track&T=R.w->trk; const Spot&P=SPOT[std::clamp(T.def.biome,0,3)]; const bool night=T.def.night>.3f; float3 f=v3(sinf(yaw),0,cosf(yaw)), r=v3(cosf(yaw),0,-sinf(yaw)); auto lamp=[&](float3 p,float reach,float3 c){ lamps.push_back({make_float4(at+p,reach),make_float4(c,0),simd_make_float4(0,0,0,-1)}); };
    lamp(f*1.9f-r*2.5f+v3(0,2.3f,0),9,P.key*(night?30.f:34.f)); lamp(f*-.6f+r*2.3f+v3(0,2.0f,0),8,P.rim*(night?22.f:16.f)); }

