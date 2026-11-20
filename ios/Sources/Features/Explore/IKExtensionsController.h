#pragma once
#import "IKTableController.h"

@interface IKExtensionsController : IKTableController <UISearchBarDelegate>
- (instancetype)initBrowse;
- (void)selectSources;
- (void)selectExtensions;
@end
