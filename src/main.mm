// Window, keyboard, and the self-recorder.
//   ./rash                                       play
//   ./rash --clip out.mp4 --secs 10 --s 900      film a computer rider, starting 900 m into the lap
//   ./rash --replay ride.bin --clip out.mp4      film a ride somebody really rode
//   ./rash --shot out.png --s 900                one picture
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "camera.h"
#include <set>
#include "../third_party/stb_image_write.h"
static std::string root;
static id<MTLTexture> target(Renderer&R,int w,int h){ MTLTextureDescriptor*d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:w height:h mipmapped:NO]; d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead; d.storageMode=MTLStorageModeShared; return [R.dev newTextureWithDescriptor:d]; }

// ---------------------------------------------------------------- rides on disk: every rider, 60 times a second
struct RideHead { char magic[4]={'K','M','0','2'}; int32_t body=sizeof(Body), riders=1; char track[20]={}; };
struct Ride { RideHead h; std::vector<Body> f; int frames() const { return int(f.size())/h.riders; }
    bool read(const std::string&p){ FILE*i=fopen(p.c_str(),"rb"); if(!i) return false; bool ok=fread(&h,sizeof h,1,i)==1&&!memcmp(h.magic,"KM02",4)&&h.body==sizeof(Body); Body b; while(ok&&fread(&b,sizeof b,1,i)==1) f.push_back(b); fclose(i); return ok&&f.size(); } };

static void hud(UI&u,const Race&r){
    const Body&b=r.b[0]; float4 w=rgb(PAPER), sh=rgb(0,.45f); char s[32]; snprintf(s,sizeof s,"%.0f",b.speed*3.6f); float x=u.W-70,y=u.H-70; u.text(s,x+3,y+4,150,sh,BLACK_I,2); u.text(s,x,y,150,w,BLACK_I,2); u.text("KM/H",x,y+34,30,rgb(PAPER,.8f),BOLD_I,2,2); float top=.0f; (void)top;
    float bw=330, x0=x-bw, yy=y-150; for(int i=0;i<22;i++){ bool on=i/22.f<b.rpm; u.box(x0+i*bw/22,yy,bw/22-4,18,on?(i>18?rgb(0xFF2A00):rgb(ORANGE)):rgb(0xFFFFFF,.22f),2,0,0,-.35f); } snprintf(s,sizeof s,"%d",b.gear); u.text(s,x0-26,yy+24,64,w,BLACK_I,2);
}

