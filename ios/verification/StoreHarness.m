#import "IKStore.h"
#import "IKLibraryPreferences.h"
#import <math.h>
#import <sqlite3.h>

NSString *IKCanonicalURL(NSString *url){return url?:@"";}
NSNumber *IKStableID(NSString *identity){return @0;}

NSString *IKString(id v){return !v||v==[NSNull null]?@"":[v description];}
NSArray *IKArray(id v){return [v isKindOfClass:[NSArray class]]?v:@[];}
NSDictionary *IKDictionary(id v){return [v isKindOfClass:[NSDictionary class]]?v:@{};}
NSString *IKDataDirectory(void) {
    static NSString *directory;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        directory = [NSTemporaryDirectory() stringByAppendingPathComponent:[@"ikisaku-verification-" stringByAppendingString:[NSUUID UUID].UUIDString]];
        [[NSFileManager defaultManager] createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    });
    return directory;
}
void IKChanged(void){}
@interface IKStore (Verification)
- (void)open;
@end
static void check(BOOL pass,const char *name){printf("%s %s\n",pass?"PASS":"FAIL",name);if(!pass)exit(1);}
static void seedLegacyDatabase(void) {
    sqlite3 *database = NULL;
    NSString *path = [IKDataDirectory() stringByAppendingPathComponent:@"Ikisaku.sqlite"];
    check(sqlite3_open(path.fileSystemRepresentation, &database) == SQLITE_OK, "open legacy database");
    const char *sql = "CREATE TABLE manga(id INTEGER PRIMARY KEY,json TEXT NOT NULL,favorite INTEGER NOT NULL DEFAULT 0,added REAL NOT NULL DEFAULT 0);"
        "INSERT INTO manga VALUES (99, '{\"id\":99,\"title\":\"Serie clásica\"}', 1, 0);";
    check(sqlite3_exec(database, sql, NULL, NULL, NULL) == SQLITE_OK, "seed pre-priority library");
    sqlite3_close(database);
}
int main(){@autoreleasepool{
    seedLegacyDatabase();
    IKStore*s=[IKStore shared];NSDictionary*m=@{@"id":@100,@"title":@"Local verification",@"status":@"ONGOING"};
    NSDictionary*a=@{@"id":@101,@"mangaId":@100,@"name":@"First",@"sourceOrder":@1,@"chapterNumber":@1},*b=@{@"id":@102,@"mangaId":@100,@"name":@"Second",@"sourceOrder":@0,@"chapterNumber":@2},*c=@{@"id":@103,@"mangaId":@100,@"name":@"New",@"sourceOrder":@0,@"chapterNumber":@3};
    check(s.library.count==1 && ![s isPriority:@99], "pre-priority favorite survives the additive migration");
    [s setFavorite:NO manga:@{@"id":@99,@"title":@"Serie clásica"}];
    check(s.library.count==0,"new library is empty");[s cacheManga:m chapters:@[a,b]];[s setFavorite:YES manga:m];
    check(s.library.count==1&&s.updates.count==0,"initial chapters do not become new-chapter notifications");
    [s setPriority:YES manga:@100];
    check([s isPriority:@100] && [s.library[0][@"priority"] boolValue], "priority is part of a saved manga");
    [s cacheManga:m chapters:@[a,b,c]];check(s.updates.count==1&&s.updateCount==1,"only newly discovered chapters become updates");
    check([s.updates[0][@"priority"] boolValue], "updates reflect current reading priority");
    [s cacheManga:m chapters:@[a,b,c]];check(s.updates.count==1,"refresh is idempotent");check([[s chapters:@100][0][@"id"]isEqual:@103],"chapter order follows actual chapter numbers");
    [s setRead:YES chapter:c];check(s.updates.count==0,"reading a new chapter clears its update locally");
    [s setRead:YES chapters:@[a,b,c]];BOOL allRead=YES;for(NSDictionary*d in [s chapters:@100])if(![d[@"isRead"]boolValue])allRead=NO;check(allRead,"bulk mark read updates every chapter locally");
    [s setRead:NO chapters:@[b,a]];BOOL firstUnread=NO,secondUnread=NO,unselectedRead=NO;for(NSDictionary*d in [s chapters:@100]){if([d[@"id"]isEqual:@101])firstUnread=![d[@"isRead"]boolValue];if([d[@"id"]isEqual:@102])secondUnread=![d[@"isRead"]boolValue];if([d[@"id"]isEqual:@103])unselectedRead=[d[@"isRead"]boolValue];}check(firstUnread&&secondUnread&&unselectedRead,"bulk mark unread changes only the selected older chapters");
    [s recordChapter:a manga:m page:7 offset:0.72 finished:NO];check(s.history.count==1&&[s.history[0][@"lastPageRead"]integerValue]==7,"local history records exact page");BOOL offset=NO;for(NSDictionary*d in [s chapters:@100])if([d[@"id"]isEqual:@101])offset=fabs([d[@"pageOffset"]doubleValue]-0.72)<0.0001;check(offset,"position within long pages is retained");
    check([[[s continuation:@100]objectForKey:@"id"]isEqual:@101],"continue targets the exact unfinished chapter");
    check([s.recentContinuation[@"chapter"][@"id"] isEqual:@101] && [s.recentContinuation[@"chapter"][@"lastPageRead"] integerValue]==7, "library resumes the latest chapter and exact page");
    check([s.library[0][@"inProgress"] boolValue], "a partially read first chapter counts as in progress");
    IKStore*reopened=[IKStore new];[reopened open];check(reopened.library.count==1&&reopened.history.count==1&&[reopened isPriority:@100],"state survives reopening the database");
    [s clearHistory];check(s.history.count==0,"clear history removes recent entries");BOOL retained=NO;for(NSDictionary*d in [s chapters:@100])if([d[@"id"]isEqual:@103])retained=[d[@"isRead"]boolValue];check(retained,"clear history preserves read markers");check([[[s continuation:@100]objectForKey:@"id"]isEqual:@101],"clearing history does not break continue reading");[s recordChapter:a manga:m page:9 finished:YES];check([[[s continuation:@100]objectForKey:@"id"]isEqual:@102],"finished chapter continues to the next unread chapter");
    check([s.recentContinuation[@"chapter"][@"id"] isEqual:@102], "library advances to the next unread chapter");
    [s cacheManga:m chapters:@[a,c]];check([s chapters:@100].count==2,"removed chapters do not inflate available chapter counts");
    check(!s.recentContinuation, "library does not advertise a completed title as a pending reading");
    NSDictionary*source=@{@"schemaVersion":@1,@"adapter":@"suwayomi",@"id":@"suwayomi:555",@"sourceId":@"555",@"name":@"Test",@"lang":@"es"};[s installSource:source];check([s hasSource:@"suwayomi:555"],"JSON source descriptor installs locally");[s removeSource:@"suwayomi:555"];check(![s hasSource:@"suwayomi:555"],"source removal remains local");
    [s setFavorite:NO manga:m];check(s.library.count==0,"removing a favorite only changes local library");
    [s setFavorite:YES manga:m];check(![s isPriority:@100], "removing a favorite clears its priority");
    IKLibraryPreferences *preferences = [IKLibraryPreferences new];
    preferences.filter = IKLibraryFilterAll;
    preferences.order = IKLibraryOrderPriority;
    NSArray *titles = @[@{@"title":@"Énfasis",@"priority":@0,@"lastActivity":@1},@{@"title":@"La noche",@"priority":@1,@"lastActivity":@0}];
    check([[[preferences visibleItemsInLibrary:titles query:@""][0] objectForKey:@"title"] isEqual:@"La noche"], "priority order is applied before recent activity");
    check([preferences visibleItemsInLibrary:titles query:@"enfasis"].count == 1, "library search accepts variations in accents and case");
    preferences.filter = IKLibraryFilterPriority;
    check([[IKLibraryPreferences new] filter] == IKLibraryFilterPriority, "library filter survives reopening preferences");
    [[NSFileManager defaultManager] removeItemAtPath:IKDataDirectory() error:NULL];
    printf("No network implementation is linked into this verification tool.\n");
}return 0;}
