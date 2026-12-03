// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

// App language: "en" or "he". Chosen with the language button; the first
// launch follows the iPad's language. Applied at launch (layout direction too).
NSString *CHLanguage(void);
BOOL CHIsHebrew(void);
void CHSetLanguage(NSString *code);   // saves and restarts the app in place
// Pick the string for the current language.
static inline NSString *L(NSString *en, NSString *he) { return CHIsHebrew() ? he : en; }
