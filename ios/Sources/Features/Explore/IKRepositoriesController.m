#import "IKRepositoriesController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKExtensionStoresController.h"


@implementation IKExtensionStoresController
- (instancetype)init {return [super initWithStyle:UITableViewStyleGrouped];}
- (void)viewDidLoad {[super viewDidLoad];self.title=@"Repositorios de extensiones";IKStyleTable(self.tableView);}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return 0;}
- (NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{return @"Ikisaku no cambia repositorios ni ajustes compartidos de Suwayomi. Las fuentes se consultan desde el catálogo público del bridge y los paquetes solo se instalan al solicitarlos.";}
@end

@implementation IKRepositoriesController
- (instancetype)init {return [super initWithStyle:UITableViewStyleGrouped];}
- (void)viewDidLoad {[super viewDidLoad];self.title=@"Catálogo de extensiones";IKStyleTable(self.tableView);}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return 0;}
- (NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{return @"El catálogo de Ikisaku se publica en el bridge. No se agregan URLs de repositorios desde esta app para mantener Suwayomi sin cambios de configuración.";}
@end
