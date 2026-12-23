// Controllers on a Mac, through Apple's GameController and CoreHaptics. On Windows: win/pad.cpp
#ifdef __APPLE__
#import <CoreHaptics/CoreHaptics.h>
#import <Foundation/Foundation.h>
#import <GameController/GameController.h>
#include "pad.h"          // after Apple's headers: they have an uint8 of their own
#include <atomic>
// One grip. macOS does not take the wave itself, as the DualSense does on Windows; it takes how strong and how sharp the vibration is, many times a second. So the wave is calculated here as well, and measured.
@interface Grip : NSObject { @public CHHapticEngine*engine; id<CHHapticAdvancedPatternPlayer> player; float was,sharp; } @end
@implementation Grip
+ (Grip*)on:(GCController*)c at:(GCHapticsLocality)where{
    CHHapticEngine*e=[c.haptics createEngineWithLocality:where]; if(!e) return nil; Grip*g=[Grip new]; g->engine=e; g->was=-1; NSError*er=nil; e.playsHapticsOnly=YES; e.autoShutdownEnabled=NO; __weak Grip*me=g; e.resetHandler=^{ dispatch_async(dispatch_get_main_queue(),^{ [me play]; }); }; if(![e startAndReturnError:&er]) return nil; return [g play]?g:nil; }
- (BOOL)play{          // one long hum that never ends; only its strength changes
    NSError*er=nil; [engine startAndReturnError:&er]; CHHapticEvent*hum=[[CHHapticEvent alloc]initWithEventType:CHHapticEventTypeHapticContinuous parameters:@[[[CHHapticEventParameter alloc]initWithParameterID:CHHapticEventParameterIDHapticIntensity value:1],[[CHHapticEventParameter alloc]initWithParameterID:CHHapticEventParameterIDHapticSharpness value:.5f]] relativeTime:0 duration:20];
    CHHapticPattern*p=[[CHHapticPattern alloc]initWithEvents:@[hum] parameters:@[[[CHHapticDynamicParameter alloc]initWithParameterID:CHHapticDynamicParameterIDHapticIntensityControl value:0 relativeTime:0]] error:&er]; player=p?[engine createAdvancedPlayerWithPattern:p error:&er]:nil; player.loopEnabled=YES; was=-1; return player&&[player startAtTime:0 error:&er]; }
- (void)strength:(float)v sharp:(float)s{
    v=std::clamp(v,0.f,1.f); s=std::clamp(s,0.f,1.f); if(fabsf(v-was)<.012f&&(v<.012f||fabsf(s-sharp)<.05f)) return; was=v; sharp=s; NSError*er=nil;
    [player sendParameters:@[[[CHHapticDynamicParameter alloc]initWithParameterID:CHHapticDynamicParameterIDHapticIntensityControl value:v relativeTime:0],[[CHHapticDynamicParameter alloc]initWithParameterID:CHHapticDynamicParameterIDHapticSharpnessControl value:s*2-1 relativeTime:0]] atTime:0 error:&er]; }
- (void)stop{ NSError*er=nil; [player stopAtTime:0 error:&er]; [engine stopWithCompletionHandler:nil]; player=nil; engine=nil; }
@end

struct Held { __strong GCController*c=nil; __strong Grip*left=nil,*right=nil; int kind=NO_PAD; Press shown[2]; bool fresh=true; uint32_t light=~0u; };
static Held H; static Touch touch; static bool running=false; static dispatch_queue_t line; static std::atomic<bool> busy{false};          // line: talking to a controller takes a moment, the picture does not wait for it
static int kindOf(GCController*c){ GCExtendedGamepad*g=c.extendedGamepad; return !g?NO_PAD:[g isKindOfClass:[GCDualSenseGamepad class]]?DUALSENSE:[g isKindOfClass:[GCDualShockGamepad class]]?DUALSHOCK:XBOX; }
static void letGo(){ [H.left stop]; if(H.right!=H.left) [H.right stop]; H=Held(); }
static void take(GCController*c){          // the controller that is used gets our attention
    if(c==H.c) return; letGo(); H.c=c; H.kind=kindOf(c); if(!H.kind) return; c.extendedGamepad.buttonOptions.preferredSystemGestureState=GCSystemGestureStateDisabled; if(!c.haptics) return; NSSet*where=c.haptics.supportedLocalities;          // the button Create is ours, not for screenshots
    if([where containsObject:GCHapticsLocalityLeftHandle]&&[where containsObject:GCHapticsLocalityRightHandle]){ H.left=[Grip on:c at:GCHapticsLocalityLeftHandle]; H.right=[Grip on:c at:GCHapticsLocalityRightHandle]; } if(!H.left||!H.right){ [H.left stop]; [H.right stop]; H.left=H.right=[Grip on:c at:GCHapticsLocalityDefault]; } }
