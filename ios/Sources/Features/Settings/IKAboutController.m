#import "IKAboutController.h"
#import "IKTheme.h"

static NSString *const IKAuthorURL = @"https://github.com/TaisenDev";

@implementation IKAboutController

- (instancetype)init { return [super initWithStyle:UITableViewStyleGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Acerca de Ikisaku";
    IKStyleTable(self.tableView);
    self.tableView.rowHeight = 60;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return @"Ikisaku para iPad"; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section { return @"Biblioteca, historial y progreso se guardan en el dispositivo."; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 3; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    IKStyleCell(cell);
    cell.textLabel.text = @[@"Versión", @"TaisenDev en GitHub", @"Copiar enlace al perfil"][indexPath.row];
    if (indexPath.row == 0) {
        cell.detailTextLabel.text = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else {
        cell.textLabel.textColor = IKAccent();
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row == 1) [[UIApplication sharedApplication] openURL:[NSURL URLWithString:IKAuthorURL]];
    if (indexPath.row == 2) {
        [UIPasteboard generalPasteboard].string = IKAuthorURL;
        IKAlert(self, @"Enlace copiado", @"El perfil de TaisenDev ya está en el portapapeles.");
    }
}

@end
