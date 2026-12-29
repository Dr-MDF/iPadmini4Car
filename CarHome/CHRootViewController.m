#import "CHRootViewController.h"
#import "CHMedia.h"
#import "CHSystem.h"
#import "CHStore.h"
#import "CHFillSlider.h"
#import "CHShortcutGrid.h"
#import "CHNav.h"
#import "CHLang.h"
#import <ContactsUI/ContactsUI.h>
#import <AVKit/AVKit.h>
#import <Contacts/Contacts.h>
#include <math.h>
#ifdef CH_DEBUG
#include <notify.h>
#endif

// Three pages, one swipe apart: 1) player  2) calls  3) places. Each page is
// exactly one screen high, so nothing scrolls freely while driving. Calls and
// places are apart because the same name can be on both, and one tap dials.
// Every page is a single column so it works full screen and as a narrow
// Split View panel next to Waze.

static const double kHotBatteryCelsius = 40.0;
static UIColor *CHCard(void) { return [UIColor colorWithWhite:0.12 alpha:1]; }
static UIColor *CHAccent(void) { return [UIColor colorWithRed:0.20 green:0.60 blue:1.0 alpha:1]; }

// Buttons react instantly (no scroll delay), but a swipe that starts on a button
// must turn the page, never press it: one tap on a name places a call.
@interface CHPager : UIScrollView
@end
@implementation CHPager
- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
    return ![view isKindOfClass:CHFillSlider.class];  // sliders keep their own drags
}
@end

// Stacks fixed-height rows and shows only as many as fit completely.
@interface CHRowsView : UIView
@property (nonatomic, copy) NSArray<UIView *> *rows;
@end
@implementation CHRowsView
static const CGFloat kRowHeight = 72, kRowGap = 10;
- (void)setRows:(NSArray<UIView *> *)rows {
    for (UIView *v in _rows) [v removeFromSuperview];
    _rows = [rows copy];
    for (UIView *v in _rows) [self addSubview:v];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat y = 0;
    for (UIView *v in _rows) {
        v.hidden = y + kRowHeight > self.bounds.size.height + 0.5;
        v.frame = CGRectMake(0, y, self.bounds.size.width, kRowHeight);
        y += kRowHeight + kRowGap;
    }
}
@end

@interface CHRootViewController () <CNContactPickerDelegate, UIScrollViewDelegate>
@end

@implementation CHRootViewController {
    CHPager *_pager;
    NSInteger _page;
    UILabel *_time, *_date, *_battery;
    UILabel *_title, *_artist, *_elapsedLabel, *_durationLabel;
    UIImageView *_artwork;
    UIButton *_playButton;
    UIView *_progressTrack, *_progressFill;
    CHFillSlider *_volume, *_brightness;
    CHRowsView *_recentList;
    CHShortcutGrid *_contactGrid, *_placeGrid;
    CHNowPlaying *_np;
    // After a tap, Spotify takes a moment to report the new state. Until it
    // agrees (or a few seconds pass) keep showing what the user asked for, so
    // the button and progress bar don't jump back.
    NSDate *_wantPlayingUntil, *_seekUntil;
    BOOL _wantPlaying;
    double _seekTarget;
    NSTimer *_timer;
    CNContactStore *_contacts;
    NSMutableDictionary<NSString *, NSString *> *_nameCache;
}

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }

#pragma mark - Small factories

- (UILabel *)label:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *l = [UILabel new];
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = UIColor.whiteColor;
    l.adjustsFontSizeToFitWidth = YES;
    l.minimumScaleFactor = 0.6;
    return l;
}

