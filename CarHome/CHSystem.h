// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

// Battery temperature in °C (IOKit). NAN if unavailable.
double CHBatteryTemperature(void);

// System media volume 0...1 via the private AVSystemController (Celestial).
float CHGetVolume(void);
void CHSetVolume(float value);

// Ask SpringBoard (CarHomeSB tweak) to show the navigation app with CarHome beside it.
void CHRequestSplitWithNav(void);