void padStart(){ if(getenv("NOPAD")) return; running=true; line=dispatch_queue_create("controller",dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL,QOS_CLASS_USER_INTERACTIVE,0)); [GCController startWirelessControllerDiscoveryWithCompletionHandler:nil]; }
void padStop(){ if(!running) return; running=false; [GCController stopWirelessControllerDiscovery]; dispatch_sync(line,^{}); GCExtendedGamepad*g=H.c.extendedGamepad; if([g isKindOfClass:[GCDualSenseGamepad class]]){ GCDualSenseGamepad*d=(GCDualSenseGamepad*)g; [d.leftTrigger setModeOff]; [d.rightTrigger setModeOff]; } letGo(); }
PadState padRead(){
    PadState o; if(!running) return o; float most=0; GCController*used=nil;
    for(GCController*c in GCController.controllers){ GCExtendedGamepad*g=c.extendedGamepad; if(!g) continue; PadState p; p.kind=kindOf(c); auto dead=[](float v){ return fabsf(v)<.10f?0.f:copysignf((fabsf(v)-.10f)/.90f,v); }; p.x=dead(g.leftThumbstick.xAxis.value); p.y=dead(g.leftThumbstick.yAxis.value); p.l2=g.leftTrigger.value; p.r2=g.rightTrigger.value;
        auto on=[&](GCControllerButtonInput*b,uint32_t bit){ if(b.isPressed) p.down|=bit; }; on(g.buttonA,PAD_A); on(g.buttonB,PAD_B); on(g.buttonX,PAD_X); on(g.buttonY,PAD_Y); on(g.leftShoulder,PAD_L1); on(g.rightShoulder,PAD_R1); on(g.buttonOptions,PAD_BACK); on(g.buttonMenu,PAD_START); on(g.dpad.up,PAD_UP); on(g.dpad.down,PAD_DOWN); on(g.dpad.left,PAD_LEFT); on(g.dpad.right,PAD_RIGHT);
        const float moved=fabsf(p.x)+fabsf(p.y)+p.l2+p.r2+(p.down?2:0); if(!used||moved>most||(moved==most&&c==H.c)){ used=c; most=moved; } if(moved>most-.001f||!o.kind) o.kind=p.kind; if(fabsf(p.x)>fabsf(o.x)) o.x=p.x; if(fabsf(p.y)>fabsf(o.y)) o.y=p.y; o.l2=std::max(o.l2,p.l2); o.r2=std::max(o.r2,p.r2); o.down|=p.down; }
    if(used!=H.c&&(most>.3f||!H.c||![GCController.controllers containsObject:H.c])){ dispatch_sync(line,^{}); take(used); } if(H.kind&&most<=.3f) o.kind=H.kind; return o; }
static void tell(float l,float r,float sharpL,float sharpR){ if(!H.left||busy.exchange(true)) return; Grip*a=H.left,*b=H.right; dispatch_async(line,^{ if(a==b) [a strength:std::max(l,r) sharp:std::max(sharpL,sharpR)]; else { [a strength:l sharp:sharpL]; [b strength:r sharp:sharpR]; } busy=false; }); }
void padShake(float big,float small){ if(running&&H.kind&&H.kind!=DUALSENSE) tell(big,small,.1f,.7f); }          // the heavy motor is on the left, the light one on the right
static void press(GCDualSenseAdaptiveTrigger*t,const Press&p){
    bool any=false; for(int z:p.zone) any|=z>0; if(!any){ [t setModeOff]; return; }
    float z[10]; for(int i=0;i<10;i++) z[i]=p.zone[i]/8.f;          // both of Apple's structs are ten numbers, one for each zone
    if(p.rattle){ GCDualSenseAdaptiveTriggerPositionalAmplitudes a; static_assert(sizeof a==sizeof z); memcpy(&a,z,sizeof a); [t setModeVibrationWithAmplitudes:a frequency:p.rattle/255.f]; } else { GCDualSenseAdaptiveTriggerPositionalResistiveStrengths s; static_assert(sizeof s==sizeof z); memcpy(&s,z,sizeof s); [t setModeFeedbackWithResistiveStrengths:s]; } }
void padFeel(const Hands&f,const std::vector<Thump>&blows,float shifted){
    if(!running||H.kind!=DUALSENSE) return; for(auto&b:blows) touch.hit(b); const int N=50; const float rate=3000; float w[2][N]; touch.render(f,w[0],w[1],N,rate); static float level[2]={}, tone[2]={.3f,.3f};          // the wave of this picture: its loudness is the strength, how often it crosses zero the sharpness
    for(int s=0;s<2;s++){ float e=0; int cross=0; for(int i=0;i<N;i++){ e+=w[s][i]*w[s][i]; if(i&&(w[s][i]>0)!=(w[s][i-1]>0)) cross++; } const float v=std::min(1.f,sqrtf(e/N)*1.9f); level[s]=v>level[s]?v:level[s]+(v-level[s])*.55f; const float hz=cross*.5f*rate/N; tone[s]+=(std::clamp((hz-30)/170,0.f,1.f)-tone[s])*.3f; } tell(level[0],level[1],tone[0],tone[1]);
    GCDualSenseGamepad*g=(GCDualSenseGamepad*)H.c.extendedGamepad; if(![g isKindOfClass:[GCDualSenseGamepad class]]) return; const Presses p=pressesFor(f,shifted); const Press*q[2]={&p.r,&p.l}; for(int k=0;k<2;k++) if(H.fresh||memcmp(q[k],&H.shown[k],sizeof(Press))){ H.shown[k]=*q[k]; press(k?g.leftTrigger:g.rightTrigger,*q[k]); } H.fresh=false;
    if(f.light!=H.light&&H.c.light){ H.light=f.light; H.c.light.color=[[GCColor alloc]initWithRed:(f.light>>16&255)/255.f green:(f.light>>8&255)/255.f blue:(f.light&255)/255.f]; } }
#endif
