// Window, keyboard, mouse, and the self-recorder.
//   ./rash                                              play
//   ./rash --clip out.mp4 --script "w3 right w1 enter w9"    film the game being used: w = wait seconds, or a key, + and - hold and let go, @900 jumps to 900 m, # takes a picture
//   ./rash --clip out.mp4 --secs 10 --s 900             film a computer rider, starting 900 m into the lap
//   ./rash --replay ride.bin --clip out.mp4             film a ride somebody really rode
//   ./rash --shot out.png --s 900                       one picture
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "game.h"
#include <sstream>
#include "../third_party/stb_image_write.h"
static std::string root;
static id<MTLTexture> target(Renderer&R,int w,int h){ MTLTextureDescriptor*d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:w height:h mipmapped:NO]; d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead; d.storageMode=MTLStorageModeShared; return [R.dev newTextureWithDescriptor:d]; }

// ---------------------------------------------------------------- rides on disk: every rider and every bang, 60 times a second
struct RideHead { char magic[4]={'K','M','0','3'}; int32_t body=sizeof(Body), riders=1; char track[20]={}; };
struct Ride { RideHead h; std::vector<Body> f; std::vector<std::vector<Event>> ev; int frames() const { return int(f.size())/h.riders; }
    bool read(const std::string&p){ FILE*i=fopen(p.c_str(),"rb"); if(!i) return false; bool ok=fread(&h,sizeof h,1,i)==1&&!memcmp(h.magic,"KM03",4)&&h.body==sizeof(Body); std::vector<Body> b(ok?h.riders:1); int32_t n; while(ok&&fread(b.data(),sizeof(Body),h.riders,i)==size_t(h.riders)&&fread(&n,4,1,i)==1&&n>=0&&n<1000){ std::vector<Event> e(n); if(n&&fread(e.data(),sizeof(Event),n,i)!=size_t(n)) break; f.insert(f.end(),b.begin(),b.end()); ev.push_back(e); } fclose(i); return ok&&f.size(); } };

// ---------------------------------------------------------------- the recorder
struct Film { FILE*pipe=nullptr,*raw[2]={}; Sound*ear=nullptr; std::string file; int w,h; std::vector<uint8_t> px; id<MTLTexture> tex; double gpu=0; int n=0;
    void open(const std::string&f,int fps=60){ file=f; char cmd[1200]; snprintf(cmd,sizeof cmd,"ffmpeg -v error -y -f rawvideo -pix_fmt bgra -s %dx%d -r %d -i - -c:v hevc_videotoolbox -tag:v hvc1 -b:v 45M -pix_fmt yuv420p '%s.video.mp4'",w,h,fps,f.c_str()); pipe=popen(cmd,"w"); raw[0]=fopen((f+".mix.raw").c_str(),"wb"); raw[1]=fopen((f+".fx.raw").c_str(),"wb"); }
    // two sound tracks: 1 = everything, 2 = without the music, so an editor can put a voice over it
    void close(){ pclose(pipe); pipe=nullptr; std::string v=file+".video.mp4", a=file+".mix.raw", b=file+".fx.raw"; for(auto*r:raw) fclose(r); std::string r=" -f f32le -ar 48000 -ac 2 -i '"; std::string c="ffmpeg -v error -y -i '"+v+"'"+r+a+"'"+r+b+"' -map 0:v -map 1:a -map 2:a -c:v copy -tag:v hvc1 -c:a aac -b:a 256k -metadata:s:a:0 title='All sound' -metadata:s:a:1 title='Without music' -disposition:a:1 0 -movflags +faststart '"+file+"'"; if(system(c.c_str())==0) for(auto&t:{v,a,b}) remove(t.c_str()); }
    void hear(){ static float s[4][800],m[1600]; if(ear) ear->render(s[0],s[1],s[2],s[3],800); else memset(s,0,sizeof s); for(int k=0;k<2;k++){ for(int i=0;i<800;i++){ m[i*2]=s[k*2][i]; m[i*2+1]=s[k*2+1][i]; } fwrite(m,4,1600,raw[k]); } }
    void take(Renderer&R,id<MTLCommandBuffer> cb,bool keep){ [cb commit]; [cb waitUntilCompleted]; if(cb.error) fprintf(stderr,"%s\n",cb.error.localizedDescription.UTF8String); gpu+=cb.GPUEndTime-cb.GPUStartTime; n++; R.readStamps(); if(pipe||keep) [tex getBytes:px.data() bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0]; if(pipe){ fwrite(px.data(),1,px.size(),pipe); hear(); } }
    void picture(const std::string&f){ for(size_t i=0;i<px.size();i+=4){ std::swap(px[i],px[i+2]); px[i+3]=255; } if(f.find(".jpg")!=std::string::npos) stbi_write_jpg(f.c_str(),w,h,4,px.data(),94); else stbi_write_png(f.c_str(),w,h,4,px.data(),w*4); } };