- (UIButton *)symbolButton:(NSString *)symbol size:(CGFloat)size action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setImage:[UIImage systemImageNamed:symbol withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:size weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    b.tintColor = UIColor.whiteColor;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIButton *)tile:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol color:(UIColor *)color action:(void (^)(void))action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.backgroundColor = color;
    b.layer.cornerRadius = 22;
    [b addAction:[UIAction actionWithHandler:^(UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:34 weight:UIImageSymbolWeightSemibold]]];
    icon.tintColor = UIColor.whiteColor;
    UILabel *t = [self label:22 weight:UIFontWeightBold];
    t.text = title;
    t.textAlignment = NSTextAlignmentCenter;
    NSMutableArray *views = [NSMutableArray arrayWithObjects:icon, t, nil];
    if (subtitle.length) {
        UILabel *s = [self label:15 weight:UIFontWeightRegular];
        s.text = subtitle;
        s.textColor = [UIColor colorWithWhite:1 alpha:0.75];
        s.textAlignment = NSTextAlignmentCenter;
        [views addObject:s];
    }
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:views];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 6;
    stack.userInteractionEnabled = NO;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [b addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:b.leadingAnchor constant:8],
        [b.heightAnchor constraintEqualToConstant:120],
    ]];
    return b;
}

// Fill `grid` with rows of two tiles.
- (void)fillGrid:(UIStackView *)grid with:(NSArray<UIView *> *)tiles {
    for (UIView *v in grid.arrangedSubviews) [v removeFromSuperview];
    for (NSUInteger i = 0; i < tiles.count; i += 2) {
        UIView *second = i + 1 < tiles.count ? tiles[i + 1] : [UIView new];
        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[tiles[i], second]];
        row.distribution = UIStackViewDistributionFillEqually;
        row.spacing = 14;
        [grid addArrangedSubview:row];
    }
}

- (UIStackView *)column {
    UIStackView *s = [UIStackView new];
    s.axis = UILayoutConstraintAxisVertical;
    s.spacing = 14;
    return s;
}

- (UILabel *)header:(NSString *)text {
    UILabel *l = [self label:26 weight:UIFontWeightHeavy];
    l.text = text;
    return l;
}

- (UIButton *)smallButton:(NSString *)title action:(void (^)(void))action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    b.tintColor = CHAccent();
    [b addAction:[UIAction actionWithHandler:^(UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    return b;
}

#pragma mark - Pages

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    _nameCache = [NSMutableDictionary dictionary];
    _contacts = [CNContactStore new];

    _pager = [CHPager new];
    _pager.pagingEnabled = YES;
    _pager.delaysContentTouches = NO;   // buttons react instantly instead of after a scroll check
    _pager.delegate = self;
    _pager.showsVerticalScrollIndicator = NO;
    _pager.alwaysBounceVertical = YES;
    _pager.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_pager];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_pager.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [_pager.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [_pager.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [_pager.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
    ]];

    NSArray<UIView *> *pages = @[[self playerPage], [self callsPage], [self placesPage]];
    UIView *previous = nil;
    for (UIView *content in pages) {
        UIView *page = [UIView new];
        page.translatesAutoresizingMaskIntoConstraints = NO;
        [_pager addSubview:page];
        content.translatesAutoresizingMaskIntoConstraints = NO;
        [page addSubview:content];
        NSLayoutConstraint *maxWidth = [content.widthAnchor constraintEqualToConstant:720];
        maxWidth.priority = UILayoutPriorityDefaultHigh;
        [NSLayoutConstraint activateConstraints:@[
            [page.widthAnchor constraintEqualToAnchor:_pager.frameLayoutGuide.widthAnchor],
            [page.heightAnchor constraintEqualToAnchor:_pager.frameLayoutGuide.heightAnchor],
            [page.leadingAnchor constraintEqualToAnchor:_pager.contentLayoutGuide.leadingAnchor],
            [page.topAnchor constraintEqualToAnchor:previous ? previous.bottomAnchor : _pager.contentLayoutGuide.topAnchor],
            [content.centerXAnchor constraintEqualToAnchor:page.centerXAnchor],
            [content.topAnchor constraintEqualToAnchor:page.topAnchor constant:18],
            [content.bottomAnchor constraintEqualToAnchor:page.bottomAnchor constant:-10],
            [content.leadingAnchor constraintGreaterThanOrEqualToAnchor:page.leadingAnchor constant:18],
            maxWidth,
        ]];
        previous = page;
    }
    [previous.bottomAnchor constraintEqualToAnchor:_pager.contentLayoutGuide.bottomAnchor].active = YES;
    [_pager.contentLayoutGuide.widthAnchor constraintEqualToAnchor:_pager.frameLayoutGuide.widthAnchor].active = YES;

    __weak typeof(self) weakSelf = self;
    CHMedia.shared.onChange = ^(CHNowPlaying *np) { [weakSelf showNowPlaying:np]; };
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(becameActive)
                                               name:UIApplicationDidBecomeActiveNotification object:nil];
    [self becameActive];
#ifdef CH_DEBUG
    for (int i = 0; i < 3; i++) {
        int token;
        notify_register_dispatch([NSString stringWithFormat:@"com.drmdf.carhome.debug.page%d", i].UTF8String, &token,
                                 dispatch_get_main_queue(), ^(int t) {
            [weakSelf debugShowPage:i];
            [[NSString stringWithFormat:@"%@\nrows=%lu list=%@ calls=%lu", CHDialCheck(@"0500000000"), (unsigned long)self->_recentList.rows.count,
                NSStringFromCGRect(self->_recentList.frame), (unsigned long)[CHStore recentCalls:6].count] writeToFile:@"/var/mobile/carhome-debug.txt" atomically:YES encoding:NSUTF8StringEncoding error:nil];
        });
    }
#endif
}

