#import "IKSettingsChoiceController.h"
#import "IKTheme.h"

@interface IKSettingsChoiceController ()
@property (nonatomic, copy) NSArray *options;
@property (nonatomic) NSInteger selected;
@property (nonatomic, copy) void (^changed)(NSInteger);
@end

@implementation IKSettingsChoiceController

- (instancetype)initWithTitle:(NSString *)title options:(NSArray *)options selected:(NSInteger)selected changed:(void (^)(NSInteger))changed {
    if ((self = [super initWithStyle:UITableViewStyleGrouped])) {
        self.title = title;
        _options = [options copy];
        _selected = selected;
        _changed = [changed copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    IKStyleTable(self.tableView);
    self.tableView.rowHeight = 60;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.options.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const reuseID = @"choice";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseID];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuseID];
    IKStyleCell(cell);
    cell.textLabel.text = self.options[indexPath.row];
    cell.accessoryType = indexPath.row == self.selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.accessibilityTraits = indexPath.row == self.selected ? UIAccessibilityTraitSelected : UIAccessibilityTraitButton;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    self.selected = indexPath.row;
    if (self.changed) self.changed(self.selected);
    [self.navigationController popViewControllerAnimated:YES];
}

@end
