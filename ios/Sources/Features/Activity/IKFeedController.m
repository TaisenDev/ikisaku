#import "IKFeedController.h"
#import "IKAPI.h"
#import "IKDetailController.h"
#import "IKEmptyView.h"
#import "IKImageView.h"
#import "IKManga.h"
#import "IKReaderController.h"
#import "IKSettingsController.h"
#import "IKStore.h"
#import "IKSync.h"
#import "IKTheme.h"

@interface IKFeedCell : UITableViewCell
@property (nonatomic, strong) IKImageView *cover;
@property (nonatomic, strong) UILabel *mangaTitle;
@property (nonatomic, strong) UILabel *chapterTitle;
- (void)showChapter:(NSDictionary *)chapter history:(BOOL)history;
@end

@implementation IKFeedCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if ((self = [super initWithStyle:style reuseIdentifier:identifier])) {
        IKStyleCell(self);
        _cover = [IKImageView new];
        _cover.clipsToBounds = YES;
        _cover.layer.cornerRadius = 4;
        _cover.contentMode = UIViewContentModeScaleAspectFill;
        _mangaTitle = IKLabel(nil, IKText());
        _mangaTitle.numberOfLines = 2;
        _chapterTitle = IKLabel(nil, IKMuted());
        _chapterTitle.numberOfLines = 2;
        for (UIView *view in @[_cover, _mangaTitle, _chapterTitle]) [self.contentView addSubview:view];
        self.accessoryType = UITableViewCellAccessoryDetailButton;
    }
    return self;
}

- (void)showChapter:(NSDictionary *)chapter history:(BOOL)history {
    NSDictionary *manga = chapter[@"manga"];
    self.mangaTitle.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.chapterTitle.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.mangaTitle.text = IKString(manga[@"title"]);
    NSMutableArray *detail = [NSMutableArray arrayWithObject:IKString(chapter[@"name"])];
    if (history) {
        NSString *state = [chapter[@"isRead"] boolValue] ? @"Leído" : [NSString stringWithFormat:@"Página %ld", (long)[chapter[@"lastPageRead"] integerValue] + 1];
        [detail addObject:state];
    } else if ([chapter[@"priority"] boolValue]) {
        [detail addObject:@"Prioridad"];
    }
    if ([chapter[@"isBookmarked"] boolValue]) [detail addObject:@"Marcador"];
    self.chapterTitle.text = [detail componentsJoinedByString:@" · "];
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", self.mangaTitle.text, self.chapterTitle.text];
    self.accessibilityTraits = UIAccessibilityTraitButton;
    NSString *path = IKString(manga[@"cover"]);
    if (![self.cover.representedPath isEqualToString:path]) [self.cover load:path maxPixelSize:180];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.contentView.bounds.size;
    self.cover.frame = CGRectMake(26, (size.height - 76) / 2, 54, 76);
    const CGFloat x = 96;
    CGFloat width = MAX(0, size.width - x - 20);
    CGFloat title = ceil(MIN(self.mangaTitle.font.lineHeight * 2, [self.mangaTitle sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height));
    CGFloat chapter = ceil(MIN(self.chapterTitle.font.lineHeight * 2, [self.chapterTitle sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height));
    CGFloat top = MAX(2, (size.height - title - chapter - 5) / 2);
    self.mangaTitle.frame = CGRectMake(x, top, width, title);
    self.chapterTitle.frame = CGRectMake(x, top + title + 5, width, chapter);
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self.cover cancel];
    self.cover.image = nil;
}

@end

@interface IKFeedController ()
@property (nonatomic) BOOL historyMode;
@property (nonatomic, copy) NSArray *items;
@property (nonatomic, copy) NSArray *sections;
@property (nonatomic, strong) IKEmptyView *empty;
@property (nonatomic, strong) UILabel *summary;
@property (nonatomic, strong) UISegmentedControl *filter;
@end

@implementation IKFeedController

- (instancetype)initHistory:(BOOL)history {
    if ((self = [super initWithStyle:UITableViewStylePlain])) {
        _historyMode = history;
        self.title = history ? @"Historial" : @"Actualizaciones";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.edgesForExtendedLayout = UIRectEdgeNone;
    IKStyleTable(self.tableView);
    [self.tableView registerClass:[IKFeedCell class] forCellReuseIdentifier:@"chapter"];
    [self createHeader];
    self.empty = [IKEmptyView new];
    self.tableView.backgroundView = self.empty;
    self.refreshControl = [UIRefreshControl new];
    self.refreshControl.tintColor = IKAccent();
    [self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:self.historyMode ? @"Limpiar" : @"Actualizar" style:UIBarButtonItemStylePlain target:self action:@selector(mainAction)];
    if (!self.historyMode) self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Marcar leídos" style:UIBarButtonItemStylePlain target:self action:@selector(markVisibleAsRead)];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(stateChanged) name:@"IKChanged" object:nil];
    [center addObserver:self selector:@selector(stateChanged) name:UIContentSizeCategoryDidChangeNotification object:nil];
    [self reload];
}

- (void)createHeader {
    CGFloat width = self.tableView.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, self.historyMode ? 60 : 110)];
    header.backgroundColor = IKBackground();
    self.summary = IKLabel([UIFont preferredFontForTextStyle:UIFontTextStyleBody], IKText());
    self.summary.frame = CGRectMake(26, 10, width - 52, 40);
    self.summary.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.summary.accessibilityTraits = UIAccessibilityTraitHeader;
    [header addSubview:self.summary];
    if (!self.historyMode) {
        self.filter = [[UISegmentedControl alloc] initWithItems:@[@"Todos", @"Prioridad"]];
        self.filter.frame = CGRectMake(26, 56, width - 52, 44);
        self.filter.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.filter.tintColor = IKAccent();
        [self.filter setTitleTextAttributes:@{NSForegroundColorAttributeName:IKOnAccent()} forState:UIControlStateSelected];
        self.filter.selectedSegmentIndex = [[NSUserDefaults standardUserDefaults] boolForKey:@"updatesPriorityOnly"] ? 1 : 0;
        [self.filter addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventValueChanged];
        [header addSubview:self.filter];
    }
    self.tableView.tableHeaderView = header;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reload];
}

