// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

// App language: one of the translations in Resources/<code>.lproj.
// The first launch picks the first iPad language that has a translation
// (English otherwise). Applied at launch, including right-to-left layout.
NSString *CHLanguage(void);
// Languages offered by the globe button: the iPad's languages that have a
// translation, plus English and the current one, in the iPad's order.
NSArray<NSString *> *CHAvailableLanguages(void);
NSString *CHLanguageName(NSString *code);   // in its own language, e.g. "Русский"
void CHSetLanguage(NSString *code);         // saves and restarts the app in place
// Translated string for the current language (key = English text).
NSString *T(NSString *english);
