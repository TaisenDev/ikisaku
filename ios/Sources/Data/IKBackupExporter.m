#import "IKBackupExporter.h"
#import "IKManga.h"
#import <sqlite3.h>

@implementation IKBackupExporter

+ (void)exportLibrary:(void (^)(NSURL *))completion {
    NSString *database = [IKDataDirectory() stringByAppendingPathComponent:@"Ikisaku.sqlite"];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *directory = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID UUID].UUIDString];
        NSFileManager *files = [NSFileManager defaultManager];
        NSString *destination = [directory stringByAppendingPathComponent:@"Ikisaku.sqlite"];
        BOOL createdDirectory = [files createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
        BOOL succeeded = createdDirectory && [self copyDatabase:database to:destination];
        if (!succeeded) [files removeItemAtPath:directory error:NULL];
        NSURL *backup = succeeded ? [NSURL fileURLWithPath:destination] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ if (completion) completion(backup); });
    });
}

+ (BOOL)copyDatabase:(NSString *)source to:(NSString *)destination {
    sqlite3 *from = NULL;
    sqlite3 *to = NULL;
    BOOL success = NO;
    if (sqlite3_open_v2(source.fileSystemRepresentation, &from, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK &&
        sqlite3_open(destination.fileSystemRepresentation, &to) == SQLITE_OK) {
        sqlite3_busy_timeout(from, 1000);
        sqlite3_busy_timeout(to, 1000);
        sqlite3_backup *backup = sqlite3_backup_init(to, "main", from, "main");
        if (backup) {
            int copied = sqlite3_backup_step(backup, -1);
            int finished = sqlite3_backup_finish(backup);
            success = copied == SQLITE_DONE && finished == SQLITE_OK;
        }
    }
    if (to) sqlite3_close(to);
    if (from) sqlite3_close(from);
    return success;
}

@end
