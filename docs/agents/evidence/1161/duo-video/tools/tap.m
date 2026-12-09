// tap: throwaway helper for the #1161 proofs, run inside the simulator with `simctl spawn`.
//   tap <x> <y> <width> <height>   tap at (x, y) points on a width x height display
// Mechanism (private, simulator only): a digitizer hand event carrying one finger, touch down
// then up, dispatched through the same IOHIDEventSystemClient as the #785 hinge helper.
// Own code.
#import <Foundation/Foundation.h>
#import <mach/mach_time.h>

typedef double IOHIDFloat;
extern CFTypeRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t,
                                                uint32_t, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat,
                                                Boolean, Boolean, uint32_t);
extern CFTypeRef IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t,
                                                      IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat, IOHIDFloat,
                                                      Boolean, Boolean, uint32_t);
extern void IOHIDEventAppendEvent(CFTypeRef, CFTypeRef, uint32_t);
extern void IOHIDEventSetIntegerValue(CFTypeRef, uint32_t, long);
extern void IOHIDEventSetSenderID(CFTypeRef, uint64_t);
extern CFTypeRef IOHIDEventSystemClientCreate(CFAllocatorRef);
extern void IOHIDEventSystemClientDispatchEvent(CFTypeRef, CFTypeRef);

static uint64_t gSender = 0; static int gIntegrated = 1;
static void touch(CFTypeRef client, double x, double y, Boolean down) {
    uint64_t t = mach_absolute_time();
    uint32_t mask = 1 | 2;  // range | touch
    CFTypeRef hand = IOHIDEventCreateDigitizerEvent(kCFAllocatorDefault, t, 3, 0, 0, mask, 0, x, y, 0, 0, 0,
                                                    down, down, 0);
    if (gIntegrated) IOHIDEventSetIntegerValue(hand, (11 << 16) | 25, 1);  // display integrated
    CFTypeRef finger = IOHIDEventCreateDigitizerFingerEvent(kCFAllocatorDefault, t, 1, 2, mask, x, y, 0,
                                                            down ? 1 : 0, 0, down, down, 0);
    IOHIDEventAppendEvent(hand, finger, 0);
    if (gSender) IOHIDEventSetSenderID(hand, gSender);
    IOHIDEventSystemClientDispatchEvent(client, hand);
    CFRelease(finger);
    CFRelease(hand);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 5) { fprintf(stderr, "usage: tap <x> <y> <width> <height>\n"); return 2; }
        double x = atof(argv[1]) / atof(argv[3]), y = atof(argv[2]) / atof(argv[4]);
        if (argc > 5) gSender = strtoull(argv[5], NULL, 0);
        if (argc > 6) gIntegrated = atoi(argv[6]);
        if (argc > 7 && atoi(argv[7])) { x = atof(argv[1]); y = atof(argv[2]); }
        CFTypeRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
        if (!client) { fprintf(stderr, "no HID client\n"); return 1; }
        touch(client, x, y, true);
        usleep(80000);
        touch(client, x, y, false);
        usleep(100000);
        CFRelease(client);
        return 0;
    }
}