- (UIView *)playerPage {
    // Clock row.
    _time = [self label:48 weight:UIFontWeightBold];
    _date = [self label:18 weight:UIFontWeightMedium];
    _date.textColor = UIColor.lightGrayColor;
    _battery = [self label:18 weight:UIFontWeightSemibold];
    _battery.textColor = UIColor.lightGrayColor;
    UIStackView *dateCol = [[UIStackView alloc] initWithArrangedSubviews:@[_date, _battery]];
    dateCol.axis = UILayoutConstraintAxisVertical;
    AVRoutePickerView *route = [AVRoutePickerView new];
    route.tintColor = UIColor.lightGrayColor;
    route.activeTintColor = CHAccent();
    [route.widthAnchor constraintEqualToConstant:52].active = YES;
    [route.heightAnchor constraintEqualToConstant:52].active = YES;
    // Language switch beside the audio output picker: a globe. With two
    // languages a tap switches; with more it opens a menu.
    UIButton *lang = [UIButton buttonWithType:UIButtonTypeSystem];
    [lang setImage:[UIImage systemImageNamed:@"globe" withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightRegular]] forState:UIControlStateNormal];
    lang.tintColor = UIColor.lightGrayColor;
    [lang.widthAnchor constraintEqualToConstant:52].active = YES;
    [lang.heightAnchor constraintEqualToConstant:52].active = YES;
    NSArray<NSString *> *langs = CHAvailableLanguages();
    if (langs.count == 2) {
        NSString *other = [langs[0] isEqualToString:CHLanguage()] ? langs[1] : langs[0];
        [lang addAction:[UIAction actionWithHandler:^(UIAction *a) { CHSetLanguage(other); }]
           forControlEvents:UIControlEventTouchUpInside];
    } else if (langs.count > 2) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSString *code in langs) {
            UIAction *a = [UIAction actionWithTitle:CHLanguageName(code) image:nil identifier:nil handler:^(UIAction *x) {
                if (![code isEqualToString:CHLanguage()]) CHSetLanguage(code);
            }];
            a.state = [code isEqualToString:CHLanguage()] ? UIMenuElementStateOn : UIMenuElementStateOff;
            [items addObject:a];
        }
        lang.menu = [UIMenu menuWithTitle:T(@"Language") children:items];
        lang.showsMenuAsPrimaryAction = YES;
    } else {
        lang.hidden = YES;
    }
    UIStackView *clock = [[UIStackView alloc] initWithArrangedSubviews:@[_time, dateCol, [UIView new], lang, route]];
    clock.spacing = 16;
    clock.alignment = UIStackViewAlignmentCenter;

    // Artwork + titles.
    _artwork = [UIImageView new];
    _artwork.contentMode = UIViewContentModeScaleAspectFill;
    _artwork.clipsToBounds = YES;
    _artwork.layer.cornerRadius = 14;
    _artwork.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1];
    _artwork.tintColor = UIColor.grayColor;
    [_artwork.widthAnchor constraintEqualToConstant:150].active = YES;
    [_artwork.heightAnchor constraintEqualToConstant:150].active = YES;
    _title = [self label:26 weight:UIFontWeightBold];
    _artist = [self label:19 weight:UIFontWeightRegular];
    _artist.textColor = UIColor.lightGrayColor;
    UIStackView *titles = [[UIStackView alloc] initWithArrangedSubviews:@[_title, _artist]];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 4;
    UIStackView *info = [[UIStackView alloc] initWithArrangedSubviews:@[_artwork, titles]];
    info.spacing = 16;
    info.alignment = UIStackViewAlignmentCenter;
    [info addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openSpotify)]];

    // Progress bar (tap or drag to seek). Always left-to-right like the arrows.
    _progressTrack = [UIView new];
    _progressTrack.backgroundColor = [UIColor colorWithWhite:0.3 alpha:1];
    _progressTrack.layer.cornerRadius = 8;
    _progressFill = [UIView new];
    _progressFill.backgroundColor = UIColor.whiteColor;
    _progressFill.layer.cornerRadius = 8;
    [_progressTrack addSubview:_progressFill];
    [_progressTrack.heightAnchor constraintEqualToConstant:16].active = YES;
    UIView *seekArea = [UIView new];
    _progressTrack.translatesAutoresizingMaskIntoConstraints = NO;
    [seekArea addSubview:_progressTrack];
    [NSLayoutConstraint activateConstraints:@[
        [_progressTrack.leadingAnchor constraintEqualToAnchor:seekArea.leadingAnchor],
        [_progressTrack.trailingAnchor constraintEqualToAnchor:seekArea.trailingAnchor],
        [_progressTrack.centerYAnchor constraintEqualToAnchor:seekArea.centerYAnchor],
        [seekArea.heightAnchor constraintEqualToConstant:52],
    ]];
    [seekArea addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(seekGesture:)]];
    [seekArea addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(seekGesture:)]];
    _elapsedLabel = [self label:15 weight:UIFontWeightMedium];
    _durationLabel = [self label:15 weight:UIFontWeightMedium];
    _elapsedLabel.textColor = _durationLabel.textColor = UIColor.lightGrayColor;
    UIStackView *times = [[UIStackView alloc] initWithArrangedSubviews:@[_elapsedLabel, [UIView new], _durationLabel]];
    UIStackView *progress = [[UIStackView alloc] initWithArrangedSubviews:@[seekArea, times]];
    progress.axis = UILayoutConstraintAxisVertical;
    progress.semanticContentAttribute = times.semanticContentAttribute = seekArea.semanticContentAttribute =
        UISemanticContentAttributeForceLeftToRight;

    // Controls: back on the left, forward on the right (like the arrows point).
    UIButton *prev = [self symbolButton:@"backward.fill" size:42 action:@selector(prevTapped)];
    _playButton = [self symbolButton:@"play.fill" size:60 action:@selector(playTapped)];
    UIButton *next = [self symbolButton:@"forward.fill" size:42 action:@selector(nextTapped)];
    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[prev, _playButton, next]];
    controls.distribution = UIStackViewDistributionFillEqually;
    controls.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    [controls.heightAnchor constraintEqualToConstant:84].active = YES;

    // Big sliders + audio output picker.
    _volume = [[CHFillSlider alloc] initWithSymbol:@"speaker.wave.2.fill"];
    [_volume addTarget:self action:@selector(volumeChanged) forControlEvents:UIControlEventValueChanged];
    _brightness = [[CHFillSlider alloc] initWithSymbol:@"sun.max.fill"];
    _brightness.fillColor = [UIColor colorWithRed:1 green:0.85 blue:0.3 alpha:1];
    [_brightness addTarget:self action:@selector(brightnessChanged) forControlEvents:UIControlEventValueChanged];

    UILabel *hint = [self label:15 weight:UIFontWeightMedium];
    hint.text = T(@"⌄  Scroll down for places and calls");
    hint.textColor = UIColor.grayColor;
    hint.textAlignment = NSTextAlignmentCenter;

    UIStackView *page = [self column];
    for (UIView *v in @[clock, info, progress, controls, _volume, _brightness, hint]) [page addArrangedSubview:v];
    page.distribution = UIStackViewDistributionEqualSpacing;
    return page;
}

