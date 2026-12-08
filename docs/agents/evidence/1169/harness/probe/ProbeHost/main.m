// Scratch host for the #950 study: a native UITextView (multi-line, body font, as Notes and
// Messages) and a UITextField (one line), with a readout of the caret like the Safari page.
#import <UIKit/UIKit.h>

static NSString *const kFixture = @"Première ligne du texte.\nDeuxième ligne, un peu plus longue que la première.\nTroisième ligne.\nQuatrième ligne, la dernière du champ de test.";

@interface ProbeViewController : UIViewController
@end

@implementation ProbeViewController {
    UILabel *_readout;
    UILabel *_log;
    UITextView *_textView;
    UITextField *_field;
    NSMutableArray<NSString *> *_changes;
    NSString *_last;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    _changes = [NSMutableArray array];
    _readout = [[UILabel alloc] initWithFrame:CGRectMake(16, 60, 370, 28)];
    _readout.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    _readout.textColor = UIColor.systemRedColor;
    _readout.numberOfLines = 2;
    _readout.text = @"R:";
    _log = [[UILabel alloc] initWithFrame:CGRectMake(16, 88, 370, 24)];
    _log.font = [UIFont monospacedSystemFontOfSize:9 weight:UIFontWeightRegular];
    _log.textColor = UIColor.grayColor;
    _log.numberOfLines = 2;
    _log.text = @"L:";
    _textView = [[UITextView alloc] initWithFrame:CGRectMake(16, 116, 370, 200)];
    _textView.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _textView.text = kFixture;
    _textView.layer.borderColor = UIColor.systemBlueColor.CGColor;
    _textView.layer.borderWidth = 1;
    _textView.autocorrectionType = UITextAutocorrectionTypeNo;
    _field = [[UITextField alloc] initWithFrame:CGRectMake(16, 326, 370, 44)];
    _field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _field.text = @"Une seule ligne, bien plus longue que le champ qui la montre en entier.";
    _field.borderStyle = UITextBorderStyleRoundedRect;
    _field.autocorrectionType = UITextAutocorrectionTypeNo;
    for (UIView *v in @[_readout, _log, _textView, _field]) [self.view addSubview:v];
    [NSTimer scheduledTimerWithTimeInterval:1.0 / 60 repeats:YES block:^(NSTimer *t) { [self poll]; }];
}

- (void)poll {
    id<UITextInput> input = nil;
    NSString *name = @"none", *text = @"";
    if (_textView.isFirstResponder) { input = _textView; name = @"t"; text = _textView.text; }
    else if (_field.isFirstResponder) { input = _field; name = @"i"; text = _field.text; }
    if (!input || !input.selectedTextRange) { _readout.text = @"R:none"; return; }
    UITextRange *r = input.selectedTextRange;
    NSInteger s = [input offsetFromPosition:input.beginningOfDocument toPosition:r.start];
    NSInteger e = [input offsetFromPosition:input.beginningOfDocument toPosition:r.end];
    NSString *before = [text substringWithRange:NSMakeRange(MAX(0, s - 12), s - MAX(0, s - 12))];
    NSString *after = [text substringWithRange:NSMakeRange(e, MIN((NSInteger)text.length, e + 8) - e)];
    NSString *ctx = [[NSString stringWithFormat:@"%@|%@", before, after] stringByReplacingOccurrencesOfString:@"\n" withString:@"⏎"];
    NSString *sel = e > s ? [NSString stringWithFormat:@" sel=«%@»", [[text substringWithRange:NSMakeRange(s, e - s)] stringByReplacingOccurrencesOfString:@"\n" withString:@"⏎"]] : @"";
    NSString *now = [NSString stringWithFormat:@"R:%@ %ld-%ld len=%lu «%@»%@", name, (long)s, (long)e, (unsigned long)text.length, ctx, sel];
    _readout.text = now;
    NSString *key = [NSString stringWithFormat:@"%ld-%ld", (long)s, (long)e];
    if (![key isEqualToString:_last]) {
        _last = key;
        long ms = (long)fmod([[NSDate date] timeIntervalSince1970] * 1000, 100000);
        [_changes addObject:[NSString stringWithFormat:@"%ld:%@", ms, e > s ? key : [NSString stringWithFormat:@"%ld", (long)s]]];
        if (_changes.count > 40) [_changes removeObjectAtIndex:0];
        _log.text = [@"L:" stringByAppendingString:[_changes componentsJoinedByString:@" "]];
    }
}
@end

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [ProbeViewController new];
    [self.window makeKeyAndVisible];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *c = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:session.role];
    c.delegateClass = [SceneDelegate class];
    return c;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
