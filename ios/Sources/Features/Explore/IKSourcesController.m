#import "IKSourcesController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKImageView.h"
#import "IKEmptyView.h"
#import "IKCollectionController.h"
#import "IKPreferencesController.h"
#import "IKExtensionsController.h"
#import "IKExtensionStoresController.h"
#import "IKRepositoriesController.h"


static NSString *IKCatalogNetworkDiagnostic(NSError *error) {
    NSMutableString *message = [NSMutableString stringWithFormat:@"%@ (código %@/%ld)", error.localizedDescription ?: @"Error de conexión", error.domain ?: @"", (long)error.code];
    if ([[[NSBundle mainBundle] objectForInfoDictionaryKey:@"IKDevelopmentBuild"] boolValue]) {
        NSURLComponents *components = [NSURLComponents componentsWithString:[[IKAPI shared] baseURL]];
        if (components.host.length) {
            NSNumber *port = components.port ?: ([components.scheme.lowercaseString isEqual:@"https"] ? @443 : @80);
            [message appendFormat:@"\nDestino de diagnóstico: %@:%@", components.host, port];
        }
        NSNumber *streamDomain = error.userInfo[@"_kCFStreamErrorDomainKey"];
        NSNumber *streamCode = error.userInfo[@"_kCFStreamErrorCodeKey"];
        if (streamDomain || streamCode) [message appendFormat:@"\nStream: %@/%@", streamDomain ?: @"?", streamCode ?: @"?"];
    }
    return message;
}

@interface IKSourceCell : UITableViewCell
@property (strong) IKImageView *icon;
@property (strong) UIButton *extensionAction;
@end
@implementation IKSourceCell
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {if((self=[super initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:r])){IKStyleCell(self);self.icon=[IKImageView new];self.icon.contentMode=UIViewContentModeScaleAspectFit;self.icon.clipsToBounds=YES;self.icon.layer.cornerRadius=6;[self.contentView addSubview:self.icon];}return self;}
- (void)layoutSubviews {[super layoutSubviews];self.icon.frame=CGRectMake(20,14,44,44);CGRect f=self.textLabel.frame;f.origin.x=80;f.size.width=MAX(50,self.contentView.bounds.size.width-100);self.textLabel.frame=f;f=self.detailTextLabel.frame;f.origin.x=80;f.size.width=MAX(50,self.contentView.bounds.size.width-100);self.detailTextLabel.frame=f;}
- (void)prepareForReuse {[super prepareForReuse];[self.icon cancel];self.icon.image=nil;}
@end

@interface IKSourcesController ()
@property (strong) NSArray *items;
@property (strong) UISearchBar *search;
@property (strong) IKEmptyView *empty;
@property (copy) NSString *busyID;
@end
@implementation IKSourcesController
- (instancetype)init {return [super initWithStyle:UITableViewStylePlain];}
- (void)viewDidLoad {[super viewDidLoad];self.title=@"Explorar";self.edgesForExtendedLayout=UIRectEdgeNone;IKStyleTable(self.tableView);self.tableView.rowHeight=72;UIView*h=[[UIView alloc]initWithFrame:CGRectMake(0,0,768,58)];self.search=[[UISearchBar alloc]initWithFrame:CGRectMake(12,4,744,48)];self.search.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.search.barStyle=UIBarStyleBlack;self.search.searchBarStyle=UISearchBarStyleMinimal;self.search.placeholder=@"Buscar fuentes activadas";self.search.delegate=self;[h addSubview:self.search];self.tableView.tableHeaderView=h;self.empty=[IKEmptyView new];self.tableView.backgroundView=self.empty;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Extensiones" style:UIBarButtonItemStylePlain target:self action:@selector(extensions)];self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(reloadRows) forControlEvents:UIControlEventValueChanged];[[NSNotificationCenter defaultCenter]addObserver:self selector:@selector(reloadRows) name:@"IKChanged" object:nil];[self reloadRows];}
- (void)extensions {[self.navigationController pushViewController:[IKExtensionsController new] animated:YES];}
- (void)viewWillAppear:(BOOL)a {[super viewWillAppear:a];[self reloadRows];}
- (void)reloadRows {NSArray*all=[[IKStore shared]installedSources];NSMutableArray*out=[NSMutableArray new];for(NSDictionary*s in all)if(!self.search.text.length||[IKString(s[@"name"])rangeOfString:self.search.text options:NSCaseInsensitiveSearch].location!=NSNotFound)[out addObject:s];self.items=out;[self.tableView reloadData];[self.refreshControl endRefreshing];self.empty.hidden=out.count>0;if(!out.count){__weak typeof(self)w=self;[self.empty showTitle:@"No hay fuentes activadas" message:@"Explora el catálogo de extensiones y añade al iPad solo las fuentes que quieras usar." button:@"Explorar extensiones"];self.empty.action=^{[w extensions];};}}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.items.count;}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip {IKSourceCell*c=[t dequeueReusableCellWithIdentifier:@"source"];if(!c)c=[[IKSourceCell alloc]initWithStyle:0 reuseIdentifier:@"source"];NSDictionary*s=self.items[ip.row];c.textLabel.text=IKString(s[@"name"]);c.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",[IKString(s[@"lang"])uppercaseString],IKString(s[@"package"])];[c.icon load:IKString(s[@"icon"]) maxPixelSize:(NSUInteger)ceil(44*[UIScreen mainScreen].scale*2)];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return c;}
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)ip {[t deselectRowAtIndexPath:ip animated:YES];[self.navigationController pushViewController:[[IKCollectionController alloc]initSource:self.items[ip.row]] animated:YES];}
- (void)searchBar:(UISearchBar*)s textDidChange:(NSString*)text {[self reloadRows];}
- (void)searchBarSearchButtonClicked:(UISearchBar*)s {[s resignFirstResponder];}
- (void)dealloc {[[NSNotificationCenter defaultCenter]removeObserver:self];}
@end

