// iPadmini4Car by Dr.MDF - MIT License
#import "CHSystem.h"
#import <objc/message.h>
#include <dlfcn.h>
#include <math.h>
#include <notify.h>

#pragma mark - Battery (IOKit has no public headers in the iOS SDK)

typedef mach_port_t io_object_t;
extern const mach_port_t kIOMasterPortDefault;
CFMutableDictionaryRef IOServiceMatching(const char *name);
io_object_t IOServiceGetMatchingService(mach_port_t master, CFDictionaryRef matching);
CFTypeRef IORegistryEntryCreateCFProperty(io_object_t entry, CFStringRef key, CFAllocatorRef allocator, uint32_t options);
kern_return_t IOObjectRelease(io_object_t object);

double CHBatteryTemperature(void) {
    // On this iPad the battery gauge lives under AppleARMPMUCharger.
    for (NSString *name in @[@"AppleARMPMUCharger", @"AppleSmartBattery"]) {
        io_object_t service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching(name.UTF8String));
        if (!service) continue;
        CFTypeRef value = IORegistryEntryCreateCFProperty(service, CFSTR("Temperature"), kCFAllocatorDefault, 0);
        IOObjectRelease(service);
        if (!value) continue;
        int centi = 0;
        BOOL ok = CFGetTypeID(value) == CFNumberGetTypeID() &&
                  CFNumberGetValue((CFNumberRef)value, kCFNumberIntType, &centi);
        CFRelease(value);
        if (ok) return centi / 100.0;
    }
    return NAN;
}

#pragma mark - Volume

static id systemController(void) {
    static id controller;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dlopen("/System/Library/PrivateFrameworks/Celestial.framework/Celestial", RTLD_LAZY);
        Class cls = NSClassFromString(@"AVSystemController");
        controller = [cls respondsToSelector:@selector(sharedAVSystemController)]
            ? ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedAVSystemController)) : nil;
        NSLog(@"[CarHome] AVSystemController=%@", controller);
    });
    return controller;
}

float CHGetVolume(void) {
    id c = systemController();
    SEL sel = NSSelectorFromString(@"getActiveCategoryVolume:andName:");
    if (![c respondsToSelector:sel]) return -1;
    float volume = 0;
    NSString *name = nil;
    ((BOOL (*)(id, SEL, float *, NSString **))objc_msgSend)(c, sel, &volume, &name);
    return volume;
}

void CHSetVolume(float value) {
    id c = systemController();
    SEL sel = NSSelectorFromString(@"setActiveCategoryVolumeTo:");
    if ([c respondsToSelector:sel]) ((BOOL (*)(id, SEL, float))objc_msgSend)(c, sel, value);
}

#pragma mark - Split view

void CHRequestSplitWithNav(void) {
    notify_post("com.drmdf.carhome.split");
}
