#include "game.h"
#include <fstream>
#include <sstream>
#include <thread>
void Save::load(const std::string&f){ file=f; std::ifstream i(f); std::string k; float v; while(i>>k>>v) n[k]=v; }
void Save::store(){ std::ofstream o(file); for(auto&k:n) o<<k.first<<" "<<k.second<<"\n"; }
static std::string clockText(float s){ if(s<=0) return "--:--.--"; char b[32]; int m=int(s/60); snprintf(b,sizeof b,"%d:%05.2f",m,s-m*60); return b; }
static float smooth01(float x){ x=std::clamp(x,0.f,1.f); return x*x*(3-2*x); }
static float4 W(float a=1){ return rgb(PAPER,a); } static float4 O(float a=1){ return rgb(ORANGE,a); } static float4 K(float a=1){ return rgb(INK,a); }

// ================================================================ worlds are built in the background, the old one stays on screen
void Game::ask(int i,bool models){
    if(asked==i) return; asked=i; ready=false; prog=0; auto job=^{ if(models){ step="Building the bikes"; prog=.05f; R.loadModels(); } std::shared_ptr<Tune> song; std::thread band([&]{ song=std::make_shared<Tune>(tuneFor(trackList()[i].id,root+"/assets/cache")); }); auto w=R.build(trackList()[i],[&](float f,const char*s){ prog=.3f+f*.7f; step=s; }); step="Writing the music"; band.join(); sound.song(song); next=w; ready=true; };
    if(wait) job(); else dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),job); }
void Game::start(){ save.load(root+"/save.txt"); sound.musicOn=save.n.count("music")?save.n["music"]:1; if(!wait) sound.start(); looks.assign(1,{}); if(save.n.count("track")) pick=std::clamp(int(save.n["track"]),0,int(trackList().size())-1); for(size_t i=0;i<trackList().size();i++) R.ui.setPic(int(i),root+"/assets/cards/"+trackList()[i].id+".jpg"); ask(pick,true); }
void Game::go(std::function<void()> f){ if(wipe<0){ wipe=0; then=f; sound.play(Sound::WHOOSH,.8f); } }          // a wipe across the screen; f runs while everything is covered
void Game::attract(){ page=HOME; pageT=0; race.start(R.w->trk,1); Body&b=race.b[0]; b.gear=4; float s=R.w->trk.len*(.30f+.1f*(int(t)%5)); race.place(b,s,0,35); b.prog=s; cam=DRONE; rig={}; lastShot=-1; cut=true; }
void Game::ride(){ page=RIDE; pageT=0; race.start(R.w->trk,1); cam=CHASE; rig={}; cut=true; save.n["track"]=pick; save.store(); sound.rewind(); }
bool Game::over(float x,float y,float w,float h){ bool o=mouse.x>=x&&mouse.x<=x+w&&mouse.y>=y&&mouse.y<=y+h; hot|=o; return o; }

