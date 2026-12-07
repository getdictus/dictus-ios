// hinge: throwaway helper for the #785 study, run inside the simulator with `simctl spawn`.
//   hinge angle <0-180>            set the hinge angle (0 closed, 180 open)
//   hinge ramp <from> <to> <ms>    move the hinge over <ms> at ~60 Hz
//   hinge rotate <portrait|landscape-left|landscape-right|pud>
// Mechanism (private, simulator only): a vendor-defined IOHID event (page 0xff61, usage 0x5b)
// carrying the same control dictionary Device Hub's hinge slider and orientation picker send.
// Reference for the payload: callstack/agent-device apple/fold-helper/Fold.m (MIT); own code.
#import <Foundation/Foundation.h>
#import <mach/mach_time.h>

extern CFDataRef IOCFSerialize(CFTypeRef object, CFOptionFlags options);
extern CFTypeRef IOHIDEventCreateVendorDefinedEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t,
                                                     const uint8_t *, CFIndex, uint32_t);
extern CFTypeRef IOHIDEventSystemClientCreate(CFAllocatorRef);
extern void IOHIDEventSystemClientDispatchEvent(CFTypeRef, CFTypeRef);

static int send(CFTypeRef client, NSString *source, NSString *type, id value) {
    NSDictionary *payload = @{@"provider": @"com.apple.Virtualization.VirtualMachines",
                              @"source": source, @"type": type, @"value": value};
    CFDataRef data = IOCFSerialize((__bridge CFTypeRef)payload, 1);
    if (!data) return 1;
    CFTypeRef event = IOHIDEventCreateVendorDefinedEvent(kCFAllocatorDefault, mach_absolute_time(), 0xff61, 0x5b, 0,
                                                         CFDataGetBytePtr(data), CFDataGetLength(data), 0);
    CFRelease(data);
    if (!event) return 1;
    IOHIDEventSystemClientDispatchEvent(client, event);
    CFRelease(event);
    return 0;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "usage: hinge angle <deg> | ramp <from> <to> <ms> | rotate <o>\n"); return 2; }
        CFTypeRef client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
        if (!client) { fprintf(stderr, "no HID client\n"); return 1; }
        NSString *cmd = @(argv[1]);
        int rc = 2;
        if ([cmd isEqualToString:@"angle"]) {
            rc = send(client, @"hinge-slider-control", @"range", @(atof(argv[2])));
        } else if ([cmd isEqualToString:@"ramp"] && argc >= 5) {
            double from = atof(argv[2]), to = atof(argv[3]), ms = atof(argv[4]);
            int steps = (int)fmax(1, ms / 16.0);
            for (int i = 0; i <= steps; i++) {
                rc = send(client, @"hinge-slider-control", @"range", @(from + (to - from) * i / steps));
                if (rc) break;
                usleep(16000);
            }
        } else if ([cmd isEqualToString:@"rotate"]) {
            rc = send(client, @"orientation-picker-control", @"enum", @(argv[2]));
        }
        usleep(100000);
        CFRelease(client);
        if (rc) fprintf(stderr, "failed (%d)\n", rc);
        return rc;
    }
}
