// iPadmini4Car by Dr.MDF - MIT License
#import "CHStore.h"
#import "CHLang.h"
#include <sqlite3.h>

@implementation CHShortcut
@end

@implementation CHRecentCall
@end

static NSUserDefaults *defaults(void) { return NSUserDefaults.standardUserDefaults; }

static NSString *stringColumn(sqlite3_stmt *st, int i) {
    const unsigned char *t = sqlite3_column_text(st, i);
    return t ? [NSString stringWithUTF8String:(const char *)t] : nil;
}

static NSString *wazeUserDB(void) {
    NSString *root = @"/var/mobile/Containers/Data/Application";
    for (NSString *uuid in [NSFileManager.defaultManager contentsOfDirectoryAtPath:root error:nil]) {
        NSString *dir = [root stringByAppendingPathComponent:uuid];
        NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:
            [dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
        if ([meta[@"MCMMetadataIdentifier"] isEqualToString:@"com.waze.iphone"]) {
            return [dir stringByAppendingPathComponent:@"Documents/user.db"];
        }
    }
    return nil;
}

// Saved places from Waze's own database ("Home", "Work", and your other favorites).
static NSArray<CHShortcut *> *wazePlaces(void) {
    NSMutableArray *out = [NSMutableArray array];
    NSString *path = wazeUserDB();
    if (!path) return out;
    sqlite3 *db = NULL;
    NSString *uri = [@"file:" stringByAppendingString:[path stringByAppendingString:@"?mode=ro"]];
    if (sqlite3_open_v2(uri.UTF8String, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, NULL) != SQLITE_OK) {
        if (db) sqlite3_close(db);
        return out;
    }
    const char *sql = "SELECT f.name, f.type, p.latitude, p.longitude FROM FAVORITES f "
                      "JOIN PLACES p ON p.id = f.place_id ORDER BY f.type = 0, f.rank";
    sqlite3_stmt *st = NULL;
    if (sqlite3_prepare_v2(db, sql, -1, &st, NULL) == SQLITE_OK) {
        while (sqlite3_step(st) == SQLITE_ROW) {
            CHShortcut *s = [CHShortcut new];
            s.kind = CHShortcutPlace;
            s.wazeType = sqlite3_column_int(st, 1);
            NSString *name = stringColumn(st, 0) ?: @"";
            s.name = s.wazeType == 1 ? T(@"Home") : s.wazeType == 2 ? T(@"Work") : name;
            s.value = [NSString stringWithFormat:@"%.6f,%.6f",
                       sqlite3_column_int64(st, 2) / 1e6, sqlite3_column_int64(st, 3) / 1e6];
            s.identifier = [@"place:" stringByAppendingString:name];
            [out addObject:s];
        }
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return out;
}

static NSArray<CHShortcut *> *contacts(void) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *d in [defaults() arrayForKey:@"favorites"]) {
        CHShortcut *s = [CHShortcut new];
        s.kind = CHShortcutContact;
        s.name = d[@"name"];
        s.value = d[@"value"];
        s.identifier = [@"contact:" stringByAppendingString:s.value ?: @""];
        [out addObject:s];
    }
    return out;
}

@implementation CHStore

+ (NSArray<CHShortcut *> *)shortcuts {
    NSSet *hidden = [NSSet setWithArray:[defaults() arrayForKey:@"hiddenShortcuts"] ?: @[]];
    NSMutableArray<CHShortcut *> *all = [NSMutableArray array];
    for (CHShortcut *s in [wazePlaces() arrayByAddingObjectsFromArray:contacts()]) {
        if (![hidden containsObject:s.identifier]) [all addObject:s];
    }
    // Apply the saved order; anything new goes to the end in its natural order.
    NSArray *order = [defaults() arrayForKey:@"shortcutOrder"] ?: @[];
    [all sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(CHShortcut *a, CHShortcut *b) {
        NSUInteger ia = [order indexOfObject:a.identifier], ib = [order indexOfObject:b.identifier];
        return ia < ib ? NSOrderedAscending : ia > ib ? NSOrderedDescending : NSOrderedSame;
    }];
    return all;
}

+ (void)saveOrder:(NSArray<CHShortcut *> *)shortcuts {
    // Contacts and places are ordered separately: keep the other kind's order.
    NSArray *ids = [shortcuts valueForKey:@"identifier"];
    NSMutableArray *order = [[defaults() arrayForKey:@"shortcutOrder"] mutableCopy] ?: [NSMutableArray array];
    [order removeObjectsInArray:ids];
    [order addObjectsFromArray:ids];
    [defaults() setObject:order forKey:@"shortcutOrder"];
}

+ (void)addContactNamed:(NSString *)name number:(NSString *)number {
    NSMutableArray *list = [[defaults() arrayForKey:@"favorites"] mutableCopy] ?: [NSMutableArray array];
    [list addObject:@{@"name": name ?: number, @"value": number}];
    [defaults() setObject:list forKey:@"favorites"];
}

+ (void)remove:(CHShortcut *)shortcut {
    if (shortcut.kind == CHShortcutContact) {
        NSMutableArray *list = [[defaults() arrayForKey:@"favorites"] mutableCopy];
        [list filterUsingPredicate:[NSPredicate predicateWithFormat:@"value != %@", shortcut.value]];
        [defaults() setObject:list forKey:@"favorites"];
    } else {
        NSMutableArray *hidden = [[defaults() arrayForKey:@"hiddenShortcuts"] mutableCopy] ?: [NSMutableArray array];
        [hidden addObject:shortcut.identifier];
        [defaults() setObject:hidden forKey:@"hiddenShortcuts"];
    }
}

+ (void)unhideAllPlaces {
    [defaults() removeObjectForKey:@"hiddenShortcuts"];
}

+ (NSArray<CHRecentCall *> *)recentCalls:(NSUInteger)limit {
    NSMutableArray *out = [NSMutableArray array];
    sqlite3 *db = NULL;
    const char *path = "file:/var/mobile/Library/CallHistoryDB/CallHistory.storedata?mode=ro";
    if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, NULL) != SQLITE_OK) {
        if (db) sqlite3_close(db);
        return out;
    }
    const char *sql = "SELECT ZADDRESS, ZNAME, ZDATE, ZORIGINATED, ZANSWERED FROM ZCALLRECORD "
                      "WHERE ZADDRESS IS NOT NULL ORDER BY ZDATE DESC LIMIT 200";
    sqlite3_stmt *st = NULL;
    NSMutableSet *seen = [NSMutableSet set];
    if (sqlite3_prepare_v2(db, sql, -1, &st, NULL) == SQLITE_OK) {
        while (sqlite3_step(st) == SQLITE_ROW && out.count < limit) {
            const void *addr = sqlite3_column_blob(st, 0);
            int len = sqlite3_column_bytes(st, 0);
            NSString *number = addr ? [[NSString alloc] initWithBytes:addr length:len encoding:NSUTF8StringEncoding] : nil;
            if (!number.length || [seen containsObject:number]) continue;
            [seen addObject:number];
            CHRecentCall *c = [CHRecentCall new];
            c.number = number;
            c.name = stringColumn(st, 1);
            c.date = [NSDate dateWithTimeIntervalSinceReferenceDate:sqlite3_column_double(st, 2)];
            c.outgoing = sqlite3_column_int(st, 3) != 0;
            c.answered = sqlite3_column_int(st, 4) != 0;
            [out addObject:c];
        }
        sqlite3_finalize(st);
    }
    sqlite3_close(db);
    return out;
}

@end
