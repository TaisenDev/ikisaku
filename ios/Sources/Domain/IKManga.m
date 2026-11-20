#import "IKManga.h"
#import "IKStore.h"
#import <CommonCrypto/CommonDigest.h>

NSString *IKString(id value) { return (!value || value == [NSNull null]) ? @"" : [value description]; }
NSArray *IKArray(id value) { return [value isKindOfClass:[NSArray class]] ? value : @[]; }
NSDictionary *IKDictionary(id value) { return [value isKindOfClass:[NSDictionary class]] ? value : @{}; }
NSString *IKDataDirectory(void) {
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Ikisaku"];
    [[NSFileManager defaultManager] createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:NULL];
    return path;
}
NSString *IKStatus(NSString *s) {
    return @{@"ONGOING":@"En publicación",@"COMPLETED":@"Completado",@"PUBLISHING_FINISHED":@"Finalizado",@"ON_HIATUS":@"En pausa",@"CANCELLED":@"Cancelado",@"LICENSED":@"Licenciado"}[s ?: @""] ?: @"Estado desconocido";
}
NSString *IKDate(id timestamp) {
    double t = [IKString(timestamp) doubleValue]; if (t > 100000000000) t /= 1000;
    if (t <= 0) return @"";
    NSDate *d = [NSDate dateWithTimeIntervalSince1970:t];
    NSDateFormatter *f = [NSDateFormatter new]; f.locale = [NSLocale localeWithLocaleIdentifier:@"es_AR"]; f.dateFormat = @"d MMM yyyy";
    return [f stringFromDate:d];
}
NSString *IKCanonicalURL(NSString *raw) {
    NSString *value=[IKString(raw)stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(!value.length)return @"";
    NSURLComponents *components=[NSURLComponents componentsWithString:value];
    if(components.host.length){components.host=components.host.lowercaseString;components.fragment=nil;if(components.path.length>1)while([components.path hasSuffix:@"/"])components.path=[components.path substringToIndex:components.path.length-1];return components.string ?: value;}
    while(value.length>1&&[value hasSuffix:@"/"])value=[value substringToIndex:value.length-1];return value;
}
NSNumber *IKStableID(NSString *identity) {
    NSData *data=[(identity ?: @"")dataUsingEncoding:NSUTF8StringEncoding];unsigned char digest[CC_SHA256_DIGEST_LENGTH]={0};CC_SHA256(data.bytes,(CC_LONG)data.length,digest);uint64_t value=0;for(int i=0;i<7;i++)value=(value<<8)|digest[i];value&=0x000FFFFFFFFFFFFFULL;return @(value?:1);
}
NSString *IKBridgeMediaPath(NSString *value) {
    NSString *raw=IKString(value);if(!raw.length)return @"";
    if([raw hasPrefix:@"/api/v1/bridge/media/"])return raw;
    if([raw hasPrefix:@"https://"]||[raw hasPrefix:@"http://"])return raw;
    return [@"/api/v1/bridge/media/" stringByAppendingString:raw];
}
NSDictionary *IKBridgeManga(NSDictionary *raw,NSDictionary *source) {
    NSString *sourceID=IKString(raw[@"sourceId"]?:source[@"sourceId"]);NSArray *urls=@[IKString(raw[@"url"]),IKString(raw[@"realUrl"])];NSString *canonical=IKCanonicalURL(IKString(raw[@"realUrl"]?:raw[@"url"]));NSNumber *mid=[[IKStore shared]mangaIdentityForSource:sourceID urls:urls];
    NSMutableDictionary *m=[@{@"id":mid,@"sourceId":sourceID,@"source":source[@"id"]?:sourceID,@"sourceName":IKString(source[@"name"]),@"sourceLang":IKString(source[@"lang"]),@"sourceInfo":source?:@{},@"url":IKString(raw[@"url"]),@"realUrl":IKString(raw[@"realUrl"]),@"title":IKString(raw[@"title"]),@"cover":IKBridgeMediaPath(IKString(raw[@"thumbnailUrl"])),@"thumbnailUrl":@"",@"author":IKString(raw[@"author"]),@"artist":IKString(raw[@"artist"]),@"description":IKString(raw[@"description"]),@"genre":IKArray(raw[@"genre"]),@"status":IKString(raw[@"status"]),@"canonicalURL":canonical} mutableCopy];
    return m;
}
static NSString *IKPreferredBridgeURL(NSArray *urls) {
    NSString *relative=@"";for(NSString *url in urls){NSString *canonical=IKCanonicalURL(url);if(!canonical.length)continue;if([canonical hasPrefix:@"http://"]||[canonical hasPrefix:@"https://"])return canonical;if(!relative.length)relative=canonical;}return relative;
}
NSDictionary *IKBridgeChapter(NSDictionary *raw,NSDictionary *manga,NSDictionary *knownChapterIDs) {
    NSString *sourceID=IKString(manga[@"sourceId"]);NSArray *urls=@[IKString(raw[@"url"]),IKString(raw[@"realUrl"])];NSNumber *cid=nil;
    for(NSString *url in urls){NSString *canonical=IKCanonicalURL(url);if(canonical.length&&(cid=knownChapterIDs[canonical]))break;}
    if(!cid){NSString *chapterURL=IKPreferredBridgeURL(urls);cid=IKStableID([NSString stringWithFormat:@"chapter|%@|%@|%@",sourceID,IKCanonicalURL(IKString(manga[@"realUrl"]?:manga[@"url"])),chapterURL]);}
    return @{@"id":cid,@"sourceId":sourceID,@"mangaId":manga[@"id"]?:@0,@"mangaUrl":IKString(manga[@"realUrl"]?:manga[@"url"]),@"url":IKString(raw[@"url"]),@"realUrl":IKString(raw[@"realUrl"]),@"name":IKString(raw[@"name"]),@"uploadDate":raw[@"uploadDate"]?:@0,@"chapterNumber":raw[@"chapterNumber"]?:@(-1),@"scanlator":IKString(raw[@"scanlator"]),@"sourceOrder":raw[@"id"]?:@0};
}
void IKChanged(void) { [[NSNotificationCenter defaultCenter] postNotificationName:@"IKChanged" object:nil]; }
