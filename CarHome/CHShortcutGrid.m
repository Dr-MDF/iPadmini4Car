// iPadmini4Car by Dr.MDF - MIT License
#import "CHShortcutGrid.h"
#import "CHLang.h"

@interface CHTileCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UILabel *title;
@end

@implementation CHTileCell
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentView.layer.cornerRadius = 22;
        self.contentView.clipsToBounds = YES;
        _icon = [UIImageView new];
        _icon.tintColor = UIColor.whiteColor;
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        _title = [UILabel new];
        _title.font = [UIFont systemFontOfSize:33 weight:UIFontWeightHeavy];
        _title.textColor = UIColor.whiteColor;
        _title.textAlignment = NSTextAlignmentCenter;
        _title.adjustsFontSizeToFitWidth = YES;
        _title.minimumScaleFactor = 0.6;
        UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[_icon, _title]];
        s.axis = UILayoutConstraintAxisVertical;
        s.alignment = UIStackViewAlignmentCenter;
        s.spacing = 4;
        s.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:s];
        [NSLayoutConstraint activateConstraints:@[
            [s.centerXAnchor constraintEqualToAnchor:self.contentView.centerXAnchor],
            [s.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [s.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.contentView.leadingAnchor constant:6],
            [_icon.heightAnchor constraintEqualToConstant:30],
            [_icon.widthAnchor constraintEqualToConstant:44],
        ]];
    }
    return self;
}
@end

@interface CHShortcutGrid () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout,
                              UICollectionViewDragDelegate, UICollectionViewDropDelegate>
@end

@implementation CHShortcutGrid {
    UICollectionView *_collection;
    NSLayoutConstraint *_height;
    NSMutableArray<CHShortcut *> *_items;
    CHShortcutKind _kind;
    CGFloat _width;
}

- (instancetype)initWithKind:(CHShortcutKind)kind {
    if ((self = [super initWithFrame:CGRectZero])) {
        _kind = kind;
        UICollectionViewFlowLayout *layout = [UICollectionViewFlowLayout new];
        layout.minimumInteritemSpacing = 14;
        layout.minimumLineSpacing = 14;
        _collection = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
        _collection.backgroundColor = UIColor.clearColor;
        _collection.scrollEnabled = NO;
        _collection.dataSource = self;
        _collection.delegate = self;
        _collection.dragDelegate = self;
        _collection.dropDelegate = self;
        _collection.dragInteractionEnabled = YES;
        [_collection registerClass:CHTileCell.class forCellWithReuseIdentifier:@"t"];
        _collection.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_collection];
        _height = [_collection.heightAnchor constraintEqualToConstant:120];
        _height.priority = 999;  // the page never grows past one screen
        [NSLayoutConstraint activateConstraints:@[
            [_collection.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_collection.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_collection.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_collection.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            _height,
        ]];
    }
    return self;
}

- (void)reload {
    _items = [[CHStore.shortcuts filteredArrayUsingPredicate:
        [NSPredicate predicateWithFormat:@"kind == %d", (int)_kind]] mutableCopy];
    [_collection reloadData];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (fabs(_width - self.bounds.size.width) > 0.5) {  // names are split to fit the tile width
        _width = self.bounds.size.width;
        [_collection reloadData];
    }
    [_collection.collectionViewLayout invalidateLayout];
    [_collection layoutIfNeeded];
    CGFloat h = _collection.collectionViewLayout.collectionViewContentSize.height;
    if (fabs(_height.constant - h) > 0.5) _height.constant = MAX(h, 120);
}

#pragma mark - Data

- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)section {
    return _items.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    CHTileCell *cell = [cv dequeueReusableCellWithReuseIdentifier:@"t" forIndexPath:ip];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightSemibold];
    CHShortcut *s = _items[ip.item];
    cell.title.text = s.name;
    // A long full name goes on two lines, so it stays as large as the short ones.
    CGFloat room = [self columnWidth] - 12;
    NSRange space = [s.name rangeOfString:@" "];
    BOOL split = [self tileHeight] >= kTallTile && space.length && [s.name sizeWithAttributes:@{NSFontAttributeName: cell.title.font}].width > room;
    cell.title.numberOfLines = split ? 2 : 1;
    if (split) cell.title.text = [s.name stringByReplacingCharactersInRange:space withString:@"\n"];
    NSString *symbol;
    UIColor *color;
    if (s.kind == CHShortcutContact) {
        symbol = @"phone.fill";
        color = [UIColor colorWithRed:0.18 green:0.62 blue:0.30 alpha:1];
    } else {
        symbol = s.wazeType == 1 ? @"house.fill" : s.wazeType == 2 ? @"briefcase.fill" : @"mappin.and.ellipse";
        color = [UIColor colorWithRed:0.20 green:0.55 blue:0.95 alpha:1];
    }
    cell.icon.image = [UIImage systemImageNamed:symbol withConfiguration:cfg];
    cell.contentView.backgroundColor = color;
    return cell;
}