static int offline(int argc,char**argv){
    std::string clip,shot,replay,track="coast"; float secs=10,s0=-1,lane=99,vmax=99,from=0,ss=.75f,speed=40; int cam=0,OW=2560,OH=1440; bool hudOn=false;
    for(int i=1;i<argc;i++){ std::string a=argv[i]; const char*v=i+1<argc?argv[i+1]:""; if(a=="--clip")clip=v; if(a=="--shot")shot=v; if(a=="--replay")replay=v; if(a=="--secs")secs=atof(v); if(a=="--cam")cam=atoi(v); if(a=="--vmax")vmax=atof(v); if(a=="--from")from=atof(v); if(a=="--s")s0=atof(v); if(a=="--lane")lane=atof(v); if(a=="--ss")ss=atof(v); if(a=="--track")track=v; if(a=="--speed")speed=atof(v); if(a=="--size") sscanf(v,"%dx%d",&OW,&OH); if(a=="--hud") hudOn=true; }
    Ride ride; if(!replay.empty()){ if(!ride.read(replay)){ fprintf(stderr,"cannot read ride %s\n",replay.c_str()); return 1; } track=ride.h.track; secs=std::min(secs,ride.frames()/60.f-from); }
    Renderer R; R.init(root); R.ss=ss; R.resize(OW,OH,ss,ss); Track T; int k=0; for(size_t i=0;i<trackList().size();i++) if(trackList()[i].id==track) k=int(i); T.build(trackList()[k],root+"/assets/cache",nullptr); R.load(T);
    id<MTLTexture> tex=target(R,OW,OH); std::vector<uint8_t> px(size_t(OW)*OH*4); Race g; g.start(T,1); if(s0>=0){ g.b[0].gear=4; g.place(g.b[0],s0,lane>50?T.val(T.line,s0):lane,std::min(speed,T.val(T.vmax,s0))); g.b[0].prog=s0; } CamRig rig; std::vector<Look> looks(1); FILE*pipe=nullptr;
    if(!clip.empty()){ char cmd[1200]; snprintf(cmd,sizeof cmd,"ffmpeg -v error -y -f rawvideo -pix_fmt bgra -s %dx%d -r 60 -i - -c:v hevc_videotoolbox -tag:v hvc1 -b:v 45M -pix_fmt yuv420p -movflags +faststart '%s'",OW,OH,clip.c_str()); pipe=popen(cmd,"w"); }
    double gpu=0; int gn=0, n=shot.empty()?int(secs*60):int(secs==10?90:secs*60); 
    for(int i=0;i<=n;i++){ @autoreleasepool{
        if(ride.f.size()){ int fr=std::min(int(from*60)+i,ride.frames()-1); for(int q=0;q<ride.h.riders;q++) g.b[q]=ride.f[size_t(fr)*ride.h.riders+q]; g.t=i/60.f; } else { g.events.clear(); Input in=g.autopilot(0,lane,vmax); g.step(in); g.step(g.autopilot(0,lane,vmax)); }
        Camera c=cameraFor(g,0,cam,rig,1/60.f,i/60.f); if(shot.size()&&i<n-32) continue;
        View v; v.race=&g; v.looks=&looks; v.cam=c; v.t=i/60.f; R.ui.begin(OW,OH); if(hudOn) hud(R.ui,g);
        id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(v,tex,cb); [cb commit]; [cb waitUntilCompleted]; if(cb.error) fprintf(stderr,"%s\n",cb.error.localizedDescription.UTF8String); gpu+=cb.GPUEndTime-cb.GPUStartTime; gn++; R.readStamps();
        if(pipe||i==n) [tex getBytes:px.data() bytesPerRow:OW*4 fromRegion:MTLRegionMake2D(0,0,OW,OH) mipmapLevel:0]; if(pipe) fwrite(px.data(),1,px.size(),pipe);
    }}
    if(pipe) pclose(pipe);
    if(!shot.empty()){ for(size_t i=0;i<px.size();i+=4){ std::swap(px[i],px[i+2]); px[i+3]=255; } if(shot.find(".jpg")!=std::string::npos) stbi_write_jpg(shot.c_str(),OW,OH,4,px.data(),94); else stbi_write_png(shot.c_str(),OW,OH,4,px.data(),OW*4); }
    R.printStamps(); const Body&b=g.b[0]; printf("graphics %.1f ms a frame; %.0f km/h, gear %d, %.0f m into the lap, %.2f m right of centre\n",gpu/std::max(gn,1)*1000,b.speed*3.6f,b.gear,b.s,b.d); return 0;
}

