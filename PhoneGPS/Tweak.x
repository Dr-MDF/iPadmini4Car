// iPadmini4Car by Dr.MDF - MIT License
// PhoneGPS: feeds the iPhone's GPS (streamed as NMEA by GPS2IP over Wi-Fi /
// Personal Hotspot) into CoreLocation inside chosen apps (Waze by default).
//
// While the iPhone feed is fresh, the iPad's own (Wi-Fi based) location
// updates are dropped and the iPhone's fixes are delivered instead. If the
// feed stops for more than kStaleSeconds, the app falls back to the iPad's
// own location automatically.
//
// Settings (domain com.drmdf.phonegps, all optional):
//   Host  - extra iPhone address to try (e.g. on home Wi-Fi). The iPhone
//           Personal Hotspot address 172.20.10.1 is always tried too.
//   Port  - default 10110 (Share GPS "TCP server" default)

#import <CoreLocation/CoreLocation.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/select.h>
#include <netdb.h>
#include <sys/socket.h>
#include <unistd.h>

static const NSTimeInterval kStaleSeconds = 5.0;

static CLLocation *gLatest;          // last fix from the iPhone
static NSDate *gLatestAt;            // when it arrived
static NSHashTable *gManagers;       // CLLocationManagers that are updating
static char kProxyKey;

static BOOL feedIsFresh(void) {
    return gLatestAt && -[gLatestAt timeIntervalSinceNow] < kStaleSeconds;
}

#pragma mark - NMEA parsing

static double nmeaToDegrees(NSString *value, NSString *hemisphere) {
    if (value.length < 4) return NAN;
    double raw = value.doubleValue;
    int degrees = (int)(raw / 100);
    double minutes = raw - degrees * 100;
    double result = degrees + minutes / 60.0;
    if ([hemisphere isEqualToString:@"S"] || [hemisphere isEqualToString:@"W"]) result = -result;
    return result;
}

// Height comes from GGA, a separate sentence; RMC has none.
// $GPGGA,hhmmss,llll.ll,a,yyyyy.yy,a,fix,satellites,hdop,altitude,M,...
static double gAltitude = 0;  // reader thread only
static void parseGGA(NSString *line) {
    NSArray<NSString *> *f = [line componentsSeparatedByString:@","];
    if (f.count > 9 && f[6].intValue > 0 && f[9].length) gAltitude = f[9].doubleValue;
}

// $GPRMC,hhmmss,A,llll.ll,a,yyyyy.yy,a,speedKnots,course,ddmmyy,...
static CLLocation *parseRMC(NSString *line) {
    NSRange star = [line rangeOfString:@"*"];
    if (star.location != NSNotFound) line = [line substringToIndex:star.location];
    NSArray<NSString *> *f = [line componentsSeparatedByString:@","];
    if (f.count < 9 || ![f[2] isEqualToString:@"A"]) return nil;
    double lat = nmeaToDegrees(f[3], f[4]);
    double lon = nmeaToDegrees(f[5], f[6]);
    if (isnan(lat) || isnan(lon)) return nil;
    double speed = f[7].length ? f[7].doubleValue * 0.514444 : -1;  // knots -> m/s
    double course = f[8].length ? f[8].doubleValue : -1;
    if (speed < 0.5) course = -1;  // course is meaningless when standing still
    // Every accuracy must be valid. With verticalAccuracy -1 Waze files the fix
    // as "no gps reception": no speedometer, and it refuses to recalculate.
    return [[CLLocation alloc] initWithCoordinate:CLLocationCoordinate2DMake(lat, lon)
                                         altitude:gAltitude
                               horizontalAccuracy:5
                                 verticalAccuracy:8
                                           course:course
                                   courseAccuracy:course < 0 ? -1 : 10
                                            speed:speed
                                    speedAccuracy:speed < 0 ? -1 : 1
                                        timestamp:[NSDate date]];
}

#pragma mark - Delivery

