#pragma once
#import <Foundation/Foundation.h>

@interface IKBackupExporter : NSObject
+ (void)exportLibrary:(void (^)(NSURL *backupURL))completion;
@end
