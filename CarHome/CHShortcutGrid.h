// iPadmini4Car by Dr.MDF - MIT License
#import <UIKit/UIKit.h>
#import "CHStore.h"

// Home-screen style grid of shortcuts (Waze places + favorite contacts).
//  - tap: run it        - drag: reorder        - long press: menu (remove)
//  - last tile "+" adds a contact
@interface CHShortcutGrid : UIView
@property (nonatomic, copy) void (^onTap)(CHShortcut *shortcut);
@property (nonatomic, copy) void (^onAddContact)(void);
- (void)reload;
@end
