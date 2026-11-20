#pragma once
#import "IKTableController.h"

@interface IKSettingsController : IKTableController
- (instancetype)initConnection;
- (instancetype)initReader;
- (instancetype)initUpdates;
@end
