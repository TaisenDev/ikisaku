#import "IKAPI.h"
#import "IKManga.h"
#import "IKStore.h"
#import <CommonCrypto/CommonDigest.h>

@implementation IKAPI
+ (instancetype)shared { static IKAPI *s; static dispatch_once_t once; dispatch_once(&once, ^{ s=[self new]; NSURLSessionConfiguration *cfg=[NSURLSessionConfiguration defaultSessionConfiguration]; cfg.timeoutIntervalForRequest=45; cfg.timeoutIntervalForResource=90; cfg.HTTPMaximumConnectionsPerHost=4; cfg.URLCache=[[NSURLCache alloc] initWithMemoryCapacity:2*1024*1024 diskCapacity:16*1024*1024 diskPath:@"IkisakuHTTP"]; s.session=[NSURLSession sessionWithConfiguration:cfg]; NSURLSessionConfiguration *images=[NSURLSessionConfiguration ephemeralSessionConfiguration]; images.timeoutIntervalForRequest=45; images.timeoutIntervalForResource=90; images.HTTPMaximumConnectionsPerHost=4; images.HTTPCookieStorage=nil; images.URLCredentialStorage=nil; images.URLCache=[[NSURLCache alloc] initWithMemoryCapacity:2*1024*1024 diskCapacity:24*1024*1024 diskPath:@"IkisakuImagesHTTP"]; s.imageSession=[NSURLSession sessionWithConfiguration:images]; }); return s; }
- (NSString *)baseURL { NSUserDefaults *defaults=[NSUserDefaults standardUserDefaults];NSString *s=[defaults stringForKey:@"bridgeURL"] ?: @"";NSURLComponents *components=[NSURLComponents componentsWithString:s];if([components.scheme.lowercaseString isEqual:@"http"]&&components.host.length){components.scheme=@"https";NSString *secure=components.string;if(secure.length){s=secure;[defaults setObject:s forKey:@"bridgeURL"];[defaults synchronize];}}while([s hasSuffix:@"/"])s=[s substringToIndex:s.length-1];return s; }
- (NSString *)token { return [[NSUserDefaults standardUserDefaults] stringForKey:@"bridgeToken"] ?: @""; }
- (NSURLRequest *)request:(NSString *)path {
    if(![self baseURL].length)return nil;
    NSString *baseString=[self baseURL];
    NSURL *base=[NSURL URLWithString:baseString];
    NSURL *baseDirectory=[NSURL URLWithString:[baseString stringByAppendingString:@"/"]];
    NSURL *u;
    if([path hasPrefix:@"/"])u=[NSURL URLWithString:[baseString stringByAppendingString:path]];
    else u=[[NSURL URLWithString:path relativeToURL:baseDirectory] absoluteURL];
    if(!u)return nil;
    // Credentials never accompany an arbitrary external URL.
    NSInteger uPort=u.port?u.port.integerValue:([u.scheme.lowercaseString isEqual:@"https"]?443:80),basePort=base.port?base.port.integerValue:([base.scheme.lowercaseString isEqual:@"https"]?443:80);
    if(![u.scheme.lowercaseString isEqual:base.scheme.lowercaseString] || ![u.host.lowercaseString isEqual:base.host.lowercaseString] || uPort!=basePort || u.user.length || u.password.length)return nil;
    NSMutableURLRequest *r=[NSMutableURLRequest requestWithURL:u]; [r setValue:[@"Bearer " stringByAppendingString:[self token]] forHTTPHeaderField:@"Authorization"]; return r;
}
- (NSURLRequest *)imageRequest:(NSString *)path {
    NSURLRequest *bridge=[self request:path];
    if(bridge){NSMutableURLRequest *r=[bridge mutableCopy];[r setValue:@"image/jpeg,image/png,image/gif,image/*;q=0.8,*/*;q=0.5" forHTTPHeaderField:@"Accept"];r.cachePolicy=NSURLRequestUseProtocolCachePolicy;r.HTTPShouldHandleCookies=NO;return r;}
    NSString *raw=IKString(path);if(!([raw hasPrefix:@"https://"]||[raw hasPrefix:@"http://"]))return nil;
    NSURLComponents *c=[NSURLComponents componentsWithString:raw];
    if(!c.host.length||c.user.length||c.password.length||![c.scheme.lowercaseString isEqual:@"https"])return nil;
    c.host=c.host.lowercaseString;c.fragment=nil;NSURL *u=c.URL;if(!u)return nil;
    NSURLComponents *base=[NSURLComponents componentsWithString:[self baseURL]];
    NSInteger defaultPort=[c.scheme.lowercaseString isEqual:@"https"]?443:80;
    NSInteger requestPort=c.port?c.port.integerValue:defaultPort,basePort=base.port?base.port.integerValue:([base.scheme.lowercaseString isEqual:@"https"]?443:80);
    if([c.host isEqual:base.host.lowercaseString]&&requestPort==basePort)return nil;
    NSMutableURLRequest *r=[NSMutableURLRequest requestWithURL:u cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:12];
    [r setValue:@"image/jpeg,image/png,image/gif,image/*;q=0.8,*/*;q=0.5" forHTTPHeaderField:@"Accept"];r.HTTPShouldHandleCookies=NO;return r;
}
- (NSURL *)directImageURLForPath:(NSString *)path {
    NSURLRequest *bridge=[self request:path];if(!bridge)return nil;
    NSURLComponents *media=[NSURLComponents componentsWithURL:bridge.URL resolvingAgainstBaseURL:NO];
    if(![media.path hasPrefix:@"/api/v1/bridge/media/"])return nil;
    NSString *handle=media.path.lastPathComponent;NSArray *pieces=[handle componentsSeparatedByString:@"."];if(pieces.count!=2)return nil;
    NSString *encoded=[pieces[0] stringByReplacingOccurrencesOfString:@"-" withString:@"+"];encoded=[encoded stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while(encoded.length%4)encoded=[encoded stringByAppendingString:@"="];
    NSData *payloadData=[[NSData alloc]initWithBase64EncodedString:encoded options:0];if(!payloadData)return nil;
    NSString *payload=[[NSString alloc]initWithData:payloadData encoding:NSUTF8StringEncoding];NSArray *fields=[payload componentsSeparatedByString:@"\n"];if(fields.count!=5||![fields[0] length]||[fields[4] length]==0)return nil;
    NSString *image=fields[4];
    NSString *urlEncoded=[image stringByReplacingOccurrencesOfString:@"-" withString:@"+"];urlEncoded=[urlEncoded stringByReplacingOccurrencesOfString:@"_" withString:@"/"];while(urlEncoded.length%4)urlEncoded=[urlEncoded stringByAppendingString:@"="];
    NSData *urlData=[[NSData alloc]initWithBase64EncodedString:urlEncoded options:0];NSString *value=urlData?[[NSString alloc]initWithData:urlData encoding:NSUTF8StringEncoding]:nil;
    NSURLComponents *candidate=value.length?[NSURLComponents componentsWithString:value]:nil;
    if(!candidate.host.length||candidate.user.length||candidate.password.length||![candidate.scheme.lowercaseString isEqual:@"https"])return nil;
    NSURLComponents *base=[NSURLComponents componentsWithString:[self baseURL]];NSInteger defaultPort=443;NSInteger candidatePort=candidate.port?candidate.port.integerValue:defaultPort,basePort=base.port?base.port.integerValue:([base.scheme.lowercaseString isEqual:@"https"]?443:80);
    if([candidate.host.lowercaseString isEqual:base.host.lowercaseString]&&candidatePort==basePort)return nil;
    candidate.host=candidate.host.lowercaseString;candidate.fragment=nil;return candidate.URL;
}
- (NSString *)directImageRefererForPath:(NSString *)path {
    NSURLRequest *bridge=[self request:path];if(!bridge)return nil;
    NSURLComponents *media=[NSURLComponents componentsWithURL:bridge.URL resolvingAgainstBaseURL:NO];
    if(![media.path hasPrefix:@"/api/v1/bridge/media/"])return nil;
    NSArray *pieces=[media.path.lastPathComponent componentsSeparatedByString:@"."];if(pieces.count!=2)return nil;
    NSString *encoded=[pieces[0] stringByReplacingOccurrencesOfString:@"-" withString:@"+"];encoded=[encoded stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while(encoded.length%4)encoded=[encoded stringByAppendingString:@"="];
    NSData *payloadData=[[NSData alloc]initWithBase64EncodedString:encoded options:0];NSString *payload=payloadData?[[NSString alloc]initWithData:payloadData encoding:NSUTF8StringEncoding]:nil;
    NSArray *fields=[payload componentsSeparatedByString:@"\n"];if(fields.count!=5||![fields[3] length])return nil;
    NSString *urlEncoded=[fields[3] stringByReplacingOccurrencesOfString:@"-" withString:@"+"];urlEncoded=[urlEncoded stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while(urlEncoded.length%4)urlEncoded=[urlEncoded stringByAppendingString:@"="];
    NSData *urlData=[[NSData alloc]initWithBase64EncodedString:urlEncoded options:0];NSString *value=urlData?[[NSString alloc]initWithData:urlData encoding:NSUTF8StringEncoding]:nil;
    NSURLComponents *candidate=value.length?[NSURLComponents componentsWithString:value]:nil;
    if(!candidate.host.length||candidate.user.length||candidate.password.length||![candidate.scheme.lowercaseString isEqual:@"https"])return nil;
    candidate.query=nil;candidate.fragment=nil;candidate.path=@"/";return candidate.string;
}
- (NSString *)imageCacheKeyForPath:(NSString *)path {
    NSString *identity=IKString(path);NSURL *direct=[self directImageURLForPath:path];if(direct)identity=direct.absoluteString;
    else {
        NSURLRequest *bridge=[self request:path];NSURLComponents *media=bridge?[NSURLComponents componentsWithURL:bridge.URL resolvingAgainstBaseURL:NO]:nil;
        if([media.path hasPrefix:@"/api/v1/bridge/media/"]){NSArray *pieces=[media.path.lastPathComponent componentsSeparatedByString:@"."];if(pieces.count==2){NSString *encoded=[pieces[0] stringByReplacingOccurrencesOfString:@"-" withString:@"+"];encoded=[encoded stringByReplacingOccurrencesOfString:@"_" withString:@"/"];while(encoded.length%4)encoded=[encoded stringByAppendingString:@"="];NSData *payloadData=[[NSData alloc]initWithBase64EncodedString:encoded options:0];NSString *payload=payloadData?[[NSString alloc]initWithData:payloadData encoding:NSUTF8StringEncoding]:nil;NSArray *fields=[payload componentsSeparatedByString:@"\n"];if(fields.count==5)identity=[NSString stringWithFormat:@"%@|%@|%@",fields[0],fields[3],fields[4]];}}
    }
    NSData *data=[identity dataUsingEncoding:NSUTF8StringEncoding];unsigned char digest[CC_SHA256_DIGEST_LENGTH]={0};CC_SHA256(data.bytes,(CC_LONG)data.length,digest);NSMutableString *key=[NSMutableString stringWithString:@"ik-image-"];for(NSUInteger i=0;i<CC_SHA256_DIGEST_LENGTH;i++)[key appendFormat:@"%02x",digest[i]];return key;
}
- (NSURLSessionDataTask *)send:(NSString *)path body:(NSDictionary *)body completion:(IKReply)reply {
    NSMutableURLRequest *r=[[self request:path] mutableCopy];
    if(!r) { if(reply) reply(nil,[NSError errorWithDomain:@"Ikisaku" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Configura tu bridge en Más → Conexión del bridge."}]); return nil; }
    if(body) { r.HTTPMethod=@"POST"; r.HTTPBody=[NSJSONSerialization dataWithJSONObject:body options:0 error:NULL]; [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"]; }
    NSURLSessionDataTask *task=[self.session dataTaskWithRequest:r completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        NSDictionary *json=data ? IKDictionary([NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:NULL]) : nil;
        NSInteger code=[(NSHTTPURLResponse *)response statusCode];
        if(!error && (code<200 || code>=300 || !json.count)) error=[NSError errorWithDomain:@"Ikisaku" code:code userInfo:@{NSLocalizedDescriptionKey:json[@"error"] ?: @"Respuesta inválida del bridge."}];
        if(error && [error.domain isEqual:NSURLErrorDomain] && error.code!=NSURLErrorCancelled) error=[NSError errorWithDomain:@"Ikisaku" code:error.code userInfo:@{NSLocalizedDescriptionKey:@"No se pudo conectar con el bridge. Comprueba la conexión y su dirección en Más → Conexión del bridge."}];
        dispatch_async(dispatch_get_main_queue(),^{ if(reply) reply(json,error); });
    }]; [task resume]; return task;
}
- (NSURLSessionDataTask *)get:(NSString *)path completion:(IKReply)reply { return [self send:path body:nil completion:reply]; }
- (NSURLSessionDataTask *)post:(NSString *)path body:(NSDictionary *)body completion:(IKReply)reply { return [self send:path body:body ?: @{} completion:reply]; }
- (NSURLSessionDataTask *)graphql:(NSString *)query variables:(NSDictionary *)variables completion:(IKReply)reply {
    return [self post:@"/api/graphql" body:@{@"query":query ?: @"", @"variables":variables ?: @{}} completion:^(NSDictionary *response,NSError *error){
        if(error){if(reply)reply(nil,error);return;}
        NSArray *errors=IKArray(response[@"errors"]);
        if(errors.count){NSString *message=IKString(IKDictionary(errors.firstObject)[@"message"]);NSRange stack=[message rangeOfString:@"\n"];if(stack.location!=NSNotFound)message=[[message substringToIndex:stack.location]stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(!message.length)message=@"La extensión no pudo completar la consulta.";if(reply)reply(nil,[NSError errorWithDomain:@"Ikisaku.GraphQL" code:2 userInfo:@{NSLocalizedDescriptionKey:message}]);return;}
        NSDictionary *data=IKDictionary(response[@"data"]);if(!data.count){if(reply)reply(nil,[NSError errorWithDomain:@"Ikisaku.GraphQL" code:3 userInfo:@{NSLocalizedDescriptionKey:@"El bridge devolvió una respuesta GraphQL vacía."}]);return;}
        if(reply)reply(data,nil);
    }];
}
- (NSURLSessionDataTask *)download:(NSString *)path completion:(IKBinaryReply)reply {
    NSMutableURLRequest *request=[[self request:path] mutableCopy];
    if(!request){if(reply)reply(nil,[NSError errorWithDomain:@"Ikisaku" code:1 userInfo:@{NSLocalizedDescriptionKey:@"La ruta de descarga no pertenece al bridge configurado."}]);return nil;}
    request.cachePolicy=NSURLRequestReloadIgnoringLocalCacheData;[request setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];
    NSURLSessionDataTask *task=[self.session dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        NSInteger code=[(NSHTTPURLResponse *)response statusCode];
        if(!error&&(code<200||code>=300)){NSString *message=@"No se pudo instalar la extensión seleccionada.";NSDictionary *json=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;if([json isKindOfClass:[NSDictionary class]]&&[json[@"error"]isKindOfClass:[NSString class]])message=json[@"error"];error=[NSError errorWithDomain:@"Ikisaku.Install" code:code userInfo:@{NSLocalizedDescriptionKey:message}];}
        dispatch_async(dispatch_get_main_queue(),^{if(reply)reply(error?nil:data,error);});
    }];[task resume];return task;
}
- (NSURLSessionDataTask *)fetchManga:(NSDictionary *)manga details:(BOOL)details chapters:(BOOL)chapters completion:(IKReply)reply {
    NSString *query=@"mutation($input: BridgeMangaInput!) { bridgeFetchMangaAndChapters(input: $input) { manga { id sourceId url realUrl title thumbnailUrl author artist description genre status } chapters { id url realUrl name uploadDate chapterNumber scanlator } } }";
    NSDictionary *input=@{@"source":IKString(manga[@"sourceId"]),@"url":IKString(manga[@"realUrl"]?:manga[@"url"]),@"title":IKString(manga[@"title"]),@"author":IKString(manga[@"author"]),@"artist":IKString(manga[@"artist"]),@"description":IKString(manga[@"description"]),@"fetchManga":@(details),@"fetchChapters":@(chapters)};
    return [self graphql:query variables:@{@"input":input} completion:^(NSDictionary *data,NSError *error){
        if(error){if(reply)reply(nil,error);return;}NSDictionary *result=IKDictionary(data[@"bridgeFetchMangaAndChapters"]);NSDictionary *source=IKDictionary(manga[@"sourceInfo"]);if(!source.count)for(NSDictionary *candidate in [[IKStore shared]installedSources])if([IKString(candidate[@"sourceId"])isEqual:IKString(manga[@"sourceId"])]){source=candidate;break;}NSDictionary *rawManga=IKDictionary(result[@"manga"]);NSDictionary *normalized=details?IKBridgeManga(rawManga,source):manga;NSDictionary *knownChapterIDs=[[IKStore shared]chapterIdentityMapForManga:normalized[@"id"]];NSMutableArray *normalizedChapters=[NSMutableArray new];for(NSDictionary *item in IKArray(result[@"chapters"]))[normalizedChapters addObject:IKBridgeChapter(item,normalized,knownChapterIDs)];if(reply)reply(@{@"manga":normalized,@"chapters":normalizedChapters},nil);
    }];
}
- (NSURLSessionDataTask *)fetchPages:(NSDictionary *)chapter manga:(NSDictionary *)manga completion:(IKArrayReply)reply {
    NSString *query=@"mutation($input: BridgePagesInput!) { bridgeFetchChapterPages(input: $input) { pages } }";
    NSDictionary *input=@{@"source":IKString(manga[@"sourceId"]),@"mangaUrl":IKString(manga[@"realUrl"]?:manga[@"url"]),@"chapterUrl":IKString(chapter[@"realUrl"]?:chapter[@"url"]),@"chapterName":IKString(chapter[@"name"]),@"chapterNumber":chapter[@"chapterNumber"]?:@(-1),@"scanlator":IKString(chapter[@"scanlator"])};
    return [self graphql:query variables:@{@"input":input} completion:^(NSDictionary *data,NSError *error){if(error){if(reply)reply(nil,error);return;}NSDictionary *result=IKDictionary(data[@"bridgeFetchChapterPages"]);if(reply)reply(IKArray(result[@"pages"]),nil);}];
}
@end
