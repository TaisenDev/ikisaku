#pragma once
#import <Foundation/Foundation.h>

NSString *IKString(id value);
NSArray *IKArray(id value);
NSDictionary *IKDictionary(id value);
NSString *IKDataDirectory(void);
NSString *IKStatus(NSString *status);
NSString *IKDate(id timestamp);
NSString *IKCanonicalURL(NSString *url);
NSNumber *IKStableID(NSString *identity);
NSString *IKBridgeMediaPath(NSString *value);
NSDictionary *IKBridgeManga(NSDictionary *manga, NSDictionary *source);
NSDictionary *IKBridgeChapter(NSDictionary *chapter, NSDictionary *manga, NSDictionary *knownChapterIDs);
void IKChanged(void);
