// iPadmini4Car by Dr.MDF - MIT License
#import <UIKit/UIKit.h>

@interface CHNowPlaying : NSObject
@property (nonatomic, copy) NSString *title, *artist;
@property (nonatomic, strong) UIImage *artwork;
@property (nonatomic) BOOL playing;
@property (nonatomic) double duration;      // seconds, 0 if unknown
@property (nonatomic) double elapsed;       // seconds at `elapsedAt`
@property (nonatomic, strong) NSDate *elapsedAt;
- (double)currentElapsed;
@end

// Wrapper over the private MediaRemote framework: controls whatever app is
// playing (Spotify, Music, radio apps...) and reports what is playing.
@interface CHMedia : NSObject
@property (nonatomic, copy) void (^onChange)(CHNowPlaying *info);
+ (instancetype)shared;
- (void)start;
- (void)refresh;
- (void)togglePlayPause;
// Explicit play/pause: rapid taps always end in the state the user last chose.
- (void)setPlaying:(BOOL)playing;
- (void)next;
- (void)previous;
- (void)seekTo:(double)seconds;
@end