- (UIStackView *)headerRow:(NSString *)title button:(UIButton *)button {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[[self header:title], [UIView new], button]];
    row.alignment = UIStackViewAlignmentCenter;
    return row;
}

// Menu to pick the navigation app shown beside CarHome, and to bring back hidden places.
- (UIButton *)navigationButton {
    UIButton *nav = [UIButton buttonWithType:UIButtonTypeSystem];
    nav.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    nav.tintColor = UIColor.lightGrayColor;
    nav.showsMenuAsPrimaryAction = YES;
    __weak UIButton *weakNav = nav;
    __weak typeof(self) weakSelf = self;
    void (^refresh)(void) = ^{
        [weakNav setTitle:[NSString stringWithFormat:T(@"Navigation: %@ ▾"), CHNavApp.current.name] forState:UIControlStateNormal];
    };
    refresh();
    nav.menu = [UIMenu menuWithTitle:T(@"Navigation app") children:@[[UIDeferredMenuElement elementWithProvider:^(void (^done)(NSArray *)) {
        NSMutableArray *items = [NSMutableArray array];
        for (CHNavApp *app in CHNavApp.installed) {
            UIAction *a = [UIAction actionWithTitle:app.name image:nil identifier:nil handler:^(UIAction *x) {
                [CHNavApp select:app];
                refresh();
            }];
            a.state = [app.bundleID isEqualToString:CHNavApp.current.bundleID] ? UIMenuElementStateOn : UIMenuElementStateOff;
            [items addObject:a];
        }
        [items addObject:[UIAction actionWithTitle:T(@"Show hidden Waze places")
            image:[UIImage systemImageNamed:@"arrow.uturn.backward"] identifier:nil handler:^(UIAction *x) {
                [CHStore unhideAllPlaces];
                [weakSelf reloadShortcuts];
            }]];
        done(items);
    }]]];
    return nav;
}

