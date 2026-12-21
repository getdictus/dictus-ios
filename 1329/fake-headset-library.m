// Throwaway: makes a simulator believe a Bluetooth headset is connected.
#import <AVFAudio/AVFAudio.h>
#import <objc/runtime.h>
#include <execinfo.h>
#include <fcntl.h>
#include <signal.h>
#include <unistd.h>
#define REFUSE @"/tmp/fake/refuse"
@interface FPort : AVAudioSessionPortDescription @end
@implementation FPort
- (AVAudioSessionPort)portType { return AVAudioSessionPortBluetoothHFP; }
- (NSString *)portName { return @"Fake headset"; }
- (NSString *)UID { return @"fake-hfp"; }
- (NSArray *)channels { return @[]; }
- (NSArray *)dataSources { return nil; }
@end
@interface FRoute : AVAudioSessionRouteDescription @end
@implementation FRoute
- (NSArray *)inputs { extern FPort *port(void); return @[port()]; }
- (NSArray *)outputs { return @[]; }
@end
FPort *port(void){ static FPort *p; static dispatch_once_t t; dispatch_once(&t,^{ p=class_createInstance(FPort.class,0); }); return p; }
static FRoute *route(void){ static FRoute *p; static dispatch_once_t t; dispatch_once(&t,^{ p=class_createInstance(FRoute.class,0); }); return p; }
static BOOL wanted; static CFAbsoluteTime since;
static void sw(SEL s, id (^mk)(IMP)){ Method m=class_getInstanceMethod(AVAudioSession.class,s); IMP o=method_getImplementation(m); method_setImplementation(m, imp_implementationWithBlock(mk(o))); }
static BOOL refused(NSUInteger o, NSError **e){ if((o&4)&&[NSFileManager.defaultManager fileExistsAtPath:REFUSE]){ [NSFileManager.defaultManager removeItemAtPath:REFUSE error:nil]; if(e)*e=[NSError errorWithDomain:NSOSStatusErrorDomain code:560557684 userInfo:nil]; return YES;} return NO; }
static void crash(int n){ int f=open([REFUSE stringByAppendingString:@".trace"].UTF8String,O_CREAT|O_WRONLY|O_APPEND,0644); void*b[60]; int c=backtrace(b,60); backtrace_symbols_fd(b,c,f); close(f); signal(n,SIG_DFL); raise(n);}
__attribute__((constructor)) static void go(void){
 signal(SIGSEGV,crash); signal(SIGBUS,crash); signal(SIGABRT,crash); signal(SIGTRAP,crash);
#ifndef REFUSE_ONLY
 sw(@selector(availableInputs), ^id(IMP o){ return ^NSArray*(AVAudioSession*s){ NSArray*a=((id(*)(id,SEL))o)(s,@selector(availableInputs)); return (s.categoryOptions&4)?[a?:@[] arrayByAddingObject:port()]:a; }; });
 sw(@selector(setPreferredInput:error:), ^id(IMP o){ return ^BOOL(AVAudioSession*s,id p,NSError**e){ if(p==port()){ if(!wanted){wanted=YES;since=CFAbsoluteTimeGetCurrent();} return YES;} wanted=NO; return ((BOOL(*)(id,SEL,id,NSError**))o)(s,@selector(setPreferredInput:error:),p,e); }; });
 sw(@selector(preferredInput), ^id(IMP o){ return ^id(AVAudioSession*s){ return wanted?port():((id(*)(id,SEL))o)(s,@selector(preferredInput)); }; });
 sw(@selector(currentRoute), ^id(IMP o){ return ^id(AVAudioSession*s){ if(wanted&&(s.categoryOptions&4)&&CFAbsoluteTimeGetCurrent()-since>1.5) return route(); return ((id(*)(id,SEL))o)(s,@selector(currentRoute)); }; });
#endif
 sw(@selector(setCategory:withOptions:error:), ^id(IMP o){ return ^BOOL(AVAudioSession*s,id c,NSUInteger op,NSError**e){ if(refused(op,e))return NO; return ((BOOL(*)(id,SEL,id,NSUInteger,NSError**))o)(s,@selector(setCategory:withOptions:error:),c,op,e); }; });
 sw(@selector(setCategory:mode:options:error:), ^id(IMP o){ return ^BOOL(AVAudioSession*s,id c,id m,NSUInteger op,NSError**e){ if(refused(op,e))return NO; return ((BOOL(*)(id,SEL,id,id,NSUInteger,NSError**))o)(s,@selector(setCategory:mode:options:error:),c,m,op,e); }; });
}
