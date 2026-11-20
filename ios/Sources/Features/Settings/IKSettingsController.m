#import "IKSettingsController.h"
#import "IKAPI.h"
#import "IKAppDelegate.h"
#import "IKManga.h"
#import "IKSettingsChoiceController.h"
#import "IKTheme.h"

typedef NS_ENUM(NSInteger, IKSettingsArea) {
    IKSettingsAreaConnection,
    IKSettingsAreaReader,
    IKSettingsAreaUpdates
};

static NSString *const IKReaderAwakeKey = @"readerKeepAwake";

@interface IKSettingsController ()
@property (nonatomic) IKSettingsArea area;
@property (nonatomic, copy) NSString *connectionStatus;
@property (nonatomic, strong) NSURLSessionDataTask *diagnosticTask;
@property (nonatomic) BOOL checkingConnection;
@property (nonatomic) NSUInteger diagnosticVersion;
@end

@implementation IKSettingsController

- (instancetype)initConnection { return [self initWithArea:IKSettingsAreaConnection]; }
- (instancetype)initReader { return [self initWithArea:IKSettingsAreaReader]; }
- (instancetype)initUpdates { return [self initWithArea:IKSettingsAreaUpdates]; }

- (instancetype)initWithArea:(IKSettingsArea)area {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) _area = area;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @[@"Conexión del bridge", @"Lector", @"Novedades y avisos"][self.area];
    IKStyleTable(self.tableView);
    self.tableView.rowHeight = 64;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.area == IKSettingsAreaUpdates ? 2 : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.area == IKSettingsAreaReader || self.area == IKSettingsAreaConnection) return 3;
    return section == 0 ? 3 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.area == IKSettingsAreaConnection) return @"Servidor privado";
    if (self.area == IKSettingsAreaReader) return @"Presentación";
    return section == 0 ? @"Comprobación de capítulos" : @"Avisos del iPad";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (self.area == IKSettingsAreaConnection) return @"El catálogo y las páginas se consultan en tu bridge. Biblioteca, filtros e historial se guardan en este iPad.";
    if (self.area == IKSettingsAreaReader) return @"Pellizca o toca dos veces para acercar. Un toque en el centro despeja la página.";
    if (section == 0) return @"Al abrir Ikisaku se comprueban capítulos si venció el intervalo. iOS 8 decide cuándo hacerlo con la app suspendida.";
    return @"El sonido y la insignia dependen de los permisos de Ikisaku en los Ajustes del iPad.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const reuseID = @"preference";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseID];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:reuseID];
    IKStyleCell(cell);
    cell.detailTextLabel.text = nil;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    switch (self.area) {
        case IKSettingsAreaConnection: [self configureConnectionRow:cell index:indexPath.row]; break;
        case IKSettingsAreaReader: [self configureReaderRow:cell index:indexPath.row]; break;
        case IKSettingsAreaUpdates: [self configureUpdatesRow:cell indexPath:indexPath]; break;
    }
    return cell;
}