static void deliver(CLLocation *location) {
    for (CLLocationManager *manager in gManagers.allObjects) {
        id delegate = objc_getAssociatedObject(manager, &kProxyKey);
        id target = [delegate valueForKey:@"target"];
        if ([target respondsToSelector:@selector(locationManager:didUpdateLocations:)]) {
            [target locationManager:manager didUpdateLocations:@[location]];
        } else if ([target respondsToSelector:@selector(locationManager:didUpdateToLocation:fromLocation:)]) {
            #pragma clang diagnostic push
            #pragma clang diagnostic ignored "-Wdeprecated-declarations"
            [target locationManager:manager didUpdateToLocation:location fromLocation:location];
            #pragma clang diagnostic pop
        }
    }
}

#pragma mark - Network reader

static BOOL connectWithTimeout(int fd, struct sockaddr_in *addr, int seconds) {
    int flags = fcntl(fd, F_GETFL, 0);
    fcntl(fd, F_SETFL, flags | O_NONBLOCK);
    int rc = connect(fd, (struct sockaddr *)addr, sizeof(*addr));
    if (rc != 0 && errno != EINPROGRESS) return NO;
    if (rc != 0) {
        fd_set wset;
        FD_ZERO(&wset);
        FD_SET(fd, &wset);
        struct timeval tv = { .tv_sec = seconds, .tv_usec = 0 };
        if (select(fd + 1, NULL, &wset, NULL, &tv) <= 0) return NO;
        int err = 0;
        socklen_t len = sizeof(err);
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &err, &len);
        if (err != 0) return NO;
    }
    fcntl(fd, F_SETFL, flags);
    return YES;
}

static void readerLoop(void) {
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:@"com.drmdf.phonegps"];
    NSUInteger attempt = 0;
    for (;;) @autoreleasepool {
        // Try the configured host (e.g. the iPhone on home Wi-Fi) and the
        // iPhone Personal Hotspot address, alternating until one answers.
        NSMutableArray<NSString *> *hosts = [NSMutableArray array];
        NSString *configured = [prefs stringForKey:@"Host"];
        if (configured.length) [hosts addObject:configured];
        if (![hosts containsObject:@"172.20.10.1"]) [hosts addObject:@"172.20.10.1"];
        NSString *host = hosts[attempt++ % hosts.count];
        NSInteger port = [prefs integerForKey:@"Port"] ?: 10110;

        struct sockaddr_in addr = {0};
        addr.sin_len = sizeof(addr);
        addr.sin_family = AF_INET;
        addr.sin_port = htons((uint16_t)port);
        if (inet_pton(AF_INET, host.UTF8String, &addr.sin_addr) != 1) { sleep(5); continue; }

        int fd = socket(AF_INET, SOCK_STREAM, 0);
        struct timeval tv = { .tv_sec = 10, .tv_usec = 0 };
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        int nosig = 1;
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &nosig, sizeof(nosig));
        if (!connectWithTimeout(fd, &addr, 3)) {
            close(fd);
            sleep(2);
            continue;
        }
        attempt--;  // stay on the host that worked when reconnecting
        NSLog(@"[PhoneGPS] connected to %@:%ld", host, (long)port);

        NSMutableData *buffer = [NSMutableData data];
        char chunk[1024];
        ssize_t n;
        while ((n = recv(fd, chunk, sizeof(chunk), 0)) > 0) @autoreleasepool {
            [buffer appendBytes:chunk length:(NSUInteger)n];
            for (;;) {
                const char *bytes = buffer.bytes;
                void *nl = memchr(bytes, '\n', buffer.length);
                if (!nl) break;
                NSUInteger len = (NSUInteger)((const char *)nl - bytes);
                NSString *line = [[NSString alloc] initWithBytes:bytes length:len encoding:NSASCIIStringEncoding];
                [buffer replaceBytesInRange:NSMakeRange(0, len + 1) withBytes:NULL length:0];
                line = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if ([line hasPrefix:@"$GPGGA"] || [line hasPrefix:@"$GNGGA"]) { parseGGA(line); continue; }
                if (!([line hasPrefix:@"$GPRMC"] || [line hasPrefix:@"$GNRMC"])) continue;
                CLLocation *loc = parseRMC(line);
                if (!loc) continue;
                static NSUInteger fixes = 0;
                if (++fixes % 60 == 0) NSLog(@"[PhoneGPS] %lu fixes received", (unsigned long)fixes);
                if (fixes % 5 == 0) {
                    // Last known position for the CarHome "my parking" tile.
                    NSDictionary *last = @{@"lat": @(loc.coordinate.latitude), @"lon": @(loc.coordinate.longitude),
                                           @"time": [NSDate date]};
                    [last writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"phonegps-last.plist"]
                           atomically:YES];
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    gLatest = loc;
                    gLatestAt = [NSDate date];
                    deliver(loc);
                });
            }
            if (buffer.length > 8192) buffer.length = 0;
        }
        close(fd);
        NSLog(@"[PhoneGPS] disconnected, retrying");
        sleep(2);
    }
}

