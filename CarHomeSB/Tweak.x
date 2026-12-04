// iPadmini4Car by Dr.MDF - MIT License
// CarHomeSB: SpringBoard side of the car setup.
//  - com.drmdf.carhome.split    -> open CarHome next to Waze (Split View)
//  - com.drmdf.carhome.snap     -> save a screenshot to /var/mobile/carhome-snap.png
//  - power automation (see "Power automation" below)

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <notify.h>
#include <dlfcn.h>
#import <objc/message.h>

static NSString *const kCarHomeID = @"com.drmdf.carhome";
static NSString *const kNavPrefs = @"/var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist";
// The navigation app chosen in CarHome (default Waze).
static NSString *navID(void) {
    NSString *b = [NSDictionary dictionaryWithContentsOfFile:kNavPrefs][@"NavApp"];
    return b.length ? b : @"com.waze.iphone";
}

@interface SBApplicationController : NSObject
+ (instancetype)sharedInstance;
- (id)applicationWithBundleIdentifier:(NSString *)bundleID;
@end

@interface SBDeviceApplicationSceneEntity : NSObject
- (instancetype)initWithApplicationForMainDisplay:(id)application;
@end

@interface SBWorkspaceApplicationSceneTransitionContext : NSObject
- (void)setEntity:(id)entity forLayoutRole:(NSInteger)role;
- (void)setRequestedSpaceConfiguration:(NSInteger)configuration;
@end

@interface SBMainWorkspaceTransitionRequest : NSObject
- (void)modifyApplicationContext:(void (^)(SBWorkspaceApplicationSceneTransitionContext *context))block;
@end

@interface SBMainWorkspace : NSObject
+ (instancetype)sharedInstance;
- (SBMainWorkspaceTransitionRequest *)createRequestWithOptions:(NSUInteger)options;
- (BOOL)executeTransitionRequest:(id)request;
@end

UIImage *_UICreateScreenUIImage(void);

static void saveScreenshot(void) {
    UIImage *image = _UICreateScreenUIImage();
    NSData *png = UIImagePNGRepresentation(image);
    BOOL ok = [png writeToFile:@"/var/mobile/carhome-snap.png" atomically:YES];
    NSLog(@"[CarHomeSB] screenshot saved=%d bytes=%lu", ok, (unsigned long)png.length);
}

// Split ratio ("space configuration"): 2 = Waze 1/3, 3 = half/half, 4 = Waze 2/3.
// Default half/half; when the user drags the divider we remember their choice.
static NSInteger gSpaceConfiguration = 3;
static NSString *const kPrefsPath = @"/var/mobile/Library/Preferences/com.drmdf.carhomesb.plist";

@interface SBMainSwitcherViewController : UIViewController
+ (instancetype)sharedInstance;
- (id)_currentLayoutState;
@end

static NSInteger savedConfiguration(void) {
    NSNumber *n = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath][@"SpaceConfiguration"];
    return n.integerValue > 1 ? n.integerValue : 3;
}

// If Waze and CarHome are on screen together, return the current ratio (else 0).
static NSInteger currentCarSplit(void) {
    Class cls = NSClassFromString(@"SBMainSwitcherViewController");
    if (![cls respondsToSelector:@selector(sharedInstance)]) return 0;
    id state = [[cls sharedInstance] _currentLayoutState];
    if (![state respondsToSelector:@selector(spaceConfiguration)]) return 0;
    NSString *d = [state description];
    if ([d rangeOfString:navID()].location == NSNotFound || [d rangeOfString:kCarHomeID].location == NSNotFound) return 0;
    NSInteger config = ((NSInteger (*)(id, SEL))objc_msgSend)(state, @selector(spaceConfiguration));
    return config > 1 ? config : 0;
}

static void rememberRatio(void) {
    NSInteger config = currentCarSplit();
    if (!config || config == savedConfiguration()) return;
    [@{@"SpaceConfiguration": @(config)} writeToFile:kPrefsPath atomically:YES];
    NSLog(@"[CarHomeSB] remembered split ratio %ld", (long)config);
}

