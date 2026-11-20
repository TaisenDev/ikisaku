#import "IKReaderController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKImageView.h"
#import "IKEmptyView.h"


@interface IKPageSlot : UIView
@property(copy)NSString *path;
@property(strong)NSDictionary *assets;
@property(strong)NSMutableArray *tiles;
@property(strong)NSURLSessionDataTask *task;
@property(strong)UIButton *status;
@property(strong)NSTimer *loadTimer;
@property(assign)BOOL failed;
@property(assign)NSInteger number;
@property(assign)NSInteger requestVersion;
@end
@implementation IKPageSlot
- (instancetype)initWithFrame:(CGRect)f {if((self=[super initWithFrame:f])){self.backgroundColor=[UIColor blackColor];self.tiles=[NSMutableArray new];self.status=[UIButton buttonWithType:UIButtonTypeSystem];self.status.tintColor=IKMuted();self.status.titleLabel.font=[UIFont systemFontOfSize:13];[self addSubview:self.status];}return self;}
- (void)dealloc {[self.task cancel];[self.loadTimer invalidate];for(IKImageView*v in self.tiles)[v cancel];}
@end

@interface IKReaderController ()
@property(strong)NSDictionary *manga;
@property(strong)NSArray *chapters;
@property(assign)NSInteger chapterIndex;
@property(strong)UIScrollView *scroll;
@property(strong)UIView *canvas;
@property(strong)NSMutableArray *slots;
@property(strong)UIView *tools;
@property(strong)UIButton *pageButton;
@property(strong)UISlider *slider;
@property(strong)UIButton *previous;
@property(strong)UIButton *next;
@property(strong)IKEmptyView *empty;
@property(strong)NSURLSessionDataTask *chapterTask;
@property(strong)NSTimer *saveTimer;
@property(assign)NSInteger pageIndex;
@property(assign)NSInteger generation;
@property(assign)BOOL paged;
@property(assign)BOOL rtl;
@property(assign)BOOL chrome;
@property(assign)BOOL layingOut;
@property(assign)BOOL checkingVisible;
@property(assign)BOOL pageReady;
@property(assign)CGFloat oldWidth;
@property(assign)CGFloat oldHeight;
@property(assign)BOOL forceRefresh;
@property(assign)BOOL previousIdleTimerState;
@end
@implementation IKReaderController
- (instancetype)initManga:(NSDictionary*)m chapters:(NSArray*)c index:(NSInteger)i {if((self=[super init])){self.manga=m;self.chapters=c;self.chapterIndex=i;self.hidesBottomBarWhenPushed=YES;self.chrome=YES;self.paged=[[NSUserDefaults standardUserDefaults]integerForKey:@"readerMode"]==1;self.rtl=[[NSUserDefaults standardUserDefaults]boolForKey:@"readerRTL"];}return self;}
- (NSDictionary*)chapter {return self.chapterIndex>=0&&self.chapterIndex<(NSInteger)self.chapters.count?self.chapters[self.chapterIndex]:nil;}
- (void)viewDidLoad {
    [super viewDidLoad];self.edgesForExtendedLayout=UIRectEdgeNone;self.view.backgroundColor=[UIColor blackColor];self.slots=[NSMutableArray new];
    self.scroll=[UIScrollView new];self.scroll.delegate=self;self.scroll.backgroundColor=[UIColor blackColor];self.scroll.indicatorStyle=UIScrollViewIndicatorStyleWhite;self.scroll.minimumZoomScale=1;self.scroll.maximumZoomScale=3;self.scroll.decelerationRate=UIScrollViewDecelerationRateFast;self.scroll.directionalLockEnabled=YES;self.scroll.alwaysBounceVertical=!self.paged;[self.view addSubview:self.scroll];self.canvas=[UIView new];[self.scroll addSubview:self.canvas];
    self.tools=[UIView new];self.tools.backgroundColor=IKHeader();[self.view addSubview:self.tools];
    self.pageButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.pageButton.tintColor = IKAccent();
    self.pageButton.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.pageButton.accessibilityHint = @"Toca para ir a una página concreta";
    [self.pageButton addTarget:self action:@selector(choosePage) forControlEvents:UIControlEventTouchUpInside];
    [self.tools addSubview:self.pageButton];
    self.slider=[UISlider new];self.slider.minimumValue=0;self.slider.tintColor=IKAccent();[self.slider addTarget:self action:@selector(sliderChanged) forControlEvents:UIControlEventValueChanged];[self.tools addSubview:self.slider];
    self.previous=[UIButton buttonWithType:UIButtonTypeSystem];[self.previous setTitle:@"‹ Cap. anterior" forState:UIControlStateNormal];self.previous.titleLabel.font=[UIFont systemFontOfSize:12];self.previous.tintColor=IKAccent();[self.previous addTarget:self action:@selector(previousChapter) forControlEvents:UIControlEventTouchUpInside];[self.tools addSubview:self.previous];
    self.next=[UIButton buttonWithType:UIButtonTypeSystem];[self.next setTitle:@"Cap. siguiente ›" forState:UIControlStateNormal];self.next.titleLabel.font=[UIFont systemFontOfSize:12];self.next.tintColor=IKAccent();[self.next addTarget:self action:@selector(nextChapter) forControlEvents:UIControlEventTouchUpInside];[self.tools addSubview:self.next];
    self.empty=[IKEmptyView new];[self.view addSubview:self.empty];__weak typeof(self)weak=self;self.empty.action=^{weak.forceRefresh=YES;[weak loadChapter];};
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc]initWithImage:IKIcon(@"more") style:UIBarButtonItemStylePlain target:self action:@selector(options)],[[UIBarButtonItem alloc]initWithTitle:@"Marcar" style:UIBarButtonItemStylePlain target:self action:@selector(bookmark)]];
    UITapGestureRecognizer*tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(tapped:)];UITapGestureRecognizer*doubleTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(doubleTapped:)];tap.delegate=self;doubleTap.delegate=self;doubleTap.numberOfTapsRequired=2;[tap requireGestureRecognizerToFail:doubleTap];[self.scroll addGestureRecognizer:tap];[self.scroll addGestureRecognizer:doubleTap];
    [[NSNotificationCenter defaultCenter]addObserver:self selector:@selector(saveProgress) name:UIApplicationWillResignActiveNotification object:nil];[self loadChapter];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height,bar=self.chrome?90:0;
    self.scroll.frame=CGRectMake(0,0,w,h-bar);self.tools.frame=CGRectMake(0,h-90,w,90);self.tools.hidden=!self.chrome;self.empty.frame=self.scroll.frame;
    self.previous.frame=CGRectMake(14,0,110,44);self.next.frame=CGRectMake(w-134,0,120,44);
    CGFloat centerWidth = MAX(44, w - 280);
    self.slider.frame = CGRectMake(24, 44, w - 48, 44);
    self.pageButton.frame = CGRectMake((w - centerWidth) / 2, 0, centerWidth, 44);
    if(fabs(self.oldWidth-w)>0.5||fabs(self.oldHeight-(h-bar))>0.5){self.oldWidth=w;self.oldHeight=h-bar;[self layoutPages:YES];}
}
- (void)loadChapter {
    self.paged=[[NSUserDefaults standardUserDefaults]integerForKey:@"readerMode"]==1;
    [self.saveTimer invalidate];self.saveTimer=nil;[self.chapterTask cancel];self.generation++;self.pageReady=NO;
    for(IKPageSlot*s in self.slots){[s.task cancel];[s.loadTimer invalidate];s.loadTimer=nil;for(IKImageView*v in s.tiles)[v cancel];[s removeFromSuperview];}[self.slots removeAllObjects];
    [self.scroll setZoomScale:1 animated:NO];self.canvas.frame=CGRectZero;self.scroll.contentSize=CGSizeZero;
    NSDictionary*c=[self chapter];self.title=IKString(c[@"name"]);self.previous.enabled=self.chapterIndex+1<(NSInteger)self.chapters.count;self.next.enabled=self.chapterIndex>0;
    [self.empty showTitle:@"Preparando capítulo…" message:IKString(self.manga[@"title"]) button:nil];
    [self.pageButton setTitle:@"Cargando páginas…" forState:UIControlStateNormal];
    self.pageButton.enabled = NO;
    self.slider.enabled = NO;
    [self updateBookmarkTitle];
    NSInteger resume=[c[@"lastPageRead"]integerValue];double resumeOffset=0;for(NSDictionary*local in [[IKStore shared]chapters:self.manga[@"id"]])if([local[@"id"]isEqual:c[@"id"]]){resume=[local[@"lastPageRead"]integerValue];resumeOffset=[local[@"pageOffset"]doubleValue];break;}
    NSInteger generation=self.generation;
    self.forceRefresh=NO;
    self.chapterTask=[[IKAPI shared]fetchPages:c manga:self.manga completion:^(NSArray*pages,NSError*e){if(generation!=self.generation)return;if(e){[self.empty showTitle:@"No se pudo abrir el capítulo" message:e.localizedDescription button:@"Reintentar"];return;}if(!pages.count){[self.empty showTitle:@"Este capítulo no tiene páginas" message:@"Actualiza el manga o prueba otro capítulo." button:@"Reintentar"];return;}
        for(NSUInteger i=0;i<pages.count;i++){IKPageSlot*s=[IKPageSlot new];s.path=IKBridgeMediaPath(IKString(pages[i]));s.number=i;[s.status setTitle:[NSString stringWithFormat:@"Página %lu · Preparando…",(unsigned long)i+1] forState:UIControlStateNormal];s.status.tag=i;[s.status addTarget:self action:@selector(retryPage:) forControlEvents:UIControlEventTouchUpInside];[self.canvas addSubview:s];[self.slots addObject:s];}
        NSMutableArray*updated=[self.chapters mutableCopy];NSMutableDictionary*chapter=[[self chapter]mutableCopy];chapter[@"pageCount"]=@(pages.count);updated[self.chapterIndex]=chapter;self.chapters=updated;
        self.pageIndex=MIN(MAX(0,resume),(NSInteger)pages.count-1);self.slider.maximumValue=MAX(0,(NSInteger)pages.count-1);self.empty.hidden=YES;[self layoutPages:NO];[self goToPage:self.pageIndex animated:NO];if(!self.paged&&resumeOffset>0){IKPageSlot*s=self.slots[self.pageIndex];self.scroll.contentOffset=CGPointMake(0,MIN(MAX(0,self.scroll.contentSize.height-self.scroll.bounds.size.height),s.frame.origin.y+resumeOffset*s.frame.size.height));}[self loadVisible];
    }];
}
- (void)layoutPages:(BOOL)preserve {
    if(self.layingOut||!self.slots.count||self.scroll.bounds.size.width<100)return;
    if(self.scroll.zoomScale>1.01)return;self.layingOut=YES;
    CGFloat w=self.scroll.bounds.size.width,h=self.scroll.bounds.size.height,y=0;NSInteger anchor=MIN(self.pageIndex,(NSInteger)self.slots.count-1);IKPageSlot*old=self.slots[anchor];CGFloat fraction=old.frame.size.height>0?(self.scroll.contentOffset.y-old.frame.origin.y)/old.frame.size.height:0;
    self.scroll.pagingEnabled=self.paged;self.scroll.alwaysBounceVertical=!self.paged;self.scroll.showsHorizontalScrollIndicator=NO;self.scroll.showsVerticalScrollIndicator=!self.paged;
    for(NSUInteger i=0;i<self.slots.count;i++){
        IKPageSlot*s=self.slots[i];CGFloat iw=[s.assets[@"width"]floatValue],ih=[s.assets[@"height"]floatValue];if(iw<=0){iw=800;ih=1160;}CGFloat ph=self.paged?h:w*ih/iw;
        s.frame=self.paged?CGRectMake((self.rtl?self.slots.count-1-i:i)*w,0,w,h):CGRectMake(0,y,w,ph);s.status.frame=CGRectMake(20,MAX(20,MIN(ph/2-18,h/2-18)),w-40,36);
        CGFloat scale=self.paged?MIN(w/iw,h/ih):w/iw,tx=(w-iw*scale)/2,ty=self.paged?(h-ih*scale)/2:0;
        NSArray*tiles=IKArray(s.assets[@"tiles"]);for(NSUInteger j=0;j<s.tiles.count&&j<tiles.count;j++){IKImageView*v=s.tiles[j];CGFloat th=[tiles[j][@"height"]floatValue]*scale;v.frame=CGRectMake(tx,ty,iw*scale,th);ty+=th;}
        y+=ph+(self.paged?0:4);
    }
    self.canvas.frame=CGRectMake(0,0,self.paged?w*self.slots.count:w,self.paged?h:y);self.scroll.contentSize=self.canvas.bounds.size;
    if(preserve){IKPageSlot*s=self.slots[anchor];if(self.paged)self.scroll.contentOffset=CGPointMake(s.frame.origin.x,0);else self.scroll.contentOffset=CGPointMake(0,MAX(0,MIN(y-h,s.frame.origin.y+fraction*s.frame.size.height)));}
    self.layingOut=NO;[self updateLabel];
}
- (void)configureImageView:(IKImageView*)v forSlot:(IKPageSlot*)s {
    __weak IKReaderController*weak=self;__weak IKPageSlot*slot=s;__weak IKImageView*weakView=v;
    v.didLoad=^(UIImage*image){IKReaderController*reader=weak;if(!reader||!slot)return;[slot.loadTimer invalidate];slot.loadTimer=nil;CGFloat width=image.size.width*image.scale,height=image.size.height*image.scale;if(width>0&&height>0){NSMutableDictionary*assets=[slot.assets mutableCopy];assets[@"width"]=@(width);assets[@"height"]=@(height);assets[@"tiles"]=@[@{@"path":slot.path,@"height":@(height)}];slot.assets=assets;[reader layoutPages:YES];weakView.hidden=NO;[reader loadVisible];}slot.status.hidden=YES;slot.status.enabled=NO;if(slot.number==reader.pageIndex){reader.pageReady=YES;[reader scheduleSave];}};
    v.didFail=^{IKReaderController*reader=weak;if(!reader||!slot)return;[slot.loadTimer invalidate];slot.loadTimer=nil;slot.failed=YES;slot.status.hidden=NO;slot.status.enabled=YES;[slot.status setTitle:@"No se pudo cargar · Reintentar" forState:UIControlStateNormal];};
}
- (void)prepare:(IKPageSlot*)s {
    if(s.task||s.assets||s.failed)return;
    // Suwayomi's bridge returns each page image directly from /bridge/media.
    // /bridge/page-assets belongs to the removed demo server and is not a route
    // in the installed Suwayomi backend.
    s.assets=@{@"width":@800,@"height":@1160,@"tiles":@[@{@"path":s.path,@"height":@1160}]};
    IKImageView*v=[IKImageView new];v.contentMode=UIViewContentModeScaleAspectFit;v.backgroundColor=[UIColor blackColor];v.hidden=YES;v.tag=0;[s addSubview:v];[s.tiles addObject:v];[self configureImageView:v forSlot:s];
    [s bringSubviewToFront:s.status];[self layoutPages:YES];
}
- (void)loadVisible {
    if(self.checkingVisible||self.layingOut||!self.slots.count)return;self.checkingVisible=YES;
    CGFloat z=self.scroll.zoomScale;CGRect visible=CGRectMake(self.scroll.contentOffset.x/z,self.scroll.contentOffset.y/z,self.scroll.bounds.size.width/z,self.scroll.bounds.size.height/z);CGRect nearby=CGRectInset(visible,self.paged?-visible.size.width:0,self.paged?0:-visible.size.height*0.6);
    for(IKPageSlot*s in self.slots){BOOL close=CGRectIntersectsRect(nearby,s.frame);if(close)[self prepare:s];else if(s.task){s.requestVersion++;[s.task cancel];s.task=nil;}
        BOOL longPage=self.paged&&[s.assets[@"height"]doubleValue]>4*MAX(1,[s.assets[@"width"]doubleValue]);NSArray*tiles=IKArray(s.assets[@"tiles"]);for(NSUInteger j=0;j<s.tiles.count;j++){IKImageView*v=s.tiles[j];CGRect tf=[s convertRect:v.frame toView:self.canvas];BOOL needed=CGRectIntersectsRect(nearby,tf)&&!longPage;if(needed&&!s.failed){if(!v.image&&!v.task){[self configureImageView:v forSlot:s];s.status.hidden=NO;s.status.enabled=NO;[s.status setTitle:[NSString stringWithFormat:@"Página %lu · Cargando imagen…",(unsigned long)s.number+1] forState:UIControlStateNormal];[s.loadTimer invalidate];__weak IKReaderController*weakReader=self;__weak IKPageSlot*weakSlot=s;__weak IKImageView*weakImage=v;s.loadTimer=[NSTimer scheduledTimerWithTimeInterval:35 target:weakReader selector:@selector(imageLoadTimedOut:) userInfo:@{ @"slot":weakSlot, @"image":weakImage } repeats:NO];[v load:tiles[j][@"path"]];if(v.image){[s.loadTimer invalidate];s.loadTimer=nil;}}}else if(!needed){if(v.task){[s.loadTimer invalidate];s.loadTimer=nil;}[v cancel];v.image=nil;}}
    }
    CGPoint center=CGPointMake(visible.origin.x+visible.size.width/2,visible.origin.y+MIN(visible.size.height/2,120));NSInteger index=self.pageIndex;
    for(IKPageSlot*s in self.slots)if(CGRectContainsPoint(s.frame,center)){index=s.number;break;}
    if(index!=self.pageIndex){self.pageIndex=index;[self scheduleSave];}[self updateLabel];self.checkingVisible=NO;IKPageSlot*current=self.slots[self.pageIndex];if(self.paged&&[current.assets[@"height"]doubleValue]>4*MAX(1,[current.assets[@"width"]doubleValue])){self.paged=NO;dispatch_async(dispatch_get_main_queue(),^{[self layoutPages:NO];[self goToPage:self.pageIndex animated:NO];});}
}
- (void)imageLoadTimedOut:(NSTimer*)timer {NSDictionary*info=timer.userInfo;IKPageSlot*s=info[@"slot"];IKImageView*v=info[@"image"];if(!s)return;s.loadTimer=nil;if(!v||v.image||!v.task)return;[v cancel];s.failed=YES;s.status.hidden=NO;s.status.enabled=YES;[s.status setTitle:@"La imagen tardó demasiado · Reintentar" forState:UIControlStateNormal];}
- (void)retryPage:(UIButton*)b {if(b.tag>=(NSInteger)self.slots.count)return;IKPageSlot*s=self.slots[b.tag];s.failed=NO;[s.loadTimer invalidate];s.loadTimer=nil;s.status.hidden=NO;s.status.enabled=NO;[s.status setTitle:[NSString stringWithFormat:@"Página %lu · Cargando imagen…",(unsigned long)s.number+1] forState:UIControlStateNormal];if(!s.assets){[self prepare:s];}else{for(IKImageView*v in [s.tiles copy])if(!v.image){[v cancel];v.hidden=YES;[self configureImageView:v forSlot:s];}}[self loadVisible];}
- (void)updateLabel {
    NSString *title = [NSString stringWithFormat:@"Página %ld de %lu", (long)self.pageIndex + 1, (unsigned long)self.slots.count];
    [self.pageButton setTitle:title forState:UIControlStateNormal];
    self.pageButton.enabled = self.slots.count > 1;
    self.slider.enabled = self.slots.count > 1;
    if (!self.slider.tracking) self.slider.value = self.pageIndex;
}