- (UIView *)callsPage {
    __weak typeof(self) weakSelf = self;
    _contactGrid = [[CHShortcutGrid alloc] initWithKind:CHShortcutContact];
    _contactGrid.onTap = ^(CHShortcut *s) { [weakSelf call:s.value]; };
    UIButton *add = [self smallButton:[@"+ " stringByAppendingString:T(@"Contact")] action:^{ [weakSelf addContact]; }];
    add.tintColor = UIColor.lightGrayColor;
    UILabel *recentHeader = [self label:20 weight:UIFontWeightBold];
    recentHeader.text = T(@"Recent calls");
    recentHeader.textColor = UIColor.lightGrayColor;
    _recentList = [CHRowsView new];  // takes whatever height is left on the page
    [_recentList setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisVertical];
    UIStackView *page = [self column];
    for (UIView *v in @[[self headerRow:T(@"Calls") button:add], _contactGrid, recentHeader, _recentList]) [page addArrangedSubview:v];
    return page;
}

- (UIView *)placesPage {
    _placeGrid = [[CHShortcutGrid alloc] initWithKind:CHShortcutPlace];
    _placeGrid.onTap = ^(CHShortcut *s) { [CHNavApp.current navigateToCoordinate:s.value]; };  // by coordinates, no free-text search
    UILabel *hint = [self label:15 weight:UIFontWeightMedium];
    hint.text = T(@"Drag to reorder · Long-press to remove · Places come from your Waze favorites");
    hint.textColor = UIColor.grayColor;
    UIView *space = [UIView new];
    [space setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisVertical];
    UILabel *credit = [self label:13 weight:UIFontWeightMedium];
    credit.text = @"iPadmini4Car by Dr.MDF";
    credit.textColor = [UIColor colorWithWhite:0.35 alpha:1];
    credit.textAlignment = NSTextAlignmentCenter;
    UIStackView *page = [self column];
    for (UIView *v in @[[self headerRow:T(@"Shortcuts") button:[self navigationButton]], _placeGrid, hint, space, credit]) [page addArrangedSubview:v];
    return page;
}

