// iPadmini4Car by Dr.MDF - MIT License
// SwipeToNav: swiping left from the first home screen page (to the Today
// View / widgets page) opens an app instead, full screen, as a normal app.
// Default: the navigation app chosen in CarHome (Waze if none). Override with:
//   defaults write com.drmdf.swipetonav BundleID -string <bundle id>
// Lock screen behaviour is unchanged.

#import <UIKit/UIKit.h>

static NSString *const kDefaultBundleID = @"com.waze.iphone";

@interface UIApplication (SpringBoardPrivate)
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
@end

@interface SBLockStateAggregator : NSObject
+ (instancetype)sharedInstance;
- (NSUInteger)lockState;
@end

@interface SBFolderController : UIViewController
- (BOOL)setCurrentPageIndex:(NSInteger)index animated:(BOOL)animated;
@end

@interface SBHIconManager : NSObject
- (SBFolderController *)rootFolderController;
@end

@interface SBIconController : UIViewController
+ (instancetype)sharedInstance;
- (SBHIconManager *)iconManager;
@end

@interface SBTodayViewController : UIViewController
@end

// Override > navigation app chosen in CarHome > Waze.
static NSString *targetBundleID(void) {
    NSString *value = [[[NSUserDefaults alloc] initWithSuiteName:@"com.drmdf.swipetonav"]
                          stringForKey:@"BundleID"];
    if (value.length) return value;
    value = [NSDictionary dictionaryWithContentsOfFile:@"/var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist"][@"NavApp"];
    return value.length ? value : kDefaultBundleID;
}

static BOOL deviceIsLocked(void) {
    Class aggregator = NSClassFromString(@"SBLockStateAggregator");
    if (![aggregator respondsToSelector:@selector(sharedInstance)]) return NO;
    id instance = [aggregator sharedInstance];
    NSUInteger state = 0;
    @try {
        state = [[instance valueForKey:@"_lockState"] unsignedIntegerValue];
    } @catch (NSException *e) {
        return NO;
    }
    // 0 = unlocked; anything else means the lock screen / cover sheet is up.
    return state != 0;
}

static void returnToFirstPage(void) {
    Class iconControllerClass = NSClassFromString(@"SBIconController");
    if (![iconControllerClass respondsToSelector:@selector(sharedInstance)]) return;
    SBIconController *iconController = [iconControllerClass sharedInstance];
    if (![iconController respondsToSelector:@selector(iconManager)]) return;
    SBHIconManager *manager = [iconController iconManager];
    if (![manager respondsToSelector:@selector(rootFolderController)]) return;
    SBFolderController *root = [manager rootFolderController];
    if ([root respondsToSelector:@selector(setCurrentPageIndex:animated:)]) {
        [root setCurrentPageIndex:0 animated:NO];
    }
}

%hook SBTodayViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (deviceIsLocked()) return;

    // Only react to the home screen Today page, not the one on the cover sheet.
    UIView *view = self.view;
    if (!view.window) return;

    NSString *bundleID = targetBundleID();
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
        [app launchApplicationWithIdentifier:bundleID suspended:NO];
    }
    // Put the home screen back on page 1 so returning home never lands here.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        returnToFirstPage();
    });
}

%end
