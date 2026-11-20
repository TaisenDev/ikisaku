#import "IKTableController.h"
#import "IKTheme.h"

@implementation IKTableController
- (void)tableView:(UITableView*)table willDisplayHeaderView:(UIView*)view forSection:(NSInteger)section {if([view isKindOfClass:[UITableViewHeaderFooterView class]]){UITableViewHeaderFooterView*h=(UITableViewHeaderFooterView*)view;h.textLabel.textColor=IKMuted();h.contentView.backgroundColor=IKBackground();}}
- (void)tableView:(UITableView*)table willDisplayFooterView:(UIView*)view forSection:(NSInteger)section {if([view isKindOfClass:[UITableViewHeaderFooterView class]]){UITableViewHeaderFooterView*h=(UITableViewHeaderFooterView*)view;h.textLabel.textColor=IKMuted();h.contentView.backgroundColor=IKBackground();}}
@end
