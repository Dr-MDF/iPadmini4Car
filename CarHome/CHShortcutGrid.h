// iPadmini4Car by Dr.MDF - MIT License
#import <UIKit/UIKit.h>
#import "CHStore.h"

// Home-screen style grid of one kind of shortcut: Waze places or favorite contacts.
//  - tap: run it        - drag: reorder        - long press: menu (remove)
@interface CHShortcutGrid : UIView
- (instancetype)initWithKind:(CHShortcutKind)kind;
@property (nonatomic, copy) void (^onTap)(CHShortcut *shortcut);
- (void)reload;
@end