static int offline(int argc,char**argv){
    std::map<std::string,std::string> o; for(int i=1;i<argc;i++) if(!strncmp(argv[i],"--",2)) o[argv[i]+2]=i+1<argc?argv[i+1]:""; auto num=[&](const char*k,float d){ return o.count(k)&&o[k].size()?float(atof(o[k].c_str())):d; };
    Film F; F.w=2560; F.h=1440; if(o.count("size")) sscanf(o["size"].c_str(),"%dx%d",&F.w,&F.h); F.px.resize(size_t(F.w)*F.h*4); Renderer R; R.init(root); R.ss=num("ss",.75f); R.resize(F.w,F.h,R.ss,R.ss); F.tex=target(R,F.w,F.h); if(o.count("clip")) F.open(o["clip"]); const std::string shot=o["shot"];
    if(o.count("script")){                                     // press the keys written in the script
        Game G(R,root); G.wait=true; F.ear=&G.sound; G.demo=o.count("demo"); if(o.count("track")) for(size_t i=0;i<trackList().size();i++) if(trackList()[i].id==o["track"]) G.first=int(i); G.start(); static const std::map<std::string,int> name={{"left",K_LEFT},{"right",K_RIGHT},{"up",K_UP},{"down",K_DOWN},{"enter",K_ENTER},{"esc",K_ESC},{"c",K_C},{"r",K_R},{"m",K_M}}; std::istringstream ss(o["script"]); std::string w; Keys k; auto run=[&](float secs){ for(int i=0;i<int(secs*60);i++) @autoreleasepool{ G.update(1/60.f,k); k.pressed.clear(); id<MTLCommandBuffer> cb=[R.q commandBuffer]; G.draw(F.tex,cb); F.take(R,cb,shot.size()); } };
        while(ss>>w){ if(w[0]=='w'&&(isdigit(w[1])||w[1]=='.')) run(atof(w.c_str()+1)); else if(w[0]=='#'){ if(shot.size()){ run(1/60.f); static int no=0; std::string f=shot; f.insert(f.rfind('.'),"-"+std::to_string(++no)); auto keep=F.px; F.picture(f); F.px=keep; } } else if(w[0]=='@') G.jump(atof(w.c_str()+1)); else if(w[0]=='+') k.down.insert(name.at(w.substr(1))); else if(w[0]=='-') k.down.erase(name.at(w.substr(1))); else k.pressed.push_back(name.at(w)); }
    } else {
        Ride ride; std::string track=o.count("track")?o["track"]:"coast"; float secs=num("secs",shot.empty()?10:1.5f), from=num("from",0), lane=num("lane",99), vmax=num("vmax",99), s0=num("s",-1); if(o.count("replay")){ if(!ride.read(o["replay"])){ fprintf(stderr,"cannot read ride\n"); return 1; } track=ride.h.track; secs=std::min(secs,ride.frames()/60.f-from); }
        int k=0; for(size_t i=0;i<trackList().size();i++) if(trackList()[i].id==track) k=int(i); R.loadModels(); R.w=R.build(trackList()[k]); const Track&T=R.w->trk; Race g; g.start(T,1); if(s0>=0){ g.b[0].gear=4; g.place(g.b[0],s0,lane>50?T.val(T.line,s0):lane,std::min(num("speed",40),T.val(T.vmax,s0))); g.b[0].prog=s0; } CamRig rig; Show show; std::vector<Look> looks(1); int cam=int(num("cam",0)), n=int(secs*60); Sound snd; F.ear=&snd; if(F.pipe) snd.song(std::make_shared<Tune>(tuneFor(track,root+"/assets/cache")));
        if(o.count("sweep")){ std::vector<std::pair<float,int>> ms; float all=0; for(int s=0;s<int(T.len);s+=int(num("sweep",100))){ g.start(T,1); g.b[0].gear=4; g.place(g.b[0],s,T.val(T.line,s),30); rig={}; float a=0; for(int i=0;i<7;i++) @autoreleasepool{ for(int q=0;q<2;q++) g.step(g.autopilot(0,99,vmax)); View v; v.cam=cameraFor(g,0,cam,rig,1/60.f,i/60.f); v.cut=i==0; v.race=&g; v.looks=&looks; v.t=i/60.f; R.ui.begin(F.w,F.h); id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(v,F.tex,cb); double g0=F.gpu; F.take(R,cb,false); if(i>=3) a+=float(F.gpu-g0)*250; } ms.push_back({a,s}); all+=a; } std::sort(ms.rbegin(),ms.rend()); printf("average %.1f ms, lightest %.1f, heaviest:",all/ms.size(),ms.back().first); for(int i=0;i<8;i++) printf(" %.1f at %d m;",ms[i].first,ms[i].second); puts(""); R.printStamps(); return 0; }
        if(o.count("tour")){ std::istringstream ts(o["tour"]); std::string w; int no=0; while(ts>>w){ float s=0; int c=0; sscanf(w.c_str(),"%f:%d",&s,&c); g.start(T,1); g.b[0].gear=4; g.place(g.b[0],s,T.val(T.line,s),std::min(42.f,T.val(T.vmax,s))); g.b[0].prog=s; rig={}; for(int i=0;i<=n;i++) @autoreleasepool{ g.events.clear(); for(int k=0;k<2;k++) g.step(g.autopilot(0,99,vmax)); View v; v.cam=cameraFor(g,0,c,rig,1/60.f,i/60.f); show.step(g,*R.w,1/60.f,v.cam.eye,i==0); if(i<n-28) continue; v.sprites=&show.spr; v.rain=show.rain; v.cut=i==n-28; v.race=&g; v.looks=&looks; v.t=i/60.f; R.ui.begin(F.w,F.h); id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(v,F.tex,cb); F.take(R,cb,i==n); } std::string f=shot; size_t dot=f.rfind('.'); f.insert(dot,"-"+std::to_string(++no)); F.picture(f); } printf("%d pictures, graphics %.1f ms a frame\n",no,F.gpu/F.n*1000); R.printStamps(); return 0; }
        for(int i=0;i<=n;i++) @autoreleasepool{
            if(ride.f.size()){ int fr=std::min(int(from*60)+i,ride.frames()-1); for(int q=0;q<ride.h.riders;q++) g.b[q]=ride.f[size_t(fr)*ride.h.riders+q]; g.events=ride.ev[fr]; g.t=i/60.f; } else { g.events.clear(); g.step(g.autopilot(0,lane,vmax)); g.step(g.autopilot(0,lane,vmax)); }
            bool cut=rig.fresh; View v; v.cam=cameraFor(g,0,cam,rig,1/60.f,i/60.f); for(auto&e:g.events) if(e.kind==HIT_RAIL) snd.play(Sound::HIT,e.power); snd.listen(g,v.cam.eye,v.cam.at,1/60.f,1,0,1,cut); show.step(g,*R.w,1/60.f,v.cam.eye,cut); v.sprites=&show.spr; v.rain=show.rain; if(shot.size()&&i<n-32) continue; v.race=&g; v.looks=&looks; v.t=i/60.f; R.ui.begin(F.w,F.h); id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(v,F.tex,cb); F.take(R,cb,i==n); }
        const Body&b=g.b[0]; printf("%.0f km/h, gear %d, %.0f m into the lap, %.2f m right of centre\n",b.speed*3.6f,b.gear,b.s,b.d); }
    if(F.pipe) F.close(); if(shot.size()) F.picture(shot); R.printStamps(); printf("graphics %.1f ms a frame\n",F.gpu/std::max(F.n,1)*1000); return 0;
}