#pragma mark - Delegate proxy (drops the iPad's own fixes while the feed is fresh)

@interface PGDelegateProxy : NSProxy
@property (nonatomic, weak) id target;
@end

@implementation PGDelegateProxy
- (instancetype)initWithTarget:(id)target { _target = target; return self; }
- (BOOL)respondsToSelector:(SEL)sel { return [_target respondsToSelector:sel]; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel {
    return [_target methodSignatureForSelector:sel] ?: [NSObject instanceMethodSignatureForSelector:@selector(init)];
}
- (void)forwardInvocation:(NSInvocation *)invocation {
    SEL sel = invocation.selector;
    if (feedIsFresh() && (sel == @selector(locationManager:didUpdateLocations:) ||
                          sel == @selector(locationManager:didUpdateToLocation:fromLocation:))) {
        return;  // iPad's own Wi-Fi fix: ignore, the iPhone feed wins
    }
    // The iPad has no GPS, so its own "location unknown" errors are routine on
    // the road. Passed on, they make Waze drop the iPhone's good fix.
    if (feedIsFresh() && sel == @selector(locationManager:didFailWithError:)) return;
    id target = _target;
    if (target) [invocation invokeWithTarget:target];
}
- (id)valueForKey:(NSString *)key { return [key isEqualToString:@"target"] ? _target : nil; }
@end

#pragma mark - Hooks

%hook CLLocationManager

- (void)setDelegate:(id)delegate {
    if (!delegate || [delegate isKindOfClass:NSClassFromString(@"PGDelegateProxy")]) { %orig; return; }
    PGDelegateProxy *proxy = [[PGDelegateProxy alloc] initWithTarget:delegate];
    objc_setAssociatedObject(self, &kProxyKey, proxy, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig(proxy);
}

- (void)startUpdatingLocation {
    %orig;
    [gManagers addObject:self];
    if (feedIsFresh()) {
        CLLocation *loc = gLatest;
        dispatch_async(dispatch_get_main_queue(), ^{ deliver(loc); });
    }
}

- (void)stopUpdatingLocation {
    [gManagers removeObject:self];
    %orig;
}

- (CLLocation *)location {
    return feedIsFresh() ? gLatest : %orig;
}

%end

%ctor {
    // Loaded into every supported navigation app; active only in the one chosen in CarHome.
    NSString *nav = [NSDictionary dictionaryWithContentsOfFile:@"/var/jb/var/mobile/Library/Preferences/com.drmdf.carhome.nav.plist"][@"NavApp"];
    if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:nav.length ? nav : @"com.waze.iphone"]) return;
    gManagers = [NSHashTable weakObjectsHashTable];
    %init;
    [NSThread detachNewThreadWithBlock:^{ readerLoop(); }];
    NSLog(@"[PhoneGPS] loaded in %@", NSBundle.mainBundle.bundleIdentifier);
}