- (void)stateChanged {
    if (self.isViewLoaded && self.view.window && self.navigationController.topViewController == self) [self reload];
}

- (void)filterChanged {
    [[NSUserDefaults standardUserDefaults] setBool:self.filter.selectedSegmentIndex == 1 forKey:@"updatesPriorityOnly"];
    [self reload];
}

- (void)reload {
    self.items = self.historyMode ? [[IKStore shared] history] : [[IKStore shared] updates];
    if (!self.historyMode && self.filter.selectedSegmentIndex == 1) {
        self.items = [self.items filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *chapter, NSDictionary *bindings) {
            return [chapter[@"priority"] boolValue];
        }]];
    }
    self.sections = [self groupByDay:self.items];
    UIFont *headline = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    UIFont *subhead = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.summary.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.tableView.rowHeight = MAX(102, ceil((headline.lineHeight + subhead.lineHeight) * 2 + 20));
    IKSync *sync = [IKSync shared];
    NSString *kind = self.historyMode ? @"lecturas recientes" : @"capítulos nuevos";
    NSString *count = [NSString stringWithFormat:@"%lu %@", (unsigned long)self.items.count, kind];
    if (self.items.count == 1) count = self.historyMode ? @"1 lectura reciente" : @"1 capítulo nuevo";
    if (self.historyMode) {
        self.summary.text = count;
        self.navigationItem.rightBarButtonItem.enabled = self.items.count > 0;
    } else {
        self.summary.text = sync.running ? [NSString stringWithFormat:@"Comprobando %ld de %ld…", (long)sync.complete, (long)sync.total] : count;
        self.navigationItem.rightBarButtonItem.title = sync.running ? @"Cancelar" : @"Actualizar";
        self.navigationItem.leftBarButtonItem.enabled = self.items.count > 0;
    }
    [self showEmptyState];
    [self.tableView reloadData];
}

- (NSArray *)groupByDay:(NSArray *)items {
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *today = [calendar startOfDayForDate:[NSDate date]];
    NSDate *yesterday = [calendar dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:today options:0];
    NSDate *currentDay = nil;
    NSMutableArray *groups = [NSMutableArray new];
    NSMutableArray *rows = nil;
    for (NSDictionary *item in items) {
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:[item[@"localAt"] doubleValue]];
        NSDate *day = [calendar startOfDayForDate:date];
        if (![day isEqualToDate:currentDay]) {
            currentDay = day;
            NSString *title = [day isEqualToDate:today] ? @"Hoy" : ([day isEqualToDate:yesterday] ? @"Ayer" : IKDate(item[@"localAt"]));
            rows = [NSMutableArray new];
            [groups addObject:@{@"title":title, @"rows":rows}];
        }
        [rows addObject:item];
    }
    return groups;
}

