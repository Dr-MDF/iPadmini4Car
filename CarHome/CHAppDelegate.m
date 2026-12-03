// iPadmini4Car by Dr.MDF - MIT License
#import "CHAppDelegate.h"
#import "CHRootViewController.h"

@implementation CHAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [CHRootViewController new];
    [self.window makeKeyAndVisible];
    // Never auto-lock while the car powers the iPad; lock normally on battery.
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    [self updateIdleTimer];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateIdleTimer)
                                               name:UIDeviceBatteryStateDidChangeNotification object:nil];
    return YES;
}

- (void)updateIdleTimer {
    UIDeviceBatteryState st = UIDevice.currentDevice.batteryState;
    UIApplication.sharedApplication.idleTimerDisabled =
        st == UIDeviceBatteryStateCharging || st == UIDeviceBatteryStateFull;
}

@end