void Game::update(float dt,const Keys&k){
    t+=dt; pageT+=dt; mouse=k.mouse; click=k.click; hot=false; auto hit=[&](int a,int b=-1){ for(int p:k.pressed) if(p==a||p==b) return true; return false; }; const bool busy=wipe>=0; toastT-=dt; if(hit(K_M)){ bool on=sound.musicOn<.5f; sound.musicOn=on; save.n["music"]=on; save.store(); toast=on?"MUSIC ON":"MUSIC OFF"; toastT=1.6f; }
    struct Ear{ Game&g; float dt; ~Ear(){ if(!g.race.b.empty()) g.sound.listen(g.race,g.shot.eye,g.shot.at,dt,g.page==HOME?.32f:g.page==PAUSED?0:1,g.page==HOME?.42f:g.page==PAUSED?.75f:0,g.page==PAUSED?.6f:1,g.cut); } } ear{*this,dt};      // whatever happens below, the sound follows at the end
    if(ready){ ready=false; R.w=next; next=nullptr; loaded=asked; if(page==LOADING) go([&]{ attract(); }); else attract(); dim=1; }
    if(wipe>=0){ float w0=wipe; wipe+=dt/.75f; if(w0<.5f&&wipe>=.5f&&then){ auto f=then; then=nullptr; f(); } if(wipe>=1) wipe=-1; }
    dim+=((page==HOME&&loaded!=pick?.85f:0.f)-dim)*(1-expf(-dt*7)); if(page==LOADING) return;
    if(page==HOME&&!busy) homePage(k,dt);
    if(page==PAUSED&&!busy){ if(hit(K_UP,13)){ item=(item+2)%3; sound.play(Sound::CLICK); } if(hit(K_DOWN,1)){ item=(item+1)%3; sound.play(Sound::CLICK); } if(hit(K_ESC)) page=RIDE; else if(hit(K_ENTER,K_SPACE)||(click&&hot)){ if(item==0) page=RIDE; if(item==1) go([&]{ ride(); }); if(item==2) go([&]{ attract(); }); } return; }
    if(page==RIDE&&!busy&&hit(K_ESC)){ page=PAUSED; item=0; return; }
    if(page==PAUSED) return;
    // the race itself always moves in steps of 1/120 s, however fast the pictures come
    auto dn=[&](int a,int b){ return k.down.count(a)||k.down.count(b)?1.f:0.f; }; Input in; in.throttle=dn(K_UP,13); in.brake=dn(K_DOWN,1); in.steer=dn(K_RIGHT,2)-dn(K_LEFT,0); if(page==RIDE&&!busy){ if(hit(K_R)) in.reset=true; if(hit(K_C)){ cam=(cam+1)%4; rig.fresh=true; cut=true; } }
    race.events.clear(); told=0; acc=std::min(acc+dt,.1f); while(acc>=DT*.999f){ race.step(page==HOME||demo?race.autopilot(0,99,99):in); in.reset=false; acc-=DT; if(++steps%2==0&&page==RIDE&&onStep){ int n=int(race.events.size()); onStep(race.events.data()+told,n-told); told=n; } } for(auto&e:race.events) if(e.kind==HIT_RAIL) sound.play(Sound::HIT,e.power*(e.rider?.5f:1)); for(auto&e:race.events) if(e.kind==RESET&&e.rider==0){ cut=true; rig.fresh=true; }
    if(page==HOME){ static const int plan[6]={DRONE,ROADSIDE,LOW,DRONE,ROADSIDE,CHASE}; int s=int(pageT/7.5f); if(s!=lastShot){ lastShot=s; cam=plan[s%6]; rig.fresh=true; cut=true; } }
    shot=cameraFor(race,0,cam,rig,dt,t);
}
void Game::homePage(const Keys&k,float dt){
    int n=int(trackList().size()); auto hit=[&](int a,int b=-1){ for(int p:k.pressed) if(p==a||p==b) return true; return false; };
    int was=pick; if(hit(K_LEFT,0)) pick=(pick+n-1)%n; if(hit(K_RIGHT,2)) pick=(pick+1)%n; if(pick!=was) sound.play(Sound::CLICK); if(pick!=loaded&&pick!=asked&&(asked==loaded||ready)) ask(pick); if(hit(K_ESC)) quit=true;
    if(hit(K_ENTER,K_SPACE)&&loaded==pick) go([&]{ ride(); });
}

// ================================================================ pages
void Game::draw(id<MTLTexture> out,id<MTLCommandBuffer> cb){
    UI&u=R.ui; u.begin(int(out.width),int(out.height)); if(page==LOADING||!R.w){ drawLoading(u); drawWipe(u); R.blank(out,cb); return; }
    if(page==HOME) drawHome(u); else { drawHud(u); if(page==PAUSED) drawPause(u); } if(toastT>0){ float a=std::min(1.f,toastT*3), w=u.width(toast.c_str(),34,BOLD_I)+60; u.box(u.W/2-w/2,92,w,62,K(.62f*a),6,0,0,-.12f); u.text(toast.c_str(),u.W/2,134,34,W(a),BOLD_I,1); } drawWipe(u);
    View v; v.race=&race; v.looks=&looks; v.cam=shot; v.t=t; v.cut=cut; v.black=page==HOME?dim:0; v.blur=page==PAUSED?.85f:0; cut=false; R.render(v,out,cb); }