- (void)showEmptyState {
    self.empty.hidden = self.items.count > 0;
    if (self.items.count) return;
    self.empty.action = nil;
    if (self.historyMode) {
        [self.empty showTitle:@"Todavía no hay lecturas" message:@"Abre un manga desde tu biblioteca o explora una fuente para empezar." button:@"Ir a Biblioteca"];
        __weak typeof(self) weakSelf = self;
        self.empty.action = ^{ weakSelf.tabBarController.selectedIndex = 0; };
    } else if ([IKSync shared].running) {
        [self.empty showTitle:@"Buscando novedades…" message:@"Los capítulos nuevos aparecerán aquí a medida que se comprueben." button:nil];
    } else if (self.filter.selectedSegmentIndex == 1) {
        [self.empty showTitle:@"Sin novedades prioritarias" message:@"Prioriza mangas desde su ficha para seguir sus próximos capítulos aquí." button:nil];
    } else {
        [self.empty showTitle:@"Sin novedades pendientes" message:@"Toca Actualizar para buscar capítulos en tu biblioteca." button:nil];
    }
}

- (void)mainAction {
    if (!self.historyMode) {
        if ([IKSync shared].running) [[IKSync shared] cancel];
        else [self refresh];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Limpiar historial" message:@"Se borrará la lista de lecturas recientes. El progreso y los marcadores seguirán disponibles en la ficha de cada manga." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Limpiar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) { [[IKStore shared] clearHistory]; }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)refresh {
    if (self.historyMode || [IKSync shared].running) {
        [self.refreshControl endRefreshing];
        [self reload];
        return;
    }
    if (![[IKAPI shared] baseURL].length) {
        [self.refreshControl endRefreshing];
        [self.navigationController pushViewController:[[IKSettingsController alloc] initConnection] animated:YES];
        return;
    }
    [[IKSync shared] startLimit:0 completion:^(NSInteger added) {
        [self.refreshControl endRefreshing];
        IKSync *sync = [IKSync shared];
        if (sync.lastError.length && !sync.cancelled) IKAlert(self, @"Actualización incompleta", sync.lastError);
        [self reload];
    }];
}

- (void)markVisibleAsRead {
    NSArray *visible = [self.items copy];
    BOOL filtered = self.filter.selectedSegmentIndex == 1;
    NSString *message = filtered ? @"Se marcarán solo los capítulos de los mangas prioritarios que aparecen aquí." : @"Se marcarán los capítulos nuevos de esta lista. El cambio se guarda en este iPad.";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Marcar novedades como leídas" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Marcar leídos" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [[IKStore shared] setRead:YES chapters:visible];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return [self.sections[section][@"rows"] count]; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return self.sections[section][@"title"]; }

- (NSDictionary *)chapterAt:(NSIndexPath *)indexPath { return self.sections[indexPath.section][@"rows"][indexPath.row]; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    IKFeedCell *cell = [tableView dequeueReusableCellWithIdentifier:@"chapter" forIndexPath:indexPath];
    [cell showChapter:[self chapterAt:indexPath] history:self.historyMode];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *chapter = [self chapterAt:indexPath];
    NSArray *chapters = [[IKStore shared] chapters:chapter[@"mangaId"]];
    NSUInteger index = [chapters indexOfObjectPassingTest:^BOOL(NSDictionary *stored, NSUInteger index, BOOL *stop) {
        return [stored[@"id"] isEqual:chapter[@"id"]];
    }];
    if (index == NSNotFound) {
        IKAlert(self, @"Capítulo no disponible", @"La fuente ya no incluye este capítulo. Abre la ficha del manga para consultar los capítulos disponibles.");
        return;
    }
    IKReaderController *reader = [[IKReaderController alloc] initManga:chapter[@"manga"] chapters:chapters index:index];
    [self.navigationController pushViewController:reader animated:YES];
}

- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    [self.navigationController pushViewController:[[IKDetailController alloc] initManga:[self chapterAt:indexPath][@"manga"]] animated:YES];
}

- (NSArray *)tableView:(UITableView *)tableView editActionsForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.historyMode) return @[];
    NSDictionary *chapter = [self chapterAt:indexPath];
    UITableViewRowAction *read = [UITableViewRowAction rowActionWithStyle:UITableViewRowActionStyleNormal title:@"Leído" handler:^(UITableViewRowAction *action, NSIndexPath *path) {
        [[IKStore shared] setRead:YES chapter:chapter];
    }];
    return @[read];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

@end
