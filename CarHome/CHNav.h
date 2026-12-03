// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

// The navigation app shown next to CarHome. Chosen in CarHome; shared with the
// tweaks through /var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist
// (NavApp = bundle id, NavExecutable = process name, NavName = display name).
@interface CHNavApp : NSObject
@property (nonatomic, copy, readonly) NSString *name, *bundleID;
+ (NSArray<CHNavApp *> *)installed;     // supported apps present on this iPad
+ (CHNavApp *)current;
+ (void)select:(CHNavApp *)app;
- (void)navigateToCoordinate:(NSString *)latLon;  // "lat,lon"
@end
