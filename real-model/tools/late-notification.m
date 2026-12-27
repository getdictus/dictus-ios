// Throwaway, simulator only, loaded next to synthetic-input.m. The iPhone's order of issue #1342: the keyboard's start
// notification reaches DictusApp after it parked the tap's start and before it is active. A helper outside the process
// (proofs/1343/post-during-url.c), or a notify_post from inside it, is delivered after the activation on this Mac.
// So this keeps the callback DictusApp registered for that notification and, when DictusApp sets dictus.coldStartActive inside
// its URL handler, calls it as the notification centre would. DictusApp's own code queues the start on the main queue, so
// it runs after the URL handler. Once, and only when the file named in LATE_NOTIFICATION_ARM exists.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <unistd.h>
static CFNotificationCallback cb; static const void *who; static CFStringRef name;
static void add(CFNotificationCenterRef c, const void *o, CFNotificationCallback f, CFStringRef n, const void *obj, CFNotificationSuspensionBehavior b) {
  if (n && CFEqual(n, CFSTR("com.pivi.dictus.startRecording"))) { cb = f; who = o; name = CFRetain(n); }
  CFNotificationCenterAddObserver(c, o, f, n, obj, b);
}
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *new, *old; } pair = {add, CFNotificationCenterAddObserver};
__attribute__((constructor)) static void go(void) {
  if (![NSProcessInfo.processInfo.processName isEqual:@"DictusApp"] || !getenv("LATE_NOTIFICATION_ARM")) return;
  Method m = class_getInstanceMethod(NSUserDefaults.class, @selector(setBool:forKey:)); __block IMP old;
  old = method_setImplementation(m, imp_implementationWithBlock(^(NSUserDefaults *d, BOOL v, NSString *k) {
    ((void (*)(id, SEL, BOOL, id))old)(d, @selector(setBool:forKey:), v, k);
    if (v && cb && [k isEqual:@"dictus.coldStartActive"] && unlink(getenv("LATE_NOTIFICATION_ARM")) == 0)
      cb(CFNotificationCenterGetDarwinNotifyCenter(), (void *)who, name, NULL, NULL);
  }));
}
