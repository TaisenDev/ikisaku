#pragma once
#import <Foundation/Foundation.h>

typedef void (^IKReply)(NSDictionary *data, NSError *error);
typedef void (^IKBinaryReply)(NSData *data, NSError *error);
typedef void (^IKArrayReply)(NSArray *items, NSError *error);
