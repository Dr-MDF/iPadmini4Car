// iPadmini4Car by Dr.MDF - MIT License
#import <UIKit/UIKit.h>
#import "CHAppDelegate.h"
#import "CHLang.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        // Run the app in the chosen language: strings, layout direction, menus.
        [NSUserDefaults.standardUserDefaults setObject:@[CHLanguage()] forKey:@"AppleLanguages"];
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(CHAppDelegate.class));
    }
}