@interface IKExtensionsController ()
@property (strong) NSArray *all;
@property (strong) NSArray *items;
@property (strong) UISearchBar *search;
@property (strong) UILabel *summary;
@property (strong) UISegmentedControl *browseTabs;
@property (strong) UIView *catalogFooter;
@property (strong) IKEmptyView *empty;
@property (assign) BOOL busy;
@property (assign) BOOL browseMode;
@property (copy) NSString *busyPackage;
@property (strong) NSDictionary *sourcesByPackage;
@property (strong) NSDictionary *iconByPackage;
@property (strong) NSDictionary *iconBySourceID;
@property (strong) NSSet *localSourceIDs;
@property (assign) NSInteger searchGeneration;
- (void)fetch;
- (void)filter;
- (void)showFilters;
- (void)showCatalogMenu;
- (void)installOrAdd:(NSDictionary*)entry;
@end
@implementation IKExtensionsController
- (instancetype)init {return [super initWithStyle:UITableViewStylePlain];}
- (instancetype)initBrowse {if((self=[super initWithStyle:UITableViewStylePlain]))self.browseMode=YES;return self;}
- (void)viewDidLoad {
    [super viewDidLoad];self.title=self.browseMode?@"Explorar":@"Extensiones";self.edgesForExtendedLayout=UIRectEdgeNone;IKStyleTable(self.tableView);self.tableView.rowHeight=88;
    UIView*h=[[UIView alloc]initWithFrame:CGRectMake(0,0,768,self.browseMode?128:94)];
    if(self.browseMode){self.browseTabs=[[UISegmentedControl alloc]initWithItems:@[@"Fuentes",@"Extensiones"]];self.browseTabs.frame=CGRectMake(16,4,736,34);self.browseTabs.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.browseTabs.tintColor=IKAccent();self.browseTabs.selectedSegmentIndex=[[NSUserDefaults standardUserDefaults]integerForKey:@"browseSection"];[self.browseTabs addTarget:self action:@selector(browseSectionChanged) forControlEvents:UIControlEventValueChanged];[h addSubview:self.browseTabs];}
    self.summary=[[UILabel alloc]initWithFrame:CGRectMake(20,self.browseMode?39:2,728,22)];self.summary.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.summary.font=[UIFont systemFontOfSize:13];self.summary.textColor=IKMuted();self.summary.text=self.browseMode?@"Fuentes activadas en este iPad":@"Todas las extensiones";[h addSubview:self.summary];
    self.search=[[UISearchBar alloc]initWithFrame:CGRectMake(12,self.browseMode?64:38,744,48)];self.search.autoresizingMask=UIViewAutoresizingFlexibleWidth;self.search.barStyle=UIBarStyleBlack;self.search.searchBarStyle=UISearchBarStyleMinimal;self.search.placeholder=self.browseMode&&self.browseTabs.selectedSegmentIndex==0?@"Buscar fuente activada":@"Buscar extensión";self.search.delegate=self;[h addSubview:self.search];self.tableView.tableHeaderView=h;
    UILabel*footerLabel=[[UILabel alloc]initWithFrame:CGRectMake(20,12,728,48)];footerLabel.autoresizingMask=UIViewAutoresizingFlexibleWidth;footerLabel.numberOfLines=0;footerLabel.font=[UIFont systemFontOfSize:12];footerLabel.textColor=IKMuted();footerLabel.text=@"Instalar agrega el paquete a Suwayomi. Las fuentes, filtros y lecturas se guardan solo en este iPad.";self.catalogFooter=[[UIView alloc]initWithFrame:CGRectMake(0,0,768,64)];[self.catalogFooter addSubview:footerLabel];self.tableView.tableFooterView=self.catalogFooter;
    self.empty=[IKEmptyView new];self.tableView.backgroundView=self.empty;
    [self updateBrowseActions];
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(fetch) forControlEvents:UIControlEventValueChanged];
    if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[self browseSectionChanged];[self fetch];
}
- (void)updateBrowseActions {UIBarButtonItem*refresh=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(fetch)];UIBarButtonItem*filters=[[UIBarButtonItem alloc]initWithImage:IKIcon(@"filter") style:UIBarButtonItemStylePlain target:self action:@selector(showFilters)];UIBarButtonItem*more=[[UIBarButtonItem alloc]initWithImage:IKIcon(@"more") style:UIBarButtonItemStylePlain target:self action:@selector(showCatalogMenu)];if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)self.navigationItem.rightBarButtonItems=@[more];else self.navigationItem.rightBarButtonItems=@[more,filters,refresh];}
- (void)selectExtensions {if(self.browseMode){[[NSUserDefaults standardUserDefaults]setInteger:1 forKey:@"browseSection"];if(!self.isViewLoaded)return;self.browseTabs.selectedSegmentIndex=1;[self browseSectionChanged];}else [self fetch];}
- (void)selectSources {if(self.browseMode){[[NSUserDefaults standardUserDefaults]setInteger:0 forKey:@"browseSection"];if(!self.isViewLoaded)return;self.browseTabs.selectedSegmentIndex=0;[self browseSectionChanged];}}
- (void)browseSectionChanged {if(!self.browseMode)return;[[NSUserDefaults standardUserDefaults]setInteger:self.browseTabs.selectedSegmentIndex forKey:@"browseSection"];self.search.text=@"";self.search.placeholder=self.browseTabs.selectedSegmentIndex==0?@"Buscar fuente activada":@"Buscar extensión";self.tableView.rowHeight=self.browseTabs.selectedSegmentIndex==0?72:88;self.tableView.tableFooterView=self.browseTabs.selectedSegmentIndex==0?[UIView new]:self.catalogFooter;self.title=@"Explorar";[self updateBrowseActions];if(self.browseTabs.selectedSegmentIndex==0)[self showInstalledSources];else [self filter];}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[self showInstalledSources];}
- (void)showInstalledSources {NSArray*all=[[IKStore shared]installedSources];NSMutableArray*out=[NSMutableArray new];NSString*q=self.search.text.lowercaseString?:@"";for(NSDictionary*s in all)if(!q.length||[IKString(s[@"name"]).lowercaseString rangeOfString:q].location!=NSNotFound||[IKString(s[@"lang"]).lowercaseString rangeOfString:q].location!=NSNotFound)[out addObject:s];self.items=out;self.summary.text=[NSString stringWithFormat:@"%lu fuentes activadas en este iPad · solo visibles aquí",(unsigned long)all.count];[self.tableView reloadData];self.empty.hidden=out.count>0;if(!out.count){__weak typeof(self)w=self;[self.empty showTitle:all.count?@"No hay coincidencias":@"No hay fuentes activadas" message:all.count?@"Prueba con otro nombre o idioma.":@"Abre Extensiones para elegir una fuente del catálogo y añadirla a este iPad." button:all.count?@"Limpiar búsqueda":@"Ver extensiones"];self.empty.action=^{if(all.count){w.search.text=@"";[w showInstalledSources];}else{w.browseTabs.selectedSegmentIndex=1;[w browseSectionChanged];}};}}
- (void)fetch {if(self.busy)return;self.busy=YES;self.summary.text=@"Actualizando catálogo…";[self.tableView reloadData];[[IKAPI shared]download:@"/index.ikisaku.json" completion:^(NSData*d,NSError*e){self.busy=NO;[self.refreshControl endRefreshing];if(e){if(!self.all.count)self.all=@[];[self updateCatalogMaps];if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[self showInstalledSources];else [self filter];IKAlert(self,@"Catálogo",IKCatalogNetworkDiagnostic(e));return;}NSDictionary*json=IKDictionary([NSJSONSerialization JSONObjectWithData:d options:0 error:NULL]);if([json[@"formatVersion"]integerValue]!=1||![IKArray(json[@"extensions"])count]){IKAlert(self,@"Catálogo inválido",@"El bridge devolvió un índice vacío o incompatible.");if(!self.all.count)self.all=@[];}else{self.all=[IKArray(json[@"extensions"])sortedArrayUsingComparator:^NSComparisonResult(NSDictionary*a,NSDictionary*b){BOOL ai=[a[@"isInstalled"]boolValue],bi=[b[@"isInstalled"]boolValue];if(ai!=bi)return ai?NSOrderedAscending:NSOrderedDescending;return [IKString(a[@"name"])localizedCaseInsensitiveCompare:IKString(b[@"name"])];}];[self updateCatalogMaps];}if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[self showInstalledSources];else [self filter];}];}
- (void)updateCatalogMaps {NSMutableDictionary*packages=[NSMutableDictionary new],*icons=[NSMutableDictionary new],*sourceIcons=[NSMutableDictionary new];for(NSDictionary*e in self.all){NSString*p=IKString(e[@"package"]);if(!p.length)continue;NSMutableArray*a=packages[p];if(!a){a=[NSMutableArray new];packages[p]=a;}NSArray*sources=IKArray(e[@"sources"]);[a addObjectsFromArray:sources];NSString*icon=IKString(e[@"iconURL"]);if(icon.length){icons[p]=icon;for(NSDictionary*s in sources){NSString*sid=IKString(s[@"sourceId"]);if(sid.length)sourceIcons[sid]=icon;}}}NSMutableSet*ids=[NSMutableSet new];for(NSDictionary*s in [[IKStore shared]installedSources]){NSString*sid=IKString(s[@"sourceId"]);if(sid.length)[ids addObject:sid];}self.sourcesByPackage=packages;self.iconByPackage=icons;self.iconBySourceID=sourceIcons;self.localSourceIDs=ids;}
- (NSArray*)sourcesForPackage:(NSString*)package {return self.sourcesByPackage[package]?:@[];}
- (BOOL)hasLocalSource:(NSString*)sourceID {return [self.localSourceIDs containsObject:sourceID?:@""];}
- (NSString*)languageName:(NSString*)code {NSString*key=code.lowercaseString;NSDictionary*names=@{@"es":@"Español",@"en":@"English",@"pt":@"Português",@"pt-br":@"Português (Brasil)",@"fr":@"Français",@"de":@"Deutsch",@"it":@"Italiano",@"id":@"Bahasa Indonesia",@"ar":@"العربية",@"ru":@"Русский",@"th":@"ไทย",@"tr":@"Türkçe",@"vi":@"Tiếng Việt",@"multi":@"Multidioma",@"all":@"Todos los idiomas"};return names[key]?:code.uppercaseString;}
- (void)filter {
    NSUserDefaults*prefs=[NSUserDefaults standardUserDefaults];NSString*language=[prefs stringForKey:@"extensionLanguageFilter"]?:@"all";NSString*status=[prefs stringForKey:@"extensionStatusFilter"]?:@"all";NSMutableArray*out=[NSMutableArray new];NSUInteger installedCount=0;
    for(NSDictionary*e in self.all){BOOL installed=[e[@"isInstalled"]boolValue];NSString*lang=IKString(e[@"lang"]).lowercaseString;BOOL include=([language isEqual:@"all"]||[language isEqual:lang])&&([status isEqual:@"all"]||([status isEqual:@"installed"]&&installed)||([status isEqual:@"available"]&&!installed));NSString*search=IKString(self.search.text).lowercaseString;BOOL matches=!search.length||[IKString(e[@"name"]).lowercaseString rangeOfString:search].location!=NSNotFound||[lang rangeOfString:search].location!=NSNotFound||[IKString(e[@"package"]).lowercaseString rangeOfString:search].location!=NSNotFound;if(include&&matches){[out addObject:e];if(installed)installedCount++;}}
    self.items=out;
    if(self.busy)self.summary.text=@"Actualizando catálogo…";else self.summary.text=[NSString stringWithFormat:@"%lu extensiones · %lu instaladas en Suwayomi",(unsigned long)out.count,(unsigned long)installedCount];
    [self.tableView reloadData];self.empty.hidden=out.count>0;if(!out.count){__weak typeof(self)w=self;BOOL hasCatalog=self.all.count>0;[self.empty showTitle:hasCatalog?@"No hay coincidencias":@"Catálogo vacío" message:hasCatalog?@"Prueba otro idioma, estado o término de búsqueda.":@"Desliza para actualizar el catálogo." button:@"Actualizar catálogo"];self.empty.action=^{[w fetch];};}
}
- (NSString*)currentStatusName {NSString*status=[[NSUserDefaults standardUserDefaults]stringForKey:@"extensionStatusFilter"]?:@"all";if([status isEqual:@"installed"])return @"Instaladas";if([status isEqual:@"available"])return @"Disponibles";return @"Todos los estados";}
- (void)presentActionSheet:(UIAlertController*)sheet from:(UIBarButtonItem*)item {if(UI_USER_INTERFACE_IDIOM()==UIUserInterfaceIdiomPad){sheet.popoverPresentationController.barButtonItem=item;}[self presentViewController:sheet animated:YES completion:nil];}
- (void)showFilters {
    NSString*language=[[NSUserDefaults standardUserDefaults]stringForKey:@"extensionLanguageFilter"]?:@"all";UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Filtrar extensiones" message:[NSString stringWithFormat:@"%@ · %@",[self languageName:language],[self currentStatusName]] preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Idioma" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self chooseLanguage];}]];[a addAction:[UIAlertAction actionWithTitle:@"Estado de instalación" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self chooseInstallState];}]];[a addAction:[UIAlertAction actionWithTitle:@"Restablecer filtros" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[[NSUserDefaults standardUserDefaults]setObject:@"all" forKey:@"extensionLanguageFilter"];[[NSUserDefaults standardUserDefaults]setObject:@"all" forKey:@"extensionStatusFilter"];[self filter];}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[self presentActionSheet:a from:self.navigationItem.rightBarButtonItems[1]];
}
- (void)chooseLanguage {
    NSMutableSet*codes=[NSMutableSet new];for(NSDictionary*e in self.all){NSString*code=IKString(e[@"lang"]).lowercaseString;if(code.length)[codes addObject:code];}NSArray*sorted=[[codes allObjects]sortedArrayUsingComparator:^NSComparisonResult(NSString*a,NSString*b){return [[self languageName:a]localizedCaseInsensitiveCompare:[self languageName:b]];}];UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Idioma" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Todos los idiomas" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[[NSUserDefaults standardUserDefaults]setObject:@"all" forKey:@"extensionLanguageFilter"];[self filter];}]];for(NSString*code in sorted)[a addAction:[UIAlertAction actionWithTitle:[self languageName:code] style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[[NSUserDefaults standardUserDefaults]setObject:code forKey:@"extensionLanguageFilter"];[self filter];}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[self presentActionSheet:a from:self.navigationItem.rightBarButtonItems[1]];
}
- (void)chooseInstallState {
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Estado de instalación" message:nil preferredStyle:UIAlertControllerStyleActionSheet];NSArray*labels=@[@"Todos los estados",@"Instaladas en Suwayomi",@"Disponibles para instalar"];NSArray*values=@[@"all",@"installed",@"available"];for(NSUInteger i=0;i<labels.count;i++){NSString*value=values[i];[a addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[[NSUserDefaults standardUserDefaults]setObject:value forKey:@"extensionStatusFilter"];[self filter];}]];}[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[self presentActionSheet:a from:self.navigationItem.rightBarButtonItems[1]];
}
- (void)showCatalogMenu {
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Explorar" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[a addAction:[UIAlertAction actionWithTitle:@"Ver extensiones" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self selectExtensions];}]];
    if(self.browseMode&&self.browseTabs.selectedSegmentIndex==1)[a addAction:[UIAlertAction actionWithTitle:@"Ver fuentes activadas" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self selectSources];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Actualizar catálogo" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self fetch];}]];[a addAction:[UIAlertAction actionWithTitle:@"Repositorios de extensiones" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self.navigationController pushViewController:[IKExtensionStoresController new] animated:YES];}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[self presentActionSheet:a from:self.navigationItem.rightBarButtonItems[0]];
}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.items.count;}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip {
    IKSourceCell*c=[t dequeueReusableCellWithIdentifier:@"browse-row"];if(!c)c=[[IKSourceCell alloc]initWithStyle:0 reuseIdentifier:@"browse-row"];NSDictionary*entry=self.items[ip.row];
    NSUInteger iconPixels=(NSUInteger)ceil(44*[UIScreen mainScreen].scale*2);
    if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0){c.textLabel.text=IKString(entry[@"name"]);c.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",[IKString(entry[@"lang"])uppercaseString],IKString(entry[@"package"])];NSString*sid=IKString(entry[@"sourceId"]);NSString*p=IKString(entry[@"package"]);[c.icon load:self.iconBySourceID[sid]?:self.iconByPackage[p]?:IKString(entry[@"icon"]) maxPixelSize:iconPixels];c.accessoryView=nil;c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return c;}
    NSString*p=IKString(entry[@"package"]);NSArray*sources=[self sourcesForPackage:p];BOOL installed=[entry[@"isInstalled"]boolValue];NSUInteger active=0;for(NSDictionary*s in sources)if([self hasLocalSource:IKString(s[@"sourceId"])])active++;c.textLabel.text=IKString(entry[@"name"]);c.detailTextLabel.text=[NSString stringWithFormat:@"%@ · v%@ · %@",[IKString(entry[@"lang"])uppercaseString],IKString(entry[@"versionName"]),installed?(active?[NSString stringWithFormat:@"%lu fuente(s) en este iPad",(unsigned long)active]:@"Instalada en Suwayomi"): @"Disponible para instalar"];[c.icon load:IKString(entry[@"iconURL"]) maxPixelSize:iconPixels];if(!c.extensionAction){c.extensionAction=[UIButton buttonWithType:UIButtonTypeSystem];c.extensionAction.frame=CGRectMake(0,0,128,40);c.extensionAction.tintColor=IKAccent();[c.extensionAction addTarget:self action:@selector(rowAction:) forControlEvents:UIControlEventTouchUpInside];}c.extensionAction.hidden=NO;c.extensionAction.tag=ip.row;NSString*title=self.busy&&[self.busyPackage isEqual:p]?@"Procesando…":(installed?(active?@"Fuentes":@"Añadir"): @"Instalar");[c.extensionAction setTitle:title forState:UIControlStateNormal];c.extensionAction.enabled=!self.busy;c.accessoryView=c.extensionAction;c.accessoryType=UITableViewCellAccessoryNone;return c;
}
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)ip {[t deselectRowAtIndexPath:ip animated:YES];if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0){[self.navigationController pushViewController:[[IKCollectionController alloc]initSource:self.items[ip.row]] animated:YES];return;}[self installOrAdd:self.items[ip.row]];}
- (void)rowAction:(UIButton*)b {if(b.tag<self.items.count)[self installOrAdd:self.items[b.tag]];}
- (void)installOrAdd:(NSDictionary*)entry {if(self.busy)return;NSString*package=IKString(entry[@"package"]);NSArray*sources=[self sourcesForPackage:package];if(![entry[@"isInstalled"]boolValue]){UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Instalar extensión" message:[NSString stringWithFormat:@"Se instalará %@ en Suwayomi para que procese las peticiones. La biblioteca, los filtros y el progreso seguirán únicamente en el iPad.",IKString(entry[@"name"])] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Instalar" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self startInstall:entry];}]];[self presentViewController:a animated:YES completion:nil];return;}if(!sources.count){[self fetch];IKAlert(self,@"Fuentes todavía no publicadas",@"El paquete está instalado pero el bridge aún no ha actualizado el índice con sus fuentes. Vuelve a actualizar en unos segundos.");return;}[self chooseSourceFrom:sources extension:entry];}
- (void)startInstall:(NSDictionary*)entry {NSString*p=IKString(entry[@"package"]);if(!p.length||[p rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-"]invertedSet]].location!=NSNotFound){IKAlert(self,@"Paquete inválido",@"El catálogo contiene un identificador de paquete no válido.");return;}self.busy=YES;self.busyPackage=p;[self.tableView reloadData];[[IKAPI shared]download:[NSString stringWithFormat:@"/install/%@.aix",p] completion:^(NSData*d,NSError*e){if(e){self.busy=NO;self.busyPackage=nil;[self.tableView reloadData];IKAlert(self,@"Instalación",e.localizedDescription);return;}[self waitForCatalogPackage:p attempt:0];}];}
- (void)waitForCatalogPackage:(NSString*)package attempt:(NSInteger)attempt {dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(2*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[[IKAPI shared]download:@"/index.ikisaku.json" completion:^(NSData*d,NSError*e){NSDictionary*j=d?IKDictionary([NSJSONSerialization JSONObjectWithData:d options:0 error:NULL]):@{};NSArray*extensions=IKArray(j[@"extensions"]);NSDictionary*updated=nil;for(NSDictionary*item in extensions)if([IKString(item[@"package"])isEqual:package]){updated=item;break;}if(updated&&[updated[@"isInstalled"]boolValue]&&IKArray(updated[@"sources"]).count){self.all=extensions;self.busy=NO;self.busyPackage=nil;[self filter];[self chooseSourceFrom:IKArray(updated[@"sources"]) extension:updated];return;}if(attempt>=19){self.busy=NO;self.busyPackage=nil;[self.tableView reloadData];IKAlert(self,@"Instalación enviada",@"Suwayomi recibió el paquete, pero sus fuentes todavía no aparecen en el índice. Actualiza el catálogo y vuelve a intentarlo.");return;}[self waitForCatalogPackage:package attempt:attempt+1];}];});}
- (void)chooseSourceFrom:(NSArray*)sources extension:(NSDictionary*)entry {UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Fuentes de la extensión" message:@"Añade fuentes a este iPad o abre las que ya activaste. La selección se guarda localmente." preferredStyle:UIAlertControllerStyleActionSheet];for(NSDictionary*raw in sources){NSString*sid=IKString(raw[@"sourceId"]);NSDictionary*active=nil;for(NSDictionary*local in [[IKStore shared]installedSources])if([IKString(local[@"sourceId"])isEqual:sid]){active=local;break;}NSString*prefix=active?@"Abrir":@"Añadir";NSString*title=[NSString stringWithFormat:@"%@ · %@ · %@",prefix,IKString(raw[@"name"]),[IKString(raw[@"lang"])uppercaseString]];[a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(active)[self.navigationController pushViewController:[[IKCollectionController alloc]initSource:active] animated:YES];else [self activate:raw package:IKString(entry[@"package"]) icon:IKString(entry[@"iconURL"])];}]];}[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=self.view;a.popoverPresentationController.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);[self presentViewController:a animated:YES completion:nil];}
- (void)activate:(NSDictionary*)raw package:(NSString*)package icon:(NSString*)icon {NSString*sid=IKString(raw[@"sourceId"]);if(!sid.length||[self hasLocalSource:sid]){IKAlert(self,@"Fuente ya añadida",@"Esta fuente ya está activada en este iPad.");return;}NSDictionary*descriptor=@{@"id":sid,@"sourceId":sid,@"adapter":@"suwayomi",@"schemaVersion":@1,@"name":IKString(raw[@"name"]),@"lang":IKString(raw[@"lang"]),@"package":package,@"icon":icon,@"supportsLatest":@YES};[[IKStore shared]installSource:descriptor];[self updateCatalogMaps];[self.navigationController pushViewController:[[IKCollectionController alloc]initSource:descriptor] animated:YES];}
- (void)searchBar:(UISearchBar*)s textDidChange:(NSString*)text {NSInteger generation=++self.searchGeneration;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.18*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(generation!=self.searchGeneration)return;if(self.browseMode&&self.browseTabs.selectedSegmentIndex==0)[self showInstalledSources];else [self filter];});}
- (void)searchBarSearchButtonClicked:(UISearchBar*)s {[s resignFirstResponder];}
@end
