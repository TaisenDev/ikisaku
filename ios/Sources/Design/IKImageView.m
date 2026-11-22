#import "IKImageView.h"
#import "IKAPI.h"
#import "IKTheme.h"
#import <ImageIO/ImageIO.h>
#import <math.h>
#import "src/webp/decode.h"

static NSMutableDictionary *IKDirectImageHostFailures(void) { static NSMutableDictionary *hosts;static dispatch_once_t once;dispatch_once(&once,^{hosts=[NSMutableDictionary new];});return hosts; }
static BOOL IKDirectImageHostIsBlocked(NSString *host) { if(!host.length)return NO;@synchronized(IKDirectImageHostFailures()){NSDate *until=IKDirectImageHostFailures()[host.lowercaseString];if(!until)return NO;if([until timeIntervalSinceNow]>0)return YES;[IKDirectImageHostFailures()removeObjectForKey:host.lowercaseString];return NO;} }
static void IKBlockDirectImageHost(NSString *host) { if(!host.length)return;@synchronized(IKDirectImageHostFailures()){IKDirectImageHostFailures()[host.lowercaseString]=[NSDate dateWithTimeIntervalSinceNow:600];} }

@interface IKCachedImage : NSObject
@property(strong)UIImage *image;
@property(strong)NSDate *expires;
@end
@implementation IKCachedImage @end

@interface IKImageView ()
@property(copy)NSString *imageKey;
+ (NSCache *)cache;
@end
@interface IKImageWaiter : NSObject
@property(weak)IKImageView *view;
@property(copy)NSString *path;
@end
@implementation IKImageWaiter @end
@interface IKImagePending : NSObject
@property(strong)NSURLSessionDataTask *task;
@property(strong)NSOperation *decodeOperation;
@property(strong)NSMutableArray *waiters;
@property(copy)NSString *key;
@property(copy)NSString *path;
@property(strong)NSURLRequest *fallback;
@property(assign)NSUInteger maxPixels;
@end
@implementation IKImagePending @end

static NSCache *imageCache;
static NSMutableDictionary *imageLoads;
static NSMutableDictionary *IKImageLoads(void) {static dispatch_once_t once;dispatch_once(&once,^{imageLoads=[NSMutableDictionary new];});return imageLoads;}

