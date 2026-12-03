// iPadmini4Car by Dr.MDF - MIT License
#import "CHFillSlider.h"

@implementation CHFillSlider {
    UIView *_fill;
    UIImageView *_icon;
}

- (instancetype)initWithSymbol:(NSString *)symbol {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1];
        self.layer.cornerRadius = 22;
        self.clipsToBounds = YES;
        self.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
        _fill = [UIView new];
        _fill.userInteractionEnabled = NO;
        [self addSubview:_fill];
        _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol
            withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightBold]]];
        _icon.tintColor = UIColor.whiteColor;
        _icon.userInteractionEnabled = NO;
        _icon.contentMode = UIViewContentModeScaleAspectFit;  // keep the symbol's proportions
        _icon.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;  // don't mirror the speaker
        [self addSubview:_icon];
        self.fillColor = UIColor.whiteColor;
        [self.heightAnchor constraintEqualToConstant:76].active = YES;
    }
    return self;
}

- (void)setFillColor:(UIColor *)fillColor {
    _fillColor = fillColor;
    _fill.backgroundColor = fillColor;
}

- (void)setValue:(float)value {
    _value = MAX(0, MIN(1, value));
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    _fill.frame = CGRectMake(0, 0, b.size.width * _value, b.size.height);
    CGSize s = CGSizeMake(36, 36);
    _icon.frame = CGRectMake(20, (b.size.height - s.height) / 2, s.width, s.height);
    // Icon turns dark when the white fill passes under it.
    _icon.tintColor = (_value * b.size.width > 20 + s.width) ? UIColor.blackColor : UIColor.whiteColor;
}

- (void)updateWithTouch:(UITouch *)touch {
    CGFloat x = [touch locationInView:self].x;
    self.value = x / MAX(1, self.bounds.size.width);
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self updateWithTouch:touch];
    return YES;
}

- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self updateWithTouch:touch];
    return YES;
}

@end
