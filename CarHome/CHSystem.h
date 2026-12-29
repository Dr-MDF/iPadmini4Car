// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

// Battery temperature in °C (IOKit). NAN if unavailable.
double CHBatteryTemperature(void);

// System media volume 0...1 via the private AVSystemController (Celestial).
float CHGetVolume(void);
void CHSetVolume(float value);

// Ask SpringBoard (CarHomeSB tweak) to show the navigation app with CarHome beside it.
void CHRequestSplitWithNav(void);

// Call a number through the iPhone at once, with no confirmation. NO if that isn't possible.
BOOL CHDial(NSString *number);
#ifdef CH_DEBUG
NSString *CHDialCheck(NSString *number);
#endif