static NSOperationQueue *IKImageDecoder(void) {
    static NSOperationQueue *queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = [NSOperationQueue new];
        queue.name = @"com.taisen.ikisaku.image-decoder";
        queue.maxConcurrentOperationCount = 2;
    });
    return queue;
}
static NSUInteger IKImageMaximumDimension(int width,int height,NSUInteger requested) {
    if(width<=0||height<=0)return MAX((NSUInteger)96,MIN((NSUInteger)4096,requested?:512));
    NSUInteger target=MAX((NSUInteger)96,MIN((NSUInteger)4096,requested?:512));double longest=MAX(width,height),shortest=MIN(width,height),aspect=longest/shortest,scale=MIN(1.0,(double)target/longest);
    if(aspect>=2.6){double tallLimit=MIN(8192.0,(double)target*aspect);scale=MIN(1.0,tallLimit/longest);double area=(double)width*(double)height;if(area>6000000.0)scale=MIN(scale,sqrt(6000000.0/area));}
    return MAX((NSUInteger)1,(NSUInteger)(longest*scale));
}
static void IKReleaseWebPImageData(void *info,const void *data,size_t size) { WebPFree((void *)data); }
static UIImage *IKDecodeImage(NSData *data,NSUInteger maxPixels,NSUInteger *costOut) {
    if(!data.length)return nil;CGImageSourceRef source=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);CGImageRef cg=NULL;
    if(source){NSDictionary *properties=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source,0,NULL));int width=[properties[(id)kCGImagePropertyPixelWidth]intValue],height=[properties[(id)kCGImagePropertyPixelHeight]intValue];NSUInteger dimension=IKImageMaximumDimension(width,height,maxPixels);NSDictionary *options=@{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(id)kCGImageSourceThumbnailMaxPixelSize:@(dimension),(id)kCGImageSourceCreateThumbnailWithTransform:@YES,(id)kCGImageSourceShouldCacheImmediately:@YES};cg=CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)options);CFRelease(source);}
    if(cg){UIImage *image=[UIImage imageWithCGImage:cg];if(costOut)*costOut=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);CGImageRelease(cg);return image;}
    // iOS 8 ImageIO does not decode WebP. Decode it locally and scale before
    // allocating the output buffer so reader pages don't retain full-size images.
    WebPDecoderConfig config;if(!WebPInitDecoderConfig(&config))return nil;
    if(WebPGetFeatures(data.bytes,data.length,&config.input)!=VP8_STATUS_OK)return nil;
    int width=config.input.width,height=config.input.height;if(width<=0||height<=0||width>20000||height>20000||(uint64_t)width*(uint64_t)height>200000000ULL)return nil;
    NSUInteger limit=IKImageMaximumDimension(width,height,maxPixels);double scale=MIN(1.0,(double)limit/(double)MAX(width,height));
    int outWidth=MAX(1,(int)(width*scale)),outHeight=MAX(1,(int)(height*scale));
    config.output.colorspace=MODE_RGBA;config.options.use_scaling=1;config.options.scaled_width=outWidth;config.options.scaled_height=outHeight;config.options.use_threads=0;config.options.no_fancy_upsampling=1;
    if(WebPDecode(data.bytes,data.length,&config)!=VP8_STATUS_OK){WebPFreeDecBuffer(&config.output);return nil;}
    uint8_t *pixels=config.output.u.RGBA.rgba;int decodedWidth=config.output.width,decodedHeight=config.output.height;int rowBytes=config.output.u.RGBA.stride;size_t byteCount=(size_t)rowBytes*(size_t)decodedHeight;
    if(!pixels||!byteCount||byteCount>64*1024*1024){WebPFreeDecBuffer(&config.output);return nil;}
    CGDataProviderRef provider=CGDataProviderCreateWithData(NULL,pixels,byteCount,IKReleaseWebPImageData);if(!provider){WebPFreeDecBuffer(&config.output);return nil;}config.output.is_external_memory=1;WebPFreeDecBuffer(&config.output);CGColorSpaceRef colorSpace=CGColorSpaceCreateDeviceRGB();
    CGImageRef webpImage=provider&&colorSpace?CGImageCreate((size_t)decodedWidth,(size_t)decodedHeight,8,32,(size_t)rowBytes,colorSpace,kCGBitmapByteOrder32Big|kCGImageAlphaLast,provider,NULL,false,kCGRenderingIntentDefault):NULL;
    if(provider)CGDataProviderRelease(provider);if(colorSpace)CGColorSpaceRelease(colorSpace);if(!webpImage)return nil;
    UIImage *image=[UIImage imageWithCGImage:webpImage];if(costOut)*costOut=CGImageGetBytesPerRow(webpImage)*CGImageGetHeight(webpImage);CGImageRelease(webpImage);return image;
}
static void IKFinishImageLoad(NSString *key,IKImagePending *pending,UIImage *image,NSUInteger cost) {
    if(IKImageLoads()[key]!=pending)return;[IKImageLoads()removeObjectForKey:key];
    if(image){IKCachedImage *entry=[IKCachedImage new];entry.image=image;entry.expires=[NSDate dateWithTimeIntervalSinceNow:300];[[IKImageView cache]setObject:entry forKey:key cost:cost];}
    for(IKImageWaiter *waiter in pending.waiters){IKImageView *view=waiter.view;if(!view||![view.representedPath isEqual:waiter.path])continue;view.task=nil;if(image){view.image=image;if(view.didLoad)view.didLoad(image);}else if(view.didFail)view.didFail();}
}
static void IKStartImageRequest(NSString *key, IKImagePending *pending, NSURLRequest *request, BOOL allowProxyFallback);

static void IKScheduleImageDecode(NSString *key, IKImagePending *pending, NSData *data, BOOL allowProxyFallback) {
    if (IKImageLoads()[key] != pending) return;
    NSUInteger maxPixels = pending.maxPixels;
    NSBlockOperation *operation = [NSBlockOperation new];
    __weak NSBlockOperation *weakOperation = operation;
    [operation addExecutionBlock:^{
        if (weakOperation.isCancelled) return;
        NSUInteger cost = 0;
        UIImage *image = IKDecodeImage(data, maxPixels, &cost);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (IKImageLoads()[key] != pending) return;
            pending.decodeOperation = nil;
            if (!image && allowProxyFallback && pending.fallback) {
                IKStartImageRequest(key, pending, pending.fallback, NO);
            } else {
                IKFinishImageLoad(key, pending, image, cost);
            }
        });
    }];
    pending.decodeOperation = operation;
    [IKImageDecoder() addOperation:operation];
}

