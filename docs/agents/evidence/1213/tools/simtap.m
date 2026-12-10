// simtap: throwaway helper for #1200's proofs, run inside the simulator with `simctl spawn`.
//   simtap <x 0-1> <y 0-1> [display]   one tap at a normalized point of the touch screen
// Dispatches a digitizer hand + finger IOHIDEvent pair, the shape UIKit's own event tests build.
#import <Foundation/Foundation.h>
#import <mach/mach_time.h>
typedef const void *HIDRef;
extern HIDRef IOHIDEventSystemClientCreate(CFAllocatorRef);
extern void IOHIDEventSystemClientDispatchEvent(HIDRef, HIDRef);
extern HIDRef IOHIDEventCreateDigitizerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t,
    double, double, double, double, double, Boolean, Boolean, uint32_t);
extern HIDRef IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t,
    double, double, double, double, double, Boolean, Boolean, uint32_t);
extern void IOHIDEventAppendEvent(HIDRef, HIDRef, uint32_t);
extern void IOHIDEventSetIntegerValue(HIDRef, uint32_t, long);
extern void IOHIDEventSetSenderID(HIDRef, uint64_t);
// kIOHIDEventFieldDigitizerIsDisplayIntegrated = (kIOHIDEventTypeDigitizer << 16) | 25
#define FIELD_DISPLAY_INTEGRATED ((11 << 16) | 25)
#define FIELD_BUILTIN 4
static void send(HIDRef client, double x, double y, BOOL down, uint64_t sender) {
    uint64_t t = mach_absolute_time();
    uint32_t mask = 0x2 | 0x1; // touch | range
    HIDRef hand = IOHIDEventCreateDigitizerEvent(kCFAllocatorDefault, t, 3 /* hand */, 0, 0, mask, 0,
                                                 x, y, 0, 0, 0, down, down, 0);
    IOHIDEventSetIntegerValue(hand, FIELD_DISPLAY_INTEGRATED, 1);
    IOHIDEventSetIntegerValue(hand, FIELD_BUILTIN, 1);
    HIDRef finger = IOHIDEventCreateDigitizerFingerEvent(kCFAllocatorDefault, t, 1, 2, mask, x, y, 0,
                                                         down ? 1.0 : 0.0, 0, down, down, 0);
    IOHIDEventAppendEvent(hand, finger, 0);
    IOHIDEventSetSenderID(hand, sender);
    IOHIDEventSystemClientDispatchEvent(client, hand);
    CFRelease(finger); CFRelease(hand);
}
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "usage: simtap x y [sender-hex]\n"); return 2; }
        HIDRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
        if (!client) { fprintf(stderr, "no HID client\n"); return 1; }
        uint64_t sender = argc > 3 ? strtoull(argv[3], NULL, 16) : 0x000000010000027F;
        double x = atof(argv[1]), y = atof(argv[2]);
        send(client, x, y, YES, sender); usleep(70000);
        send(client, x, y, NO, sender); usleep(100000);
        CFRelease(client);
        return 0;
    }
}
