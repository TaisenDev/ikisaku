#import "IKSync.h"
#import "IKAPI.h"
#import "IKStore.h"
#import "IKManga.h"
#import <UIKit/UIKit.h>

@interface IKSync ()
@property (nonatomic) BOOL running;
@property (nonatomic) BOOL cancelled;
@property (nonatomic) NSInteger complete;
@property (nonatomic) NSInteger total;
@property (nonatomic, copy) NSString *lastError;
@property (nonatomic, copy) NSArray *items;
@property (nonatomic) NSInteger updateCountBefore;
@property (nonatomic, copy) void (^completion)(NSInteger);
@property (nonatomic, strong) NSURLSessionDataTask *request;
@property (nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@property (nonatomic) NSUInteger generation;
@property (nonatomic) BOOL automatic;
@property (nonatomic) NSInteger cycleStart;
@property (nonatomic) NSInteger cycleSize;
@end

@implementation IKSync

+ (instancetype)shared {
    static IKSync *sync;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ sync = [self new]; });
    return sync;
}

- (NSArray *)itemsForLimit:(NSInteger)limit {
    NSArray *library = [[IKStore shared] library];
    self.automatic = limit > 0;
    self.cycleSize = library.count;
    self.cycleStart = 0;
    if (!self.automatic) {
        return [library sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSDictionary *first, NSDictionary *second) {
            return [second[@"priority"] compare:first[@"priority"]];
        }];
    }
    if (!self.cycleSize) return @[];
    NSInteger cursor = [[NSUserDefaults standardUserDefaults] integerForKey:@"backgroundCursor"];
    self.cycleStart = MAX(cursor, 0) % self.cycleSize;
    NSMutableArray *batch = [NSMutableArray new];
    for (NSInteger index = 0; index < MIN(limit, self.cycleSize); index++) {
        [batch addObject:library[(self.cycleStart + index) % self.cycleSize]];
    }
    return batch;
}

- (void)startLimit:(NSInteger)limit completion:(void (^)(NSInteger))done {
    if (self.running) { if (done) done(0); return; }
    self.items = [self itemsForLimit:limit];
    self.running = YES;
    self.cancelled = NO;
    self.lastError = nil;
    self.complete = 0;
    self.total = self.items.count;
    self.updateCountBefore = [[IKStore shared] updateCount];
    self.completion = done;
    NSUInteger generation = ++self.generation;
    self.backgroundTask = [[UIApplication sharedApplication] beginBackgroundTaskWithExpirationHandler:^{
        if (self.generation == generation) [self cancel];
    }];
    IKChanged();
    [self fetchNext:generation];
}

- (void)fetchNext:(NSUInteger)generation {
    if (!self.running || self.generation != generation) return;
    if (self.complete >= self.total) { [self finish]; return; }
    NSDictionary *manga = self.items[self.complete];
    self.request = [[IKAPI shared] fetchManga:manga details:NO chapters:YES completion:^(NSDictionary *data, NSError *error) {
        if (!self.running || self.generation != generation) return;
        if (error) {
            self.lastError = error.localizedDescription;
        } else {
            [[IKStore shared] cacheManga:data[@"manga"] chapters:IKArray(data[@"chapters"])];
        }
        self.complete++;
        IKChanged();
        dispatch_async(dispatch_get_main_queue(), ^{ [self fetchNext:generation]; });
    }];
}

- (void)recordCheckProgress {
    NSUserDefaults *preferences = [NSUserDefaults standardUserDefaults];
    if (self.automatic && self.cycleSize) {
        NSInteger processed = [preferences integerForKey:@"backgroundProcessed"] + self.complete;
        [preferences setInteger:(self.cycleStart + self.complete) % self.cycleSize forKey:@"backgroundCursor"];
        if (processed >= self.cycleSize) {
            [preferences setObject:[NSDate date] forKey:@"lastCheck"];
            processed = 0;
        }
        [preferences setInteger:processed forKey:@"backgroundProcessed"];
    } else if (!self.cancelled && self.complete >= self.total && self.total > 0) {
        [preferences setObject:[NSDate date] forKey:@"lastCheck"];
        [preferences setInteger:0 forKey:@"backgroundProcessed"];
        [preferences setInteger:0 forKey:@"backgroundCursor"];
    }
}

- (void)finish {
    if (!self.running) return;
    self.running = NO;
    NSUInteger pending = [[IKStore shared] updateCount];
    NSInteger added = MAX(0, (NSInteger)pending - self.updateCountBefore);
    void (^completed)(NSInteger) = self.completion;
    self.completion = nil;
    self.items = nil;
    self.request = nil;
    [self recordCheckProgress];

    UIApplication *app = [UIApplication sharedApplication];
    if (added > 0 && [[NSUserDefaults standardUserDefaults] boolForKey:@"notifyUpdates"]) {
        UILocalNotification *notice = [UILocalNotification new];
        notice.alertBody = added == 1 ? @"Ikisaku encontró un capítulo nuevo en tu biblioteca." : [NSString stringWithFormat:@"Ikisaku encontró %ld capítulos nuevos en tu biblioteca.", (long)added];
        notice.alertAction = @"Abrir";
        notice.soundName = UILocalNotificationDefaultSoundName;
        notice.applicationIconBadgeNumber = pending;
        [app presentLocalNotificationNow:notice];
    }
    if (self.backgroundTask != UIBackgroundTaskInvalid) {
        [app endBackgroundTask:self.backgroundTask];
        self.backgroundTask = UIBackgroundTaskInvalid;
    }
    IKChanged();
    if (completed) completed(added);
}

- (void)cancel {
    if (!self.running) return;
    self.cancelled = YES;
    self.generation++;
    [self.request cancel];
    [self finish];
}

@end