// ---------------------------------------------------------------- the game in a window
@interface Screen : NSView @end
static Keys keys;
@implementation Screen
- (BOOL)acceptsFirstResponder{return YES;} - (BOOL)wantsUpdateLayer{return YES;} - (BOOL)acceptsFirstMouse:(NSEvent*)e{return YES;}
- (CALayer*)makeBackingLayer{return [CAMetalLayer layer];}
- (void)keyDown:(NSEvent*)e{ keys.down.insert(e.keyCode); if(!e.isARepeat) keys.pressed.push_back(e.keyCode); }
- (void)keyUp:(NSEvent*)e{ keys.down.erase(e.keyCode); }
- (void)at:(NSEvent*)e{ NSPoint p=[self convertPoint:e.locationInWindow fromView:nil]; float k=1080/self.bounds.size.height; keys.mouse=simd_make_float2(p.x*k,1080-p.y*k); }
- (void)mouseMoved:(NSEvent*)e{ [self at:e]; } - (void)mouseDragged:(NSEvent*)e{ [self at:e]; } - (void)mouseDown:(NSEvent*)e{ [self at:e]; keys.click=true; }
@end
@interface App : NSObject<NSApplicationDelegate,NSWindowDelegate> @end
@implementation App{ NSWindow*win; Screen*view; Renderer R; std::unique_ptr<Game> G; double last,fpsT; float gt; FILE*rec; int fpsN,slow,late; Game::Page was; dispatch_semaphore_t gate; }
- (void)applicationDidFinishLaunching:(NSNotification*)n{
    NSRect s=[NSScreen mainScreen].visibleFrame; float w=std::min(1600.,s.size.width*.94), h=w*9/16; win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,w,h) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    win.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary; win.acceptsMouseMovedEvents=YES; view=[Screen new]; view.wantsLayer=YES; win.contentView=view; win.title=@GAME_NAME_1 " " GAME_NAME_2; win.delegate=self; [win center]; [win makeKeyAndOrderFront:nil]; [win makeFirstResponder:view]; [NSApp activateIgnoringOtherApps:YES]; if(!getenv("WINDOW")) [win toggleFullScreen:nil];
    R.init(root); CAMetalLayer*l=(CAMetalLayer*)view.layer; l.device=R.dev; l.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; l.framebufferOnly=YES; l.maximumDrawableCount=3; [self fit]; gate=dispatch_semaphore_create(2); G=std::make_unique<Game>(R,root); G->demo=getenv("DEMO")!=nullptr; __weak App*me=self; G->onStep=[me](const Event*e,int n){ [me keep:e count:n]; }; G->start(); last=CACurrentMediaTime();
    CADisplayLink*dl=[view displayLinkWithTarget:self selector:@selector(frame:)]; [dl addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
- (void)fit{ CAMetalLayer*l=(CAMetalLayer*)view.layer; float s=win.backingScaleFactor; int w=int(view.bounds.size.width*s), h=int(view.bounds.size.height*s); if(w<64||h<64) return; float most=getenv("MAXW")?atof(getenv("MAXW")):2560; if(w>most){ h=int(h*most/w); w=int(most); } w&=~1; h&=~1; if(w==R.OW&&h==R.OH) return; id<MTLCommandBuffer> cb=[R.q commandBuffer]; [cb commit]; [cb waitUntilCompleted]; l.drawableSize=CGSizeMake(w,h); R.resize(w,h,.40f,.80f); }
- (void)record{ if(G->page==Game::RIDE&&was!=Game::RIDE&&was!=Game::PAUSED){ if(rec) fclose(rec); NSString*d=[@(root.c_str()) stringByAppendingPathComponent:@"rides"]; [[NSFileManager defaultManager]createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; NSDateFormatter*df=[NSDateFormatter new]; df.dateFormat=@"yyyyMMdd-HHmmss"; rec=fopen([d stringByAppendingFormat:@"/%@.bin",[df stringFromDate:[NSDate date]]].UTF8String,"wb"); RideHead rh; rh.riders=int(G->race.b.size()); strncpy(rh.track,R.w->trk.def.id.c_str(),19); if(rec) fwrite(&rh,sizeof rh,1,rec); } if(G->page==Game::HOME&&rec){ fclose(rec); rec=nullptr; } was=G->page; }
- (void)keep:(const Event*)e count:(int32_t)n{ if(!rec) return; auto&r=G->race; fwrite(r.b.data(),sizeof(Body),r.b.size(),rec); fwrite(&n,4,1,rec); fwrite(e,sizeof(Event),n,rec); }
- (void)frame:(CADisplayLink*)dl{ @autoreleasepool{
    [self fit]; if(dispatch_semaphore_wait(gate,dispatch_time(DISPATCH_TIME_NOW,40*NSEC_PER_MSEC))) return; id<CAMetalDrawable> dr=[(CAMetalLayer*)view.layer nextDrawable]; if(!dr){ dispatch_semaphore_signal(gate); return; }
    double now=CACurrentMediaTime(), dt=std::min(now-last,.05); last=now; gt+=dt; for(int k:keys.pressed) if(k==3) [win toggleFullScreen:nil]; G->update(dt,keys); keys.pressed.clear(); keys.click=false; if(G->quit){ [NSApp terminate:nil]; return; } [self record];
    id<MTLCommandBuffer> cb=[R.q commandBuffer]; G->draw(dr.texture,cb); [cb presentDrawable:dr]; __weak App*me=self; auto sem=gate; [cb addCompletedHandler:^(id<MTLCommandBuffer> c){ float ms=(c.GPUEndTime-c.GPUStartTime)*1000; dispatch_semaphore_signal(sem); dispatch_async(dispatch_get_main_queue(),^{ App*s=me; if(s) s->R.gpuMs+=(ms-s->R.gpuMs)*.14f; }); }]; [cb commit];
    // keep 60 pictures a second by drawing slightly fewer dots when the scene is heavy
    // (the chip lowers its clock when it is not busy, so only a time close to the limit, or a missed picture, means "too heavy")
    if(dt>.021&&gt>2) late=std::min(late+1,6); if(++slow%5==0&&gt>1&&G->page!=Game::LOADING){ if(R.gpuMs>15.7f||late>=2){ R.ss=std::max(R.ssMin,R.ss*std::clamp(sqrtf(15.1f/std::max(R.gpuMs,15.2f)),.90f,.985f)); late=0; } else if(R.gpuMs<14.9f) R.ss=std::min(R.ssMax,R.ss+.006f); if(slow%60==0) late=0; }
    fpsN++; if(now-fpsT>1){ if(getenv("LOG")) fprintf(stderr,"%.0f fps, graphics %.1f ms, drawn at %d x %d for %d x %d, %.0f km/h\n",fpsN/(now-fpsT),R.gpuMs,R.W,R.H,R.OW,R.OH,G->race.b.empty()?0.f:G->race.b[0].speed*3.6f); fpsT=now; fpsN=0; }
}}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)a{return YES;}
- (void)applicationWillTerminate:(NSNotification*)n{ if(rec)fclose(rec); G->sound.stop(); }
@end
int main(int argc,char**argv){ @autoreleasepool{
    root=[[[NSProcessInfo processInfo].arguments[0] stringByResolvingSymlinksInPath] stringByDeletingLastPathComponent].UTF8String; if(root.empty())root=".";
    for(int i=1;i<argc;i++){ std::string a=argv[i]; if(!strncmp(argv[i],"--",2)) return offline(argc,argv); }      // any option means: film or measure, no window
    [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; App*a=[App new]; [NSApp setDelegate:a]; [NSApp run]; } }