#pragma mark - Dynamic content

- (void)reloadShortcuts { [_contactGrid reload]; [_placeGrid reload]; }

- (void)rebuildCalls {
    __weak typeof(self) weakSelf = self;
    NSMutableArray<UIView *> *rows = [NSMutableArray array];
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"HH:mm  d/M";
    for (CHRecentCall *c in [CHStore recentCalls:6]) {
        NSString *name = c.name.length ? c.name : [self contactNameFor:c.number] ?: c.number;
        UIButton *row = [UIButton buttonWithType:UIButtonTypeCustom];
        row.backgroundColor = CHCard();
        row.layer.cornerRadius = 14;
        [row addAction:[UIAction actionWithHandler:^(UIAction *a) { [weakSelf call:c.number]; }] forControlEvents:UIControlEventTouchUpInside];
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:
            c.outgoing ? @"phone.arrow.up.right.fill" : (c.answered ? @"phone.arrow.down.left.fill" : @"phone.down.fill")]];
        icon.tintColor = (!c.outgoing && !c.answered) ? UIColor.systemRedColor : UIColor.lightGrayColor;
        UILabel *n = [self label:30 weight:UIFontWeightBold];
        n.text = name;
        UILabel *d = [self label:17 weight:UIFontWeightMedium];
        d.textColor = UIColor.lightGrayColor;
        // The name gets the room; the time keeps its natural size.
        [d setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [n setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        d.text = [f stringFromDate:c.date];
        UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[icon, n, [UIView new], d]];
        s.spacing = 12;
        s.alignment = UIStackViewAlignmentCenter;
        s.userInteractionEnabled = NO;
        s.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:s];
        [NSLayoutConstraint activateConstraints:@[
            [s.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:16],
            [s.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-16],
            [s.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        ]];
        [rows addObject:row];
    }
    _recentList.rows = rows;
}

- (NSString *)contactNameFor:(NSString *)number {
    if (_nameCache[number]) return _nameCache[number].length ? _nameCache[number] : nil;
    if ([CNContactStore authorizationStatusForEntityType:CNEntityTypeContacts] != CNAuthorizationStatusAuthorized) return nil;
    NSPredicate *p = [CNContact predicateForContactsMatchingPhoneNumber:[CNPhoneNumber phoneNumberWithStringValue:number]];
    NSArray *found = [_contacts unifiedContactsMatchingPredicate:p keysToFetch:@[[CNContactFormatter descriptorForRequiredKeysForStyle:CNContactFormatterStyleFullName]] error:nil];
    NSString *name = found.count ? [CNContactFormatter stringFromContact:found.firstObject style:CNContactFormatterStyleFullName] : @"";
    _nameCache[number] = name ?: @"";
    return name.length ? name : nil;
}

#pragma mark - Updates

