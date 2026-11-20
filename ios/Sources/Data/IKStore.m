#import "IKStore.h"
#import "IKManga.h"
#import <sqlite3.h>

@interface IKStore ()
@property (assign) sqlite3 *db;
@end

static BOOL IKStoredURLsMatch(NSDictionary *object,NSArray *candidates) {
    NSMutableSet *wanted=[NSMutableSet new];for(NSString *url in candidates){NSString *canonical=IKCanonicalURL(url);if(canonical.length)[wanted addObject:canonical];}
    for(NSString *key in @[@"url",@"realUrl",@"canonicalURL",@"mangaUrl"]) {NSString *canonical=IKCanonicalURL(IKString(object[key]));if(canonical.length&&[wanted containsObject:canonical])return YES;}
    return NO;
}
static NSString *IKPreferredCanonicalURL(NSArray *urls) {
    NSString *relative=@"";for(NSString *url in urls){NSString *canonical=IKCanonicalURL(url);if(!canonical.length)continue;if([canonical hasPrefix:@"http://"]||[canonical hasPrefix:@"https://"])return canonical;if(!relative.length)relative=canonical;}return relative;
}

@implementation IKStore
+ (instancetype)shared {static IKStore *s;static dispatch_once_t once;dispatch_once(&once,^{s=[self new];[s open];});return s;}
- (void)open {
    NSString *path=[IKDataDirectory() stringByAppendingPathComponent:@"Ikisaku.sqlite"];
    if(sqlite3_open(path.fileSystemRepresentation,&_db)!=SQLITE_OK) return;
    sqlite3_busy_timeout(_db,1000);
    sqlite3_exec(_db,"PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; CREATE TABLE IF NOT EXISTS manga(id INTEGER PRIMARY KEY,json TEXT NOT NULL,favorite INTEGER NOT NULL DEFAULT 0,added REAL NOT NULL DEFAULT 0); CREATE TABLE IF NOT EXISTS chapters(id INTEGER PRIMARY KEY,mid INTEGER NOT NULL,json TEXT NOT NULL); CREATE INDEX IF NOT EXISTS chapters_mid ON chapters(mid); CREATE TABLE IF NOT EXISTS progress(id INTEGER PRIMARY KEY,mid INTEGER,page INTEGER DEFAULT 0,finished INTEGER DEFAULT 0,bookmarked INTEGER DEFAULT 0,at REAL DEFAULT 0); CREATE TABLE IF NOT EXISTS updates(id INTEGER PRIMARY KEY,mid INTEGER,at REAL); CREATE TABLE IF NOT EXISTS baseline(mid INTEGER PRIMARY KEY);",NULL,NULL,NULL);
    sqlite3_exec(_db,"ALTER TABLE progress ADD COLUMN offset REAL NOT NULL DEFAULT 0",NULL,NULL,NULL);
    sqlite3_exec(_db,"ALTER TABLE chapters ADD COLUMN available INTEGER NOT NULL DEFAULT 1",NULL,NULL,NULL);
    sqlite3_exec(_db,"ALTER TABLE progress ADD COLUMN hidden INTEGER NOT NULL DEFAULT 0",NULL,NULL,NULL);
    sqlite3_exec(_db,"ALTER TABLE manga ADD COLUMN priority INTEGER NOT NULL DEFAULT 0",NULL,NULL,NULL);
}
- (void)bind:(NSArray *)args statement:(sqlite3_stmt *)s {
    for(NSUInteger i=0;i<args.count;i++) {id v=args[i]; if([v isKindOfClass:[NSNumber class]])sqlite3_bind_double(s,(int)i+1,[v doubleValue]);else sqlite3_bind_text(s,(int)i+1,[IKString(v) UTF8String],-1,SQLITE_TRANSIENT);}
}
- (NSArray *)rows:(NSString *)sql args:(NSArray *)args {
    if(!self.db)return @[];sqlite3_stmt *s=NULL;NSMutableArray *rows=[NSMutableArray new];
    if(sqlite3_prepare_v2(self.db,sql.UTF8String,-1,&s,NULL)==SQLITE_OK){[self bind:args statement:s];while(sqlite3_step(s)==SQLITE_ROW){NSMutableDictionary *row=[NSMutableDictionary new];for(int i=0;i<sqlite3_column_count(s);i++){NSString *key=@(sqlite3_column_name(s,i));int type=sqlite3_column_type(s,i);if(type==SQLITE_INTEGER)row[key]=@(sqlite3_column_int64(s,i));else if(type==SQLITE_FLOAT)row[key]=@(sqlite3_column_double(s,i));else if(type==SQLITE_TEXT)row[key]=@((const char *)sqlite3_column_text(s,i));} [rows addObject:row];}} sqlite3_finalize(s);return rows;
}
- (void)exec:(NSString *)sql args:(NSArray *)args {
    if(!self.db)return;sqlite3_stmt *s=NULL;
    if(sqlite3_prepare_v2(self.db,sql.UTF8String,-1,&s,NULL)==SQLITE_OK){[self bind:args statement:s];sqlite3_step(s);}sqlite3_finalize(s);
}
- (NSNumber *)mangaIdentityForSource:(NSString *)sourceID urls:(NSArray *)urls {
    for(NSDictionary *row in [self rows:@"SELECT id,json FROM manga" args:@[]]){NSDictionary *stored=[self object:row[@"json"]];NSString *oldSource=IKString(stored[@"sourceId"]);if(![oldSource isEqual:sourceID])continue;if(IKStoredURLsMatch(stored,urls))return row[@"id"];}
    NSString *url=IKPreferredCanonicalURL(urls);return IKStableID([NSString stringWithFormat:@"manga|%@|%@",sourceID,url]);
}
- (NSNumber *)chapterIdentityForManga:(NSNumber *)mangaID sourceID:(NSString *)sourceID mangaURL:(NSString *)mangaURL urls:(NSArray *)urls {
    for(NSDictionary *row in [self rows:@"SELECT id,json FROM chapters WHERE mid=?" args:@[mangaID?:@0]]){NSDictionary *stored=[self object:row[@"json"]];if(IKStoredURLsMatch(stored,urls))return row[@"id"];}
    NSString *chapterURL=IKPreferredCanonicalURL(urls);return IKStableID([NSString stringWithFormat:@"chapter|%@|%@|%@",sourceID,IKCanonicalURL(mangaURL),chapterURL]);
}
- (NSDictionary *)chapterIdentityMapForManga:(NSNumber *)mangaID {
    NSMutableDictionary *map=[NSMutableDictionary new];
    for(NSDictionary *row in [self rows:@"SELECT id,json FROM chapters WHERE mid=?" args:@[mangaID?:@0]]){
        NSDictionary *stored=[self object:row[@"json"]];
        for(NSString *key in @[@"url",@"realUrl",@"canonicalURL",@"mangaUrl"]){
            NSString *canonical=IKCanonicalURL(IKString(stored[key]));
            if(canonical.length&&!map[canonical])map[canonical]=row[@"id"];
        }
    }
    return map;
}
- (NSString *)json:(id)value {NSData *d=[NSJSONSerialization dataWithJSONObject:value options:0 error:NULL];return d?[[NSString alloc]initWithData:d encoding:NSUTF8StringEncoding]:@"{}";}
- (NSMutableDictionary *)object:(NSString *)json {NSData *d=[json dataUsingEncoding:NSUTF8StringEncoding];return [IKDictionary(d?[NSJSONSerialization JSONObjectWithData:d options:0 error:NULL]:nil) mutableCopy];}
- (BOOL)isFavorite:(NSNumber *)mid {return [self rows:@"SELECT id FROM manga WHERE id=? AND favorite=1" args:@[mid?:@0]].count>0;}
- (NSDictionary *)decorateManga:(NSDictionary *)m {
    NSMutableDictionary *d=[m mutableCopy];NSNumber *mid=d[@"id"]?:@0;
    NSDictionary *counts=[self rows:@"SELECT COUNT(*) AS total, SUM(CASE WHEN COALESCE(p.finished,0)=0 THEN 1 ELSE 0 END) AS unread FROM chapters c LEFT JOIN progress p ON p.id=c.id WHERE c.mid=? AND c.available=1" args:@[mid]].firstObject;
    d[@"chapterCount"]=counts[@"total"]?:@0;d[@"unreadCount"]=counts[@"unread"]?:@0;d[@"inLibrary"]=@([self isFavorite:mid]);return d;
}
- (NSDictionary *)manga:(NSNumber *)mid {NSDictionary *r=[self rows:@"SELECT json FROM manga WHERE id=?" args:@[mid?:@0]].firstObject;return r?[self decorateManga:[self object:r[@"json"]]]:nil;}
- (NSArray *)library {
    NSString *query = @"SELECT m.json,m.priority,COUNT(c.id) AS total,"
         "SUM(CASE WHEN c.id IS NOT NULL AND COALESCE(p.finished,0)=0 THEN 1 ELSE 0 END) AS unread,"
         "MAX(CASE WHEN p.finished=0 AND p.at>0 THEN 1 ELSE 0 END) AS inProgress,"
         "COALESCE(MAX(p.at),0) AS lastActivity "
         "FROM manga m LEFT JOIN chapters c ON c.mid=m.id AND c.available=1 "
         "LEFT JOIN progress p ON p.id=c.id WHERE m.favorite=1 GROUP BY m.id "
         "ORDER BY m.added DESC,m.id DESC";
    NSMutableArray *library = [NSMutableArray new];
    for (NSDictionary *row in [self rows:query args:@[]]) {
        NSMutableDictionary *manga = [self object:row[@"json"]];
        manga[@"chapterCount"] = row[@"total"];
        manga[@"unreadCount"] = row[@"unread"];
        manga[@"inProgress"] = row[@"inProgress"];
        manga[@"lastActivity"] = row[@"lastActivity"];
        manga[@"priority"] = row[@"priority"];
        manga[@"inLibrary"] = @YES;
        [library addObject:manga];
    }
    return library;
}
- (NSArray *)chapters:(NSNumber *)mid {
    NSMutableArray *out=[NSMutableArray new];for(NSDictionary *r in [self rows:@"SELECT c.json,COALESCE(p.page,0) AS page,COALESCE(p.offset,0) AS offset,COALESCE(p.at,0) AS at,COALESCE(p.finished,0) AS finished,COALESCE(p.bookmarked,0) AS bookmarked FROM chapters c LEFT JOIN progress p ON p.id=c.id WHERE c.mid=? AND c.available=1" args:@[mid?:@0]]) {
        NSMutableDictionary *d=[self object:r[@"json"]];d[@"lastPageRead"]=r[@"page"];d[@"pageOffset"]=r[@"offset"];d[@"readAt"]=r[@"at"];d[@"isRead"]=r[@"finished"];d[@"isBookmarked"]=r[@"bookmarked"];[out addObject:d];
    } [out sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){NSComparisonResult byNumber=[(b[@"chapterNumber"]?:@0) compare:(a[@"chapterNumber"]?:@0)];return byNumber==NSOrderedSame?[(a[@"sourceOrder"]?:@0) compare:(b[@"sourceOrder"]?:@0)]:byNumber;}];return out;
}
- (void)cacheManga:(NSDictionary *)manga chapters:(NSArray *)chapters {
    NSNumber *mid=manga[@"id"];if(!mid)return;
    [self exec:@"INSERT OR IGNORE INTO manga(id,json) VALUES(?,?)" args:@[mid,[self json:manga]]];
    [self exec:@"UPDATE manga SET json=? WHERE id=?" args:@[[self json:manga],mid]];
    if(!chapters)return;
    BOOL detect=[self isFavorite:mid] && [self rows:@"SELECT mid FROM baseline WHERE mid=?" args:@[mid]].count;
    NSMutableSet *known=[NSMutableSet new];for(NSDictionary *r in [self rows:@"SELECT id FROM chapters WHERE mid=?" args:@[mid]])[known addObject:r[@"id"]];
    [self exec:@"BEGIN IMMEDIATE" args:@[]];
    [self exec:@"UPDATE chapters SET available=0 WHERE mid=?" args:@[mid]];
    sqlite3_stmt *insertChapter=NULL,*insertUpdate=NULL;
    BOOL canInsert=sqlite3_prepare_v2(self.db,"INSERT OR REPLACE INTO chapters(id,mid,json) VALUES(?,?,?)",-1,&insertChapter,NULL)==SQLITE_OK;
    if(detect)sqlite3_prepare_v2(self.db,"INSERT OR IGNORE INTO updates(id,mid,at) VALUES(?,?,?)",-1,&insertUpdate,NULL);
    double updateTime=[[NSDate date]timeIntervalSince1970];
    for(NSDictionary *c in chapters) {
        id chapterID=c[@"id"];if(!chapterID)continue;NSString *json=[self json:c];
        if(canInsert){sqlite3_bind_double(insertChapter,1,[chapterID doubleValue]);sqlite3_bind_double(insertChapter,2,[mid doubleValue]);sqlite3_bind_text(insertChapter,3,json.UTF8String,-1,SQLITE_TRANSIENT);sqlite3_step(insertChapter);sqlite3_reset(insertChapter);sqlite3_clear_bindings(insertChapter);}
        else [self exec:@"INSERT OR REPLACE INTO chapters(id,mid,json) VALUES(?,?,?)" args:@[chapterID,mid,json]];
        if(detect && ![known containsObject:chapterID]){if(insertUpdate){sqlite3_bind_double(insertUpdate,1,[chapterID doubleValue]);sqlite3_bind_double(insertUpdate,2,[mid doubleValue]);sqlite3_bind_double(insertUpdate,3,updateTime);sqlite3_step(insertUpdate);sqlite3_reset(insertUpdate);sqlite3_clear_bindings(insertUpdate);}else [self exec:@"INSERT OR IGNORE INTO updates(id,mid,at) VALUES(?,?,?)" args:@[chapterID,mid,@(updateTime)]];}
    }
    if(insertChapter)sqlite3_finalize(insertChapter);if(insertUpdate)sqlite3_finalize(insertUpdate);
    [self exec:@"INSERT OR IGNORE INTO baseline(mid) VALUES(?)" args:@[mid]];
    [self exec:@"COMMIT" args:@[]];IKChanged();
}
- (void)setFavorite:(BOOL)favorite manga:(NSDictionary *)m {
    [self cacheManga:m chapters:nil];[self exec:@"UPDATE manga SET favorite=?,added=? WHERE id=?" args:@[@(favorite),@([[NSDate date]timeIntervalSince1970]),m[@"id"]]];
    if (!favorite) {
        [self exec:@"DELETE FROM updates WHERE mid=?" args:@[m[@"id"]]];
        [self exec:@"UPDATE manga SET priority=0 WHERE id=?" args:@[m[@"id"]]];
    }
    IKChanged();
}
- (BOOL)isPriority:(NSNumber *)mangaID {
    if (!mangaID) return NO;
    return [self rows:@"SELECT id FROM manga WHERE id=? AND favorite=1 AND priority=1" args:@[mangaID]].count > 0;
}
- (void)setPriority:(BOOL)priority manga:(NSNumber *)mangaID {
    if (!mangaID) return;
    [self exec:@"UPDATE manga SET priority=? WHERE id=? AND favorite=1" args:@[@(priority), mangaID]];
    IKChanged();
}
- (void)ensureProgress:(NSDictionary *)c {if(c[@"id"])[self exec:@"INSERT OR IGNORE INTO progress(id,mid) VALUES(?,?)" args:@[c[@"id"],c[@"mangaId"]?:@0]];}
- (void)recordChapter:(NSDictionary *)c manga:(NSDictionary *)m page:(NSInteger)p finished:(BOOL)f {[self recordChapter:c manga:m page:p offset:0 finished:f];}
- (void)recordChapter:(NSDictionary *)c manga:(NSDictionary *)m page:(NSInteger)p offset:(double)offset finished:(BOOL)f {
    if(!c[@"id"])return;[self cacheManga:m chapters:nil];[self exec:@"INSERT OR REPLACE INTO chapters(id,mid,json) VALUES(?,?,?)" args:@[c[@"id"],m[@"id"],[self json:c]]];[self ensureProgress:c];
    [self exec:@"UPDATE progress SET page=?,offset=?,finished=MAX(finished,?),hidden=0,at=? WHERE id=?" args:@[@(MAX(0,p)),@(MAX(0,MIN(1,offset))),@(f),@([[NSDate date]timeIntervalSince1970]),c[@"id"]]];IKChanged();
}
- (void)setRead:(BOOL)read chapter:(NSDictionary *)c {[self ensureProgress:c];[self exec:@"UPDATE progress SET finished=? WHERE id=?" args:@[@(read),c[@"id"]]];IKChanged();}
- (void)setRead:(BOOL)read chapters:(NSArray *)chapters {
    if(!chapters.count)return;
    [self exec:@"BEGIN IMMEDIATE" args:@[]];
    for(NSDictionary*c in chapters){if(!c[@"id"])continue;[self ensureProgress:c];[self exec:@"UPDATE progress SET finished=? WHERE id=?" args:@[@(read),c[@"id"]]];}
    [self exec:@"COMMIT" args:@[]];IKChanged();
}
- (void)setBookmarked:(BOOL)b chapter:(NSDictionary *)c {[self ensureProgress:c];[self exec:@"UPDATE progress SET bookmarked=? WHERE id=?" args:@[@(b),c[@"id"]]];IKChanged();}
- (NSArray *)feed:(BOOL)history {
    NSString *sql=history?@"SELECT c.json,m.json AS manga,m.priority,p.page,p.finished,p.bookmarked,p.at FROM progress p JOIN chapters c ON c.id=p.id JOIN manga m ON m.id=c.mid WHERE p.at>0 AND p.hidden=0 ORDER BY p.at DESC LIMIT 300":@"SELECT c.json,m.json AS manga,m.priority,COALESCE(p.page,0) AS page,COALESCE(p.finished,0) AS finished,COALESCE(p.bookmarked,0) AS bookmarked,u.at FROM updates u JOIN chapters c ON c.id=u.id JOIN manga m ON m.id=u.mid LEFT JOIN progress p ON p.id=u.id WHERE m.favorite=1 AND c.available=1 AND COALESCE(p.finished,0)=0 ORDER BY u.at DESC,c.id DESC";
    NSMutableArray *out=[NSMutableArray new];for(NSDictionary *r in [self rows:sql args:@[]]){NSMutableDictionary *d=[self object:r[@"json"]];d[@"manga"]=[self object:r[@"manga"]];d[@"priority"]=r[@"priority"]?:@0;d[@"lastPageRead"]=r[@"page"]?:@0;d[@"isRead"]=r[@"finished"]?:@0;d[@"isBookmarked"]=r[@"bookmarked"]?:@0;d[@"localAt"]=r[@"at"]?:@0;[out addObject:d];}return out;
}
- (NSArray *)history {return [self feed:YES];}
- (NSDictionary *)lastReadChapter:(NSNumber*)mid {NSDictionary*r=[self rows:@"SELECT c.json,p.page,p.finished,p.at FROM progress p JOIN chapters c ON c.id=p.id WHERE p.mid=? AND p.at>0 AND c.available=1 ORDER BY p.at DESC LIMIT 1" args:@[mid?:@0]].firstObject;if(!r)return nil;NSMutableDictionary*d=[self object:r[@"json"]];d[@"lastPageRead"]=r[@"page"]?:@0;d[@"isRead"]=r[@"finished"]?:@0;d[@"readAt"]=r[@"at"]?:@0;return d;}
- (NSDictionary*)continuation:(NSNumber*)mid {NSArray*chapters=[self chapters:mid];NSDictionary*last=[self lastReadChapter:mid];if(last){for(NSUInteger i=0;i<chapters.count;i++)if([chapters[i][@"id"]isEqual:last[@"id"]]){if(![last[@"isRead"]boolValue])return chapters[i];for(NSInteger j=(NSInteger)i-1;j>=0;j--)if(![chapters[j][@"isRead"]boolValue])return chapters[j];break;}}for(NSDictionary*c in [chapters reverseObjectEnumerator])if(![c[@"isRead"]boolValue])return c;return last?:chapters.lastObject;}
- (NSDictionary *)recentContinuation {
    NSString *query = @"SELECT c.mid,m.json FROM progress p JOIN chapters c ON c.id=p.id "
        "JOIN manga m ON m.id=c.mid WHERE p.at>0 AND p.hidden=0 AND c.available=1 "
        "AND EXISTS(SELECT 1 FROM chapters pending LEFT JOIN progress q ON q.id=pending.id "
        "WHERE pending.mid=c.mid AND pending.available=1 AND COALESCE(q.finished,0)=0) "
        "ORDER BY p.at DESC,c.id DESC LIMIT 1";
    NSDictionary *recent = [self rows:query args:@[]].firstObject;
    if (!recent) return nil;
    NSDictionary *chapter = [self continuation:recent[@"mid"]];
    if (!chapter || [chapter[@"isRead"] boolValue]) return nil;
    return @{@"manga":[self object:recent[@"json"]], @"chapter":chapter};
}
- (NSArray *)updates {return [self feed:NO];}
- (NSUInteger)updateCount {
    NSString *query = @"SELECT COUNT(*) AS count FROM updates u JOIN chapters c ON c.id=u.id "
        "JOIN manga m ON m.id=u.mid LEFT JOIN progress p ON p.id=u.id "
        "WHERE m.favorite=1 AND c.available=1 AND COALESCE(p.finished,0)=0";
    NSDictionary *row = [self rows:query args:@[]].firstObject;
    return [row[@"count"] unsignedIntegerValue];
}
- (void)clearHistory {[self exec:@"UPDATE progress SET hidden=1" args:@[]];IKChanged();}
- (NSArray *)installedSources {return IKArray([[NSUserDefaults standardUserDefaults] arrayForKey:@"installedSources"]);}
- (BOOL)hasSource:(NSString *)sid {for(NSDictionary *s in [self installedSources])if([s[@"id"]isEqual:sid])return YES;return NO;}
- (void)installSource:(NSDictionary *)s {if(![s[@"adapter"]isEqual:@"suwayomi"]||[s[@"schemaVersion"]integerValue]!=1)return;for(NSDictionary*old in [self installedSources])if([old isEqual:s])return;NSMutableArray *all=[[self installedSources]mutableCopy];[all filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *d,NSDictionary *bindings){return ![d[@"id"]isEqual:s[@"id"]];}]];[all addObject:s];[[NSUserDefaults standardUserDefaults]setObject:all forKey:@"installedSources"];NSString*folder=[IKDataDirectory()stringByAppendingPathComponent:@"Sources"];[[NSFileManager defaultManager]createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:NULL];NSString*sid=IKString(s[@"sourceId"]);if(sid.length&&[sid rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet]invertedSet]].location==NSNotFound)[[NSJSONSerialization dataWithJSONObject:s options:0 error:NULL]writeToFile:[folder stringByAppendingPathComponent:[sid stringByAppendingString:@".json"]] atomically:YES];IKChanged();}
- (void)removeSource:(NSString *)sid {NSMutableArray *all=[[self installedSources]mutableCopy];for(NSDictionary*s in all)if([s[@"id"]isEqual:sid]){NSString*number=IKString(s[@"sourceId"]);if(number.length&&[number rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet]invertedSet]].location==NSNotFound){NSString*path=[[IKDataDirectory()stringByAppendingPathComponent:@"Sources"]stringByAppendingPathComponent:[number stringByAppendingString:@".json"]];[[NSFileManager defaultManager]removeItemAtPath:path error:NULL];}}[all filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *d,NSDictionary *b){return ![d[@"id"]isEqual:sid];}]];[[NSUserDefaults standardUserDefaults]setObject:all forKey:@"installedSources"];IKChanged();}
- (NSArray *)filters:(NSString *)sid {return IKArray([[NSUserDefaults standardUserDefaults]arrayForKey:[@"filters:"stringByAppendingString:sid]]);}
- (void)saveFilters:(NSArray *)filters source:(NSString *)sid {[[NSUserDefaults standardUserDefaults]setObject:filters forKey:[@"filters:"stringByAppendingString:sid]];}
- (NSArray*)repositories {return IKArray([[NSUserDefaults standardUserDefaults]arrayForKey:@"repositories"]);}
- (void)addRepository:(NSDictionary*)repo {if(!IKString(repo[@"url"]).length)return;NSMutableArray*a=[[self repositories]mutableCopy];[a filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary*d,NSDictionary*b){return ![d[@"url"]isEqual:repo[@"url"]];}]];[a addObject:@{@"url":repo[@"url"],@"name":IKString(repo[@"name"])}];[[NSUserDefaults standardUserDefaults]setObject:a forKey:@"repositories"];IKChanged();}
- (void)removeRepository:(NSString*)url {NSMutableArray*a=[[self repositories]mutableCopy];[a filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary*d,NSDictionary*b){return ![d[@"url"]isEqual:url];}]];[[NSUserDefaults standardUserDefaults]setObject:a forKey:@"repositories"];IKChanged();}
@end