- (void)configureConnectionRow:(UITableViewCell *)cell index:(NSInteger)index {
    BOOL hasBridge = [[IKAPI shared] baseURL].length > 0;
    if (index == 0) {
        cell.textLabel.text = @"Configuración";
        cell.detailTextLabel.text = hasBridge ? @"HTTPS" : @"Sin configurar";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (index == 1) {
        cell.textLabel.text = hasBridge ? @"Editar dirección y credencial" : @"Configurar dirección y credencial";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @"Comprobar catálogo";
        cell.textLabel.textColor = hasBridge && !self.checkingConnection ? IKAccent() : IKMuted();
        cell.detailTextLabel.text = self.checkingConnection ? @"Comprobando…" : self.connectionStatus;
        if (!hasBridge || self.checkingConnection) cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
}

- (void)configureReaderRow:(UITableViewCell *)cell index:(NSInteger)index {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (index == 0) {
        cell.textLabel.text = @"Modo de lectura";
        cell.detailTextLabel.text = [defaults integerForKey:@"readerMode"] == 1 ? @"Por páginas" : @"Desplazamiento vertical";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (index == 1) {
        cell.textLabel.text = @"Dirección horizontal";
        cell.detailTextLabel.text = [defaults boolForKey:@"readerRTL"] ? @"Derecha a izquierda" : @"Izquierda a derecha";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @"Mantener pantalla activa al leer";
        [self installSwitchOnCell:cell key:IKReaderAwakeKey action:@selector(screenAwakeChanged:)];
    }
}

- (void)configureUpdatesRow:(UITableViewCell *)cell indexPath:(NSIndexPath *)indexPath {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Comprobación automática";
            [self installSwitchOnCell:cell key:@"autoCheck" action:@selector(automaticChanged:)];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Intervalo";
            NSInteger hours = [defaults integerForKey:@"checkInterval"] / 3600;
            cell.detailTextLabel.text = [self intervalLabel:hours ?: 24];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Última comprobación";
            NSDate *date = [defaults objectForKey:@"lastCheck"];
            cell.detailTextLabel.text = [date isKindOfClass:[NSDate class]] ? IKDate(@(date.timeIntervalSince1970)) : @"Sin comprobaciones";
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
    } else if (indexPath.row == 0) {
        cell.textLabel.text = @"Avisar de capítulos nuevos";
        [self installSwitchOnCell:cell key:@"notifyUpdates" action:@selector(notificationsChanged:)];
    } else {
        cell.textLabel.text = @"Enviar notificación de prueba";
        cell.textLabel.textColor = IKAccent();
    }
}

- (void)installSwitchOnCell:(UITableViewCell *)cell key:(NSString *)key action:(SEL)action {
    UISwitch *control = [UISwitch new];
    control.onTintColor = IKAccent();
    control.on = [[NSUserDefaults standardUserDefaults] boolForKey:key];
    control.accessibilityLabel = cell.textLabel.text;
    [control addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = control;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.area == IKSettingsAreaConnection) {
        if (indexPath.row == 1) [self editConnection];
        if (indexPath.row == 2) [self checkConnection];
    } else if (self.area == IKSettingsAreaReader) {
        if (indexPath.row == 0) [self selectReaderMode];
        if (indexPath.row == 1) [self selectReaderDirection];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        [self selectInterval];
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        [(IKAppDelegate *)[UIApplication sharedApplication].delegate sendTestNotification];
    }
}

- (void)editConnection {
    IKAPI *api = [IKAPI shared];
    NSString *currentAddress = [api baseURL];
    UIAlertController *form = [UIAlertController alertControllerWithTitle:@"Conexión del bridge" message:@"La credencial se conserva si la dirección sigue igual y dejas su campo vacío." preferredStyle:UIAlertControllerStyleAlert];
    [form addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = currentAddress;
        field.placeholder = @"https://servidor.example";
        field.accessibilityLabel = @"Dirección HTTPS";
        field.keyboardType = UIKeyboardTypeURL;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [form addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"Credencial nueva";
        field.accessibilityLabel = @"Credencial nueva";
        field.secureTextEntry = YES;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakForm = form;
    [form addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [form addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSArray *fields = weakForm.textFields;
        [weakSelf saveAddress:[fields[0] text] token:[fields[1] text] current:currentAddress];
    }]];
    [self presentViewController:form animated:YES completion:nil];
}

- (void)saveAddress:(NSString *)address token:(NSString *)token current:(NSString *)current {
    NSCharacterSet *space = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    address = [address stringByTrimmingCharactersInSet:space];
    token = [token stringByTrimmingCharactersInSet:space];
    NSURLComponents *components = address.length ? [NSURLComponents componentsWithString:address] : nil;
    BOOL valid = [components.scheme.lowercaseString isEqualToString:@"https"] && components.host.length && components.URL;
    if (!valid || components.user.length || components.password.length || components.query || components.fragment) {
        [self showConnectionFormError:@"Ingresa la dirección HTTPS completa de tu bridge, sin usuario, contraseña ni parámetros."];
        return;
    }
    if ([token rangeOfCharacterFromSet:space].location != NSNotFound && token.length) {
        [self showConnectionFormError:@"La credencial no puede tener espacios ni saltos de línea."];
        return;
    }
    components.scheme = @"https";
    components.host = components.host.lowercaseString;
    address = components.string;
    while ([address hasSuffix:@"/"]) address = [address substringToIndex:address.length - 1];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![current isEqualToString:address] || token.length) {
        [defaults setObject:address forKey:@"bridgeURL"];
        [defaults setObject:token ?: @"" forKey:@"bridgeToken"];
    }
    self.diagnosticVersion++;
    [self.diagnosticTask cancel];
    self.diagnosticTask = nil;
    self.checkingConnection = NO;
    self.connectionStatus = nil;
    IKChanged();
    [self.tableView reloadData];
}

- (void)showConnectionFormError:(NSString *)message {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        IKAlert(self, @"Revisar conexión", message);
    });
}

