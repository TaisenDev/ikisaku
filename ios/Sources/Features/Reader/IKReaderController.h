#pragma once
#import <UIKit/UIKit.h>

@interface IKReaderController : UIViewController <UIScrollViewDelegate, UIGestureRecognizerDelegate>
- (instancetype)initManga:(NSDictionary *)manga chapters:(NSArray *)chapters index:(NSInteger)index;
@end