- (void)choosePage {
    NSUInteger count = self.slots.count;
    if (count < 2) return;
    UIAlertController *prompt = [UIAlertController alertControllerWithTitle:@"Ir a página" message:[NSString stringWithFormat:@"Escribe un número del 1 al %lu.", (unsigned long)count] preferredStyle:UIAlertControllerStyleAlert];
    [prompt addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeNumberPad;
        field.placeholder = @"Número de página";
        field.accessibilityLabel = @"Número de página";
    }];
    __weak UIAlertController *weakPrompt = prompt;
    __weak typeof(self) weakSelf = self;
    [prompt addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [prompt addAction:[UIAlertAction actionWithTitle:@"Ir" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *input = [weakPrompt.textFields.firstObject text] ?: @"";
        NSScanner *scanner = [NSScanner scannerWithString:input];
        NSInteger page = 0;
        if ([scanner scanInteger:&page] && scanner.isAtEnd && page >= 1 && page <= (NSInteger)count) {
            [weakSelf goToPage:page - 1 animated:NO];
        } else {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [weakSelf choosePage]; });
        }
    }]];
    [self presentViewController:prompt animated:YES completion:nil];
}
- (void)goToPage:(NSInteger)index animated:(BOOL)animated {if(!self.slots.count)return;index=MAX(0,MIN(index,(NSInteger)self.slots.count-1));self.pageIndex=index;[self.scroll setZoomScale:1 animated:NO];IKPageSlot*s=self.slots[index];CGFloat y=self.paged?0:MIN(s.frame.origin.y,MAX(0,self.scroll.contentSize.height-self.scroll.bounds.size.height));[self.scroll setContentOffset:self.paged?CGPointMake(s.frame.origin.x,0):CGPointMake(0,y) animated:animated];[self loadVisible];[self updateLabel];[self scheduleSave];}
- (void)sliderChanged {[self goToPage:lroundf(self.slider.value) animated:NO];}
- (void)tapped:(UITapGestureRecognizer*)tap {CGPoint p=[tap locationInView:self.scroll];if(self.paged&&(p.x<self.scroll.bounds.size.width*0.22||p.x>self.scroll.bounds.size.width*0.78)){NSInteger delta=p.x>self.scroll.bounds.size.width/2?1:-1;[self goToPage:self.pageIndex+(self.rtl?-delta:delta) animated:YES];return;}self.chrome=!self.chrome;[self.navigationController setNavigationBarHidden:!self.chrome animated:YES];[[UIApplication sharedApplication]setStatusBarHidden:!self.chrome withAnimation:UIStatusBarAnimationFade];[self.view setNeedsLayout];}
- (void)doubleTapped:(UITapGestureRecognizer*)tap {if(self.scroll.zoomScale>1.1){[self.scroll setZoomScale:1 animated:YES];return;}CGPoint p=[tap locationInView:self.canvas];CGFloat w=self.scroll.bounds.size.width/2,h=self.scroll.bounds.size.height/2;[self.scroll zoomToRect:CGRectMake(p.x-w/2,p.y-h/2,w,h) animated:YES];}
- (BOOL)gestureRecognizer:(UIGestureRecognizer*)gesture shouldReceiveTouch:(UITouch*)touch {UIView*v=touch.view;while(v&&v!=self.scroll){if([v isKindOfClass:[UIControl class]])return NO;v=v.superview;}return YES;}
- (UIView*)viewForZoomingInScrollView:(UIScrollView*)s {return self.canvas;}
- (void)scrollViewDidScroll:(UIScrollView*)s {[self loadVisible];}
- (void)scrollViewDidZoom:(UIScrollView*)s {[self loadVisible];}
- (void)scrollViewDidEndZooming:(UIScrollView*)s withView:(UIView*)v atScale:(CGFloat)scale {if(scale<=1.01){[self layoutPages:YES];[self loadVisible];}}
- (void)scrollViewDidEndDecelerating:(UIScrollView*)s {[self scheduleSave];}
- (void)scheduleSave {[self.saveTimer invalidate];if(!self.pageReady)return;self.saveTimer=[NSTimer scheduledTimerWithTimeInterval:2 target:self selector:@selector(saveProgress) userInfo:nil repeats:NO];}
- (void)saveProgress {if(!self.pageReady||!self.slots.count)return;BOOL last=self.pageIndex==(NSInteger)self.slots.count-1;BOOL finished=last&&(self.paged||self.scroll.contentOffset.y+self.scroll.bounds.size.height>=self.scroll.contentSize.height-32);IKPageSlot*s=self.slots[self.pageIndex];double offset=self.paged?0:(self.scroll.contentOffset.y/self.scroll.zoomScale-s.frame.origin.y)/MAX(1,s.frame.size.height);[[IKStore shared]recordChapter:[self chapter] manga:self.manga page:self.pageIndex offset:offset finished:finished];}
- (void)previousChapter {if(self.chapterIndex+1>=(NSInteger)self.chapters.count)return;[self saveProgress];self.chapterIndex++;[self loadChapter];}
- (void)nextChapter {if(self.chapterIndex<=0)return;[self saveProgress];self.chapterIndex--;[self loadChapter];}
- (NSDictionary *)storedChapter {
    NSNumber *chapterID = [self chapter][@"id"];
    for (NSDictionary *chapter in [[IKStore shared] chapters:self.manga[@"id"]]) {
        if ([chapter[@"id"] isEqual:chapterID]) return chapter;
    }
    return [self chapter];
}
- (void)updateBookmarkTitle {
    BOOL marked = [[self storedChapter][@"isBookmarked"] boolValue];
    self.navigationItem.rightBarButtonItems[1].title = marked ? @"Marcado" : @"Marcar";
}
- (void)bookmark {
    NSDictionary *chapter = [self storedChapter];
    if (chapter[@"id"]) [[IKStore shared] setBookmarked:![chapter[@"isBookmarked"] boolValue] chapter:chapter];
    [self updateBookmarkTitle];
}
- (void)options {
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Lectura" message:@"Pellizca o toca dos veces para ampliar. Toca el centro para ocultar las barras." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Desplazamiento vertical" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){self.paged=NO;[self changeMode];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Páginas · Izquierda a derecha" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){self.paged=YES;self.rtl=NO;[self changeMode];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Páginas · Derecha a izquierda" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){self.paged=YES;self.rtl=YES;[self changeMode];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Marcar capítulo como leído" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[[IKStore shared]setRead:YES chapter:[self chapter]];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Actualizar páginas del capítulo" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self saveProgress];self.forceRefresh=YES;[self loadChapter];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cerrar" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)changeMode {[[NSUserDefaults standardUserDefaults]setInteger:self.paged?1:0 forKey:@"readerMode"];[[NSUserDefaults standardUserDefaults]setBool:self.rtl forKey:@"readerRTL"];[self.scroll setZoomScale:1 animated:NO];[self layoutPages:NO];[self goToPage:self.pageIndex animated:NO];}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    UIApplication *app = [UIApplication sharedApplication];
    self.previousIdleTimerState = app.idleTimerDisabled;
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"readerKeepAwake"]) app.idleTimerDisabled = YES;
}
- (void)viewWillDisappear:(BOOL)a {[super viewWillDisappear:a];[UIApplication sharedApplication].idleTimerDisabled=self.previousIdleTimerState;[self.saveTimer invalidate];self.saveTimer=nil;[self saveProgress];if(self.isMovingFromParentViewController){self.generation++;[self.chapterTask cancel];[self.navigationController setNavigationBarHidden:NO animated:YES];[[UIApplication sharedApplication]setStatusBarHidden:NO withAnimation:UIStatusBarAnimationNone];for(IKPageSlot*s in self.slots){[s.task cancel];[s.loadTimer invalidate];s.loadTimer=nil;for(IKImageView*v in s.tiles)[v cancel];}}}
- (void)didReceiveMemoryWarning {[super didReceiveMemoryWarning];[IKImageView clearMemory];[self loadVisible];}
- (void)dealloc {[self.chapterTask cancel];[self.saveTimer invalidate];[[NSNotificationCenter defaultCenter]removeObserver:self];}
@end
