#pragma once
#import <UIKit/UIKit.h>

@interface IKCollectionController : UIViewController <UICollectionViewDataSource, UICollectionViewDelegate, UISearchBarDelegate>
- (instancetype)initSource:(NSDictionary *)source;
- (void)reload;
@end