- (void)checkConnection {
    if (![[IKAPI shared] baseURL].length || self.checkingConnection) return;
    self.checkingConnection = YES;
    NSUInteger version = ++self.diagnosticVersion;
    [self.tableView reloadData];
    __weak typeof(self) weakSelf = self;
    self.diagnosticTask = [[IKAPI shared] download:@"/index.ikisaku.json" completion:^(NSData *data, NSError *error) {
        IKSettingsController *strongSelf = weakSelf;
        if (!strongSelf || strongSelf.diagnosticVersion != version) return;
        NSDictionary *catalog = IKDictionary(data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil);
        BOOL readable = !error && [catalog[@"formatVersion"] integerValue] == 1 && [catalog[@"extensions"] isKindOfClass:[NSArray class]];
        strongSelf.checkingConnection = NO;
        strongSelf.diagnosticTask = nil;
        strongSelf.connectionStatus = readable ? @"Accesible" : @"Revisar conexión";
        [strongSelf.tableView reloadData];
        if (!readable) IKAlert(strongSelf, @"Catálogo inaccesible", @"Comprueba la red, la dirección HTTPS y la credencial configurada para este bridge.");
    }];
}

- (void)selectReaderMode {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    IKSettingsChoiceController *choices = [[IKSettingsChoiceController alloc] initWithTitle:@"Modo de lectura" options:@[@"Desplazamiento vertical", @"Por páginas"] selected:[defaults integerForKey:@"readerMode"] changed:^(NSInteger index) {
        [defaults setInteger:index forKey:@"readerMode"];
    }];
    [self.navigationController pushViewController:choices animated:YES];
}

- (void)selectReaderDirection {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    IKSettingsChoiceController *choices = [[IKSettingsChoiceController alloc] initWithTitle:@"Dirección horizontal" options:@[@"Izquierda a derecha", @"Derecha a izquierda"] selected:[defaults boolForKey:@"readerRTL"] changed:^(NSInteger index) {
        [defaults setBool:index == 1 forKey:@"readerRTL"];
    }];
    [self.navigationController pushViewController:choices animated:YES];
}

- (NSString *)intervalLabel:(NSInteger)hours {
    return hours == 1 ? @"Cada hora" : [NSString stringWithFormat:@"Cada %ld horas", (long)hours];
}

- (void)selectInterval {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSArray *hours = @[@1, @6, @12, @24];
    NSInteger selected = [hours indexOfObject:@([defaults integerForKey:@"checkInterval"] / 3600)];
    if (selected == NSNotFound) selected = 3;
    NSMutableArray *labels = [NSMutableArray new];
    for (NSNumber *value in hours) [labels addObject:[self intervalLabel:value.integerValue]];
    IKSettingsChoiceController *choices = [[IKSettingsChoiceController alloc] initWithTitle:@"Intervalo de comprobación" options:labels selected:selected changed:^(NSInteger index) {
        [defaults setInteger:[hours[index] integerValue] * 3600 forKey:@"checkInterval"];
    }];
    [self.navigationController pushViewController:choices animated:YES];
}

- (void)screenAwakeChanged:(UISwitch *)control {
    [[NSUserDefaults standardUserDefaults] setBool:control.on forKey:IKReaderAwakeKey];
}

- (void)automaticChanged:(UISwitch *)control {
    [[NSUserDefaults standardUserDefaults] setBool:control.on forKey:@"autoCheck"];
    [[UIApplication sharedApplication] setMinimumBackgroundFetchInterval:control.on ? UIApplicationBackgroundFetchIntervalMinimum : UIApplicationBackgroundFetchIntervalNever];
}

- (void)notificationsChanged:(UISwitch *)control {
    [[NSUserDefaults standardUserDefaults] setBool:control.on forKey:@"notifyUpdates"];
    UIApplication *app = [UIApplication sharedApplication];
    if (control.on) {
        [app registerUserNotificationSettings:[UIUserNotificationSettings settingsForTypes:UIUserNotificationTypeAlert | UIUserNotificationTypeBadge | UIUserNotificationTypeSound categories:nil]];
        IKChanged();
    } else {
        app.applicationIconBadgeNumber = 0;
    }
}

- (void)dealloc {
    [self.diagnosticTask cancel];
}

@end
