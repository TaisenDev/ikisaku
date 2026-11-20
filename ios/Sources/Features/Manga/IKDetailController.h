#pragma once
#import "IKTableController.h"

@interface IKDetailController : IKTableController
- (instancetype)initManga:(NSDictionary *)manga;
- (void)openChapterID:(NSNumber *)chapterID;
@end
