#import "IKLibraryController.h"
#import "IKAPI.h"
#import "IKCoverCell.h"
#import "IKDetailController.h"
#import "IKEmptyView.h"
#import "IKLibraryHeader.h"
#import "IKLibraryPreferences.h"
#import "IKManga.h"
#import "IKReaderController.h"
#import "IKSettingsController.h"
#import "IKStore.h"
#import "IKSync.h"
#import "IKTheme.h"

static NSString *const IKLibraryMangaReuseID = @"library-manga";
static NSString *const IKLibraryHeaderReuseID = @"library-header";
static NSString *const IKLibraryEmptyReuseID = @"library-empty";

@interface IKLibraryEmptyFooter : UICollectionReusableView
@property (nonatomic, strong) IKEmptyView *emptyView;
@end

@implementation IKLibraryEmptyFooter
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _emptyView = [[IKEmptyView alloc] initWithFrame:self.bounds];
        _emptyView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_emptyView];
    }
    return self;
}
@end

@interface IKLibraryController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchBarDelegate>
@property (nonatomic, strong) UICollectionView *grid;
@property (nonatomic, strong) UICollectionViewFlowLayout *layout;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) IKLibraryPreferences *preferences;
@property (nonatomic, strong) NSArray *library;
@property (nonatomic, strong) NSArray *visibleItems;
@property (nonatomic, strong) NSDictionary *continuation;
@property (nonatomic) NSUInteger updates;
@property (nonatomic) BOOL searching;
@end

@implementation IKLibraryController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.edgesForExtendedLayout = UIRectEdgeNone;
    self.automaticallyAdjustsScrollViewInsets = NO;
    self.title = @"Biblioteca";
    self.view.backgroundColor = IKBackground();
    self.preferences = [IKLibraryPreferences new];

    self.layout = [UICollectionViewFlowLayout new];
    self.layout.sectionInset = UIEdgeInsetsMake(18, 26, 24, 26);
    self.layout.minimumInteritemSpacing = 18;
    self.layout.minimumLineSpacing = 19;
    self.grid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:self.layout];
    self.grid.backgroundColor = IKBackground();
    self.grid.dataSource = self;
    self.grid.delegate = self;
    self.grid.alwaysBounceVertical = YES;
    self.grid.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    self.grid.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.grid registerClass:[IKCoverCell class] forCellWithReuseIdentifier:IKLibraryMangaReuseID];
    [self.grid registerClass:[IKLibraryHeader class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:IKLibraryHeaderReuseID];
    [self.grid registerClass:[IKLibraryEmptyFooter class] forSupplementaryViewOfKind:UICollectionElementKindSectionFooter withReuseIdentifier:IKLibraryEmptyReuseID];
    [self.view addSubview:self.grid];

    self.refreshControl = [UIRefreshControl new];
    self.refreshControl.tintColor = IKAccent();
    [self.refreshControl addTarget:self action:@selector(checkUpdates) forControlEvents:UIControlEventValueChanged];
    [self.grid addSubview:self.refreshControl];

    self.searchBar = [UISearchBar new];
    self.searchBar.delegate = self;
    self.searchBar.placeholder = @"Título, autor o fuente";
    self.searchBar.barStyle = UIBarStyleBlack;
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.tintColor = IKAccent();
    self.searchBar.showsCancelButton = YES;
    self.searchBar.hidden = YES;
    [self.view addSubview:self.searchBar];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:IKIcon(@"search") style:UIBarButtonItemStylePlain target:self action:@selector(toggleSearch)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"Buscar en la biblioteca";

    NSNotificationCenter *notifications = [NSNotificationCenter defaultCenter];
    [notifications addObserver:self selector:@selector(stateChanged) name:@"IKChanged" object:nil];
    [notifications addObserver:self selector:@selector(stateChanged) name:UIContentSizeCategoryDidChangeNotification object:nil];
    [self reloadLibrary];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadLibrary];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat searchHeight = self.searching ? 52 : 0;
    CGSize size = self.view.bounds.size;
    self.searchBar.frame = CGRectMake(18, 0, size.width - 36, searchHeight);
    CGRect gridFrame = CGRectMake(0, searchHeight, size.width, MAX(0, size.height - searchHeight));
    if (!CGRectEqualToRect(gridFrame, self.grid.frame)) {
        self.grid.frame = gridFrame;
        [self.layout invalidateLayout];
    }
}

