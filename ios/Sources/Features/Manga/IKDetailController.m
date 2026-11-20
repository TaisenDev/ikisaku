#import "IKDetailController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKImageView.h"
#import "IKReaderController.h"


@interface IKDetailController ()
@property(strong)NSDictionary*manga;
@property(strong)NSArray*chapters;
@property(strong)NSArray*visibleChapters;
@property(strong)UIView*info;
@property(strong)IKImageView*cover;
@property(strong)UILabel*titleLabel;
@property(strong)UILabel*metaLabel;
@property(strong)UILabel*genreLabel;
@property(strong)UILabel*descriptionLabel;
@property(strong)UIButton*favorite;
@property(strong)UIButton*read;
@property(strong)UIButton*expand;
@property(strong)UISegmentedControl*filter;
@property(assign)BOOL expanded;
@property(assign)BOOL ascending;
@property(assign)BOOL loading;
@property(assign)BOOL accepting;
@property(assign)BOOL hasCachedDetail;
@property(strong)NSNumber*pendingChapterID;
@property(strong)NSURLSessionDataTask *detailRequest;
@property(assign)NSUInteger requestVersion;
@property(strong)UIBarButtonItem *priorityItem;
@end
@implementation IKDetailController
- (instancetype)initManga:(NSDictionary*)m {if((self=[super initWithStyle:UITableViewStylePlain])){self.manga=m;self.chapters=@[];}return self;}
- (void)viewDidLoad {
    [super viewDidLoad];self.edgesForExtendedLayout=UIRectEdgeNone;self.title=IKString(self.manga[@"title"]);IKStyleTable(self.tableView);self.tableView.rowHeight=66;
    self.info=[UIView new];self.info.backgroundColor=IKBackground();self.cover=[IKImageView new];self.cover.contentMode=UIViewContentModeScaleAspectFill;self.cover.clipsToBounds=YES;self.cover.layer.cornerRadius=4;
    self.titleLabel=IKLabel(IKReadingTitle(),IKText());self.titleLabel.numberOfLines=3;
    self.metaLabel=[UILabel new];self.metaLabel.font=[UIFont systemFontOfSize:14];self.metaLabel.numberOfLines=8;self.metaLabel.textColor=IKMuted();
    self.genreLabel=[UILabel new];self.genreLabel.font=[UIFont systemFontOfSize:13];self.genreLabel.textColor=IKAccent();self.genreLabel.numberOfLines=3;
    self.descriptionLabel=[UILabel new];self.descriptionLabel.font=[UIFont systemFontOfSize:15];self.descriptionLabel.textColor=IKMuted();self.descriptionLabel.numberOfLines=5;
    self.favorite=[UIButton buttonWithType:UIButtonTypeSystem];self.favorite.tintColor=IKAccent();self.favorite.layer.borderColor=IKAccent().CGColor;self.favorite.layer.borderWidth=1;self.favorite.layer.cornerRadius=4;[self.favorite addTarget:self action:@selector(toggleFavorite) forControlEvents:UIControlEventTouchUpInside];
    self.read=[UIButton buttonWithType:UIButtonTypeSystem];self.read.backgroundColor=IKAccent();[self.read setTitleColor:IKOnAccent() forState:UIControlStateNormal];self.read.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];self.read.layer.cornerRadius=7;[self.read setTitle:@"Continuar lectura" forState:UIControlStateNormal];[self.read addTarget:self action:@selector(continueReading) forControlEvents:UIControlEventTouchUpInside];
    self.expand=[UIButton buttonWithType:UIButtonTypeSystem];self.expand.tintColor=IKAccent();self.expand.titleLabel.font=[UIFont systemFontOfSize:13];[self.expand addTarget:self action:@selector(expandDescription) forControlEvents:UIControlEventTouchUpInside];
    for(UIView*v in @[self.cover,self.titleLabel,self.metaLabel,self.genreLabel,self.descriptionLabel,self.favorite,self.read,self.expand])[self.info addSubview:v];
    self.filter=[[UISegmentedControl alloc]initWithItems:@[@"Todos",@"Sin leer",@"Marcadores"]];self.filter.selectedSegmentIndex=0;self.filter.tintColor=IKAccent();[self.filter addTarget:self action:@selector(filterChapters) forControlEvents:UIControlEventValueChanged];
    self.refreshControl=[UIRefreshControl new];self.refreshControl.tintColor=IKAccent();[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    UIBarButtonItem *refreshItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    self.priorityItem = [[UIBarButtonItem alloc] initWithTitle:@"Priorizar" style:UIBarButtonItemStylePlain target:self action:@selector(togglePriority)];
    self.navigationItem.rightBarButtonItems = @[refreshItem, self.priorityItem];
    [[NSNotificationCenter defaultCenter]addObserver:self selector:@selector(stateChanged) name:@"IKChanged" object:nil];
    NSDictionary*cached=[[IKStore shared]manga:self.manga[@"id"]];self.hasCachedDetail=cached!=nil;if(cached)self.manga=cached;self.chapters=[[IKStore shared]chapters:self.manga[@"id"]];[self render];[self load];NSNumber*pending=self.pendingChapterID;if(pending&&self.chapters.count)dispatch_async(dispatch_get_main_queue(),^{if([self.pendingChapterID isEqual:pending]&&self.chapters.count)[self openChapterID:pending];});
}
- (void)viewWillAppear:(BOOL)a {[super viewWillAppear:a];[self localChanged];}
- (void)load {
    [self fetchDetailsAndChapters:self.chapters.count == 0 explicitRefresh:NO];
}
- (void)accept:(NSDictionary *)data updateChapters:(BOOL)updateChapters {
    self.accepting = YES;
    [[IKStore shared] cacheManga:data[@"manga"] chapters:updateChapters ? IKArray(data[@"chapters"]) : nil];
    self.accepting = NO;
    self.manga = [[IKStore shared] manga:self.manga[@"id"]] ?: self.manga;
    self.chapters = [[IKStore shared] chapters:self.manga[@"id"]];
    if (self.pendingChapterID) [self openChapterID:self.pendingChapterID];
}
- (void)refresh { [self fetchDetailsAndChapters:YES explicitRefresh:YES]; }
- (void)fetchDetailsAndChapters:(BOOL)chapters explicitRefresh:(BOOL)explicitRefresh {
    NSUInteger version = ++self.requestVersion;
    [self.detailRequest cancel];
    self.loading = YES;
    [self render];
    __weak typeof(self) weakSelf = self;
    self.detailRequest = [[IKAPI shared] fetchManga:self.manga details:YES chapters:chapters completion:^(NSDictionary *data, NSError *error) {
        IKDetailController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.requestVersion != version) return;
        strongSelf.loading = NO;
        [strongSelf.refreshControl endRefreshing];
        if (!error) {
            strongSelf.hasCachedDetail = YES;
            [strongSelf accept:data updateChapters:chapters];
        } else if (explicitRefresh || !strongSelf.hasCachedDetail) {
            IKAlert(strongSelf, @"No se pudo actualizar el manga", error.localizedDescription);
        }
        [strongSelf render];
    }];
}
- (void)localChanged {if(!self.isViewLoaded||self.accepting)return;NSDictionary*m=[[IKStore shared]manga:self.manga[@"id"]];if(m)self.manga=m;self.chapters=[[IKStore shared]chapters:self.manga[@"id"]];[self render];}
- (void)stateChanged {if(!self.accepting&&self.isViewLoaded&&self.view.window)[self localChanged];}
- (void)render {
    self.title=IKString(self.manga[@"title"]);self.titleLabel.text=self.title;NSString*author=IKString(self.manga[@"author"]);NSString*artist=IKString(self.manga[@"artist"]);
    self.metaLabel.text=[NSString stringWithFormat:@"%@%@%@\n%@\n%lu capítulos · %ld sin leer",author,artist.length&&![artist isEqual:author]?@"\n":@"",artist.length&&![artist isEqual:author]?artist:@"",IKStatus(IKString(self.manga[@"status"])),(unsigned long)self.chapters.count,(long)[self.manga[@"unreadCount"]integerValue]];
    NSDictionary*last=[[IKStore shared]lastReadChapter:self.manga[@"id"]];NSString*readTitle=@"Comenzar lectura";if(last){NSString*position=[NSString stringWithFormat:@"Página %ld%@",(long)[last[@"lastPageRead"]integerValue]+1,[last[@"pageCount"]integerValue]>0?[NSString stringWithFormat:@" de %@",last[@"pageCount"]]:@""];self.metaLabel.text=[self.metaLabel.text stringByAppendingFormat:@"\n\nÚltima lectura · %@\n%@%@",IKString(last[@"name"]),position,[last[@"isRead"]boolValue]?@" · Leído":@""];readTitle=[last[@"isRead"]boolValue]?@"Siguiente capítulo":[NSString stringWithFormat:@"Continuar · pág. %ld",(long)[last[@"lastPageRead"]integerValue]+1];}[self.read setTitle:readTitle forState:UIControlStateNormal];
    BOOL continuationRead=NO;
    if(last&&[last[@"isRead"]boolValue]){continuationRead=YES;NSUInteger index=NSNotFound;for(NSUInteger i=0;i<self.chapters.count;i++)if([self.chapters[i][@"id"]isEqual:last[@"id"]]){index=i;break;}if(index!=NSNotFound)for(NSInteger i=(NSInteger)index-1;i>=0;i--)if(![self.chapters[(NSUInteger)i][@"isRead"]boolValue]){continuationRead=NO;break;}}
    else if(!last&&self.chapters.count){continuationRead=YES;for(NSDictionary*c in self.chapters)if(![c[@"isRead"]boolValue]){continuationRead=NO;break;}}
    if(continuationRead)[self.read setTitle:@"Volver al capítulo" forState:UIControlStateNormal];
    self.genreLabel.text=[IKArray(self.manga[@"genre"])componentsJoinedByString:@"  ·  "];self.descriptionLabel.text=[IKString(self.manga[@"description"])stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];if(!self.descriptionLabel.text.length)self.descriptionLabel.text=self.loading?@"Cargando información de la fuente…":@"La fuente no proporciona una descripción.";
    self.descriptionLabel.numberOfLines=self.expanded?0:5;[self.expand setTitle:self.expanded?@"Ver menos":@"Ver descripción completa" forState:UIControlStateNormal];self.expand.hidden=IKString(self.manga[@"description"]).length<230;
    BOOL favorite = [[IKStore shared] isFavorite:self.manga[@"id"]];
    [self.favorite setTitle:favorite ? @"En biblioteca" : @"Añadir a biblioteca" forState:UIControlStateNormal];
    self.priorityItem.enabled = favorite;
    self.priorityItem.title = [[IKStore shared] isPriority:self.manga[@"id"]] ? @"Quitar prioridad" : @"Priorizar";
    self.priorityItem.accessibilityHint = @"Añade o retira este manga del filtro Prioridad de la biblioteca";
    self.read.enabled=self.chapters.count>0;self.read.alpha=self.read.enabled?1:0.4;
    if(![self.cover.representedPath isEqual:IKString(self.manga[@"cover"])])[self.cover load:IKString(self.manga[@"cover"])];[self layoutInfo];[self filterChapters];
}
- (void)viewDidLayoutSubviews {[super viewDidLayoutSubviews];[self layoutInfo];}
- (void)layoutInfo {
    CGFloat w=self.tableView.bounds.size.width;if(w<100)return;CGFloat pad=20,cw=w>=650?144:100,ch=cw*1.45,x=pad+cw+20,rw=w-x-pad;
    self.cover.frame=CGRectMake(pad,pad,cw,ch);CGSize ts=[self.titleLabel sizeThatFits:CGSizeMake(rw,90)];self.titleLabel.frame=CGRectMake(x,pad,rw,MIN(85,ts.height));CGFloat y=CGRectGetMaxY(self.titleLabel.frame)+12;
    CGSize ms=[self.metaLabel sizeThatFits:CGSizeMake(rw,180)];self.metaLabel.frame=CGRectMake(x,y,rw,MIN(176,ms.height));CGFloat genresY=MAX(ch+pad,CGRectGetMaxY(self.metaLabel.frame))+16;
    CGSize gs=[self.genreLabel sizeThatFits:CGSizeMake(w-pad*2,80)];self.genreLabel.frame=CGRectMake(pad,genresY,w-pad*2,gs.height);y=CGRectGetMaxY(self.genreLabel.frame)+18;
    CGFloat half=(w-pad*2-12)/2;self.favorite.frame=CGRectMake(pad,y,half,48);self.read.frame=CGRectMake(pad+half+12,y,half,48);y+=66;
    CGSize ds=[self.descriptionLabel sizeThatFits:CGSizeMake(w-pad*2,CGFLOAT_MAX)];self.descriptionLabel.frame=CGRectMake(pad,y,w-pad*2,ds.height);y+=ds.height+5;
    self.expand.frame=CGRectMake(pad,y,w-pad*2,self.expand.hidden?0:44);y+=self.expand.hidden?15:52;
    if(fabs(self.info.frame.size.height-y)>0.5||fabs(self.info.frame.size.width-w)>0.5){self.info.frame=CGRectMake(0,0,w,y);self.tableView.tableHeaderView=self.info;}
}
- (void)toggleFavorite {BOOL add=![[IKStore shared]isFavorite:self.manga[@"id"]];[[IKStore shared]setFavorite:add manga:self.manga];}
- (void)togglePriority {
    IKStore *store = [IKStore shared];
    NSNumber *mangaID = self.manga[@"id"];
    [store setPriority:![store isPriority:mangaID] manga:mangaID];
}
- (void)expandDescription {self.expanded=!self.expanded;[self render];}
- (void)filterChapters {NSMutableArray*a=[NSMutableArray new];for(NSDictionary*c in self.chapters){NSInteger f=self.filter.selectedSegmentIndex;if((f==1&&[c[@"isRead"]boolValue])||(f==2&&![c[@"isBookmarked"]boolValue]))continue;[a addObject:c];}if(self.ascending)a=[[[a reverseObjectEnumerator]allObjects]mutableCopy];self.visibleChapters=a;[self.tableView reloadData];}
- (void)sort {self.ascending=!self.ascending;[self filterChapters];}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.visibleChapters.count;}
- (CGFloat)tableView:(UITableView*)t heightForHeaderInSection:(NSInteger)s{return 88;}
- (UIView*)tableView:(UITableView*)t viewForHeaderInSection:(NSInteger)s {CGFloat w=t.bounds.size.width;UIView*v=[[UIView alloc]initWithFrame:CGRectMake(0,0,w,88)];v.backgroundColor=IKSurface();UILabel*l=[[UILabel alloc]initWithFrame:CGRectMake(20,7,w-180,25)];l.font=[UIFont boldSystemFontOfSize:16];l.textColor=IKText();l.text=self.loading?@"Comprobando capítulos…":[NSString stringWithFormat:@"Capítulos · %lu",(unsigned long)self.chapters.count];[v addSubview:l];UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];b.frame=CGRectMake(w-145,2,125,36);b.tintColor=IKAccent();[b setTitle:self.ascending?@"Más antiguos ↑":@"Más recientes ↓" forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12];[b addTarget:self action:@selector(sort) forControlEvents:UIControlEventTouchUpInside];[v addSubview:b];self.filter.frame=CGRectMake(20,42,w-40,30);[v addSubview:self.filter];return v;}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip {UITableViewCell*c=[t dequeueReusableCellWithIdentifier:@"chapter"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"chapter"];IKStyleCell(c);NSDictionary*d=self.visibleChapters[ip.row];c.textLabel.text=IKString(d[@"name"]);c.textLabel.font=[UIFont systemFontOfSize:15];c.textLabel.textColor=[d[@"isRead"]boolValue]?IKMuted():IKText();NSString*scan=IKString(d[@"scanlator"]),*progress=@"";if([d[@"isRead"]boolValue])progress=@"Leído · ";else if([d[@"readAt"]doubleValue]>0)progress=[NSString stringWithFormat:@"En curso · Página %ld%@ · ",(long)[d[@"lastPageRead"]integerValue]+1,[d[@"pageCount"]integerValue]>0?[NSString stringWithFormat:@" de %@",d[@"pageCount"]]:@""];c.detailTextLabel.text=[NSString stringWithFormat:@"%@%@%@%@%@",progress,IKDate(d[@"uploadDate"]),scan.length?@" · ":@"",scan,[d[@"isBookmarked"]boolValue]?@" · Marcador":@""];UIButton*actions=[UIButton buttonWithType:UIButtonTypeSystem];actions.frame=CGRectMake(0,0,44,44);actions.tag=ip.row;actions.tintColor=IKAccent();actions.titleLabel.font=[UIFont boldSystemFontOfSize:22];[actions setTitle:@"⋯" forState:UIControlStateNormal];actions.accessibilityLabel=@"Acciones del capítulo";[actions addTarget:self action:@selector(chapterActions:) forControlEvents:UIControlEventTouchUpInside];c.accessoryView=actions;return c;}
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)ip {[t deselectRowAtIndexPath:ip animated:YES];[self openChapterID:self.visibleChapters[ip.row][@"id"]];}
- (void)openChapterID:(NSNumber*)cid {if(!cid)return;if(!self.chapters.count){self.pendingChapterID=cid;return;}for(NSUInteger i=0;i<self.chapters.count;i++)if([self.chapters[i][@"id"]isEqual:cid]){self.pendingChapterID=nil;[self.navigationController pushViewController:[[IKReaderController alloc]initManga:self.manga chapters:self.chapters index:i] animated:YES];return;}self.pendingChapterID=cid;}
- (void)continueReading {NSDictionary*target=[[IKStore shared]continuation:self.manga[@"id"]];if(target)[self openChapterID:target[@"id"]];}
- (void)chapterActions:(UIButton*)sender {
    NSInteger visibleIndex=sender.tag;if(visibleIndex<0||visibleIndex>=(NSInteger)self.visibleChapters.count)return;
    NSDictionary*chapter=self.visibleChapters[(NSUInteger)visibleIndex];NSUInteger chapterIndex=[self.chapters indexOfObjectPassingTest:^BOOL(NSDictionary*c,NSUInteger i,BOOL*stop){return [c[@"id"]isEqual:chapter[@"id"]];}];if(chapterIndex==NSNotFound)return;BOOL read=[chapter[@"isRead"]boolValue];
    UIAlertController*menu=[UIAlertController alertControllerWithTitle:IKString(chapter[@"name"]) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [menu addAction:[UIAlertAction actionWithTitle:read?@"Marcar como no leído":@"Marcar como leído" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setRead:!read chapter:chapter];}]];
    NSMutableArray*currentAndOlder=[NSMutableArray new];for(NSUInteger i=chapterIndex;i<self.chapters.count;i++)[currentAndOlder addObject:self.chapters[i]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Este y los anteriores (más antiguos): leídos" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setRead:YES chapters:currentAndOlder];}]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Este y los anteriores (más antiguos): no leídos" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setRead:NO chapters:currentAndOlder];}]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Marcar todos como leídos" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setRead:YES chapters:self.chapters];}]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Marcar todos como no leídos" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setRead:NO chapters:self.chapters];}]];
    [menu addAction:[UIAlertAction actionWithTitle:[chapter[@"isBookmarked"]boolValue]?@"Quitar marcador":@"Agregar marcador" style:UIAlertActionStyleDefault handler:^(UIAlertAction*a){[[IKStore shared]setBookmarked:![chapter[@"isBookmarked"]boolValue] chapter:chapter];}]];
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController*popover=menu.popoverPresentationController;if(popover){popover.sourceView=sender;popover.sourceRect=sender.bounds;popover.permittedArrowDirections=UIPopoverArrowDirectionAny;}
    [self presentViewController:menu animated:YES completion:nil];
}
- (NSArray*)tableView:(UITableView*)t editActionsForRowAtIndexPath:(NSIndexPath*)ip {NSDictionary*c=self.visibleChapters[ip.row];return @[[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:[c[@"isRead"]boolValue]?@"No leído":@"Leído" handler:^(UITableViewRowAction*a,NSIndexPath*p){[[IKStore shared]setRead:![c[@"isRead"]boolValue] chapter:c];}],[UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:[c[@"isBookmarked"]boolValue]?@"Quitar marca":@"Marcador" handler:^(UITableViewRowAction*a,NSIndexPath*p){[[IKStore shared]setBookmarked:![c[@"isBookmarked"]boolValue] chapter:c];}]];}
- (void)dealloc {[[NSNotificationCenter defaultCenter]removeObserver:self];[self.detailRequest cancel];}
@end
