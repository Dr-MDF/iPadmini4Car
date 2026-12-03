// iPadmini4Car by Dr.MDF - MIT License
#import "CHNav.h"
#import "CHSystem.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>
#include <notify.h>

static NSString *const kNavPrefs = @"/var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist";

@interface CHNavApp ()
@property (nonatomic, copy, readwrite) NSString *name, *bundleID;
@end

@implementation CHNavApp

+ (NSArray<CHNavApp *> *)known {
    static NSArray *list;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *a = [NSMutableArray array];
        for (NSArray *p in @[@[@"Waze", @"com.waze.iphone"], @[@"Google Maps", @"com.google.Maps"], @[@"Apple Maps", @"com.apple.Maps"]]) {
            CHNavApp *n = [CHNavApp new]; n.name = p[0]; n.bundleID = p[1]; [a addObject:n];
        }
        list = a;
    });
    return list;
}

static id appProxy(NSString *bundleID) {
    Class c = NSClassFromString(@"LSApplicationProxy");
    return [c respondsToSelector:@selector(applicationProxyForIdentifier:)]
        ? ((id (*)(id, SEL, id))objc_msgSend)(c, @selector(applicationProxyForIdentifier:), bundleID) : nil;
}

static BOOL isInstalled(NSString *bundleID) {
    id p = appProxy(bundleID);
    return [p respondsToSelector:@selector(isInstalled)] && ((BOOL (*)(id, SEL))objc_msgSend)(p, @selector(isInstalled));
}

+ (NSArray<CHNavApp *> *)installed {
    return [[self known] filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(CHNavApp *a, id b) {
        return isInstalled(a.bundleID);
    }]];
}

+ (CHNavApp *)current {
    NSString *bid = [NSDictionary dictionaryWithContentsOfFile:kNavPrefs][@"NavApp"] ?: @"com.waze.iphone";
    for (CHNavApp *a in [self known]) if ([a.bundleID isEqualToString:bid]) return a;
    return [self known].firstObject;
}

+ (void)select:(CHNavApp *)app {
    id p = appProxy(app.bundleID);
    NSString *exe = [p respondsToSelector:@selector(bundleExecutable)] ? [p performSelector:@selector(bundleExecutable)] : nil;
    [@{@"NavApp": app.bundleID, @"NavName": app.name, @"NavExecutable": exe ?: app.name}
        writeToFile:kNavPrefs atomically:YES];
    notify_post("com.drmdf.carhome.navchanged");
    CHRequestSplitWithNav();
}

- (void)navigateToCoordinate:(NSString *)ll {
    UIApplication *ua = UIApplication.sharedApplication;
    if ([self.bundleID isEqualToString:@"com.waze.iphone"]) {
        // The universal link goes straight into driving mode (the waze:// scheme
        // shows a route list that doesn't fit a half-width Split View).
        NSURL *ul = [NSURL URLWithString:[NSString stringWithFormat:@"https://waze.com/ul?ll=%@&navigate=yes", ll]];
        NSURL *fallback = [NSURL URLWithString:[NSString stringWithFormat:@"waze://?ll=%@&navigate=yes", ll]];
        [ua openURL:ul options:@{UIApplicationOpenURLOptionUniversalLinksOnly: @YES}
          completionHandler:^(BOOL ok) { if (!ok) [ua openURL:fallback options:@{} completionHandler:nil]; }];
    } else if ([self.bundleID isEqualToString:@"com.google.Maps"]) {
        [ua openURL:[NSURL URLWithString:[NSString stringWithFormat:@"comgooglemaps://?daddr=%@&directionsmode=driving", ll]]
            options:@{} completionHandler:nil];
    } else {
        [ua openURL:[NSURL URLWithString:[NSString stringWithFormat:@"maps://?daddr=%@&dirflg=d", ll]]
            options:@{} completionHandler:nil];
    }
    CHRequestSplitWithNav();
}

@end
