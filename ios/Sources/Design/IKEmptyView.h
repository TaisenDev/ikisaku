#pragma once
#import <UIKit/UIKit.h>

@interface IKEmptyView : UIView
@property (strong) UILabel *heading;
@property (strong) UILabel *message;
@property (strong) UIButton *button;
@property (copy) void (^action)(void);
- (void)showTitle:(NSString *)title message:(NSString *)message button:(NSString *)button;
@end