static void openSplit(void) {
    if (currentCarSplit()) {  // already side by side: keep whatever ratio the user has
        rememberRatio();
        NSLog(@"[CarHomeSB] split already shown, keeping ratio");
        return;
    }
    gSpaceConfiguration = savedConfiguration();
    SBApplicationController *apps = [NSClassFromString(@"SBApplicationController") sharedInstance];
    id carHome = [apps applicationWithBundleIdentifier:kCarHomeID];
    id waze = [apps applicationWithBundleIdentifier:navID()];
    if (!carHome || !waze) { NSLog(@"[CarHomeSB] split: app missing carhome=%@ waze=%@", carHome, waze); return; }

    Class entityClass = NSClassFromString(@"SBDeviceApplicationSceneEntity");
    SEL genSel = @selector(initWithApplicationForMainDisplay:generatingNewPrimarySceneIfRequired:);
    id (*initGen)(id, SEL, id, BOOL) = (void *)objc_msgSend;
    id wazeEntity = initGen([entityClass alloc], genSel, waze, YES);
    id carEntity = initGen([entityClass alloc], genSel, carHome, YES);

    SBMainWorkspace *workspace = [NSClassFromString(@"SBMainWorkspace") sharedInstance];
    void (^builder)(id) = ^(SBMainWorkspaceTransitionRequest *request) {
        [request modifyApplicationContext:^(SBWorkspaceApplicationSceneTransitionContext *context) {
            [context setEntity:wazeEntity forLayoutRole:1];  // primary (large)
            [context setEntity:carEntity forLayoutRole:2];   // side (narrow)
            [context setRequestedSpaceConfiguration:gSpaceConfiguration];
        }];
    };
    SEL reqSel = @selector(requestTransitionWithOptions:builder:validator:);
    if ([workspace respondsToSelector:reqSel]) {
        void (*req)(id, SEL, NSUInteger, id, id) = (void *)objc_msgSend;
        req(workspace, reqSel, 0, builder, nil);
        NSLog(@"[CarHomeSB] split requested via builder config=%ld", (long)gSpaceConfiguration);
    } else {
        NSLog(@"[CarHomeSB] requestTransitionWithOptions:builder:validator: missing");
    }
}

static void listen(const char *name, void (^block)(void)) {
    int token;
    notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) { block(); });
}

%hook SBMainSwitcherViewController
- (void)layoutStateTransitionCoordinator:(id)coordinator transitionDidEndWithTransitionContext:(id)context {
    %orig;
    rememberRatio();  // catches the user dragging the Split View divider
}
%end

#pragma mark - Power automation
// Car 12 V on  -> wake, unlock (no passcode), restore driving brightness,
//                 Low Power Mode off, Waze + CarHome side by side.
// Car 12 V off -> (after 8 s, so engine cranking dips are ignored) pause music,
//                 remember brightness, Low Power Mode on, lock.
// Test without unplugging: notifyutil -p com.drmdf.carhome.poweron / .poweroff
// Log: /var/mobile/carhome-power.log

static void plog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], msg];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:@"/var/mobile/carhome-power.log"];
    if (!h) { [line writeToFile:@"/var/mobile/carhome-power.log" atomically:NO encoding:NSUTF8StringEncoding error:nil]; return; }
    [h seekToEndOfFile]; [h writeData:[line dataUsingEncoding:NSUTF8StringEncoding]]; [h closeFile];
}