// ---------------------------------------------------------------- the game in a window
@interface Screen : NSView @end
static std::set<int> keys; static std::vector<int> pressed;
@implementation Screen
- (BOOL)acceptsFirstResponder{return YES;} - (BOOL)wantsUpdateLayer{return YES;}
- (CALayer*)makeBackingLayer{return [CAMetalLayer layer];}
- (void)keyDown:(NSEvent*)e{ keys.insert(e.keyCode); if(!e.isARepeat) pressed.push_back(e.keyCode); }
- (void)keyUp:(NSEvent*)e{ keys.erase(e.keyCode); }
@end
@interface App : NSObject<NSApplicationDelegate,NSWindowDelegate> @end
@implementation App{ NSWindow*win; Screen*view; Renderer R; Track T; Race g; CamRig rig; std::vector<Look> looks; double last,acc,fpsT; float gt; FILE*rec; int tick,fpsN,cam,slow,late; bool cut; dispatch_semaphore_t gate; }
- (void)applicationDidFinishLaunching:(NSNotification*)n{
    NSRect s=[NSScreen mainScreen].visibleFrame; float w=std::min(1600.,s.size.width*.94), h=w*9/16; win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,w,h) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    win.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary; view=[Screen new]; view.wantsLayer=YES; win.contentView=view; win.title=@"Knuckle Mile"; win.delegate=self; [win center]; [win makeKeyAndOrderFront:nil]; [win makeFirstResponder:view]; [NSApp activateIgnoringOtherApps:YES]; if(!getenv("WINDOW")) [win toggleFullScreen:nil];
    R.init(root); CAMetalLayer*l=(CAMetalLayer*)view.layer; l.device=R.dev; l.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; l.framebufferOnly=YES; l.maximumDrawableCount=3; T.build(trackList()[0],root+"/assets/cache",nullptr); [self fit]; R.load(T); looks.resize(1); g.start(T,1); gate=dispatch_semaphore_create(2);
    NSString*d=[@(root.c_str()) stringByAppendingPathComponent:@"rides"]; [[NSFileManager defaultManager]createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; NSDateFormatter*df=[NSDateFormatter new]; df.dateFormat=@"yyyyMMdd-HHmmss"; rec=fopen([d stringByAppendingFormat:@"/%@.bin",[df stringFromDate:[NSDate date]]].UTF8String,"wb"); RideHead rh; strncpy(rh.track,T.def.id.c_str(),19); if(rec) fwrite(&rh,sizeof rh,1,rec);
    last=CACurrentMediaTime(); CADisplayLink*dl=[view displayLinkWithTarget:self selector:@selector(frame:)]; [dl addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
- (void)fit{ CAMetalLayer*l=(CAMetalLayer*)view.layer; float s=win.backingScaleFactor; int w=int(view.bounds.size.width*s), h=int(view.bounds.size.height*s); if(w<64||h<64) return; float most=getenv("MAXW")?atof(getenv("MAXW")):2560; if(w>most){ h=int(h*most/w); w=int(most); } w&=~1; h&=~1; if(w==R.OW&&h==R.OH) return; id<MTLCommandBuffer> cb=[R.q commandBuffer]; [cb commit]; [cb waitUntilCompleted]; l.drawableSize=CGSizeMake(w,h); R.resize(w,h,.40f,.67f); fprintf(stderr,"screen %d x %d\n",w,h); }
- (void)frame:(CADisplayLink*)dl{ @autoreleasepool{
    [self fit]; if(dispatch_semaphore_wait(gate,dispatch_time(DISPATCH_TIME_NOW,40*NSEC_PER_MSEC))) return; id<CAMetalDrawable> dr=[(CAMetalLayer*)view.layer nextDrawable]; if(!dr){ dispatch_semaphore_signal(gate); return; }
    double now=CACurrentMediaTime(), dt=std::min(now-last,.05); last=now; acc+=dt; gt+=dt; bool reset=false; for(int k:pressed){ if(k==8){ cam=(cam+1)%4; rig.fresh=true; } if(k==15) reset=true; if(k==3) [win toggleFullScreen:nil]; if(k==53) [NSApp terminate:nil]; } pressed.clear();
    auto k=[&](int a,int b){ return keys.count(a)||keys.count(b)?1.f:0.f; }; Input in; in.throttle=k(126,13); in.brake=k(125,1); in.steer=k(124,2)-k(123,0); in.reset=reset; g.events.clear();
    while(acc>=DT){ g.step(getenv("DEMO")?g.autopilot(0,99,99):in); in.reset=false; acc-=DT; if(++tick%2==0&&rec) fwrite(g.b.data(),sizeof(Body),g.b.size(),rec); } for(auto&e:g.events) if(e.kind==RESET) cut=true;
    View v; v.race=&g; v.looks=&looks; v.cam=cameraFor(g,0,cam,rig,dt,gt); v.t=gt; v.cut=cut; if(cut){ rig.fresh=true; } cut=false; R.ui.begin(R.OW,R.OH); hud(R.ui,g);
    id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(v,dr.texture,cb); [cb presentDrawable:dr]; __weak App*me=self; auto sem=gate; [cb addCompletedHandler:^(id<MTLCommandBuffer> c){ float ms=(c.GPUEndTime-c.GPUStartTime)*1000; dispatch_semaphore_signal(sem); dispatch_async(dispatch_get_main_queue(),^{ App*s=me; if(s) s->R.gpuMs+=(ms-s->R.gpuMs)*.08f; }); }]; [cb commit];
    // keep 60 pictures a second by drawing slightly fewer dots when the scene is heavy
    // (the chip lowers its clock when it is not busy, so only a time close to the limit, or a missed picture, means "too heavy")
    if(dt>.021&&gt>2) late=std::min(late+1,6); if(++slow%6==0&&gt>1){ if(R.gpuMs>15.9f||late>=2){ R.ss=std::max(R.ssMin,R.ss-.015f); late=0; } else if(R.gpuMs<15.1f) R.ss=std::min(R.ssMax,R.ss+.008f); if(slow%60==0) late=0; }
    fpsN++; if(now-fpsT>1){ if(getenv("LOG")) fprintf(stderr,"%.0f fps, graphics %.1f ms, drawn at %d x %d, %.0f km/h\n",fpsN/(now-fpsT),R.gpuMs,R.W,R.H,g.b[0].speed*3.6f); fpsT=now; fpsN=0; }
}}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)a{return YES;}
- (void)applicationWillTerminate:(NSNotification*)n{ if(rec)fclose(rec); }
@end
int main(int argc,char**argv){ @autoreleasepool{
    root=[[[NSProcessInfo processInfo].arguments[0] stringByResolvingSymlinksInPath] stringByDeletingLastPathComponent].UTF8String; if(root.empty())root=".";
    for(int i=1;i<argc;i++){ std::string a=argv[i]; if(a=="--clip"||a=="--shot") return offline(argc,argv); }
    [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; App*a=[App new]; [NSApp setDelegate:a]; [NSApp run]; } }