static void title(UI&u,float x,float y,float s,float a=1){ u.text(GAME_NAME_1,x+4,y+5,s,rgb(0,.35f*a),BLACK_I); float w=u.text(GAME_NAME_1,x,y,s,W(a),BLACK_I,0,-1); u.text(GAME_NAME_2,x+w+s*.17f+4,y+5,s,rgb(0,.35f*a),BLACK_I); u.text(GAME_NAME_2,x+w+s*.17f,y,s,O(a),BLACK_I,0,-1); }
void Game::drawLoading(UI&u){ float cx=u.W/2, w=u.width(GAME_NAME_1,170,BLACK_I,-1)+u.width(GAME_NAME_2,170,BLACK_I,-1)+29; title(u,cx-w/2,520,170); float p=prog; u.box(cx-w/2,575,w,8,W(.16f),4); if(p>.01f) u.box(cx-w/2,575,w*p,8,O(),4); u.text(step.load(),cx-w/2,628,30,W(.65f),SEMI,0,1); }
static void trackLine(UI&u,int i,float cx,float cy,float r,float4 c,float w,float mark=-1){ auto&s=shapeOf(i); std::vector<float2> p; for(auto&q:s.p) p.push_back(simd_make_float2(cx+q.x*r,cy-q.y*r)); u.line(p,w+7,rgb(0,.35f),true); u.line(p,w,c,true); float2 a=p[0],b=p[1],d=simd_normalize(b-a),n=simd_make_float2(-d.y,d.x); u.line({a-n*13,a+n*13},6,W()); if(mark>=0){ float2 m=p[int(mark*p.size())%p.size()]; u.box(m.x-11,m.y-11,22,22,O(),11); u.box(m.x-11,m.y-11,22,22,W(),11,0,3); } }
void Game::drawHome(UI&u){
    float in=smooth01(pageT/.6f), sl=(1-in)*-60; u.fade(0,0,u.W*.62f,u.H,K(.78f*in),K(0)); u.fade(0,u.H*.52f,u.W,u.H*.48f,K(0),K(.86f*in),true);
    title(u,92+sl,196,150,in); u.box(96+sl,226,64,9,O(in),0,0,0,-.35f); u.text("CHOOSE YOUR ROAD",176+sl,238,34,W(.85f*in),BOLD_I,0,3);
    auto&L=trackList(); auto&d=L[pick]; auto&s=shapeOf(pick); float tx=96+sl, ty=u.H-560;
    u.text(d.place,tx,ty,32,O(in),BOLD_I,0,1.5f); u.text(d.name,tx-3,ty+84,92,W(in),BLACK_I); u.text(d.line,tx,ty+130,30,W(.82f*in),MEDIUM);
    char b[64]; float x=tx; auto stat=[&](const char*n,const std::string&v){ u.text(n,x,ty+180,20,W(.55f*in),BOLD,0,2); float w=u.text(v,x,ty+220,40,W(in),BOLD_I); x+=std::max(w,u.width(n,20,BOLD,2))+46; }; snprintf(b,sizeof b,"%.1f KM",s.km); stat("LENGTH",b); snprintf(b,sizeof b,"%d",s.corners); stat("BENDS",b); snprintf(b,sizeof b,"%d",d.laps); stat("LAPS",b); stat("BEST LAP",clockText(save.n.count("best_"+d.id)?save.n["best_"+d.id]:0));
    trackLine(u,pick,u.W-300,u.H*.36f,190,W(in),7,race.b.empty()||loaded!=pick?-1:race.b[0].s/R.w->trk.len);
    drawSong(u,u.W-300,u.H*.36f+262,in);
    // the row of tracks
    float cw=322, ch=cw*.625f, gap=24, y=u.H-292; for(int i=0;i<4;i++){ bool have=i<int(L.size()), sel=i==pick; float px=96+i*(cw+gap)+(1-smooth01((pageT-.08f*i)/.5f))*-90, a=in, lift=sel?10:0; if(have&&over(px,y,cw,ch)){ if(click){ if(sel&&loaded==pick) go([&]{ ride(); }); else pick=i; } lift+=4; }
        if(have){ u.box(px-3,y-lift+8,cw+6,ch,rgb(0,.5f*a),8,22); u.pic(i,px,y-lift,cw,ch,8,simd_make_float4(1,1,1,a*(sel?1:.62f)),-.06f); if(sel) u.box(px-1,y-lift-1,cw+2,ch+2,O(a),9,0,6,-.06f); u.text(L[i].name,px+4,y+ch+34,29,sel?W(a):W(.6f*a),BOLD_I); }
        else { u.box(px,y,cw,ch,W(.07f*a),8,0,0,-.06f); u.box(px,y,cw,ch,W(.28f*a),8,0,2,-.06f); u.text("ROAD NOT BUILT YET",px+cw/2,y+ch/2+9,26,W(.5f*a),BOLD_I,1,1); } }
    float bx=u.W-96; auto key=[&](const char*k,const char*n){ float w=u.width(n,28,SEMI); u.text(n,bx,u.H-44,28,W(.85f*in),SEMI,2); bx-=w+14; float kw=u.width(k,24,BOLD)+24; u.box(bx-kw,u.H-73,kw,38,W(.92f*in),7); u.text(k,bx-kw/2,u.H-45,24,K(in),BOLD,1); bx-=kw+34; }; key("ESC","QUIT"); if(L.size()>1) key("< >","CHOOSE"); key("ENTER","RIDE");
    if(loaded!=pick){ float p=prog; u.box(u.W/2-150,u.H*.45f,300,6,W(.2f),3); u.box(u.W/2-150,u.H*.45f,300*p,6,O(),3); u.text(step.load(),u.W/2,u.H*.45f-18,30,W(.9f),SEMI,1); } }
