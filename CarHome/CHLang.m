// iPadmini4Car by Dr.MDF - MIT License
#import "CHLang.h"
#include <notify.h>

static NSString *const kLangKey = @"CHLanguage";

NSString *CHLanguage(void) {
    static NSString *lang;
    if (!lang) {
        lang = [NSUserDefaults.standardUserDefaults stringForKey:kLangKey];
        if (!lang.length) {
            NSString *sys = [[NSUserDefaults.standardUserDefaults persistentDomainForName:NSGlobalDomain][@"AppleLanguages"] firstObject];
            lang = [sys hasPrefix:@"he"] || [sys hasPrefix:@"iw"] ? @"he" : @"en";
        }
    }
    return lang;
}

BOOL CHIsHebrew(void) { return [CHLanguage() isEqualToString:@"he"]; }

void CHSetLanguage(NSString *code) {
    [NSUserDefaults.standardUserDefaults setObject:code forKey:kLangKey];
    [NSUserDefaults.standardUserDefaults synchronize];
    // SpringBoard (CarHomeSB) reopens the split screen once we are gone.
    notify_post("com.drmdf.carhome.restart");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ exit(0); });
}
