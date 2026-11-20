#pragma once
#import <UIKit/UIKit.h>

UIColor *IKBackground(void);
UIColor *IKSurface(void);
UIColor *IKHeader(void);
UIColor *IKAccent(void);
UIColor *IKText(void);
UIColor *IKMuted(void);
UIColor *IKLine(void);
UIColor *IKOnAccent(void);
UIFont *IKReadingTitle(void);
UILabel *IKLabel(UIFont *font, UIColor *color);
void IKAlert(UIViewController *vc, NSString *title, NSString *message);
void IKStyleTable(UITableView *table);
void IKStyleCell(UITableViewCell *cell);
UIImage *IKIcon(NSString *name);