- (void)becameActive {
    _brightness.value = UIScreen.mainScreen.brightness;
    float v = CHGetVolume();
    if (v >= 0) _volume.value = v;
    [CHMedia.shared start];
    [self reloadShortcuts];
    if ([CNContactStore authorizationStatusForEntityType:CNEntityTypeContacts] == CNAuthorizationStatusNotDetermined) {
        [_contacts requestAccessForEntityType:CNEntityTypeContacts completionHandler:^(BOOL granted, NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self rebuildCalls]; });
        }];
    }
    [self rebuildCalls];
    [self tick];
}

- (void)tick {
    NSDate *now = [NSDate date];
    NSDateFormatter *tf = [NSDateFormatter new];
    tf.dateFormat = @"HH:mm";
    _time.text = [tf stringFromDate:now];
    NSDateFormatter *df = [NSDateFormatter new];
    df.locale = [NSLocale localeWithLocaleIdentifier:CHLanguage()];
    [df setLocalizedDateFormatFromTemplate:@"EEEEMMMMd"];
    _date.text = [df stringFromDate:now];

    static NSUInteger ticks;
    if (ticks++ % 10 == 0) {  // battery every 10 s
        float level = UIDevice.currentDevice.batteryLevel;
        double temp = CHBatteryTemperature();
        NSMutableString *s = [NSMutableString string];
        if (level >= 0) [s appendFormat:T(@"Battery %d%%"), (int)lroundf(level * 100)];
        if (!isnan(temp)) [s appendFormat:@"  ·  %.0f°", temp];
        BOOL hot = !isnan(temp) && temp >= kHotBatteryCelsius;
        if (hot) [s appendString:T(@"  ·  Too hot! Move it out of the sun")];
        _battery.text = s;
        _battery.textColor = hot ? UIColor.systemRedColor : UIColor.lightGrayColor;
    }
    [self updateProgress];
}

- (void)showNowPlaying:(CHNowPlaying *)np {
    if (_wantPlayingUntil && [_wantPlayingUntil timeIntervalSinceNow] > 0) {
        // Spotify reports in-between states while it switches (playing ->
        // stopped -> playing), which made the button flip 3 times. Keep the
        // user's choice for the whole window, whatever Spotify says meanwhile.
        np.playing = _wantPlaying;
    }
    if (_seekUntil && [_seekUntil timeIntervalSinceNow] > 0) {
        if (fabs(np.elapsed - _seekTarget) < 3) _seekUntil = nil;
        else { np.elapsed = _seekTarget; np.elapsedAt = [NSDate date]; }
    }
    _np = np;
    _title.text = np.title.length ? np.title : T(@"Nothing playing");
    _artist.text = np.artist ?: @"";
    _artwork.image = np.artwork ?: [UIImage systemImageNamed:@"music.note"];
    _artwork.contentMode = np.artwork ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;
    [_playButton setImage:[UIImage systemImageNamed:(np.playing ? @"pause.fill" : @"play.fill") withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:60 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    [self updateProgress];
}

static NSString *fmt(double s) {
    if (s < 0 || isnan(s)) s = 0;
    return [NSString stringWithFormat:@"%d:%02d", (int)s / 60, (int)s % 60];
}

- (void)updateProgress {
    double d = _np.duration, e = [_np currentElapsed];
    CGFloat w = _progressTrack.bounds.size.width;
    _progressFill.frame = CGRectMake(0, 0, d > 0 ? w * MIN(1, e / d) : 0, _progressTrack.bounds.size.height);
    _elapsedLabel.text = d > 0 ? fmt(e) : @"";
    _durationLabel.text = d > 0 ? fmt(d) : @"";
}

#pragma mark - Actions

- (void)openSpotify { [self open:@"spotify://"]; }

- (void)playTapped {
    if (!_np.title.length) {
        // Nothing is "now playing" (e.g. Spotify was just restarted). Like Control
        // Center, ask iOS to resume the last music app; open Spotify only if
        // nothing starts.
        [CHMedia.shared setPlaying:YES];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (!self->_np.title.length) [self openSpotify];
        });
        return;
    }
    _wantPlaying = !_np.playing;                            // instant feedback
    _wantPlayingUntil = [NSDate dateWithTimeIntervalSinceNow:3];
    _np.playing = _wantPlaying;
    [self showNowPlaying:_np];
    [CHMedia.shared setPlaying:_np.playing];
}
// Spotify needs a moment to fetch the next song; show that right away.
- (void)showSkipping {
    _title.text = T(@"Loading…");
    _artist.text = @"";
    _np.elapsed = 0;
    _np.elapsedAt = [NSDate date];
    [self updateProgress];
}
- (void)nextTapped { [self showSkipping]; [CHMedia.shared next]; }
- (void)prevTapped { [self showSkipping]; [CHMedia.shared previous]; }
- (void)volumeChanged { CHSetVolume(_volume.value); }
- (void)brightnessChanged { UIScreen.mainScreen.brightness = MAX(0.02, _brightness.value); }

