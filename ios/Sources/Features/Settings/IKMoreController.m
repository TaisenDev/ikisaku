#import "IKMoreController.h"
#import "IKAPI.h"
#import "IKAboutController.h"
#import "IKBackupExporter.h"
#import "IKExtensionsController.h"
#import "IKImageView.h"
#import "IKSettingsController.h"
#import "IKStore.h"
#import "IKTheme.h"

typedef NS_ENUM(NSInteger, IKMoreSection) {
    IKMoreSectionPreferences,
    IKMoreSectionSources,
    IKMoreSectionStorage,
    IKMoreSectionAbout,
    IKMoreSectionCount
};

@interface IKMoreController ()
@property (nonatomic) BOOL exporting;
@end

@implementation IKMoreController

- (instancetype)init { return [super initWithStyle:UITableViewStyleGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Más";
    IKStyleTable(self.tableView);
    self.tableView.rowHeight = 60;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return IKMoreSectionCount; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Ajustes", @"Fuentes", @"Datos del iPad", @"Información"][section];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section == IKMoreSectionStorage ? @"Las copias incluyen la biblioteca, los marcadores y el progreso. Vaciar la caché libera imágenes temporales." : nil;
}

- (NSArray *)labelsForSection:(IKMoreSection)section {
    switch (section) {
        case IKMoreSectionPreferences: return @[@"Lector", @"Novedades y avisos", @"Conexión del bridge"];
        case IKMoreSectionSources: return @[@"Mis fuentes", @"Catálogo de extensiones"];
        case IKMoreSectionStorage: return @[self.exporting ? @"Preparando copia…" : @"Exportar biblioteca", @"Vaciar caché de imágenes"];
        case IKMoreSectionAbout: return @[@"Acerca de Ikisaku"];
        case IKMoreSectionCount: return @[];
    }
    return @[];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self labelsForSection:section].count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const reuseID = @"more";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseID];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:reuseID];
    IKStyleCell(cell);
    cell.textLabel.text = [self labelsForSection:indexPath.section][indexPath.row];
    cell.detailTextLabel.text = nil;
    cell.accessoryType = indexPath.section == IKMoreSectionStorage ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (indexPath.section == IKMoreSectionSources && indexPath.row == 0) {
        NSUInteger count = [[IKStore shared] installedSources].count;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu", (unsigned long)count];
    } else if (indexPath.section == IKMoreSectionPreferences && indexPath.row == 2) {
        cell.detailTextLabel.text = [[IKAPI shared] baseURL].length ? @"Configurada" : @"Sin configurar";
    } else if (indexPath.section == IKMoreSectionStorage && indexPath.row == 0 && self.exporting) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.textColor = IKMuted();
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == IKMoreSectionPreferences) {
        [self openPreferences:indexPath.row];
    } else if (indexPath.section == IKMoreSectionSources) {
        [self openSourcesCatalog:indexPath.row == 1];
    } else if (indexPath.section == IKMoreSectionStorage) {
        if (indexPath.row == 0) [self exportLibraryAtIndexPath:indexPath];
        else [self clearImageCache];
    } else {
        [self.navigationController pushViewController:[IKAboutController new] animated:YES];
    }
}

- (void)openPreferences:(NSInteger)row {
    IKSettingsController *settings;
    switch (row) {
        case 0: settings = [[IKSettingsController alloc] initReader]; break;
        case 1: settings = [[IKSettingsController alloc] initUpdates]; break;
        default: settings = [[IKSettingsController alloc] initConnection]; break;
    }
    [self.navigationController pushViewController:settings animated:YES];
}

- (void)openSourcesCatalog:(BOOL)catalog {
    self.tabBarController.selectedIndex = 3;
    UINavigationController *navigation = (UINavigationController *)self.tabBarController.selectedViewController;
    [navigation popToRootViewControllerAnimated:NO];
    IKExtensionsController *explore = navigation.viewControllers.firstObject;
    if (catalog) [explore selectExtensions];
    else [explore selectSources];
}

- (void)clearImageCache {
    [IKImageView clearMemory];
    [[IKAPI shared].session.configuration.URLCache removeAllCachedResponses];
    [[IKAPI shared].imageSession.configuration.URLCache removeAllCachedResponses];
    IKAlert(self, @"Caché vaciada", @"Las imágenes volverán a cargarse cuando las abras.");
}

- (void)exportLibraryAtIndexPath:(NSIndexPath *)indexPath {
    if (self.exporting) return;
    self.exporting = YES;
    [self.tableView reloadData];
    [IKBackupExporter exportLibrary:^(NSURL *backup) {
        self.exporting = NO;
        [self.tableView reloadData];
        if (!backup) {
            IKAlert(self, @"No se pudo exportar la biblioteca", @"Inténtalo otra vez cuando termine la actualización de capítulos.");
            return;
        }
        if (!self.view.window || self.navigationController.topViewController != self || self.presentedViewController) {
            [[NSFileManager defaultManager] removeItemAtURL:[backup URLByDeletingLastPathComponent] error:NULL];
            return;
        }
        UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[backup] applicationActivities:nil];
        CGRect row = [self.tableView rectForRowAtIndexPath:indexPath];
        CGRect anchor = CGRectIntersection(self.tableView.bounds, row);
        share.popoverPresentationController.sourceView = self.tableView;
        share.popoverPresentationController.sourceRect = CGRectIsEmpty(anchor) ? self.tableView.bounds : anchor;
        share.completionWithItemsHandler = ^(NSString *type, BOOL completed, NSArray *items, NSError *error) {
            [[NSFileManager defaultManager] removeItemAtURL:[backup URLByDeletingLastPathComponent] error:NULL];
        };
        [self presentViewController:share animated:YES completion:nil];
    }];
}

@end
