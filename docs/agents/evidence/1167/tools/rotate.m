// rotate: throwaway helper for the iPad keyboard study. Turns a simulator the way Simulator.app's
// Rotate menu does: a GSEvent "device orientation changed" (type 50) sent to the device's
// PurpleWorkspacePort. Message layout after idb's SimulatorPurpleHID.swift (MIT, Meta).
//   rotate <udid> <1 portrait | 2 upside down | 3 landscape right | 4 landscape left>
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach/mach.h>
int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3) { fprintf(stderr, "usage: rotate udid orientation\n"); return 1; }
        dlopen("/Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulator", RTLD_NOW);
        id ctx = [NSClassFromString(@"SimServiceContext") performSelector:@selector(sharedServiceContextForDeveloperDir:error:)
                                                             withObject:@"/Applications/Xcode.app/Contents/Developer" withObject:nil];
        id set = [ctx performSelector:@selector(defaultDeviceSetWithError:) withObject:nil];
        id device = [set valueForKey:@"devicesByUDID"][[[NSUUID alloc] initWithUUIDString:@(argv[1])]];
        if (!device) { fprintf(stderr, "no device\n"); return 2; }
        NSError *err = nil;
        typedef mach_port_t (*LookupFn)(id, SEL, NSString *, NSError **);
        SEL sel = NSSelectorFromString(@"lookup:error:");
        mach_port_t port = ((LookupFn)[device methodForSelector:sel])(device, sel, @"PurpleWorkspacePort", &err);
        if (!port) { fprintf(stderr, "no port %s\n", err.description.UTF8String); return 3; }
        unsigned char buf[112] = {0};
        uint32_t *w = (uint32_t *)buf;
        w[0x00 / 4] = 0x13; w[0x04 / 4] = 108; w[0x14 / 4] = 0x7B;
        w[0x18 / 4] = 50 | 0x20000; w[0x48 / 4] = 4; w[0x4C / 4] = (uint32_t)atoi(argv[2]);
        mach_msg_header_t *h = (mach_msg_header_t *)buf;
        h->msgh_remote_port = port;
        kern_return_t kr = mach_msg(h, MACH_SEND_MSG | MACH_SEND_TIMEOUT, h->msgh_size, 0, MACH_PORT_NULL, 2000, MACH_PORT_NULL);
        if (kr != KERN_SUCCESS) { fprintf(stderr, "send: %s\n", mach_error_string(kr)); return 4; }
    }
    return 0;
}