static id sharedOf(NSString *cls) {
    Class c = NSClassFromString(cls);
    for (NSString *sel in @[@"sharedInstance", @"sharedInstanceIfExists", @"sharedBrightnessController"])
        if ([c respondsToSelector:NSSelectorFromString(sel)]) return ((id (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(sel));
    return nil;
}

static void callInt(id obj, NSString *selName, long long arg) {
    SEL sel = NSSelectorFromString(selName);
    if (![obj respondsToSelector:sel]) { plog(@"missing -[%@ %@]", [obj class], selName); return; }
    NSMethodSignature *sig = [obj methodSignatureForSelector:sel];
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
    inv.target = obj; inv.selector = sel;
    for (NSUInteger i = 2; i < sig.numberOfArguments; i++) {
        const char *t = [sig getArgumentTypeAtIndex:i];
        if (t[0] == '@' || t[0] == '?') { id n = nil; [inv setArgument:&n atIndex:i]; }
        else if (i == 2) {
            if (t[0] == 'B' || t[0] == 'c') { BOOL b = arg != 0; [inv setArgument:&b atIndex:i]; }
            else if (t[0] == 'i' || t[0] == 'I') { int v = (int)arg; [inv setArgument:&v atIndex:i]; }
            else { long long v = arg; [inv setArgument:&v atIndex:i]; }
        } else { long long z = 0; [inv setArgument:&z atIndex:i]; }
    }
    [inv invoke];
    plog(@"called -[%@ %@] %lld", [obj class], selName, arg);
}

static NSString *const kPowerPrefs = @"/var/mobile/Library/Preferences/com.drmdf.carhomesb.power.plist";


// Day or night now, from sunrise/sunset (NOAA approximation) for central
// Israel (32.0 N, 34.8 E). Override with keys Latitude/Longitude in the power prefs.
static BOOL isDaytime(void) {
    NSDictionary *pr = [NSDictionary dictionaryWithContentsOfFile:kPowerPrefs];
    double lat = pr[@"Latitude"] ? [pr[@"Latitude"] doubleValue] : 32.0;
    double lon = pr[@"Longitude"] ? [pr[@"Longitude"] doubleValue] : 34.8;
    NSCalendar *utc = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    utc.timeZone = [NSTimeZone timeZoneWithName:@"UTC"];
    NSDate *now = [NSDate date];
    NSInteger doy = [utc ordinalityOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitYear forDate:now];
    NSDateComponents *c = [utc components:NSCalendarUnitHour | NSCalendarUnitMinute fromDate:now];
    double nowMin = c.hour * 60 + c.minute;
    double g = 2 * M_PI / 365 * (doy - 1 + (c.hour - 12) / 24.0);
    double eqt = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g));
    double decl = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g)
                + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g);
    double latR = lat * M_PI / 180;
    double ha = acos(cos(90.833 * M_PI / 180) / (cos(latR) * cos(decl)) - tan(latR) * tan(decl)) * 180 / M_PI;
    double rise = 720 - 4 * (lon + ha) - eqt, set = 720 - 4 * (lon - ha) - eqt;  // minutes UTC
    return nowMin >= rise && nowMin < set;
}

// Brightness is remembered separately for day and night: unplugging saves the
// current level into the current period; plugging in restores the level of the
// period it is now. Missing period: derived from the other one.
static const float kMinBrightness = 0.15f;
static void saveDrivingBrightness(float b) {
    NSMutableDictionary *pr = [[NSDictionary dictionaryWithContentsOfFile:kPowerPrefs] mutableCopy] ?: [NSMutableDictionary dictionary];
    NSString *key = isDaytime() ? @"DayBrightness" : @"NightBrightness";
    pr[key] = @(b);
    [pr removeObjectForKey:@"DrivingBrightness"];
    [pr writeToFile:kPowerPrefs atomically:YES];
    plog(@"saved %@ %.2f", key, b);
}

static float drivingBrightness(void) {
    NSDictionary *pr = [NSDictionary dictionaryWithContentsOfFile:kPowerPrefs];
    NSNumber *day = pr[@"DayBrightness"] ?: pr[@"DrivingBrightness"], *night = pr[@"NightBrightness"];
    BOOL isDay = isDaytime();
    float b = isDay ? (day ? day.floatValue : night ? MIN(1.0f, night.floatValue * 2.5f) : 1.0f)
                    : (night ? night.floatValue : day ? MAX(0.1f, day.floatValue * 0.4f) : 0.35f);
    b = MAX(kMinBrightness, b);  // never wake into an unreadable screen
    plog(@"%@ -> brightness %.2f", isDay ? @"day" : @"night", b);
    return b;
}

