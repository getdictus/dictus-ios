// Throwaway library for the #1381 replay, linked into a copy of DictusApp. Not in the PR.
// 1. No microphone: AVAudioEngine never really starts and the tap is never installed on the
//    input. A timer feeds the tap a synthesized sentence instead.
// 2. The audio session's deactivation can take N ms longer (file release-ms, 0 = untouched).
//    How long the deactivation took, and the shared status right after it, are logged.
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#include <unistd.h>
#include <mach/mach_time.h>
#define DIR "<scratch>/replay/"
static float *gVoice; static long gCount, gPos;
static __weak AVAudioEngine *gRunning; static AVAudioNodeTapBlock gTap; static AVAudioFormat *gFormat;
static dispatch_source_t gTimer;

static void note(NSString *line) {
    FILE *f = fopen(DIR "release.log", "a"); if (!f) return;
    NSDateFormatter *d = [NSDateFormatter new]; d.dateFormat = @"HH:mm:ss.SSS";
    fprintf(f, "%s [%d] %s\n", [d stringFromDate:NSDate.date].UTF8String, getpid(), line.UTF8String);
    fclose(f);
}
static NSString *shared(void) {
    CFStringRef g = CFSTR("group.solutions.pivi.dictus"); CFPreferencesAppSynchronize(g);
    return CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("dictus.dictationStatus"), g));
}

typedef BOOL (*SetActive)(id, SEL, BOOL, NSUInteger, NSError **);
static SetActive origSetActive;
static BOOL slowSetActive(id self, SEL cmd, BOOL active, NSUInteger options, NSError **error) {
    if (active) return origSetActive(self, cmd, active, options, error);
    int extra = [NSString stringWithContentsOfFile:@DIR "release-ms" encoding:NSUTF8StringEncoding error:nil].intValue;
    note(@"release begins");
    NSTimeInterval t0 = NSProcessInfo.processInfo.systemUptime;
    BOOL ok = origSetActive(self, cmd, active, options, error);
    int own = (NSProcessInfo.processInfo.systemUptime - t0) * 1000;
    if (extra) usleep(extra * 1000);
    note([NSString stringWithFormat:@"release ends ownMs=%d addedMs=%d shared=%@", own, extra, shared()]);
    return ok;
}

static BOOL fakeStart(AVAudioEngine *self, SEL cmd, NSError **error) {
    gRunning = self; note(@"engine start faked, microphone not opened");
    if (gTimer) return YES;
    gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_queue_create("voice", 0));
    dispatch_source_set_timer(gTimer, DISPATCH_TIME_NOW, NSEC_PER_SEC / 10, 0);
    dispatch_source_set_event_handler(gTimer, ^{
        AVAudioNodeTapBlock tap = gTap;
        if (!gRunning || !tap) return;
        AVAudioFormat *fmt = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:1];
        AVAudioPCMBuffer *b = [[AVAudioPCMBuffer alloc] initWithPCMFormat:fmt frameCapacity:4800];
        b.frameLength = 4800;
        for (int i = 0; i < 4800; i++) b.floatChannelData[0][i] = gVoice[gPos++ % gCount];
        tap(b, [AVAudioTime timeWithHostTime:mach_absolute_time()]);
    });
    dispatch_resume(gTimer);
    return YES;
}
static void fakeStop(AVAudioEngine *self, SEL cmd) { if (gRunning == self) gRunning = nil; }
static BOOL fakeIsRunning(AVAudioEngine *self, SEL cmd) { return gRunning == self; }
static void fakePrepare(AVAudioEngine *self, SEL cmd) {}
static void fakeInstall(id self, SEL cmd, AVAudioNodeBus bus, AVAudioFrameCount n, AVAudioFormat *f, AVAudioNodeTapBlock block) { gPos = 0; gTap = [block copy]; }
static void fakeRemove(id self, SEL cmd, AVAudioNodeBus bus) { gTap = nil; }

static void swap(Class c, SEL s, IMP i) {
    Method m = class_getInstanceMethod(c, s);
    if (!m) { note(@"MISSING METHOD"); abort(); }
    method_setImplementation(m, i);
}
__attribute__((constructor)) static void setup(void) {
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.pivi.dictus"]) return;
    NSData *voice = [NSData dataWithContentsOfFile:@DIR "voice.f32"];
    if (voice.length < 48000 * 4) { note(@"NO VOICE, aborting"); abort(); }
    gCount = voice.length / sizeof(float); gVoice = malloc(voice.length); memcpy(gVoice, voice.bytes, voice.length);
    swap(AVAudioEngine.class, @selector(startAndReturnError:), (IMP)fakeStart);
    swap(AVAudioEngine.class, @selector(stop), (IMP)fakeStop);
    swap(AVAudioEngine.class, @selector(pause), (IMP)fakeStop);
    swap(AVAudioEngine.class, @selector(prepare), (IMP)fakePrepare);
    swap(AVAudioEngine.class, @selector(isRunning), (IMP)fakeIsRunning);
    swap(AVAudioNode.class, @selector(installTapOnBus:bufferSize:format:block:), (IMP)fakeInstall);
    swap(AVAudioNode.class, @selector(removeTapOnBus:), (IMP)fakeRemove);
    Method m = class_getInstanceMethod(AVAudioSession.class, @selector(setActive:withOptions:error:));
    origSetActive = (SetActive)method_setImplementation(m, (IMP)slowSetActive);
    note([NSString stringWithFormat:@"library loaded voiceSamples=%ld", gCount]);
}