// a small "now playing": four bars that jump with the beat
void Game::drawSong(UI&u,float x,float y,float a){ std::string n=songName(R.w->trk.def.id); if(n.empty()||a<=0) return; float w=u.width(n.c_str(),30,BOLD_I)+52, x0=x-w/2, b=sound.beat; for(int i=0;i<4;i++){ float h=6+20*fabsf(sinf(3.1416f*(b*.5f+i*.37f)))*(sound.musicOn>.5f?1:0); u.box(x0+i*9,y-h,6,h,O(a),1); } u.text(n.c_str(),x0+52,y,30,W(.9f*a),BOLD_I,0,1); }
void Game::drawHud(UI&u){
    if(page==RIDE&&pageT<7) drawSong(u,230,u.H-60,smooth01(pageT*2-1)*smooth01((7-pageT)*1.5f));
    const Body&b=race.b[0]; char s[32]; u.fade(u.W-620,u.H-330,620,330,K(0),K(.34f)); snprintf(s,sizeof s,"%.0f",b.speed*3.6f); float x=u.W-76,y=u.H-82; u.text(s,x+3,y+4,158,rgb(0,.4f),BLACK_I,2); u.text(s,x,y,158,W(),BLACK_I,2,-2); u.text("KM/H",x-2,y+36,30,W(.75f),BOLD_I,2,2);
    float bw=340, x0=x-bw, yy=y-158; for(int i=0;i<24;i++){ bool on=i/24.f<b.rpm, red=i>20; u.box(x0+i*bw/24,yy,bw/24-4,20,on?(red?rgb(0xFF2A1A):O()):W(.20f),2,0,0,-.35f); } snprintf(s,sizeof s,"%d",b.gear); u.text(s,x0-24,yy+27,70,W(),BLACK_I,2); }
void Game::drawPause(UI&u){
    u.fade(0,0,u.W,u.H,K(.55f),K(.55f)); float x=u.W/2-250,y=360; title(u,x,y-60,96); const char*n[3]={"BACK TO THE RACE","START AGAIN","HOME"}; for(int i=0;i<3;i++){ float yy=y+i*92; if(over(x,yy,500,76)) item=i; bool on=i==item; u.box(x,yy,500,76,on?O():W(.10f),6,0,0,-.12f); u.text(n[i],x+34,yy+52,42,on?W():W(.85f),BOLD_I); } }
void Game::drawWipe(UI&u){ if(wipe<0) return; float w=u.W*1.5f, e=smooth01(wipe)*2-1; for(int i=0;i<2;i++){ float x=(e*1.25f+(i?-.0f:(wipe<.5f?.10f:-.10f)))*(u.W*1.15f)-w/2+u.W/2; u.box(x,-20,w,u.H+40,i?K():O(),0,0,0,-.28f); } }
