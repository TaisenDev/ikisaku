#pragma once
#import <UIKit/UIKit.h>

@interface IKAppDelegate : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@property (strong) UITabBarController *tabs;
- (void)snapshot:(NSString *)name;
- (void)sendTestNotification;
@end
