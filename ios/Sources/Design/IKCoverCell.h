#pragma once
#import <UIKit/UIKit.h>

@interface IKCoverCell : UICollectionViewCell
+ (CGSize)sizeForWidth:(CGFloat)width;
- (void)showManga:(NSDictionary *)manga library:(BOOL)library;
@end
