#pragma once
#import <Foundation/Foundation.h>

@interface IKSync : NSObject
+ (instancetype)shared;
@property (nonatomic, readonly) BOOL running;
@property (nonatomic, readonly) BOOL cancelled;
@property (nonatomic, readonly) NSInteger complete;
@property (nonatomic, readonly) NSInteger total;
@property (nonatomic, readonly, copy) NSString *lastError;
- (void)startLimit:(NSInteger)limit completion:(void (^)(NSInteger added))done;
- (void)cancel;
@end
