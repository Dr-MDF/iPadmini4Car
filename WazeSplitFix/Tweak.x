// iPadmini4Car by Dr.MDF - MIT License
// WazeSplitFix: keep Waze's cards and sheets inside its Split View half,
// and cap its map at 30 fps.

#import <UIKit/UIKit.h>
#include <notify.h>

static UIWindow *keyWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) if (w.isKeyWindow) return w;
    }
    return nil;
}

#pragma mark - The fix

// Waze sizes its bottom sheets (route list, trip overview) to the whole screen
// width instead of its window. In Split View that pushes "Go" off-screen.
// 1) Report the window size as the screen size inside Waze. (Needed: the
//    clamp below alone does not fix the route list. Waze's nonstop shader
//    compiling happens with or without this hook.)
%hook UIScreen
- (CGRect)bounds {
    CGRect screen = %orig;
    if (self != UIScreen.mainScreen || !NSThread.isMainThread) return screen;
    CGSize win = keyWindow().bounds.size;
    if (win.width > 0 && win.width < screen.size.width - 1) return CGRectMake(0, 0, win.width, win.height);
    return screen;
}
%end

// 2) Never let a sheet container be wider than the view that holds it.
@interface WCUHitTestPasserView : UIView
@end
static CGRect clampToSuperview(UIView *v, CGRect frame) {
    CGFloat max = v.superview.bounds.size.width;
    if (max > 0 && frame.size.width > max + 0.5) {
        frame.size.width = max;
        frame.origin.x = 0;
    }
    return frame;
}

%hook WCUHitTestPasserView
- (void)setFrame:(CGRect)frame { %orig(clampToSuperview(self, frame)); }
- (void)layoutSubviews {
    CGRect clamped = clampToSuperview(self, self.frame);
    if (!CGRectEqualToRect(clamped, self.frame)) self.frame = clamped;
    %orig;
}
%end

#pragma mark - Lighter map rendering

// Waze redraws its map up to 60 times a second. On this A8 that (plus
// backboardd compositing it) starves Spotify: resuming playback took 1.7-4 s
// with Waze drawing vs 0.36 s with Waze paused. 30 fps is plenty in a car.
#import <QuartzCore/QuartzCore.h>
// Cap is read from /var/jb/var/mobile/Library/Preferences/com.drmdf.wazefix.plist
// (key "fps", default 30) and re-applied live on `com.drmdf.wazefix.fps`.
static NSInteger gMaxFPS = 30;
static NSHashTable<CADisplayLink *> *gLinks;

static void loadFPS(void) {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@"/var/jb/var/mobile/Library/Preferences/com.drmdf.wazefix.plist"];
    NSInteger f = [d[@"fps"] integerValue];
    gMaxFPS = (f >= 5 && f <= 60) ? f : 30;
}

static NSInteger capped(NSInteger fps) { return (fps == 0 || fps > gMaxFPS) ? gMaxFPS : fps; }

%hook CADisplayLink
- (void)addToRunLoop:(NSRunLoop *)runloop forMode:(NSRunLoopMode)mode {
    [gLinks addObject:self];
    self.preferredFramesPerSecond = capped(self.preferredFramesPerSecond);
    %orig;
}
- (void)setPreferredFramesPerSecond:(NSInteger)fps { %orig(capped(fps)); }
%end

static void reapplyFPS(void) {
    loadFPS();
    for (CADisplayLink *l in gLinks.allObjects) l.preferredFramesPerSecond = gMaxFPS;
    NSLog(@"[WazeSplitFix] fps cap %ld on %lu links", (long)gMaxFPS, (unsigned long)gLinks.count);
}

// (Metal diagnostics removed after investigation, 2026-12-02: at launch Waze
// builds ~50 shader libraries from source, ~180 specialized functions and ~45
// compute pipelines; the system compiler then stays busy for minutes.)

%ctor {
    gLinks = [NSHashTable weakObjectsHashTable];
    loadFPS();
    %init;
    int token4;
    notify_register_dispatch("com.drmdf.wazefix.fps", &token4, dispatch_get_main_queue(), ^(int t) { reapplyFPS(); });
}
