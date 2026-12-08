// hostdrag (from hosttap): press at a point, hold, slide to another, release.
//   hostdrag <udid> <x1> <y1> <x2> <y2> <screenW> <screenH> [holdMs]
// hosttap: throwaway helper for #1160's proofs. Taps a simulator from the Mac through
// SimulatorKit's HID client (the route idb and axe take). Not product code.
//   hosttap <udid> <x> <y> <screenW> <screenH> [count] [gapMs] [holdMs]  (holdMs added for the iPad keyboard study)
// Message layout after idb's FBSimulatorIndigoHID (MIT).
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <dlfcn.h>
#import <mach/mach.h>
#import <mach/mach_time.h>

#pragma pack(push, 4)
typedef struct {
    unsigned int field1, field2, field3;
    double xRatio, yRatio, field6, field7, field8;
    unsigned int field9, field10, field11, field12, field13;
    double field14, field15, field16, field17, field18;
} IndigoTouch;
typedef union { IndigoTouch touch; unsigned char pad[200]; } IndigoEvent;
typedef struct { unsigned int field1; unsigned long long timestamp; unsigned int field3; IndigoEvent event; } IndigoPayload;
typedef struct { mach_msg_header_t header; unsigned int innerSize; unsigned char eventType; IndigoPayload payload; } IndigoMessage;
#pragma pack(pop)

typedef IndigoMessage *(*MouseFn)(CGPoint *, CGPoint *, unsigned int, NSEventType, BOOL);

static NSData *touch(MouseFn fn, CGPoint p, BOOL down) {
    IndigoMessage *m = fn(&p, NULL, 0x32, down ? NSEventTypeLeftMouseDown : NSEventTypeLeftMouseUp, NO);
    m->payload.event.touch.xRatio = p.x;
    m->payload.event.touch.yRatio = p.y;
    size_t stride = sizeof(IndigoPayload), size = sizeof(IndigoMessage) + stride;
    IndigoMessage *d = calloc(1, size);
    memcpy(d, m, sizeof(IndigoMessage));
    d->innerSize = (unsigned int)stride;
    d->eventType = 2; // touch
    d->payload.field1 = 0x0000000b;
    d->payload.timestamp = mach_absolute_time();
    void *dest = ((char *)&d->payload) + stride;
    memcpy(dest, &d->payload, stride);
    IndigoPayload *second = dest;
    second->event.touch.field1 = 0x00000001;
    second->event.touch.field2 = 0x00000002;
    free(m);
    return [NSData dataWithBytesNoCopy:d length:size freeWhenDone:YES];
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 8) { fprintf(stderr, "usage: hostdrag udid x1 y1 x2 y2 w h [holdMs]\n"); return 1; }
        NSString *dev = @"/Applications/Xcode.app/Contents/Developer";
        dlopen("/Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulator", RTLD_NOW);
        dlopen("/Applications/Xcode.app/Contents/SharedFrameworks/SimulatorKit.framework/SimulatorKit", RTLD_NOW);
        MouseFn fn = (MouseFn)dlsym(RTLD_DEFAULT, "IndigoHIDMessageForMouseNSEvent");
        NSError *err = nil;
        id ctx = [NSClassFromString(@"SimServiceContext") performSelector:@selector(sharedServiceContextForDeveloperDir:error:) withObject:dev withObject:nil];
        id set = [ctx performSelector:@selector(defaultDeviceSetWithError:) withObject:nil];
        NSDictionary *byUDID = [set valueForKey:@"devicesByUDID"];
        id device = byUDID[[[NSUUID alloc] initWithUUIDString:@(argv[1])]];
        if (!fn || !device) { fprintf(stderr, "no fn or device\n"); return 2; }
        Class cls = NSClassFromString(@"SimulatorKit.SimDeviceLegacyHIDClient");
        id client = [[cls alloc] performSelector:@selector(initWithDevice:error:) withObject:device withObject:(__bridge id)(void *)&err];
        if (!client) { fprintf(stderr, "client: %s\n", err.description.UTF8String); return 3; }
        double W = atof(argv[6]), H = atof(argv[7]);
        CGPoint a = CGPointMake(atof(argv[2]) / W, atof(argv[3]) / H), b = CGPointMake(atof(argv[4]) / W, atof(argv[5]) / H);
        int hold = argc > 8 ? atoi(argv[8]) : 1200, steps = 12;
        dispatch_queue_t q = dispatch_queue_create("hostdrag", DISPATCH_QUEUE_SERIAL);
        SEL send = NSSelectorFromString(@"sendWithMessage:freeWhenDone:completionQueue:completion:");
        typedef void (*SendFn)(id, SEL, void *, BOOL, dispatch_queue_t, void (^)(NSError *));
        SendFn sendFn = (SendFn)[client methodForSelector:send];
        void (^post)(CGPoint, BOOL) = ^(CGPoint p, BOOL down) {
            NSData *msg = touch(fn, p, down);
            void *copy = malloc(msg.length); memcpy(copy, msg.bytes, msg.length);
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            sendFn(client, send, copy, YES, q, ^(NSError *e) { dispatch_semaphore_signal(sem); });
            dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC));
        };
        post(a, YES); usleep(hold * 1000);
        for (int i = 1; i <= steps; i++) {
            CGPoint m = CGPointMake(a.x + (b.x - a.x) * i / steps, a.y + (b.y - a.y) * i / steps);
            post(m, YES); usleep(25000);
        }
        usleep(150000); post(b, NO);
    }
    return 0;
}
