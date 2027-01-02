// hid <plan> <log> <stop file>: runs inside the simulator (simctl spawn). Plays fingers as raw digitizer events,
// each finger with its own landing and lift time; lands and lifts due within 0.5 ms go in one event.
// Plan: id <TAB> steps: cmd:<name> wait:<ms> touch:<x>,<y>,<down ms>,<up ms>[,<x>,<y>,<ms>...][;...] (then the points it slides to, and when)
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach_time.h>
#include <pthread.h>
typedef struct __IOHIDEvent *Ev; typedef struct __IOHIDEventSystemClient *Cl;
Cl IOHIDEventSystemClientCreate(CFAllocatorRef); void IOHIDEventSystemClientDispatchEvent(Cl, Ev);
Ev IOHIDEventCreateDigitizerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, Boolean, Boolean, uint32_t);
Ev IOHIDEventCreateDigitizerFingerEvent(CFAllocatorRef, uint64_t, uint32_t, uint32_t, uint32_t, double, double, double, double, double, Boolean, Boolean, uint32_t);
void IOHIDEventAppendEvent(Ev, Ev, uint32_t); void IOHIDEventSetIntegerValue(Ev, uint32_t, long); void IOHIDEventSetSenderID(Ev, uint64_t);
static double W = 402, H = 874;
static Cl client; static FILE *lg; static mach_timebase_info_data_t tb;
static void slog(NSString *e, NSString *d) { fprintf(lg, "%.4f\tR\t%s\t%s\n", CACurrentMediaTime(), e.UTF8String, d.UTF8String); fflush(lg); }
typedef struct { double x, y, t; int f, down; } Act;
static void play(NSString *v) {
    NSArray *ts = [v componentsSeparatedByString:@";"]; int n = (int)ts.count; static Act a[4096]; int na = 0; double fx[32], fy[32]; BOOL on[32] = {0}; int ident[32];
    static int nextId = 2;
    for (int i = 0; i < n; i++) { NSArray *p = [ts[i] componentsSeparatedByString:@","];
        fx[i] = [p[0] doubleValue]; fy[i] = [p[1] doubleValue]; ident[i] = 2 + (nextId++ % 200);
        a[na++] = (Act){fx[i], fy[i], [p[2] doubleValue], i, 1}; 
        double x = fx[i], y = fy[i], t = [p[2] doubleValue];
        for (int k = 4; k + 2 < (int)p.count; k += 3) { double X = [p[k] doubleValue], Y = [p[k+1] doubleValue], T = [p[k+2] doubleValue];
            for (double u = t + 8; u < T + 8 && na < 4000; u += 8) { double q = fmin(1, (u - t) / (T - t)); a[na++] = (Act){x + (X - x) * q, y + (Y - y) * q, fmin(u, T), i, 2}; }
            x = X; y = Y; t = T; }
        a[na++] = (Act){x, y, [p[3] doubleValue], i, 0}; }
    qsort_b(a, na, sizeof(Act), ^(const void *p, const void *q) { const Act *x = p, *y = q; if (fabs(x->t - y->t) > 1e-9) return x->t < y->t ? -1 : 1; return x->down != y->down ? x->down - y->down : x->f - y->f; });
    uint64_t t0 = mach_absolute_time() + 5000000ull * tb.denom / tb.numer; double c0 = CACurrentMediaTime() + 0.005;
    NSMutableArray *sent = [NSMutableArray array];
    for (int i = 0; i < na;) {
        uint64_t due = t0 + (uint64_t)(a[i].t * 1e6) * tb.denom / tb.numer; mach_wait_until(due);
        int j = i; BOOL ch[32] = {0}; while (j < na && a[j].t - a[i].t < 0.5) { if (a[j].down != 2) { ch[a[j].f] = YES; on[a[j].f] = a[j].down; } fx[a[j].f] = a[j].x; fy[a[j].f] = a[j].y; j++; }
        uint64_t now = mach_absolute_time(); BOOL any = NO; for (int f = 0; f < n; f++) any |= on[f];
        Ev hand = IOHIDEventCreateDigitizerEvent(NULL, now, 3, 0, 0, 2, 0, 0, 0, 0, 0, 0, any, any, 0);
        IOHIDEventSetIntegerValue(hand, 0xB0019, 1); IOHIDEventSetIntegerValue(hand, 0x4, 1);
        for (int f = 0; f < n; f++) if (on[f] || ch[f]) {
            Ev e = IOHIDEventCreateDigitizerFingerEvent(NULL, now, f + 1, ident[f], ch[f] ? 3 : 4, fx[f] / W, fy[f] / H, 0, on[f] ? 0.3 : 0, 0, on[f], on[f], 0);
            IOHIDEventSetIntegerValue(e, 0xB0019, 1); IOHIDEventAppendEvent(hand, e, 0); CFRelease(e); }
        IOHIDEventSetSenderID(hand, 0x8000000817319372); IOHIDEventSystemClientDispatchEvent(client, hand); CFRelease(hand);
        for (int k = i; k < j; k++) if (a[k].down != 2) [sent addObject:[NSString stringWithFormat:@"%.0f%s%d", (CACurrentMediaTime() - c0) * 1000, a[k].down ? "D" : "U", a[k].f]];
        i = j;
    }
    slog(@"sent", [NSString stringWithFormat:@"%.4f %@", c0, [sent componentsJoinedByString:@" "]]);
}
int main(int c, char **v) { @autoreleasepool {
    if (getenv("HID_W")) { W = atof(getenv("HID_W")); H = atof(getenv("HID_H")); }
    mach_timebase_info(&tb); pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
    NSString *plan = [NSString stringWithContentsOfFile:@(v[1]) encoding:NSUTF8StringEncoding error:nil]; lg = fopen(v[2], "w");
    client = IOHIDEventSystemClientCreate(NULL); if (!client || !plan) { fprintf(stderr, "no client or plan\n"); return 1; }
    for (NSString *line in [plan componentsSeparatedByString:@"\n"]) {
        NSArray *f = [line componentsSeparatedByString:@"\t"]; if (f.count < 2) continue;
        if (c > 3 && access(v[3], F_OK) == 0) { slog(@"stopped", @""); break; }
        slog(@"trial", f[0]);
        for (NSString *s in [f[1] componentsSeparatedByString:@" "]) {
            NSRange r = [s rangeOfString:@":"]; NSString *k = [s substringToIndex:r.location], *a = [s substringFromIndex:r.location + 1];
            if ([k isEqual:@"cmd"]) CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge CFStringRef)[@"s614." stringByAppendingString:a], NULL, NULL, true);
            else if ([k isEqual:@"wait"]) usleep((useconds_t)(a.doubleValue * 1000)); else play(a);
        } }
    slog(@"planEnd", @""); } return 0; }
