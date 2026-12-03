// iPadmini4Car by Dr.MDF - MIT License
#import <UIKit/UIKit.h>

// Thick Control-Center style slider: a rounded bar that fills from the left.
// Drag anywhere on it to set the value (0...1). Sends UIControlEventValueChanged.
@interface CHFillSlider : UIControl
@property (nonatomic) float value;
@property (nonatomic, strong) UIColor *fillColor;
- (instancetype)initWithSymbol:(NSString *)symbol;
@end
