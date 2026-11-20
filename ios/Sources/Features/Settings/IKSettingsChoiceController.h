#pragma once
#import "IKTableController.h"

@interface IKSettingsChoiceController : IKTableController
- (instancetype)initWithTitle:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected changed:(void (^)(NSInteger index))changed;
@end
