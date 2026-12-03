// iPadmini4Car by Dr.MDF - MIT License
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, CHShortcutKind) { CHShortcutPlace, CHShortcutContact };

// One tile in the shortcuts grid: a place saved in Waze, or a favorite contact.
@interface CHShortcut : NSObject
@property (nonatomic) CHShortcutKind kind;
@property (nonatomic, copy) NSString *identifier;  // stable id used for ordering
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *value;       // "lat,lon" for places, phone number for contacts
@property (nonatomic) NSInteger wazeType;          // 1 home, 2 work, 0 other
@end

@interface CHRecentCall : NSObject
@property (nonatomic, copy) NSString *name, *number;
@property (nonatomic, strong) NSDate *date;
@property (nonatomic) BOOL outgoing, answered;
@end

@interface CHStore : NSObject
// Waze places (read live from Waze) + favorite contacts, in the user's order, minus hidden ones.
+ (NSArray<CHShortcut *> *)shortcuts;
+ (void)saveOrder:(NSArray<CHShortcut *> *)shortcuts;
+ (void)addContactNamed:(NSString *)name number:(NSString *)number;
+ (void)remove:(CHShortcut *)shortcut;   // contacts are deleted, Waze places are hidden
+ (void)unhideAllPlaces;
// Recent calls (synced from the iPhone), newest first, one row per number.
+ (NSArray<CHRecentCall *> *)recentCalls:(NSUInteger)limit;
@end