static void IKStartImageRequest(NSString *key,IKImagePending *pending,NSURLRequest *request,BOOL allowProxyFallback) {
    if(IKImageLoads()[key]!=pending||!request)return;IKAPI *api=[IKAPI shared];
    pending.task=[api.imageSession dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        NSInteger status=[(NSHTTPURLResponse *)response statusCode];
        if(allowProxyFallback&&status==403)IKBlockDirectImageHost(request.URL.host);
        if((error||status!=200||!data.length)&&allowProxyFallback&&(!error||error.code!=NSURLErrorCancelled)){
            dispatch_async(dispatch_get_main_queue(),^{if(IKImageLoads()[key]==pending&&pending.fallback)IKStartImageRequest(key,pending,pending.fallback,NO);});return;
        }
        if(error||status!=200||!data.length){dispatch_async(dispatch_get_main_queue(),^{IKFinishImageLoad(key,pending,nil,0);});return;}
        dispatch_async(dispatch_get_main_queue(), ^{ IKScheduleImageDecode(key, pending, data, allowProxyFallback); });
    }];for(IKImageWaiter *waiter in pending.waiters)waiter.view.task=pending.task;[pending.task resume];
}
static void IKSubscribeImage(IKImageView *view,NSString *path,NSString *key,NSUInteger maxPixels,NSURLRequest *request,NSURLRequest *fallback) {
    IKImagePending *pending=IKImageLoads()[key];IKImageWaiter *waiter=[IKImageWaiter new];waiter.view=view;waiter.path=path;
    if(pending){[pending.waiters addObject:waiter];pending.maxPixels=MAX(pending.maxPixels,maxPixels);view.task=pending.task;return;}
    if(!request){if(view.didFail)view.didFail();return;}
    pending=[IKImagePending new];pending.key=key;pending.path=path;pending.maxPixels=maxPixels;pending.fallback=fallback;pending.waiters=[NSMutableArray new];[pending.waiters addObject:waiter];IKImageLoads()[key]=pending;view.task=nil;IKStartImageRequest(key,pending,request,fallback!=nil);
}
static void IKUnsubscribeImage(IKImageView *view,NSString *key) {
    if(!key.length)return;void(^remove)(void)=^{IKImagePending *pending=IKImageLoads()[key];if(!pending)return;NSIndexSet *matches=[pending.waiters indexesOfObjectsPassingTest:^BOOL(IKImageWaiter *w,NSUInteger i,BOOL *stop){return w.view==view||!w.view;}];if(matches.count)[pending.waiters removeObjectsAtIndexes:matches];if(!pending.waiters.count){[pending.task cancel];[pending.decodeOperation cancel];pending.decodeOperation=nil;[IKImageLoads()removeObjectForKey:key];}};
    if([NSThread isMainThread])remove();else dispatch_async(dispatch_get_main_queue(),remove);
}

@implementation IKImageView
+ (NSCache *)cache { static dispatch_once_t once; dispatch_once(&once,^{imageCache=[NSCache new]; imageCache.totalCostLimit=16*1024*1024;}); return imageCache; }
+ (void)clearMemory { [[self cache] removeAllObjects]; }
- (void)cancel { NSString *key=self.imageKey;IKUnsubscribeImage(self,key);self.task=nil;self.imageKey=nil;self.representedPath=nil;self.didLoad=nil;self.didFail=nil; }
- (void)load:(NSString *)path {[self load:path maxPixelSize:0];}
- (void)load:(NSString *)path maxPixelSize:(NSUInteger)targetPixelSize {
    NSString *oldKey=self.imageKey;IKUnsubscribeImage(self,oldKey);self.task=nil;self.imageKey=nil;self.representedPath=path;self.backgroundColor=IKHeader();self.image=nil;if(!path.length)return;
    CGFloat needed = MAX(self.bounds.size.width, self.bounds.size.height) * [UIScreen mainScreen].scale * 2;
    NSUInteger maxPixels = (NSUInteger)MAX(96, MIN(2048, targetPixelSize ?: (NSUInteger)(needed > 0 ? needed : 512)));
    maxPixels = ((maxPixels + 63) / 64) * 64;
    NSString *key = [NSString stringWithFormat:@"%lu:%@", (unsigned long)maxPixels, [[IKAPI shared] imageCacheKeyForPath:path]];
    self.imageKey=key;IKCachedImage *cached=[[[self class]cache]objectForKey:key];
    if(cached&&[cached.expires timeIntervalSinceNow]>0){self.image=cached.image;if(self.didLoad)self.didLoad(cached.image);return;}if(cached)[[[self class]cache]removeObjectForKey:key];
    NSURLRequest *proxy=[[IKAPI shared]imageRequest:path];NSURL *direct=[[IKAPI shared]directImageURLForPath:path];BOOL tryDirect=direct&&!IKDirectImageHostIsBlocked(direct.host);NSURLRequest *request=proxy;
    if(tryDirect){NSMutableURLRequest *directRequest=[NSMutableURLRequest requestWithURL:direct cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:12];[directRequest setValue:@"image/jpeg,image/png,image/gif,image/*;q=0.8,*/*;q=0.5" forHTTPHeaderField:@"Accept"];NSString *referer=[[IKAPI shared]directImageRefererForPath:path];if(referer.length)[directRequest setValue:referer forHTTPHeaderField:@"Referer"];directRequest.HTTPShouldHandleCookies=NO;request=directRequest;}
    if(!request){if(self.didFail)self.didFail();return;}
    IKSubscribeImage(self,path,key,maxPixels,request,tryDirect?proxy:nil);
}
@end
