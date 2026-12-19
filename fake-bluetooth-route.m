// Throwaway: pretends AirPods are connected. A2DP output always; the HFP input is offered only
// while the category allows it, and takes the route 600 ms after setPreferredInput.
#import <AVFAudio/AVFAudio.h>
#import <objc/runtime.h>
#import <objc/message.h>
@interface FPort : AVAudioSessionPortDescription @property(copy) NSString *t; @end
@implementation FPort
- (NSString *)portType { return self.t; } - (NSString *)UID { return self.t; } - (NSString *)portName { return self.t; }
- (BOOL)isEqual:(id)o { return [o isKindOfClass:FPort.class] && [[o t] isEqual:self.t]; } - (NSUInteger)hash { return self.t.hash; }
@end
@interface FRoute : AVAudioSessionRouteDescription @property(strong) NSArray *i, *o; @end
@implementation FRoute
- (NSArray *)inputs { return self.i; } - (NSArray *)outputs { return self.o; }
@end
static FPort *P(NSString *t) { static NSMutableDictionary *d; @synchronized(FPort.class) { if (!d) d = [NSMutableDictionary new];
  if (!d[t]) { FPort *p = class_createInstance(FPort.class, 0); p.t = t; d[t] = p; } return d[t]; } }
static FPort *pref; static BOOL linkUp; static BOOL hfpAllowed;
static void note(NSString *s) { NSLog(@"FAKEBT %@", s); }
static BOOL (*oCat)(id, SEL, id, NSUInteger, NSError **);
static BOOL nCat(id s, SEL c, id cat, NSUInteger opt, NSError **e) {
  BOOL ok = oCat(s, c, cat, opt & ~(NSUInteger)(0x4 | 0x80000), e); hfpAllowed = ok && (opt & 0x4);
  if (!hfpAllowed) { linkUp = NO; if ([pref.t isEqual:AVAudioSessionPortBluetoothHFP]) pref = nil; }
  note([NSString stringWithFormat:@"setCategory options=0x%lx ok=%d", (unsigned long)opt, ok]); return ok; }
static BOOL nPref(id s, SEL c, FPort *p, NSError **e) { pref = p; note([NSString stringWithFormat:@"setPreferredInput %@", p.t ?: @"nil"]);
  if ([p.t isEqual:AVAudioSessionPortBluetoothHFP]) dispatch_after(dispatch_time(0, 600 * NSEC_PER_MSEC), dispatch_get_global_queue(0, 0), ^{ if (hfpAllowed && [pref.t isEqual:p.t]) { linkUp = YES; note(@"HFP link up"); } });
  else linkUp = NO; return YES; }
static id gPref(id s, SEL c) { return pref; }
static id gAvail(id s, SEL c) { return hfpAllowed ? @[P(AVAudioSessionPortBuiltInMic), P(AVAudioSessionPortBluetoothHFP)] : @[P(AVAudioSessionPortBuiltInMic)]; }
static id gRoute(id s, SEL c) { FRoute *r = class_createInstance(FRoute.class, 0);
  r.i = @[P(linkUp ? AVAudioSessionPortBluetoothHFP : AVAudioSessionPortBuiltInMic)];
  r.o = @[P(linkUp ? AVAudioSessionPortBluetoothHFP : AVAudioSessionPortBluetoothA2DP)]; return r; }
static void sw(SEL s, IMP n, IMP *o) { Method m = class_getInstanceMethod(AVAudioSession.class, s); if (!m) { note(NSStringFromSelector(s)); return; } IMP old = method_setImplementation(m, n); if (o) *o = old; }
__attribute__((constructor)) static void go(void) {
  if (![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.pivi.dictus"]) return;
  sw(@selector(setCategory:withOptions:error:), (IMP)nCat, (IMP *)&oCat); sw(@selector(setPreferredInput:error:), (IMP)nPref, 0);
  sw(@selector(preferredInput), (IMP)gPref, 0); sw(@selector(availableInputs), (IMP)gAvail, 0); sw(@selector(currentRoute), (IMP)gRoute, 0); note(@"loaded"); }
