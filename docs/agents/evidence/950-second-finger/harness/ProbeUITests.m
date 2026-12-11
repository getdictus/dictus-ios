// Scratch harness for the #950 study: plays scripted touches (one or two fingers, exact
// timings) on whatever app is in front, through XCTest's own event records, and writes
// screenshots and readouts. Not part of Dictus.
#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>

// XCTest's event-record classes, declared by selector only (looked up at run time).
@interface NSObject (ProbePrivate)
- (id)initForTouchAtPoint:(CGPoint)point offset:(double)offset;
- (void)moveToPoint:(CGPoint)point atOffset:(double)offset;
- (void)liftUpAtOffset:(double)offset;
- (id)initWithName:(NSString *)name interfaceOrientation:(long long)orientation;
- (void)addPointerEventPath:(id)path;
- (BOOL)synthesizeWithError:(NSError **)error;
- (id)eventSynthesizer;
- (void)synthesizeEvent:(id)event completion:(void (^)(BOOL, NSError *))completion;
@end

@interface ProbeUITests : XCTestCase
@end

@implementation ProbeUITests {
    NSString *_out;
    NSFileHandle *_log;
    NSDate *_t0;
}

- (void)prep {
    if (_log) return;
    NSDictionary *env = NSProcessInfo.processInfo.environment;
    _out = env[@"PROBE_OUT"] ?: NSTemporaryDirectory();
    [[NSFileManager defaultManager] createDirectoryAtPath:_out withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *logPath = [_out stringByAppendingPathComponent:@"results.jsonl"];
    if (![[NSFileManager defaultManager] fileExistsAtPath:logPath]) {
        [[NSFileManager defaultManager] createFileAtPath:logPath contents:nil attributes:nil];
    }
    _log = [NSFileHandle fileHandleForWritingAtPath:logPath];
    [_log seekToEndOfFile];
    _t0 = [NSDate date];
}

- (XCUIApplication *)app {
    [self prep];
    NSString *bundle = NSProcessInfo.processInfo.environment[@"PROBE_APP"] ?: @"com.apple.mobilesafari";
    XCUIApplication *app = [[XCUIApplication alloc] initWithBundleIdentifier:bundle];
    return app;
}

- (void)record:(NSDictionary *)entry {
    NSMutableDictionary *e = [entry mutableCopy];
    e[@"t"] = @([[NSDate date] timeIntervalSinceDate:_t0]);
    e[@"wall"] = @([[NSDate date] timeIntervalSince1970]);
    NSData *d = [NSJSONSerialization dataWithJSONObject:e options:0 error:nil];
    [_log writeData:d];
    [_log writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
}

- (void)shot:(NSString *)name {
    XCUIScreenshot *s = [XCUIScreen mainScreen].screenshot;
    [s.PNGRepresentation writeToFile:[_out stringByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES];
}

- (NSString *)logout:(XCUIApplication *)app {
    XCUIElement *el = [app.staticTexts matchingPredicate:[NSPredicate predicateWithFormat:@"label BEGINSWITH 'L:'"]].firstMatch;
    return el.exists ? el.label : @"(none)";
}

- (NSString *)readout:(XCUIApplication *)app {
    XCUIElementQuery *q = [app.staticTexts matchingPredicate:[NSPredicate predicateWithFormat:@"label BEGINSWITH 'R:'"]];
    XCUIElement *el = q.firstMatch;
    return el.exists ? el.label : @"(none)";
}

/// fingers: [{ "pts": [[t, x, y], ...] }], t in seconds from the gesture's start; each
/// finger touches down at its first point and lifts at its last; moves are interpolated
/// at 120 Hz between the points.
- (BOOL)play:(NSArray *)fingers name:(NSString *)name {
    Class pathClass = NSClassFromString(@"XCPointerEventPath");
    Class recordClass = NSClassFromString(@"XCSynthesizedEventRecord");
    if (!pathClass || !recordClass) { [self record:@{@"error": @"no event classes"}]; return NO; }
    id record = [[recordClass alloc] initWithName:name interfaceOrientation:UIInterfaceOrientationPortrait];
    for (NSDictionary *finger in fingers) {
        NSArray *pts = finger[@"pts"];
        NSArray *p0 = pts[0];
        CGPoint start = CGPointMake([p0[1] doubleValue], [p0[2] doubleValue]);
        id path = [[pathClass alloc] initForTouchAtPoint:start offset:[p0[0] doubleValue]];
        for (NSUInteger i = 1; i < pts.count; i++) {
            NSArray *a = pts[i - 1], *b = pts[i];
            double ta = [a[0] doubleValue], tb = [b[0] doubleValue];
            double xa = [a[1] doubleValue], ya = [a[2] doubleValue], xb = [b[1] doubleValue], yb = [b[2] doubleValue];
            BOOL still = (xa == xb && ya == yb);
            int steps = still ? 1 : MAX(1, (int)round((tb - ta) * 120));
            for (int s = 1; s <= steps; s++) {
                double f = (double)s / steps;
                [path moveToPoint:CGPointMake(xa + (xb - xa) * f, ya + (yb - ya) * f) atOffset:ta + (tb - ta) * f];
            }
        }
        NSArray *last = pts.lastObject;
        [path liftUpAtOffset:[last[0] doubleValue] + 0.001];
        [record addPointerEventPath:path];
    }
    NSError *error = nil;
    BOOL ok = NO;
    if ([record respondsToSelector:@selector(synthesizeWithError:)]) {
        ok = [record synthesizeWithError:&error];
    } else {
        id synth = [[XCUIDevice sharedDevice] eventSynthesizer];
        XCTestExpectation *done = [self expectationWithDescription:@"synth"];
        __block BOOL result = NO;
        [synth synthesizeEvent:record completion:^(BOOL r, NSError *e) { result = r; [done fulfill]; }];
        [self waitForExpectations:@[done] timeout:60];
        ok = result;
    }
    if (!ok) [self record:@{@"error": error.description ?: @"synth failed", @"name": name}];
    return ok;
}

- (void)testShot {
    XCUIApplication *app = [self app];
    [app activate];
    sleep(1);
    NSString *name = NSProcessInfo.processInfo.environment[@"PROBE_NAME"] ?: @"shot";
    [self shot:name];
    [app.debugDescription writeToFile:[_out stringByAppendingPathComponent:[name stringByAppendingString:@"-tree.txt"]] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [self record:@{@"op": @"shot", @"name": name, @"readout": [self readout:app]}];
    [self record:@{@"op": @"done"}];
}

/// Long-presses the globe and picks the keyboard whose menu row starts with PROBE_KB.
- (void)switchTo:(NSString *)kb app:(XCUIApplication *)app {
    XCUIElement *globe = [[app.buttons matchingPredicate:[NSPredicate predicateWithFormat:@"label IN {'Clavier suivant', 'Next keyboard'}"]] firstMatch];
    if (!globe.exists) { [self record:@{@"error": @"no globe"}]; [self shot:@"switch-noglobe"]; return; }
    [globe pressForDuration:1.8];
    sleep(1);
    [self shot:@"switch-menu"];
    XCUIElement *row = [[app descendantsMatchingType:XCUIElementTypeAny] matchingPredicate:[NSPredicate predicateWithFormat:@"label BEGINSWITH %@", kb]].firstMatch;
    if (!row.exists) {
        XCUIApplication *sb = [[XCUIApplication alloc] initWithBundleIdentifier:@"com.apple.springboard"];
        row = [[sb descendantsMatchingType:XCUIElementTypeAny] matchingPredicate:[NSPredicate predicateWithFormat:@"label BEGINSWITH %@", kb]].firstMatch;
    }
    if (!row.exists) { [self record:@{@"error": @"no row", @"kb": kb}]; [app.debugDescription writeToFile:[_out stringByAppendingPathComponent:@"switch-tree.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
    [row tap];
    sleep(1);
    [self shot:@"switch-done"];
    [self record:@{@"op": @"switch", @"kb": kb}];
}

/// Plays PROBE_SCRIPT: a JSON list of steps.
- (void)testRun {
    XCUIApplication *app = [self app];
    [app activate];
    NSData *d = [NSData dataWithContentsOfFile:NSProcessInfo.processInfo.environment[@"PROBE_SCRIPT"]];
    NSArray *steps = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    for (NSDictionary *step in steps) {
        NSString *op = step[@"op"];
        NSString *name = step[@"name"] ?: op;
        if ([op isEqualToString:@"gesture"]) {
            [self record:@{@"op": @"gesture-start", @"name": name}];
            BOOL ok = [self play:step[@"fingers"] name:name];
            [self record:@{@"op": @"gesture-end", @"name": name, @"ok": @(ok)}];
            [NSThread sleepForTimeInterval:[step[@"settle"] ?: @1.0 doubleValue]];
            [self shot:name];
            [self record:@{@"op": @"after", @"name": name, @"readout": [self readout:app], @"log": [self logout:app]}];
        } else if ([op isEqualToString:@"pdrag"]) {
            // XCTest's public press-and-drag: holds `hold` s, then drags at `v` pt/s.
            XCUICoordinate *origin = [app coordinateWithNormalizedOffset:CGVectorMake(0, 0)];
            XCUICoordinate *a = [origin coordinateWithOffset:CGVectorMake([step[@"x"] doubleValue], [step[@"y"] doubleValue])];
            XCUICoordinate *b = [origin coordinateWithOffset:CGVectorMake([step[@"x"] doubleValue] + [step[@"dx"] doubleValue], [step[@"y"] doubleValue] + [step[@"dy"] doubleValue])];
            [self record:@{@"op": @"gesture-start", @"name": name}];
            [a pressForDuration:[step[@"hold"] doubleValue] thenDragToCoordinate:b withVelocity:[step[@"v"] doubleValue] thenHoldForDuration:[step[@"end"] ?: @0.1 doubleValue]];
            [self record:@{@"op": @"gesture-end", @"name": name, @"ok": @YES}];
            [NSThread sleepForTimeInterval:[step[@"settle"] ?: @1.0 doubleValue]];
            [self shot:name];
            [self record:@{@"op": @"after", @"name": name, @"readout": [self readout:app], @"log": [self logout:app]}];
        } else if ([op isEqualToString:@"tap"]) {
            [self play:@[@{@"pts": @[@[@0, step[@"x"], step[@"y"]], @[@0.05, step[@"x"], step[@"y"]]]}] name:name];
            [NSThread sleepForTimeInterval:[step[@"settle"] ?: @0.8 doubleValue]];
            [self record:@{@"op": @"tap", @"name": name, @"readout": [self readout:app]}];
        } else if ([op isEqualToString:@"shot"]) {
            [self shot:name];
            [self record:@{@"op": @"shot", @"name": name, @"readout": [self readout:app]}];
        } else if ([op isEqualToString:@"read"]) {
            [self record:@{@"op": @"read", @"name": name, @"readout": [self readout:app]}];
        } else if ([op isEqualToString:@"switch"]) {
            [self switchTo:step[@"kb"] app:app];
        } else if ([op isEqualToString:@"tapel"]) {
            // Taps the first element whose identifier or label matches, scrolling up to 6 times.
            NSPredicate *pred = [NSPredicate predicateWithFormat:@"identifier == %@ OR label == %@", step[@"key"], step[@"key"]];
            XCUIElement *el = [[app descendantsMatchingType:XCUIElementTypeAny] matchingPredicate:pred].firstMatch;
            for (int i = 0; i < 6 && !(el.exists && el.isHittable); i++) { [app swipeUp]; }
            if (el.exists) { [el tap]; [self record:@{@"op": @"tapel", @"key": step[@"key"]}]; }
            else { [self record:@{@"error": @"no element", @"key": step[@"key"]}]; [app.debugDescription writeToFile:[_out stringByAppendingPathComponent:@"tree.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
            [NSThread sleepForTimeInterval:[step[@"settle"] ?: @1.0 doubleValue]];
        } else if ([op isEqualToString:@"sleep"]) {
            [NSThread sleepForTimeInterval:[step[@"s"] doubleValue]];
        } else if ([op isEqualToString:@"type"]) {
            [app typeText:step[@"text"]];
        }
    }
    [self record:@{@"op": @"done"}];
}
@end