- (NSInteger)columns {
    CGFloat w = _collection.bounds.size.width;
    return w > 560 ? 4 : w > 380 ? 3 : 2;
}

// The page doesn't scroll: with many tiles, make them lower.
static const CGFloat kTallTile = 124;  // room for an icon and two large lines
- (CGFloat)tileHeight {
    NSInteger columns = [self columns], rows = (_items.count + columns - 1) / columns;
    return rows <= 3 ? kTallTile : rows == 4 ? 92 : 76;
}

- (CGFloat)columnWidth {
    NSInteger columns = [self columns];
    return floor((_collection.bounds.size.width - 14 * (columns - 1)) / columns);
}

- (CGSize)collectionView:(UICollectionView *)cv layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)ip {
    return CGSizeMake([self columnWidth], [self tileHeight]);
}

- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
    if (self.onTap) self.onTap(_items[ip.item]);
}

#pragma mark - Long-press menu

- (UIContextMenuConfiguration *)collectionView:(UICollectionView *)cv contextMenuConfigurationForItemAtIndexPath:(NSIndexPath *)ip point:(CGPoint)point {
    __weak typeof(self) weakSelf = self;
    CHShortcut *s = _items[ip.item];
    NSString *title = s.kind == CHShortcutContact ? T(@"Remove contact") : T(@"Hide (stays in Waze)");
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *x) {
        UIAction *remove = [UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"minus.circle"]
                                          identifier:nil handler:^(UIAction *a) {
            [CHStore remove:s];
            [weakSelf reload];
        }];
        remove.attributes = UIMenuElementAttributesDestructive;
        return [UIMenu menuWithChildren:@[remove]];
    }];
}

#pragma mark - Drag to reorder

- (NSArray<UIDragItem *> *)collectionView:(UICollectionView *)cv itemsForBeginningDragSession:(id<UIDragSession>)session atIndexPath:(NSIndexPath *)ip {
    if (ip.item >= (NSInteger)_items.count) return @[];
    UIDragItem *item = [[UIDragItem alloc] initWithItemProvider:[NSItemProvider new]];
    item.localObject = _items[ip.item];
    return @[item];
}

- (UICollectionViewDropProposal *)collectionView:(UICollectionView *)cv dropSessionDidUpdate:(id<UIDropSession>)session withDestinationIndexPath:(NSIndexPath *)ip {
    if (!session.localDragSession || ip.item >= (NSInteger)_items.count) {
        return [[UICollectionViewDropProposal alloc] initWithDropOperation:UIDropOperationForbidden];
    }
    return [[UICollectionViewDropProposal alloc] initWithDropOperation:UIDropOperationMove
                                                                intent:UICollectionViewDropIntentInsertAtDestinationIndexPath];
}

- (void)collectionView:(UICollectionView *)cv performDropWithCoordinator:(id<UICollectionViewDropCoordinator>)coordinator {
    NSIndexPath *dest = coordinator.destinationIndexPath;
    id<UICollectionViewDropItem> drop = coordinator.items.firstObject;
    NSIndexPath *src = drop.sourceIndexPath;
    if (!dest || !src || dest.item >= (NSInteger)_items.count) return;
    CHShortcut *moved = _items[src.item];
    [cv performBatchUpdates:^{
        [self->_items removeObjectAtIndex:src.item];
        [self->_items insertObject:moved atIndex:dest.item];
        [cv moveItemAtIndexPath:src toIndexPath:dest];
    } completion:nil];
    [coordinator dropItem:drop.dragItem toItemAtIndexPath:dest];
    [CHStore saveOrder:_items];
}

@end
