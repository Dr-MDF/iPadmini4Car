// iPadmini4Car by Dr.MDF - MIT License
#import "CHLang.h"
#include <notify.h>

static NSString *const kLangKey = @"CHLanguage";

static NSArray<NSString *> *translations(void) {
    NSMutableArray *a = [NSBundle.mainBundle.localizations mutableCopy];
    [a removeObject:@"Base"];
    return a;
}

// "pt-BR" -> "pt", "zh-Hans-CN" -> "zh-Hans", if we have that translation.
static NSString *supported(NSString *code) {
    NSArray *have = translations();
    for (NSString *c in @[code ?: @"", [code componentsSeparatedByString:@"-"].firstObject ?: @""]) {
        if ([have containsObject:c]) return c;
    }
    if ([code hasPrefix:@"zh-Hans"] && [have containsObject:@"zh-Hans"]) return @"zh-Hans";
    if ([code hasPrefix:@"iw"] && [have containsObject:@"he"]) return @"he";
    return nil;
}

static NSArray<NSString *> *deviceLanguages(void) {
    // The global list, not this app's override.
    NSArray *l = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("AppleLanguages"), kCFPreferencesAnyApplication,
                                                          kCFPreferencesCurrentUser, kCFPreferencesAnyHost));
    return [l isKindOfClass:NSArray.class] ? l : @[];
}

NSString *CHLanguage(void) {
    static NSString *lang;
    if (!lang) {
        lang = supported([NSUserDefaults.standardUserDefaults stringForKey:kLangKey]);
        for (NSString *d in deviceLanguages()) { if (lang) break; lang = supported(d); }
        if (!lang) lang = @"en";
    }
    return lang;
}

NSArray<NSString *> *CHAvailableLanguages(void) {
    NSMutableOrderedSet *s = [NSMutableOrderedSet orderedSet];
    for (NSString *d in deviceLanguages()) { NSString *c = supported(d); if (c) [s addObject:c]; }
    [s addObject:@"en"];
    [s addObject:CHLanguage()];
    return s.array;
}

NSString *CHLanguageName(NSString *code) {
    NSString *n = [[NSLocale localeWithLocaleIdentifier:code] localizedStringForLanguageCode:code] ?: code;
    return [n capitalizedStringWithLocale:[NSLocale localeWithLocaleIdentifier:code]];
}

void CHSetLanguage(NSString *code) {
    [NSUserDefaults.standardUserDefaults setObject:code forKey:kLangKey];
    [NSUserDefaults.standardUserDefaults synchronize];
    // SpringBoard (CarHomeSB) reopens the split screen once we are gone.
    notify_post("com.drmdf.carhome.restart");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ exit(0); });
}

NSString *T(NSString *english) {
    static NSBundle *bundle;
    if (!bundle) {
        NSString *path = [NSBundle.mainBundle pathForResource:CHLanguage() ofType:@"lproj"];
        bundle = path ? [NSBundle bundleWithPath:path] : NSBundle.mainBundle;
    }
    return [bundle localizedStringForKey:english value:english table:nil];
}
