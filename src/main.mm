// Window, keyboard, and the self-recorder.
//   ./rash                              play (arrows or WASD, R restart, C camera)
//   ./rash --clip out.mp4 --secs 10     film the fixed test shot
//   ./rash --replay ride.bin --clip out.mp4 --cam 1
//   ./rash --shot out.png --at 6
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include "renderer.h"
#include "math.h"
#include <set>
#include <vector>
#include <string>
#include "../third_party/stb_image_write.h"
static Camera cameraFor(const Game&g,int mode,Camera*prev,float dt){
    const Bike&b=g.p; float3 pos{b.x,b.y,b.z}, f{sinf(b.yaw),0,cosf(b.yaw)}, r{cosf(b.yaw),0,-sinf(b.yaw)}; Camera c; float v=b.speed;
    if(mode==0){ c.eye=pos-f*(3.9f+v*.012f)+float3{0,1.75f,0}+r*(b.lean*.5f); c.at=pos+f*6+float3{0,1.05f,0}; c.fov=58+v*.34f; c.roll=-b.lean*.28f; }
    if(mode==1){ c.eye=pos+r*2.6f+f*.5f+float3{0,.8f,0}; c.at=pos+float3{0,.8f,0}; c.fov=52; }
    if(mode==2){ c.eye=pos+f*4.2f-r*1.1f+float3{0,.7f,0}; c.at=pos+float3{0,.9f,0}; c.fov=48; }
    if(mode==3){ c.eye=pos+f*.25f+float3{0,1.45f,0}+r*(b.lean*.6f); c.at=c.eye+f*10-float3{0,1.2f,0}; c.fov=78; c.roll=-b.lean*.8f; }
    if(prev&&mode==0&&dt>0){ float k=1-expf(-dt*9); float3 want=c.eye-pos, had=prev->eye; c.eye=pos+had+(want-had)*k; c.fov=prev->fov+(c.fov-prev->fov)*k; c.roll=prev->roll+(c.roll-prev->roll)*k; }
    { float gh=terrain(c.eye.x,c.eye.z,8)+.45f; if(c.eye.y<gh) c.eye.y=gh; }
    if(prev){ *prev=c; prev->eye=c.eye-pos; } return c;
}
static std::string root;
static id<MTLTexture> target(Renderer&R,int w,int h){ MTLTextureDescriptor*d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:w height:h mipmapped:NO]; d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead; d.storageMode=MTLStorageModeShared; return [R.dev newTextureWithDescriptor:d]; }
static int offline(int argc,char**argv,int W,int H){
    std::string clip,shot,replay,sky="kloppenheim_06_puresky"; float secs=10,at=6,lane=1.8f,vmax=52,from=0; int cam=0,RW=W,RH=H; 
    for(int i=1;i+1<argc;i++){ std::string a=argv[i]; auto v=argv[i+1]; if(a=="--clip")clip=v; if(a=="--shot")shot=v; if(a=="--replay")replay=v; if(a=="--secs")secs=atof(v); if(a=="--at")at=atof(v); if(a=="--cam")cam=atoi(v); if(a=="--vmax")vmax=atof(v); if(a=="--from")from=atof(v); if(a=="--sky")sky=v; if(a=="--scale"){ RW=int(W*atof(v)); RH=int(H*atof(v)); } }
    Renderer R; R.init(root,RW,RH,W,H,sky); id<MTLTexture> tex=target(R,W,H); std::vector<uint8_t> px(W*H*4);
    std::vector<Bike> ride; if(!replay.empty()){ FILE*f=fopen(replay.c_str(),"rb"); if(!f)return 1; Bike b; while(fread(&b,sizeof b,1,f)==1) ride.push_back(b); fclose(f); secs=std::min(secs,ride.size()/60.f-from); }
    Game g; g.reset(); g.p.speed=30; Camera pc; bool first=true; FILE*pipe=nullptr;
    if(!clip.empty()){ char cmd[1200]; snprintf(cmd,sizeof cmd,"ffmpeg -v error -y -f rawvideo -pix_fmt bgra -s %dx%d -r 60 -i - -c:v h264_videotoolbox -b:v 40M -pix_fmt yuv420p -movflags +faststart '%s'",W,H,clip.c_str()); pipe=popen(cmd,"w"); }
    double gpu=0; int gn=0; int n=int((shot.empty()?secs:at)*60);
    for(int i=0;i<=n;i++){ @autoreleasepool{
        if(!ride.empty()){ g.p=ride[std::min<size_t>(size_t(from*60)+i,ride.size()-1)]; g.t=i/60.f; } else { g.step(g.autopilot(lane,vmax)); g.step(g.autopilot(lane,vmax)); }
        Camera c=cameraFor(g,cam,&pc,first?0:1/60.f); first=false;
        if(shot.size()&&i<n-24) continue;        // only the last frames matter for a still
        id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(g,c,tex,cb); [cb commit]; [cb waitUntilCompleted]; gpu+=cb.GPUEndTime-cb.GPUStartTime; gn++;
        [tex getBytes:px.data() bytesPerRow:W*4 fromRegion:MTLRegionMake2D(0,0,W,H) mipmapLevel:0];
        if(pipe) fwrite(px.data(),1,px.size(),pipe);
    }}
    if(pipe) pclose(pipe);
    if(!shot.empty()){ for(size_t i=0;i<px.size();i+=4){ std::swap(px[i],px[i+2]); px[i+3]=255; } stbi_write_png(shot.c_str(),W,H,4,px.data(),W*4); }
    printf("graphics %.1f ms a frame\n",gpu/std::max(gn,1)*1000); printf("speed %.0f km/h, lateral %.2f m, z %.0f\n",g.p.speed*3.6f,g.lateral(),g.p.z); return 0;
}
@interface View : NSView @end
static std::set<int> keys; static int camMode=0; static bool restart=false;
@implementation View
- (BOOL)acceptsFirstResponder{return YES;} - (BOOL)wantsUpdateLayer{return YES;}
- (CALayer*)makeBackingLayer{return [CAMetalLayer layer];}
- (void)keyDown:(NSEvent*)e{ keys.insert(e.keyCode); if(!e.isARepeat){ if(e.keyCode==8)camMode=(camMode+1)%4; if(e.keyCode==15)restart=true; if(e.keyCode==53)[NSApp terminate:nil]; } }
- (void)keyUp:(NSEvent*)e{ keys.erase(e.keyCode); }
@end
@interface App : NSObject<NSApplicationDelegate> @end
@implementation App{ CATextLayer*hud; NSWindow*win; View*view; Renderer R; Game g; Camera pc; double last,acc; FILE*rec; int tick; NSTimer*timer; double fpsT; int fpsN; }
- (void)applicationDidFinishLaunching:(NSNotification*)n{
    win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,1600,900) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    view=[View new]; view.wantsLayer=YES; win.contentView=view; win.title=@"video 11 prototype"; [win center]; [win makeKeyAndOrderFront:nil]; [win makeFirstResponder:view]; [NSApp activateIgnoringOtherApps:YES];
    R.init(root,1200,676,1920,1080,"kloppenheim_06_puresky"); CAMetalLayer*l=(CAMetalLayer*)view.layer; l.device=R.dev; l.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; l.drawableSize=CGSizeMake(1920,1080); l.framebufferOnly=YES;
    hud=[CATextLayer layer]; hud.frame=CGRectMake(1600-330,24,300,90); hud.alignmentMode=kCAAlignmentRight; hud.contentsScale=2; hud.font=(__bridge CFTypeRef)[NSFont monospacedDigitSystemFontOfSize:64 weight:NSFontWeightHeavy]; hud.fontSize=64; hud.shadowOpacity=.6; hud.shadowRadius=4; hud.actions=@{@"contents":[NSNull null]}; [l addSublayer:hud];
    g.reset(); last=CACurrentMediaTime(); NSString*d=[@(root.c_str()) stringByAppendingPathComponent:@"rides"]; [[NSFileManager defaultManager]createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil];
    NSDateFormatter*df=[NSDateFormatter new]; df.dateFormat=@"yyyyMMdd-HHmmss"; rec=fopen([d stringByAppendingFormat:@"/%@.bin",[df stringFromDate:[NSDate date]]].UTF8String,"wb");
    timer=[NSTimer timerWithTimeInterval:1/240. target:self selector:@selector(frame) userInfo:nil repeats:YES]; [[NSRunLoop mainRunLoop]addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)frame{ @autoreleasepool{
    id<CAMetalDrawable> dr=[(CAMetalLayer*)view.layer nextDrawable]; if(!dr)return;
    double now=CACurrentMediaTime(), dt=std::min(now-last,.05); last=now; acc+=dt; if(restart){ g.reset(); restart=false; }
    auto k=[&](int a,int b){ return keys.count(a)||keys.count(b)?1.f:0.f; }; if(getenv("DEMO")) keys={126}; Input in; in.throttle=k(126,13); in.brake=k(125,1); in.steer=k(124,2)-k(123,0);
    while(acc>=DT){ g.step(in); acc-=DT; if(++tick%2==0&&rec) fwrite(&g.p,sizeof(Bike),1,rec); }
    Camera c=cameraFor(g,camMode,&pc,dt); id<MTLCommandBuffer> cb=[R.q commandBuffer]; R.render(g,c,dr.texture,cb); [cb presentDrawable:dr]; [cb commit];
    hud.string=[NSString stringWithFormat:@"%.0f",g.p.speed*3.6];
    fpsN++; if(now-fpsT>.5){ win.title=[NSString stringWithFormat:@"%.0f km/h   %.0f fps",g.p.speed*3.6,fpsN/(now-fpsT)]; if(getenv("LOG")) fprintf(stderr,"%s\n",win.title.UTF8String); fpsT=now; fpsN=0; }
}}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)a{return YES;}
- (void)applicationWillTerminate:(NSNotification*)n{ if(rec)fclose(rec); }
@end
int main(int argc,char**argv){ @autoreleasepool{
    root=[[[NSProcessInfo processInfo].arguments[0] stringByResolvingSymlinksInPath] stringByDeletingLastPathComponent].UTF8String; if(root.empty())root=".";
    for(int i=1;i<argc;i++){ std::string a=argv[i]; if(a=="--clip"||a=="--shot") return offline(argc,argv,1920,1080); }
    [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; App*a=[App new]; [NSApp setDelegate:a]; [NSApp run]; } }