- (void)reloadLibrary {
    IKStore *store = [IKStore shared];
    self.library = [store library];
    self.continuation = [store recentContinuation];
    self.updates = [store updateCount];
    [self applyFilters];
}

- (void)applyFilters {
    NSString *query = [self.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.visibleItems = [self.preferences visibleItemsInLibrary:self.library query:query];
    [self.layout invalidateLayout];
    [self.grid reloadData];
}

- (void)stateChanged {
    if (self.isViewLoaded && self.view.window && self.navigationController.topViewController == self) [self reloadLibrary];
}

- (BOOL)showsOverview {
    return !self.searching && (self.library.count || self.continuation || [IKSync shared].running);
}

- (void)setSearchVisible:(BOOL)visible focus:(BOOL)focus {
    self.searching = visible;
    self.searchBar.hidden = !visible;
    if (!visible) {
        self.searchBar.text = @"";
        [self.searchBar resignFirstResponder];
    }
    [self.view setNeedsLayout];
    [self applyFilters];
    [self.grid setContentOffset:CGPointZero animated:NO];
    if (visible && focus) [self.searchBar becomeFirstResponder];
}

- (void)toggleSearch { [self setSearchVisible:!self.searching focus:YES]; }
- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar { [self setSearchVisible:NO focus:NO]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar { [searchBar resignFirstResponder]; }
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText { [self applyFilters]; }

- (void)changeFilter:(UISegmentedControl *)sender {
    self.preferences.filter = sender.selectedSegmentIndex;
    [self applyFilters];
}

- (void)chooseOrder:(UIButton *)sender {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Ordenar la biblioteca" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *titles = [IKLibraryPreferences orderTitles];
    for (NSUInteger index = 0; index < titles.count; index++) {
        [menu addAction:[UIAlertAction actionWithTitle:titles[index] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            self.preferences.order = index;
            [self applyFilters];
        }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    menu.popoverPresentationController.sourceView = sender;
    menu.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)checkUpdates {
    if ([IKSync shared].running) {
        [self.refreshControl endRefreshing];
        return;
    }
    if (![[IKAPI shared] baseURL].length || !self.library.count) {
        [self.refreshControl endRefreshing];
        return;
    }
    [[IKSync shared] startLimit:0 completion:^(NSInteger added) {
        [self.refreshControl endRefreshing];
        if ([IKSync shared].lastError.length) IKAlert(self, @"Actualización incompleta", [IKSync shared].lastError);
    }];
}

- (void)resumeReading {
    NSDictionary *manga = self.continuation[@"manga"];
    NSNumber *chapterID = self.continuation[@"chapter"][@"id"];
    NSArray *chapters = [[IKStore shared] chapters:manga[@"id"]];
    NSUInteger index = [chapters indexOfObjectPassingTest:^BOOL(NSDictionary *chapter, NSUInteger index, BOOL *stop) {
        return [chapter[@"id"] isEqual:chapterID];
    }];
    if (index != NSNotFound) {
        [self.navigationController pushViewController:[[IKReaderController alloc] initManga:manga chapters:chapters index:index] animated:YES];
    } else {
        [self reloadLibrary];
    }
}

- (void)openUpdates { self.tabBarController.selectedIndex = 1; }
- (void)explore { self.tabBarController.selectedIndex = 3; }

- (void)configureBridge {
    self.tabBarController.selectedIndex = 4;
    UINavigationController *navigation = (UINavigationController *)self.tabBarController.selectedViewController;
    [navigation popToRootViewControllerAnimated:NO];
    [navigation pushViewController:[[IKSettingsController alloc] initConnection] animated:YES];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.visibleItems.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    IKCoverCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:IKLibraryMangaReuseID forIndexPath:indexPath];
    [cell showManga:self.visibleItems[indexPath.item] library:YES];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [self.searchBar resignFirstResponder];
    [collectionView deselectItemAtIndexPath:indexPath animated:NO];
    [self.navigationController pushViewController:[[IKDetailController alloc] initManga:self.visibleItems[indexPath.item]] animated:YES];
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat width = collectionView.bounds.size.width;
    NSInteger columns = width >= 950 ? 4 : (width >= 650 ? 3 : 2);
    CGFloat available = width - self.layout.sectionInset.left - self.layout.sectionInset.right - self.layout.minimumInteritemSpacing * (columns - 1);
    return [IKCoverCell sizeForWidth:MAX(1, floor(available / columns))];
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout referenceSizeForHeaderInSection:(NSInteger)section {
    return CGSizeMake(collectionView.bounds.size.width, [IKLibraryHeader heightWithOverview:[self showsOverview] continuation:self.continuation != nil]);
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout referenceSizeForFooterInSection:(NSInteger)section {
    if (self.visibleItems.count) return CGSizeZero;
    return CGSizeMake(collectionView.bounds.size.width, 260);
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    if ([kind isEqualToString:UICollectionElementKindSectionFooter]) {
        IKLibraryEmptyFooter *footer = [collectionView dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:IKLibraryEmptyReuseID forIndexPath:indexPath];
        [self configureEmptyView:footer.emptyView];
        return footer;
    }

    IKLibraryHeader *header = [collectionView dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:IKLibraryHeaderReuseID forIndexPath:indexPath];
    [header showTotal:self.library.count visible:self.visibleItems.count filter:self.preferences.filter order:[IKLibraryPreferences orderTitles][self.preferences.order]];
    IKSync *sync = [IKSync shared];
    NSString *status = sync.running ? [NSString stringWithFormat:@"Comprobando %ld de %ld…", (long)sync.complete, (long)sync.total] : nil;
    [header showOverview:[self showsOverview] continuation:self.continuation updates:self.updates progress:status];
    [header.orderButton addTarget:self action:@selector(chooseOrder:) forControlEvents:UIControlEventTouchUpInside];
    [header.filterControl addTarget:self action:@selector(changeFilter:) forControlEvents:UIControlEventValueChanged];
    [header.resumeButton addTarget:self action:@selector(resumeReading) forControlEvents:UIControlEventTouchUpInside];
    [header.updatesButton addTarget:self action:@selector(openUpdates) forControlEvents:UIControlEventTouchUpInside];
    return header;
}

- (void)configureEmptyView:(IKEmptyView *)empty {
    __weak typeof(self) weakSelf = self;
    if (!self.library.count) {
        BOOL hasConnection = [[IKAPI shared] baseURL].length > 0;
        [empty showTitle:@"Tu biblioteca está vacía"
                message:hasConnection ? @"Abre una fuente y guarda los mangas que quieras leer desde su ficha." : @"Conecta tu bridge de Ikisaku para explorar fuentes y guardar tus primeras lecturas."
                 button:hasConnection ? @"Explorar fuentes" : @"Configurar bridge"];
        empty.action = ^{ if (hasConnection) [weakSelf explore]; else [weakSelf configureBridge]; };
    } else if (self.preferences.filter == IKLibraryFilterPriority && !self.searchBar.text.length) {
        [empty showTitle:@"Todavía no hay prioridades" message:@"Abre la ficha de un manga de tu biblioteca y toca Priorizar para mantenerlo a mano." button:@"Ver toda la biblioteca"];
        empty.action = ^{ [weakSelf resetFilters]; };
    } else {
        [empty showTitle:@"Sin títulos en esta vista" message:@"Cambia el filtro o prueba con otro título, autor o fuente." button:@"Ver toda la biblioteca"];
        empty.action = ^{ [weakSelf resetFilters]; };
    }
}

- (void)resetFilters {
    self.preferences.filter = IKLibraryFilterAll;
    [self setSearchVisible:NO focus:NO];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