static void (*BKSSet)(float, int);
static void loadBKS(void) {
    if (BKSSet) return;
    void *h = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
    BKSSet = dlsym(h, "BKSDisplayBrightnessSet");
}

static void setLowPower(BOOL on) {
    dlopen("/System/Library/PrivateFrameworks/LowPowerMode.framework/LowPowerMode", RTLD_LAZY);
    dlopen("/System/Library/PrivateFrameworks/CoreDuet.framework/CoreDuet", RTLD_LAZY);
    id pm = sharedOf(@"_PMLowPowerMode");
    if (pm && [pm respondsToSelector:@selector(setPowerMode:fromSource:withCompletion:)]) {
        ((void (*)(id, SEL, long long, id, id))objc_msgSend)(pm, @selector(setPowerMode:fromSource:withCompletion:), on, @"SpringBoard", ^(BOOL ok, NSError *e) { plog(@"low power %d ok=%d %@", on, ok, e ?: @""); });
        return;
    }
    Class bs = NSClassFromString(@"_CDBatterySaver");
    id saver = [bs respondsToSelector:@selector(batterySaver)] ? [bs performSelector:@selector(batterySaver)] : nil;
    if (saver) { callInt(saver, @"setMode:", on); return; }
    plog(@"low power: no API found");
}

static int deviceLockState(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MobileKeyBag.framework/MobileKeyBag", RTLD_LAZY);
    int (*get)(CFDictionaryRef) = dlsym(h, "MKBGetDeviceLockState");
    return get ? get(NULL) : -1;  // 0 unlocked, 1 locked, 3 no passcode
}

static void wakeScreen(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
    void (*undim)(void) = dlsym(h, "SBSUndimScreen");
    // Async: SpringBoard answers this request itself, so never call it on the main thread.
    if (undim) dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ undim(); plog(@"undim sent"); });
    else plog(@"SBSUndimScreen missing");
}

static BOOL isLocked(id lsm) {
    return [lsm respondsToSelector:@selector(isUILocked)] && ((BOOL (*)(id, SEL))objc_msgSend)(lsm, @selector(isUILocked));
}

// No passcode on this iPad: dismiss the lock screen. Tries the known paths in order.
static void unlockNow(id lsm) {
    NSArray *steps = @[@"lockScreenViewControllerRequestsUnlock", @"unlock17", @"home"];
    __block NSUInteger i = 0;
    __block void (^next)(void);
    __weak __block void (^weakNext)(void);
    weakNext = next = ^{
        if (!isLocked(lsm) || i >= steps.count) { plog(@"unlock done, locked=%d after %lu steps", isLocked(lsm), (unsigned long)i); return; }
        NSString *st = steps[i++];
        if ([st isEqualToString:@"unlock17"]) {
            callInt(lsm, @"unlockUIFromSource:withOptions:", 17);
        } else if ([st isEqualToString:@"home"]) {
            id ui = sharedOf(@"SBUIController");
            if ([ui respondsToSelector:@selector(handleHomeButtonSinglePressUp)]) callInt(ui, @"handleHomeButtonSinglePressUp", 0);
            else plog(@"no home press API");
        } else {
            callInt(lsm, st, 0);
        }
        void (^n)(void) = weakNext;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 600 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (n) n(); });
    };
    next();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ next = nil; });
}

static void powerOn(void) {
    plog(@"== power ON (keybag state %d)", deviceLockState());
    wakeScreen();
    setLowPower(NO);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        id lsm = sharedOf(@"SBLockScreenManager");
        BOOL locked = isLocked(lsm);
        plog(@"UI locked=%d", locked);
        if (locked) unlockNow(lsm);
        loadBKS();
        if (BKSSet) BKSSet(drivingBrightness(), 1);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2000 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ openSplit(); plog(@"split requested"); });
}

