#pragma once
#import <UIKit/UIKit.h>

@interface IKLibraryHeader : UICollectionReusableView
@property (nonatomic, readonly) UIButton *orderButton;
@property (nonatomic, readonly) UISegmentedControl *filterControl;
@property (nonatomic, readonly) UIButton *resumeButton;
@property (nonatomic, readonly) UIButton *updatesButton;
+ (CGFloat)heightWithOverview:(BOOL)showOverview continuation:(BOOL)canResume;
- (void)showTotal:(NSUInteger)total visible:(NSUInteger)visible filter:(NSInteger)filter order:(NSString *)order;
- (void)showOverview:(BOOL)showOverview continuation:(NSDictionary *)continuation updates:(NSUInteger)updates progress:(NSString *)progress;
@end
