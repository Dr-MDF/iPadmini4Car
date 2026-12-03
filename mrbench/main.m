// iPadmini4Car by Dr.MDF - MIT License
// mrbench <toggle|next> [runs] : send a media command and measure how long until
// the now-playing info really changes (play state for toggle, title for next).
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#import <AVFoundation/AVFoundation.h>

typedef void (*SendFn)(int, NSDictionary *);
typedef void (*InfoFn)(dispatch_queue_t, void (^)(NSDictionary *));

static NSDictionary *info(InfoFn getInfo) {
    __block NSDictionary *result = nil;
    dispatch_semaphore_t s = dispatch_semaphore_create(0);
    getInfo(dispatch_get_global_queue(0, 0), ^(NSDictionary *d) { result = d; dispatch_semaphore_signal(s); });
    dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC));
    return result;
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        for (AVAudioSessionPortDescription *o in AVAudioSession.sharedInstance.currentRoute.outputs)
            printf("audio output: %s (%s)\n", o.portName.UTF8String, o.portType.UTF8String);
        if (argc > 1 && !strcmp(argv[1], "route")) return 0;
        // "resume <idleSeconds>": pause, wait, then measure how long play takes.
        if (argc > 1 && !strcmp(argv[1], "resume")) {
            void *mr0 = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
            SendFn send0 = dlsym(mr0, "MRMediaRemoteSendCommand");
            InfoFn info0 = dlsym(mr0, "MRMediaRemoteGetNowPlayingInfo");
            int idle = argc > 2 ? atoi(argv[2]) : 30;
            send0(1, nil);  // pause
            CFAbsoluteTime p0 = CFAbsoluteTimeGetCurrent();
            while (CFAbsoluteTimeGetCurrent() - p0 < 15 &&
                   [info(info0)[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue] > 0) usleep(30000);
            printf("pause took: %.0f ms\n", (CFAbsoluteTimeGetCurrent() - p0) * 1000);
            sleep(idle);
            CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
            send0(0, nil);  // play
            double ms = -1;
            while (CFAbsoluteTimeGetCurrent() - t0 < 15) {
                if ([info(info0)[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue] > 0) { ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000; break; }
                usleep(30000);
            }
            printf("play after %d s paused: %s\n", idle, ms < 0 ? "no start in 15 s" : [[NSString stringWithFormat:@"%.0f ms", ms] UTF8String]);
            return 0;
        }
        // "skip": next track; report when the title changes and when the new
        // song's position actually starts moving (= audio is playing).
        if (argc > 1 && !strcmp(argv[1], "skip")) {
            void *mr1 = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
            SendFn send1 = dlsym(mr1, "MRMediaRemoteSendCommand");
            InfoFn info1 = dlsym(mr1, "MRMediaRemoteGetNowPlayingInfo");
            int runs1 = argc > 2 ? atoi(argv[2]) : 3;
            for (int r = 0; r < runs1; r++) {
                NSString *title0 = info(info1)[@"kMRMediaRemoteNowPlayingInfoTitle"];
                CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
                send1(4, nil);
                double titleMs = -1, audioMs = -1;
                while (CFAbsoluteTimeGetCurrent() - t0 < 15) {
                    NSDictionary *d = info(info1);
                    double now = (CFAbsoluteTimeGetCurrent() - t0) * 1000;
                    if (titleMs < 0 && ![d[@"kMRMediaRemoteNowPlayingInfoTitle"] isEqual:title0]) titleMs = now;
                    if (titleMs >= 0) {
                        double rate = [d[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue];
                        double el = [d[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] doubleValue];
                        NSDate *ts = d[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
                        double live = el + (rate > 0 && ts ? -[ts timeIntervalSinceNow] : 0);
                        if (rate > 0 && el > 0.05) { audioMs = now - live * 1000; break; }
                    }
                    usleep(50000);
                }
                printf("skip #%d: title %.0f ms, audio started ~%.0f ms\n", r + 1, titleMs, audioMs);
                sleep(4);
            }
            return 0;
        }
        BOOL next = argc > 1 && !strcmp(argv[1], "next");
        int runs = argc > 2 ? atoi(argv[2]) : 3;
        void *mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        SendFn send = dlsym(mr, "MRMediaRemoteSendCommand");
        InfoFn getInfo = dlsym(mr, "MRMediaRemoteGetNowPlayingInfo");
        for (int r = 0; r < runs; r++) {
            NSDictionary *before = info(getInfo);
            NSString *title0 = before[@"kMRMediaRemoteNowPlayingInfoTitle"];
            double rate0 = [before[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue];
            CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
            send(next ? 4 : 2, nil);
            double ms = -1;
            while (CFAbsoluteTimeGetCurrent() - t0 < 10) {
                NSDictionary *now = info(getInfo);
                BOOL changed = next ? ![now[@"kMRMediaRemoteNowPlayingInfoTitle"] isEqual:title0]
                                    : [now[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue] != rate0;
                if (changed) { ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000; break; }
                usleep(30000);
            }
            printf("%s #%d: %s\n", next ? "next" : "toggle", r + 1, ms < 0 ? "no change in 10 s" : [[NSString stringWithFormat:@"%.0f ms", ms] UTF8String]);
            sleep(3);
        }
    }
    return 0;
}
