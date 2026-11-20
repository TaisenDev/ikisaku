#pragma once
#import <Foundation/Foundation.h>

@interface IKStore : NSObject
+ (instancetype)shared;
- (NSArray *)library;
- (NSArray *)chapters:(NSNumber *)mangaID;
- (NSDictionary *)manga:(NSNumber *)mangaID;
- (void)cacheManga:(NSDictionary *)manga chapters:(NSArray *)chapters;
- (NSNumber *)mangaIdentityForSource:(NSString *)sourceID urls:(NSArray *)urls;
- (NSNumber *)chapterIdentityForManga:(NSNumber *)mangaID sourceID:(NSString *)sourceID mangaURL:(NSString *)mangaURL urls:(NSArray *)urls;
- (NSDictionary *)chapterIdentityMapForManga:(NSNumber *)mangaID;
- (BOOL)isFavorite:(NSNumber *)mangaID;
- (void)setFavorite:(BOOL)favorite manga:(NSDictionary *)manga;
- (BOOL)isPriority:(NSNumber *)mangaID;
- (void)setPriority:(BOOL)priority manga:(NSNumber *)mangaID;
- (void)recordChapter:(NSDictionary *)chapter manga:(NSDictionary *)manga page:(NSInteger)page finished:(BOOL)finished;
- (void)recordChapter:(NSDictionary *)chapter manga:(NSDictionary *)manga page:(NSInteger)page offset:(double)offset finished:(BOOL)finished;
- (void)setRead:(BOOL)read chapter:(NSDictionary *)chapter;
- (void)setRead:(BOOL)read chapters:(NSArray *)chapters;
- (void)setBookmarked:(BOOL)bookmarked chapter:(NSDictionary *)chapter;
- (NSArray *)history;
- (NSDictionary *)lastReadChapter:(NSNumber *)mangaID;
- (NSDictionary *)continuation:(NSNumber *)mangaID;
- (NSDictionary *)recentContinuation;
- (NSArray *)updates;
- (NSUInteger)updateCount;
- (void)clearHistory;
- (NSArray *)installedSources;
- (BOOL)hasSource:(NSString *)sourceID;
- (void)installSource:(NSDictionary *)source;
- (void)removeSource:(NSString *)sourceID;
- (NSArray *)filters:(NSString *)sourceID;
- (void)saveFilters:(NSArray *)filters source:(NSString *)sourceID;
- (NSArray *)repositories;
- (void)addRepository:(NSDictionary *)repository;
- (void)removeRepository:(NSString *)url;
@end
