// Throwaway, simulator only: Dictus runs its real start/stop code, but no microphone is ever opened.
// AVAudioEngine.inputNode is a stand-in that is never attached to the engine; it feeds the tap a quiet tone.
// The engine itself runs output only (silence) and the real session category is `playback`, which has no input:
// with `playAndRecord`, even an output-only engine starts the Mac's default input device.
// The app reads back the category it asked for, and a stand-in route: the built-in microphone, or, with
// FAKE_HEADSET=1 and a category that allows Bluetooth, a headset that takes 1.5 s to become the route.
#import <AVFAudio/AVFAudio.h>
#import <objc/runtime.h>
#include <mach/mach_time.h>
static AVAudioNodeTapBlock tap; static dispatch_source_t timer; static __weak AVAudioEngine *owner; static AVAudioFormat *fmt;
@interface SyntheticInput : AVAudioInputNode @end
@implementation SyntheticInput
- (AVAudioFormat *)outputFormatForBus:(AVAudioNodeBus)b { return fmt; }
- (AVAudioFormat *)inputFormatForBus:(AVAudioNodeBus)b { return fmt; }
- (void)removeTapOnBus:(AVAudioNodeBus)b { tap = nil; }
- (void)installTapOnBus:(AVAudioNodeBus)b bufferSize:(AVAudioFrameCount)n format:(AVAudioFormat *)f block:(AVAudioNodeTapBlock)block { tap = [block copy]; }
@end
static SyntheticInput *node(void){ static SyntheticInput *p; static dispatch_once_t t; dispatch_once(&t,^{ p=class_createInstance(SyntheticInput.class,0); CFRetain((__bridge CFTypeRef)p); }); return p; }
@interface FPort : AVAudioSessionPortDescription @end
@interface FHead : FPort @end
@interface FRoute : AVAudioSessionRouteDescription @end
static FPort *mic, *head; static FRoute *route; static BOOL headset, wantHead, wantMic; static CFAbsoluteTime since; static NSUInteger opts; static NSString *cat;
static BOOL headIsRoute(void){ return wantHead && (opts & 4) && CFAbsoluteTimeGetCurrent()-since > 1.5; }
@implementation FPort
- (AVAudioSessionPort)portType { return AVAudioSessionPortBuiltInMic; }
- (NSString *)portName { return @"iPhone Microphone"; }
- (NSString *)UID { return @"stand-in-built-in"; }
- (NSArray *)channels { return @[]; }
- (NSArray *)dataSources { return nil; }
@end
@implementation FHead
- (AVAudioSessionPort)portType { return AVAudioSessionPortBluetoothHFP; }
- (NSString *)portName { return @"Fake headset"; }
- (NSString *)UID { return @"stand-in-headset"; }
@end
@implementation FRoute
- (NSArray *)inputs { return @[headIsRoute() ? head : mic]; }
- (NSArray *)outputs { return @[]; }
@end
static id immortal(Class c){ id p=class_createInstance(c,0); CFRetain((__bridge CFTypeRef)p); return p; }
static IMP put(Class c, SEL s, id block){ Method m=class_getInstanceMethod(c,s); return method_setImplementation(m, imp_implementationWithBlock(block)); }
__attribute__((constructor)) static void go(void){
  if (![NSBundle.mainBundle.bundleIdentifier hasSuffix:@".dictus"] && ![NSProcessInfo.processInfo.processName isEqual:@"DictusApp"]) return;
  fmt=[[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:1];
  put(AVAudioSession.class,@selector(recordPermission),^NSUInteger(id s){ return 'grnt'; });
  put(AVAudioApplication.class,@selector(recordPermission),^NSInteger(id s){ return 'grnt'; });
  mic=immortal(FPort.class); head=immortal(FHead.class); route=immortal(FRoute.class); headset=getenv("FAKE_HEADSET")!=NULL;
  Class S=AVAudioSession.class; __block IMP set;
  set=put(S,@selector(setCategory:withOptions:error:),^BOOL(AVAudioSession *s,NSString *c,NSUInteger o,NSError **e){
    BOOL rec=[c isEqual:AVAudioSessionCategoryPlayAndRecord]||[c isEqual:AVAudioSessionCategoryRecord]; cat=c; opts=o;
    return ((BOOL(*)(id,SEL,id,NSUInteger,NSError**))set)(s,@selector(setCategory:withOptions:error:),rec?AVAudioSessionCategoryPlayback:c,rec?1:o,e); });
  put(S,@selector(category),^NSString*(id s){ return cat?:AVAudioSessionCategorySoloAmbient; });
  put(S,@selector(categoryOptions),^NSUInteger(id s){ return opts; });
  put(S,@selector(currentRoute),^id(id s){ return route; });
  put(S,@selector(availableInputs),^NSArray*(id s){ return headset&&(opts&4)?@[mic,head]:@[mic]; });
  put(S,@selector(preferredInput),^id(id s){ return wantHead?head:wantMic?mic:nil; });
  put(S,@selector(setPreferredInput:error:),^BOOL(id s,id p,NSError **e){ if(p==head&&!wantHead) since=CFAbsoluteTimeGetCurrent(); wantHead=p==head; wantMic=p==mic; return YES; });
  put(AVAudioEngine.class,@selector(inputNode),^id(id s){ return node(); });
  __block IMP start; start=put(AVAudioEngine.class,@selector(startAndReturnError:),^BOOL(AVAudioEngine *e,NSError **err){
    e.mainMixerNode.outputVolume=0; owner=e;
    return ((BOOL(*)(id,SEL,NSError**))start)(e,@selector(startAndReturnError:),err); });
  timer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0));
  dispatch_source_set_timer(timer,DISPATCH_TIME_NOW,4096*NSEC_PER_SEC/48000,NSEC_PER_MSEC);
  dispatch_source_set_event_handler(timer,^{ AVAudioNodeTapBlock b=tap; AVAudioEngine *e=owner; if(!b||!e.isRunning) return;
    static double ph; AVAudioPCMBuffer *p=[[AVAudioPCMBuffer alloc] initWithPCMFormat:fmt frameCapacity:4096]; p.frameLength=4096;
    BOOL muted=AVAudioApplication.sharedInstance.isInputMuted;
    for(int i=0;i<4096;i++){ ph+=2*M_PI*220/48000; p.floatChannelData[0][i]=muted?0:0.08*sin(ph)*(0.6+0.4*sin(ph/60)); }
    b(p,[AVAudioTime timeWithHostTime:mach_absolute_time()]); });
  dispatch_resume(timer);
  NSLog(@"synthetic input installed");
}
