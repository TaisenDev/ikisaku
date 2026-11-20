#pragma once
#import "IKTypes.h"

@interface IKAPI : NSObject
+ (instancetype)shared;
@property (strong) NSURLSession *session;
@property (strong) NSURLSession *imageSession;
- (NSString *)baseURL;
- (NSString *)token;
- (NSURLRequest *)request:(NSString *)path;
- (NSURLRequest *)imageRequest:(NSString *)path;
- (NSURL *)directImageURLForPath:(NSString *)path;
- (NSString *)directImageRefererForPath:(NSString *)path;
- (NSString *)imageCacheKeyForPath:(NSString *)path;
- (NSURLSessionDataTask *)get:(NSString *)path completion:(IKReply)reply;
- (NSURLSessionDataTask *)post:(NSString *)path body:(NSDictionary *)body completion:(IKReply)reply;
- (NSURLSessionDataTask *)graphql:(NSString *)query variables:(NSDictionary *)variables completion:(IKReply)reply;
- (NSURLSessionDataTask *)download:(NSString *)path completion:(IKBinaryReply)reply;
- (NSURLSessionDataTask *)fetchManga:(NSDictionary *)manga details:(BOOL)details chapters:(BOOL)chapters completion:(IKReply)reply;
- (NSURLSessionDataTask *)fetchPages:(NSDictionary *)chapter manga:(NSDictionary *)manga completion:(IKArrayReply)reply;
@end