static void powerOff(void) {
    plog(@"== power OFF");
    void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    void (*send)(int, id) = dlsym(mr, "MRMediaRemoteSendCommand");
    if (send) send(1, nil);  // pause

    setLowPower(YES);
    id lsm = sharedOf(@"SBLockScreenManager");
    if ([lsm respondsToSelector:@selector(lockUIFromSource:withOptions:)]) {
        NSDictionary *opts = @{@"SBUILockOptionsUseScreenOffModeKey": @YES,
                               @"SBUILockOptionsForceLockKey": @YES,
                               @"SBUILockOptionsLockAutomaticallyKey": @YES};
        ((void (*)(id, SEL, int, id))objc_msgSend)(lsm, @selector(lockUIFromSource:withOptions:), 1, opts);
        plog(@"locked with screen-off options");
    } else plog(@"no lockUIFromSource:withOptions:");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        id bl = sharedOf(@"SBBacklightController");
        BOOL on = [bl respondsToSelector:@selector(screenIsOn)] && ((BOOL (*)(id, SEL))objc_msgSend)(bl, @selector(screenIsOn));
        plog(@"screen on after lock = %d (backlight api %@)", on, bl ? @"yes" : @"no");
        if (on && [bl respondsToSelector:@selector(_animateBacklightToFactor:duration:source:silently:completion:)]) {
            ((void (*)(id, SEL, float, double, long long, BOOL, id))objc_msgSend)(bl,
                @selector(_animateBacklightToFactor:duration:source:silently:completion:), 0.0f, 0.3, 0, NO, nil);
            plog(@"backlight -> 0");
        }
    });
}

static BOOL gOnPower;
static BOOL gActive;  // the mode last applied: YES = driving, NO = asleep
static NSUInteger gPowerGen;
static void powerChanged(void) {
    UIDeviceBatteryState st = UIDevice.currentDevice.batteryState;
    BOOL on = st == UIDeviceBatteryStateCharging || st == UIDeviceBatteryStateFull;
    if (on == gOnPower) return;
    gOnPower = on;
    NSUInteger gen = ++gPowerGen;
    plog(@"battery state %ld -> %@", (long)st, on ? @"on power" : @"on battery");
    // Remember the driving brightness now, before iOS starts dimming. Only when
    // the iPad was really in driving mode: a short blip while it sleeps would
    // otherwise save the sleep brightness and restore a black screen next time.
    if (!on && gActive) {
        float cur = UIScreen.mainScreen.brightness;
        if (cur >= kMinBrightness) saveDrivingBrightness(cur);
        else plog(@"not saving low brightness %.2f", cur);
    }
    // Debounce: act only if the state holds (cranking the engine can drop 12 V briefly).
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (on ? 2 : 8) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (gen != gPowerGen) { plog(@"ignored short %@", on ? @"on" : @"off"); return; }
        if (on == gActive) { plog(@"already %@", on ? @"on" : @"off"); return; }
        gActive = on;
        on ? powerOn() : powerOff();
    });
}

static void startPowerWatch(void) {
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    UIDeviceBatteryState st = UIDevice.currentDevice.batteryState;
    gOnPower = st == UIDeviceBatteryStateCharging || st == UIDeviceBatteryStateFull;
    gActive = gOnPower;
    [NSNotificationCenter.defaultCenter addObserverForName:UIDeviceBatteryStateDidChangeNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { powerChanged(); }];
    plog(@"power watch started, on power=%d", gOnPower);
}

%ctor {
    listen("com.drmdf.carhome.snap", ^{ saveScreenshot(); });
    listen("com.drmdf.carhome.split", ^{ openSplit(); });
    // CarHome quits to switch language; bring it back beside the navigation app.
    listen("com.drmdf.carhome.restart", ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ openSplit(); });
    });
    for (NSInteger c = 1; c <= 4; c++) {
        NSString *name = [NSString stringWithFormat:@"com.drmdf.carhome.split%ld", (long)c];
        listen(name.UTF8String, ^{ [@{@"SpaceConfiguration": @(c)} writeToFile:kPrefsPath atomically:YES]; openSplit(); });
    }
    listen("com.drmdf.carhome.poweron", ^{ gActive = YES; powerOn(); });
    listen("com.drmdf.carhome.poweroff", ^{ gActive = NO; powerOff(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ startPowerWatch(); });
    NSLog(@"[CarHomeSB] loaded");
}
