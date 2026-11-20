#pragma once
#import <UIKit/UIKit.h>

@interface IKImageView : UIImageView
@property (copy) NSString *representedPath;
@property (strong) NSURLSessionDataTask *task;
@property (copy) void (^didLoad)(UIImage *image);
@property (copy) void (^didFail)(void);
- (void)load:(NSString *)path;
- (void)load:(NSString *)path maxPixelSize:(NSUInteger)maxPixelSize;
- (void)cancel;
+ (void)clearMemory;
@end