- (void)seekGesture:(UIGestureRecognizer *)g {
    if (_np.duration <= 0) return;
    CGFloat x = [g locationInView:_progressTrack].x / MAX(1, _progressTrack.bounds.size.width);
    double target = MAX(0, MIN(1, x)) * _np.duration;
    _np.elapsed = target;
    _np.elapsedAt = [NSDate date];
    [self updateProgress];
    if (g.state == UIGestureRecognizerStateEnded) {
        _seekTarget = target;
        _seekUntil = [NSDate dateWithTimeIntervalSinceNow:4];
        [CHMedia.shared seekTo:target];
    }
}

- (void)open:(NSString *)url {
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
}

- (void)addContact {
    CNContactPickerViewController *picker = [CNContactPickerViewController new];
    picker.delegate = self;
    picker.displayedPropertyKeys = @[CNContactPhoneNumbersKey];
    picker.predicateForSelectionOfProperty = [NSPredicate predicateWithFormat:@"key == 'phoneNumbers'"];
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)contactPicker:(CNContactPickerViewController *)picker didSelectContactProperty:(CNContactProperty *)property {
    NSString *number = [(CNPhoneNumber *)property.value stringValue];
    if (!number.length) return;
    NSString *name = [CNContactFormatter stringFromContact:property.contact style:CNContactFormatterStyleFullName];
    [CHStore addContactNamed:name number:number];
    [self reloadShortcuts];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)sv willDecelerate:(BOOL)decelerate {
    if (!decelerate) [self scrollViewDidEndDecelerating:sv];
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)sv {
    _page = lround(sv.contentOffset.y / MAX(1, sv.bounds.size.height));
}

// Rotating or dragging the Split View divider changes the page height: stay on the same page.
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (_pager.dragging || _pager.decelerating) return;
    CGFloat y = _page * _pager.bounds.size.height;
    if (fabs(_pager.contentOffset.y - y) > 0.5) _pager.contentOffset = CGPointMake(0, y);
}

// One tap calls right away through the iPhone, without iOS asking to confirm.
- (void)call:(NSString *)number {
    static NSDate *last;  // a nervous double tap must not dial twice
    if (last && -last.timeIntervalSinceNow < 3) return;
    last = [NSDate date];
    NSString *digits = [[number componentsSeparatedByCharactersInSet:
        [NSCharacterSet characterSetWithCharactersInString:@"+*#0123456789"].invertedSet] componentsJoinedByString:@""];
    if (!digits.length || CHDial(digits)) return;
    NSString *escaped = [digits stringByReplacingOccurrencesOfString:@"#" withString:@"%23"];
    [self open:[@"tel://" stringByAppendingString:escaped]];  // fallback: iOS asks first
}

#ifdef CH_DEBUG
- (void)debugShowPage:(NSInteger)page {
    _page = page;
    _pager.contentOffset = CGPointMake(0, page * _pager.bounds.size.height);
}
#endif

@end
