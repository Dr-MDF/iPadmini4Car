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

#pragma mark - Calls

// tel: links always ask "Call?" first. The Phone app's own framework can dial
// directly; it needs the com.apple.telephonyutilities.callservicesd entitlement.
static id callCenter(void) {
    dlopen("/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities", RTLD_LAZY);
    Class cls = NSClassFromString(@"TUCallCenter");
    return [cls respondsToSelector:@selector(sharedInstance)]
        ? ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstance)) : nil;
}

static id dialRequest(NSString *number) {
    id center = callCenter();
    SEL managerSel = NSSelectorFromString(@"providerManager"), phoneSel = NSSelectorFromString(@"telephonyProvider");
    if (![center respondsToSelector:managerSel]) return nil;
    id manager = ((id (*)(id, SEL))objc_msgSend)(center, managerSel);
    if (![manager respondsToSelector:phoneSel]) return nil;
    id provider = ((id (*)(id, SEL))objc_msgSend)(manager, phoneSel);
    Class requestClass = NSClassFromString(@"TUDialRequest"), handleClass = NSClassFromString(@"TUHandle");
    SEL initSel = NSSelectorFromString(@"initWithProvider:"), handleSel = NSSelectorFromString(@"handleWithDestinationID:");
    if (!provider || ![requestClass instancesRespondToSelector:initSel] || ![handleClass respondsToSelector:handleSel]) return nil;
    id request = ((id (*)(id, SEL, id))objc_msgSend)([requestClass alloc], initSel, provider);
    id handle = ((id (*)(id, SEL, id))objc_msgSend)(handleClass, handleSel, number);
    ((void (*)(id, SEL, id))objc_msgSend)(request, NSSelectorFromString(@"setHandle:"), handle);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(request, NSSelectorFromString(@"setShowUIPrompt:"), NO);
    return request;
}

static BOOL canDial(id request) {
    id center = callCenter();
    SEL valid = NSSelectorFromString(@"isValid"), can = NSSelectorFromString(@"canDialWithRequest:");
    return request && [request respondsToSelector:valid] && ((BOOL (*)(id, SEL))objc_msgSend)(request, valid) &&
           [center respondsToSelector:can] && ((BOOL (*)(id, SEL, id))objc_msgSend)(center, can, request);
}

BOOL CHDial(NSString *number) {
    id request = dialRequest(number);
    SEL dial = NSSelectorFromString(@"dialWithRequest:");
    if (!canDial(request) || ![callCenter() respondsToSelector:dial]) return NO;
    return ((id (*)(id, SEL, id))objc_msgSend)(callCenter(), dial, request) != nil;
}

#ifdef CH_DEBUG
// Builds and validates a request without dialing.
NSString *CHDialCheck(NSString *number) {
    id request = dialRequest(number);
    return [NSString stringWithFormat:@"canDial=%d errors=%@ request=%@", canDial(request),
            request ? ((id (*)(id, SEL))objc_msgSend)(request, NSSelectorFromString(@"validityErrors")) : nil, request];
}
#endif
