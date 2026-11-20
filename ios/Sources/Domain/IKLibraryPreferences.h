#pragma once
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, IKLibraryFilter) {
    IKLibraryFilterAll,
    IKLibraryFilterInProgress,
    IKLibraryFilterUnread,
    IKLibraryFilterPriority,
    IKLibraryFilterFinished
};

typedef NS_ENUM(NSInteger, IKLibraryOrder) {
    IKLibraryOrderPriority,
    IKLibraryOrderActivity,
    IKLibraryOrderAdded,
    IKLibraryOrderUnread,
    IKLibraryOrderTitle
};

@interface IKLibraryPreferences : NSObject
@property (nonatomic) IKLibraryFilter filter;
@property (nonatomic) IKLibraryOrder order;
+ (NSArray *)filterTitles;
+ (NSArray *)orderTitles;
- (NSArray *)visibleItemsInLibrary:(NSArray *)library query:(NSString *)query;
@end
