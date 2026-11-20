#import "IKCollectionController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKCoverCell.h"
#import "IKEmptyView.h"
#import "IKFilterController.h"
#import "IKDetailController.h"


@interface IKCollectionController ()
@property (strong) NSDictionary *source;
@property (strong) UICollectionView *grid;
@property (strong) UICollectionViewFlowLayout *flow;
@property (strong) UIView *header;
@property (strong) UILabel *summary;
@property (strong) UISegmentedControl *segment;
@property (strong) UISearchBar *search;
@property (strong) IKEmptyView *empty;
@property (strong) UIRefreshControl *refresh;
@property (strong) NSMutableArray *items;
@property (strong) NSURLSessionDataTask *task;
@property (assign) BOOL fetching;
@property (assign) BOOL hasNext;
@property (assign) NSInteger page;
@property (assign) NSInteger generation;
@property (assign) BOOL showSearch;
@property (copy) NSString *query;
@property (strong) NSDictionary *popularSnapshot;
@property (copy) NSString *popularSnapshotKey;
@property (strong) NSDictionary *latestSnapshot;
@property (copy) NSString *latestSnapshotKey;
@property (assign) BOOL forceRefresh;
@end

@implementation IKCollectionController
- (instancetype)initSource:(NSDictionary *)s {if((self=[super init])){self.source=s;self.title=s[@"name"];}return self;}
- (void)viewDidLoad {
    [super viewDidLoad];self.edgesForExtendedLayout=UIRectEdgeNone;self.view.backgroundColor=IKBackground();self.items=[NSMutableArray new];self.query=@"";
    self.header=[UIView new];self.header.backgroundColor=IKSurface();[self.view addSubview:self.header];
    self.summary=[UILabel new];self.summary.font=[UIFont systemFontOfSize:13];self.summary.textColor=IKMuted();self.summary.textAlignment=NSTextAlignmentCenter;[self.header addSubview:self.summary];
    NSArray *segments = [self.source[@"supportsLatest"] boolValue] ? @[@"Populares", @"Recientes"] : @[@"Populares"];
    self.segment=[[UISegmentedControl alloc]initWithItems:segments];self.segment.selectedSegmentIndex=0;self.segment.tintColor=IKAccent();[self.segment addTarget:self action:@selector(segmentChanged) forControlEvents:UIControlEventValueChanged];[self.header addSubview:self.segment];
    self.search=[UISearchBar new];self.search.delegate=self;self.search.placeholder=@"Buscar en esta fuente";self.search.barStyle=UIBarStyleBlack;self.search.searchBarStyle=UISearchBarStyleMinimal;self.search.tintColor=IKAccent();self.search.hidden=YES;[self.header addSubview:self.search];
    self.flow=[UICollectionViewFlowLayout new];self.flow.minimumInteritemSpacing=16;self.flow.minimumLineSpacing=18;self.flow.sectionInset=UIEdgeInsetsMake(16,20,20,20);
    self.grid=[[UICollectionView alloc]initWithFrame:CGRectZero collectionViewLayout:self.flow];self.grid.dataSource=self;self.grid.delegate=self;self.grid.backgroundColor=IKBackground();self.grid.alwaysBounceVertical=YES;self.grid.indicatorStyle=UIScrollViewIndicatorStyleWhite;[self.grid registerClass:[IKCoverCell class] forCellWithReuseIdentifier:@"manga"];[self.view addSubview:self.grid];
    self.refresh=[UIRefreshControl new];self.refresh.tintColor=IKAccent();[self.refresh addTarget:self action:@selector(refreshRequested) forControlEvents:UIControlEventValueChanged];[self.grid addSubview:self.refresh];
    self.empty=[IKEmptyView new];[self.view addSubview:self.empty];__weak typeof(self) w=self;self.empty.action=^{[w reload];};
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc]initWithImage:IKIcon(@"search") style:UIBarButtonItemStylePlain target:self action:@selector(toggleSearch)],[[UIBarButtonItem alloc]initWithImage:IKIcon(@"filter") style:UIBarButtonItemStylePlain target:self action:@selector(options)]];
    [self reload];
}
- (void)viewDidDisappear:(BOOL)animated {[super viewDidDisappear:animated];if(self.isMovingFromParentViewController||!self.navigationController){[self.task cancel];self.task=nil;self.fetching=NO;}}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.showSearch?140:88;
    self.header.frame=CGRectMake(0,0,w,h);self.summary.frame=CGRectMake(20,6,w-40,22);self.segment.frame=CGRectMake(20,35,w-40,44);self.search.frame=CGRectMake(12,87,w-24,47);
    self.grid.frame=CGRectMake(0,h,w,self.view.bounds.size.height-h);self.empty.frame=self.grid.frame;
    NSInteger cols=w>=950?4:(w>=650?3:2);CGFloat size=floor((w-40-16*(cols-1))/cols);
    CGSize desired=[IKCoverCell sizeForWidth:size];if(!CGSizeEqualToSize(desired,self.flow.itemSize)){self.flow.itemSize=desired;[self.flow invalidateLayout];}
}
- (void)toggleSearch {self.showSearch=!self.showSearch;self.search.hidden=!self.showSearch;if(self.showSearch)[self.search becomeFirstResponder];else{[self.search resignFirstResponder];self.query=@"";self.search.text=@"";[self reload];}[self.view setNeedsLayout];}
- (void)options {
    IKFilterController *filters = [[IKFilterController alloc] initSource:self.source];
    [self.navigationController pushViewController:filters animated:YES];
}
- (void)segmentChanged {self.query=@"";self.search.text=@"";[self reload];}
- (void)refreshRequested {
    self.forceRefresh = YES;
    [self reload];
}
- (void)reload { [self fetchPage:1]; }
- (NSString *)browseSnapshotKeyForKind:(NSString *)kind {
    id filters=[[IKStore shared]filters:self.source[@"id"]]?:@{};
    NSData *data=[NSJSONSerialization dataWithJSONObject:filters options:0 error:nil];
    NSString *filterKey=data?[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding]:[filters description];
    return [NSString stringWithFormat:@"%@|%@|%@",IKString(self.source[@"sourceId"]),kind,filterKey?:@""];
}
- (BOOL)restoreBrowseSnapshotForKind:(NSString *)kind {
    NSString *key=[self browseSnapshotKeyForKind:kind];NSDictionary *snapshot=nil;
    if([kind isEqual:@"LATEST"] && [self.latestSnapshotKey isEqual:key])snapshot=self.latestSnapshot;
    else if([kind isEqual:@"POPULAR"] && [self.popularSnapshotKey isEqual:key])snapshot=self.popularSnapshot;
    if(!snapshot)return NO;
    // Gateway media URLs are short-lived signed handles. Keep browse snapshots
    // briefly so tab switches are instant, then refetch before their covers expire.
    if([[NSDate date]timeIntervalSince1970]-[snapshot[@"savedAt"]doubleValue]>2400){
        if([kind isEqual:@"LATEST"])self.latestSnapshot=nil;else self.popularSnapshot=nil;
        return NO;
    }
    [self.task cancel];self.task=nil;self.generation++;self.fetching=NO;
    self.items=[NSMutableArray arrayWithArray:IKArray(snapshot[@"items"])];self.page=[snapshot[@"page"]integerValue];self.hasNext=[snapshot[@"hasNext"]boolValue];
    self.summary.text=[NSString stringWithFormat:@"%@ · %@ · %lu títulos",self.source[@"name"],[[IKString(self.source[@"lang"])uppercaseString]description],(unsigned long)self.items.count];
    [self.grid reloadData];self.empty.hidden=self.items.count>0;
    return YES;
}
- (void)fetchPage:(NSInteger)page {
    if(page>1 && (self.fetching||!self.hasNext))return;
    NSString *kind=self.query.length?@"SEARCH":(self.segment.selectedSegmentIndex==1?@"LATEST":@"POPULAR");
    BOOL bypassSnapshot=self.forceRefresh;self.forceRefresh=NO;
    if(page==1 && !bypassSnapshot && !self.query.length && [self restoreBrowseSnapshotForKind:kind])return;
    if(page==1){[self.task cancel];self.generation++;self.page=0;self.hasNext=YES;[self.items removeAllObjects];[self.grid reloadData];self.empty.hidden=YES;}
    NSInteger generation=self.generation;self.fetching=YES;self.summary.text=page==1?@"Cargando catálogo…":@"Cargando más títulos…";
    NSDictionary *input=@{@"source":IKString(self.source[@"sourceId"]),@"type":kind,@"page":@(page),@"query":self.query?:@"",@"filters":[[IKStore shared]filters:self.source[@"id"]]};
    NSString *query=@"mutation($input: BridgeFetchSourceInput!) { bridgeFetchSourceManga(input: $input) { mangas { id sourceId url realUrl title thumbnailUrl author artist description genre status } hasNextPage } }";
    self.task=[[IKAPI shared]graphql:query variables:@{@"input":input} completion:^(NSDictionary *d,NSError *e){
        if(generation!=self.generation)return;self.fetching=NO;[self.refresh endRefreshing];
        if(e){if(e.code==NSURLErrorCancelled)return;self.summary.text=@"No se pudo cargar la fuente";if(!self.items.count)[self.empty showTitle:@"La fuente no respondió" message:e.localizedDescription button:@"Reintentar"];else IKAlert(self,@"Fuente",e.localizedDescription);return;}
        NSDictionary *result=IKDictionary(d[@"bridgeFetchSourceManga"]);for(NSDictionary *raw in IKArray(result[@"mangas"])){NSDictionary*m=IKBridgeManga(raw,self.source);BOOL duplicate=NO;for(NSDictionary *old in self.items)if([old[@"id"]isEqual:m[@"id"]]){duplicate=YES;break;}if(!duplicate)[self.items addObject:m];}
        self.page=page;self.hasNext=[result[@"hasNextPage"]boolValue];self.summary.text=[NSString stringWithFormat:@"%@ · %@ · %lu títulos%@",self.source[@"name"],[[IKString(self.source[@"lang"])uppercaseString]description],(unsigned long)self.items.count,self.query.length?[@" · "stringByAppendingString:self.query]:@""];
        if(!self.query.length){NSDictionary *snapshot=@{@"items":[self.items copy],@"page":@(self.page),@"hasNext":@(self.hasNext),@"savedAt":@([[NSDate date]timeIntervalSince1970])};NSString *snapshotKey=[self browseSnapshotKeyForKind:kind];if([kind isEqual:@"LATEST"]){self.latestSnapshot=snapshot;self.latestSnapshotKey=snapshotKey;}else if([kind isEqual:@"POPULAR"]){self.popularSnapshot=snapshot;self.popularSnapshotKey=snapshotKey;}}
        [self.grid reloadData];self.empty.hidden=self.items.count>0;if(!self.items.count)[self.empty showTitle:@"Sin resultados" message:@"Prueba con otro título o cambia los filtros de esta fuente." button:@"Reintentar"];
    }];
}
- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)s {return self.items.count;}
- (UICollectionViewCell *)collectionView:(UICollectionView *)view cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    IKCoverCell *cell = [view dequeueReusableCellWithReuseIdentifier:@"manga" forIndexPath:indexPath];
    [cell showManga:self.items[indexPath.item] library:NO];
    return cell;
}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)ip {[self.search resignFirstResponder];[self.navigationController pushViewController:[[IKDetailController alloc]initManga:self.items[ip.item]] animated:YES];}
- (void)collectionView:(UICollectionView *)v willDisplayCell:(UICollectionViewCell *)c forItemAtIndexPath:(NSIndexPath *)ip {if(ip.item+6>=self.items.count && self.hasNext && !self.fetching)[self fetchPage:self.page+1];}
- (void)searchBarSearchButtonClicked:(UISearchBar *)s {self.query=s.text?:@"";[s resignFirstResponder];[self reload];}
- (void)searchBar:(UISearchBar *)s textDidChange:(NSString *)text {if(!text.length && self.query.length){self.query=@"";[self reload];}}
- (void)viewDidAppear:(BOOL)a {[super viewDidAppear:a];if([[NSUserDefaults standardUserDefaults]boolForKey:@"filtersChanged"]){[[NSUserDefaults standardUserDefaults]setBool:NO forKey:@"filtersChanged"];[self reload];}}
- (void)dealloc {[self.task cancel];}
@end
