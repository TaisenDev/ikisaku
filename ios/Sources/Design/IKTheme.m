#import "IKTheme.h"

static UIColor *IKColor(NSUInteger hex) {
    return [UIColor colorWithRed:((hex >> 16) & 255) / 255.0
                           green:((hex >> 8) & 255) / 255.0
                            blue:(hex & 255) / 255.0 alpha:1];
}

UIColor *IKBackground(void) { return IKColor(0x19161D); }
UIColor *IKSurface(void) { return IKColor(0x241F29); }
UIColor *IKHeader(void) { return IKColor(0x302A36); }
UIColor *IKAccent(void) { return IKColor(0xFFA696); }
UIColor *IKText(void) { return IKColor(0xF8F0ED); }
UIColor *IKMuted(void) { return IKColor(0xC0B3C3); }
UIColor *IKLine(void) { return IKColor(0x413848); }
UIColor *IKOnAccent(void) { return IKColor(0x2E171A); }

UIFont *IKReadingTitle(void) {
    CGFloat size = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline].pointSize + 9;
    return [UIFont fontWithName:@"Georgia-Bold" size:size] ?: [UIFont boldSystemFontOfSize:size];
}

UILabel *IKLabel(UIFont *font, UIColor *color) {
    UILabel *label = [UILabel new];
    label.font = font;
    label.textColor = color;
    return label;
}
void IKAlert(UIViewController *vc, NSString *title, NSString *message) {
    if (!vc.view.window || vc.presentedViewController) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}
void IKStyleTable(UITableView *t) { t.backgroundColor = IKBackground(); t.separatorColor = IKLine(); t.tableFooterView = [UIView new]; t.indicatorStyle = UIScrollViewIndicatorStyleWhite; }
void IKStyleCell(UITableViewCell *c) {
    c.backgroundColor = IKSurface(); c.textLabel.textColor = IKText(); c.detailTextLabel.textColor = IKMuted();
    c.textLabel.font = [UIFont systemFontOfSize:16]; c.detailTextLabel.font = [UIFont systemFontOfSize:13];
    UIView *v = [UIView new]; v.backgroundColor = IKHeader(); c.selectedBackgroundView = v;
}
UIImage *IKIcon(NSString *name) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(28,28), NO, 0);
    CGContextRef c = UIGraphicsGetCurrentContext(); CGContextSetStrokeColorWithColor(c, [UIColor whiteColor].CGColor); CGContextSetFillColorWithColor(c, [UIColor whiteColor].CGColor); CGContextSetLineWidth(c,1.6);
    if ([name isEqualToString:@"library"]) {
        for (int i=0;i<3;i++) { CGContextStrokeRect(c,CGRectMake(4+i*7,5,5,20)); CGContextMoveToPoint(c,5+i*7,20); CGContextAddLineToPoint(c,8+i*7,20); CGContextStrokePath(c); }
    } else if ([name isEqualToString:@"updates"]) {
        CGContextAddArc(c,14,14,10,0.2,5.5,0); CGContextStrokePath(c); CGContextMoveToPoint(c,20,3); CGContextAddLineToPoint(c,23,7); CGContextAddLineToPoint(c,18,8); CGContextStrokePath(c);
    } else if ([name isEqualToString:@"history"]) {
        CGContextStrokeEllipseInRect(c,CGRectMake(3,3,22,22)); CGContextMoveToPoint(c,14,7); CGContextAddLineToPoint(c,14,14); CGContextAddLineToPoint(c,19,17); CGContextStrokePath(c);
    } else if ([name isEqualToString:@"explore"]) {
        CGContextStrokeEllipseInRect(c,CGRectMake(3,3,22,22)); CGContextMoveToPoint(c,19,8); CGContextAddLineToPoint(c,16,17); CGContextAddLineToPoint(c,8,20); CGContextAddLineToPoint(c,11,11); CGContextClosePath(c); CGContextStrokePath(c);
    } else if ([name isEqualToString:@"search"]) {
        CGContextStrokeEllipseInRect(c,CGRectMake(4,3,15,15)); CGContextMoveToPoint(c,17,17); CGContextAddLineToPoint(c,25,25); CGContextStrokePath(c);
    } else if ([name isEqualToString:@"filter"]) {
        for(int i=0;i<3;i++) { CGFloat y=7+i*7; CGContextMoveToPoint(c,3,y); CGContextAddLineToPoint(c,25,y); CGContextStrokePath(c); CGContextFillEllipseInRect(c,CGRectMake(i==1?8:17,y-2,4,4)); }
    } else { for(int i=0;i<3;i++) CGContextFillEllipseInRect(c,CGRectMake(4+i*9,12,3,3)); }
    UIImage *im = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext(); return [im imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
