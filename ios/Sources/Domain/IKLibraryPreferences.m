#import "IKLibraryPreferences.h"
#import "IKManga.h"

static NSString *const IKLibraryFilterKey = @"library.filter";
static NSString *const IKLibraryOrderKey = @"library.order";

@implementation IKLibraryPreferences

+ (NSArray *)filterTitles {
    return @[@"Todo", @"En curso", @"Sin leer", @"Prioridad", @"Finalizados"];
}

+ (NSArray *)orderTitles {
    return @[@"Prioridad primero", @"Última lectura", @"Recién añadidos", @"Más sin leer", @"Título A–Z"];
}

- (IKLibraryFilter)filter {
    NSInteger value = [[NSUserDefaults standardUserDefaults] integerForKey:IKLibraryFilterKey];
    return value >= 0 && value < (NSInteger)[[self class] filterTitles].count ? value : IKLibraryFilterAll;
}

- (void)setFilter:(IKLibraryFilter)filter {
    [[NSUserDefaults standardUserDefaults] setInteger:filter forKey:IKLibraryFilterKey];
}

- (IKLibraryOrder)order {
    NSInteger value = [[NSUserDefaults standardUserDefaults] integerForKey:IKLibraryOrderKey];
    return value >= 0 && value < (NSInteger)[[self class] orderTitles].count ? value : IKLibraryOrderPriority;
}

- (void)setOrder:(IKLibraryOrder)order {
    [[NSUserDefaults standardUserDefaults] setInteger:order forKey:IKLibraryOrderKey];
}

- (NSArray *)visibleItemsInLibrary:(NSArray *)library query:(NSString *)query {
    IKLibraryFilter filter = self.filter;
    NSMutableArray *visible = [NSMutableArray new];
    for (NSDictionary *manga in library) {
        if ([self matchesFilter:filter manga:manga] && [self matchesQuery:query manga:manga]) {
            [visible addObject:manga];
        }
    }

    IKLibraryOrder order = self.order;
    if (order == IKLibraryOrderAdded) return visible;
    [visible sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSDictionary *first, NSDictionary *second) {
        if (order == IKLibraryOrderPriority) {
            NSComparisonResult priority = [second[@"priority"] compare:first[@"priority"]];
            if (priority != NSOrderedSame) return priority;
        }
        if (order == IKLibraryOrderPriority || order == IKLibraryOrderActivity) {
            return [second[@"lastActivity"] compare:first[@"lastActivity"]];
        }
        if (order == IKLibraryOrderUnread) {
            return [second[@"unreadCount"] compare:first[@"unreadCount"]];
        }
        return [IKString(first[@"title"]) localizedCaseInsensitiveCompare:IKString(second[@"title"])];
    }];
    return visible;
}

- (BOOL)matchesFilter:(IKLibraryFilter)filter manga:(NSDictionary *)manga {
    NSInteger unread = [manga[@"unreadCount"] integerValue];
    switch (filter) {
        case IKLibraryFilterInProgress:
            return unread > 0 && ([manga[@"inProgress"] boolValue] || [manga[@"chapterCount"] integerValue] > unread);
        case IKLibraryFilterUnread:
            return unread > 0;
        case IKLibraryFilterPriority:
            return [manga[@"priority"] boolValue];
        case IKLibraryFilterFinished:
            return [@[@"COMPLETED", @"PUBLISHING_FINISHED"] containsObject:IKString(manga[@"status"])];
        case IKLibraryFilterAll:
            return YES;
    }
    return NO;
}

- (BOOL)matchesQuery:(NSString *)query manga:(NSDictionary *)manga {
    if (!query.length) return YES;
    for (NSString *field in @[@"title", @"author", @"sourceName"]) {
        if ([IKString(manga[field]) rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) {
            return YES;
        }
    }
    return NO;
}

@end
