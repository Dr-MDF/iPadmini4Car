// iPadmini4Car by Dr.MDF - MIT License
#import "CHMedia.h"
#include <dlfcn.h>

typedef void (*MRSendCommandFn)(int command, NSDictionary *options);
typedef void (*MRGetInfoFn)(dispatch_queue_t queue, void (^handler)(NSDictionary *info));
typedef void (*MRRegisterFn)(dispatch_queue_t queue);
typedef void (*MRSetElapsedFn)(double seconds);

enum { kMRPlay = 0, kMRPause = 1, kMRTogglePlayPause = 2, kMRNextTrack = 4, kMRPreviousTrack = 5 };

@implementation CHNowPlaying
- (double)currentElapsed {
    double e = self.elapsed;
    if (self.playing && self.elapsedAt) e += -[self.elapsedAt timeIntervalSinceNow];
    return self.duration > 0 ? MIN(e, self.duration) : e;
}
@end

@implementation CHMedia {
    MRSendCommandFn _send;
    MRGetInfoFn _getInfo;
    MRRegisterFn _register;
    MRSetElapsedFn _setElapsed;
    NSString *_lastArtworkKey;
    UIImage *_lastArtwork;
    BOOL _inFlight, _pending, _scheduled;
}

+ (instancetype)shared {
    static CHMedia *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [CHMedia new]; });
    return instance;
}

- (instancetype)init {
    if ((self = [super init])) {
        void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        if (mr) {
            _send = (MRSendCommandFn)dlsym(mr, "MRMediaRemoteSendCommand");
            _getInfo = (MRGetInfoFn)dlsym(mr, "MRMediaRemoteGetNowPlayingInfo");
            _register = (MRRegisterFn)dlsym(mr, "MRMediaRemoteRegisterForNowPlayingNotifications");
            _setElapsed = (MRSetElapsedFn)dlsym(mr, "MRMediaRemoteSetElapsedTime");
        }
    }
    return self;
}

- (void)start {
    static BOOL started;
    if (!started) {
        started = YES;
        if (_register) _register(dispatch_get_main_queue());
        for (NSString *name in @[@"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                                 @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
                                 @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification"]) {
            [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:name object:nil];
        }
    }
    [self refresh];
}

// Spotify fires several "changed" notifications per event, and every info
// request carries the cover image. Answering each one separately queued up
// dozens of requests in the media service, and button commands waited behind
// them (22 s once). So: at most one request in flight, coalesced, max ~3/s.
- (void)refresh {
    if (!_getInfo) return;
    if (_inFlight) { _pending = YES; return; }
    if (_scheduled) return;
    _scheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_scheduled = NO;
        [self fetchNow];
    });
}

- (void)fetchNow {
    _inFlight = YES;
    _getInfo(dispatch_get_main_queue(), ^(NSDictionary *info) {
        self->_inFlight = NO;
        if (self->_pending) { self->_pending = NO; [self refresh]; }
        CHNowPlaying *np = [CHNowPlaying new];
        np.title = info[@"kMRMediaRemoteNowPlayingInfoTitle"];
        np.artist = info[@"kMRMediaRemoteNowPlayingInfoArtist"];
        np.playing = [info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue] > 0;
        np.duration = [info[@"kMRMediaRemoteNowPlayingInfoDuration"] doubleValue];
        np.elapsed = [info[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] doubleValue];
        np.elapsedAt = info[@"kMRMediaRemoteNowPlayingInfoTimestamp"] ?: [NSDate date];

        // Artwork often arrives in a later update; keep the last one for the same track.
        NSString *key = [NSString stringWithFormat:@"%@|%@", np.title, np.artist];
        NSData *art = info[@"kMRMediaRemoteNowPlayingInfoArtworkData"];
        if (art) {
            self->_lastArtwork = [UIImage imageWithData:art];
            self->_lastArtworkKey = key;
        } else if (![key isEqualToString:self->_lastArtworkKey]) {
            self->_lastArtwork = nil;
            // Ask again shortly: Spotify fills the artwork in after the title.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ [self refreshArtworkFor:key]; });
        }
        np.artwork = self->_lastArtwork;
        if (self.onChange) self.onChange(np);
    });
}

- (void)refreshArtworkFor:(NSString *)key {
    if ([key isEqualToString:_lastArtworkKey]) return;
    [self refresh];
}

- (void)send:(int)command {
    if (_send) _send(command, nil);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self refresh]; });
}

- (void)togglePlayPause { [self send:kMRTogglePlayPause]; }
- (void)setPlaying:(BOOL)playing { [self send:playing ? kMRPlay : kMRPause]; }
- (void)next { [self send:kMRNextTrack]; }
- (void)previous { [self send:kMRPreviousTrack]; }

- (void)seekTo:(double)seconds {
    if (_setElapsed) _setElapsed(seconds);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self refresh]; });
}

@end
