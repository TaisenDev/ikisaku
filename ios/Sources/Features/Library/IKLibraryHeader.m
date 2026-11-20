#import "IKLibraryHeader.h"
#import "IKImageView.h"
#import "IKLibraryPreferences.h"
#import "IKManga.h"
#import "IKTheme.h"

@interface IKLibraryHeader ()
@property (nonatomic, readwrite, strong) UIButton *orderButton;
@property (nonatomic, readwrite, strong) UISegmentedControl *filterControl;
@property (nonatomic, readwrite, strong) UIButton *resumeButton;
@property (nonatomic, readwrite, strong) UIButton *updatesButton;
@property (nonatomic, strong) UILabel *summary;
@property (nonatomic, strong) UILabel *resumeHeading;
@property (nonatomic, strong) UILabel *resumeTitle;
@property (nonatomic, strong) UILabel *resumeChapter;
@property (nonatomic, strong) UILabel *updatesHeading;
@property (nonatomic, strong) UILabel *updatesStatus;
@property (nonatomic, strong) IKImageView *resumeCover;
@property (nonatomic, strong) UIView *line;
@end

@implementation IKLibraryHeader

+ (CGFloat)heightWithOverview:(BOOL)showOverview continuation:(BOOL)canResume {
    CGFloat collectionHeight = MAX(58, ceil(IKReadingTitle().lineHeight) + 22) + 44;
    if (!showOverview) return collectionHeight + 2;
    CGFloat size = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline].lineHeight;
    return collectionHeight + (canResume ? MAX(128, size * 4 + 48) : MAX(78, size * 2 + 27));
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _summary = IKLabel(IKReadingTitle(), IKText());
        _summary.adjustsFontSizeToFitWidth = YES;
        _summary.minimumScaleFactor = 0.72;
        _summary.accessibilityTraits = UIAccessibilityTraitHeader;

        _orderButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _orderButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
        _orderButton.tintColor = IKAccent();
        _orderButton.accessibilityHint = @"Elige cómo se ordena tu colección";
        _filterControl = [[UISegmentedControl alloc] initWithItems:[IKLibraryPreferences filterTitles]];
        _filterControl.tintColor = IKAccent();
        [_filterControl setTitleTextAttributes:@{NSForegroundColorAttributeName:IKOnAccent()} forState:UIControlStateSelected];

        _resumeButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _resumeButton.backgroundColor = IKSurface();
        _resumeButton.layer.cornerRadius = 10;
        _resumeCover = [IKImageView new];
        _resumeCover.clipsToBounds = YES;
        _resumeCover.layer.cornerRadius = 4;
        _resumeCover.contentMode = UIViewContentModeScaleAspectFill;
        _resumeHeading = IKLabel(nil, IKAccent());
        _resumeHeading.text = @"Retomar lectura";
        _resumeTitle = IKLabel(nil, IKText());
        _resumeChapter = IKLabel(nil, IKMuted());
        _resumeChapter.numberOfLines = 2;

        _updatesButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _updatesButton.backgroundColor = IKSurface();
        _updatesButton.layer.cornerRadius = 10;
        _updatesHeading = IKLabel(nil, IKAccent());
        _updatesHeading.text = @"Novedades";
        _updatesStatus = IKLabel(nil, IKText());
        _updatesStatus.numberOfLines = 2;

        for (UIView *view in @[_resumeCover, _resumeHeading, _resumeTitle, _resumeChapter]) [_resumeButton addSubview:view];
        [_updatesButton addSubview:_updatesHeading];
        [_updatesButton addSubview:_updatesStatus];
        _line = [UIView new];
        _line.backgroundColor = IKLine();
        for (UIView *view in @[_summary, _orderButton, _filterControl, _resumeButton, _updatesButton, _line]) [self addSubview:view];
    }
    return self;
}

- (void)showTotal:(NSUInteger)total visible:(NSUInteger)visible filter:(NSInteger)filter order:(NSString *)order {
    self.summary.font = IKReadingTitle();
    if (visible == total) {
        self.summary.text = total == 1 ? @"1 título" : [NSString stringWithFormat:@"%lu títulos", (unsigned long)total];
    } else {
        self.summary.text = [NSString stringWithFormat:@"%lu de %lu títulos", (unsigned long)visible, (unsigned long)total];
    }
    [self.orderButton setTitle:order forState:UIControlStateNormal];
    self.orderButton.accessibilityLabel = [NSString stringWithFormat:@"Orden: %@", order];
    self.filterControl.selectedSegmentIndex = filter;
    [self setNeedsLayout];
}

- (void)showOverview:(BOOL)showOverview continuation:(NSDictionary *)continuation updates:(NSUInteger)updates progress:(NSString *)progress {
    self.resumeButton.hidden = !showOverview || !continuation;
    self.updatesButton.hidden = !showOverview;
    self.line.hidden = !showOverview;
    self.resumeHeading.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.resumeTitle.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.resumeChapter.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    self.updatesHeading.font = self.resumeHeading.font;
    self.updatesStatus.font = self.resumeTitle.font;

    if (continuation && showOverview) {
        NSDictionary *manga = continuation[@"manga"], *chapter = continuation[@"chapter"];
        self.resumeTitle.text = IKString(manga[@"title"]);
        NSString *page = [chapter[@"readAt"] doubleValue] > 0 ? [NSString stringWithFormat:@" · Página %ld", (long)[chapter[@"lastPageRead"] integerValue] + 1] : @"";
        self.resumeChapter.text = [IKString(chapter[@"name"]) stringByAppendingString:page];
        self.resumeButton.accessibilityLabel = [NSString stringWithFormat:@"Retomar lectura, %@, %@", self.resumeTitle.text, self.resumeChapter.text];
        NSString *path = IKString(manga[@"cover"]);
        if (![self.resumeCover.representedPath isEqualToString:path]) [self.resumeCover load:path maxPixelSize:180];
    } else {
        [self.resumeCover cancel];
        self.resumeCover.image = nil;
    }
    NSString *count = updates == 1 ? @"1 capítulo nuevo" : [NSString stringWithFormat:@"%lu capítulos nuevos", (unsigned long)updates];
    self.updatesStatus.text = progress.length ? progress : (updates ? count : @"Biblioteca al día");
    self.updatesButton.accessibilityLabel = [NSString stringWithFormat:@"Novedades, %@", self.updatesStatus.text];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    const CGFloat inset = 26;
    CGFloat width = MAX(0, self.bounds.size.width - inset * 2);
    CGFloat summaryHeight = MAX(58, ceil(self.summary.font.lineHeight) + 22);
    CGFloat orderWidth = MIN(width * 0.50, 200);
    self.summary.frame = CGRectMake(inset, 0, width - orderWidth - 10, summaryHeight);
    self.orderButton.frame = CGRectMake(inset + width - orderWidth, (summaryHeight - 44) / 2, orderWidth, 44);
    self.filterControl.frame = CGRectMake(inset, summaryHeight, width, 44);
    CGFloat top = CGRectGetMaxY(self.filterControl.frame) + 14;
    CGFloat actionHeight = MAX(0, self.bounds.size.height - top - 12);
    CGFloat resumeWidth = self.resumeButton.hidden ? 0 : floor(width * 0.66);
    CGFloat updatesX = self.resumeButton.hidden ? inset : inset + resumeWidth + 12;
    self.resumeButton.frame = CGRectMake(inset, top, resumeWidth, actionHeight);
    self.updatesButton.frame = CGRectMake(updatesX, top, inset + width - updatesX, actionHeight);
    self.line.frame = CGRectMake(inset, self.bounds.size.height - 1.0 / [UIScreen mainScreen].scale, width, 1.0 / [UIScreen mainScreen].scale);

    CGFloat coverHeight = MAX(0, MIN(actionHeight - 20, 88));
    self.resumeCover.frame = CGRectMake(12, (actionHeight - coverHeight) / 2, floor(coverHeight * 0.72), coverHeight);
    CGFloat x = CGRectGetMaxX(self.resumeCover.frame) + 14;
    CGFloat labelWidth = MAX(0, resumeWidth - x - 12);
    CGFloat heading = ceil(self.resumeHeading.font.lineHeight);
    CGFloat title = ceil(self.resumeTitle.font.lineHeight);
    CGFloat chapter = ceil(self.resumeChapter.font.lineHeight * 2);
    CGFloat textTop = MAX(8, (actionHeight - heading - title - chapter - 8) / 2);
    self.resumeHeading.frame = CGRectMake(x, textTop, labelWidth, heading);
    self.resumeTitle.frame = CGRectMake(x, CGRectGetMaxY(self.resumeHeading.frame) + 4, labelWidth, title);
    self.resumeChapter.frame = CGRectMake(x, CGRectGetMaxY(self.resumeTitle.frame) + 4, labelWidth, chapter);

    CGFloat updatesWidth = MAX(0, self.updatesButton.bounds.size.width - 28);
    CGFloat statusHeight = ceil([self.updatesStatus sizeThatFits:CGSizeMake(updatesWidth, CGFLOAT_MAX)].height);
    CGFloat updatesTop = MAX(6, (actionHeight - heading - statusHeight - 4) / 2);
    self.updatesHeading.frame = CGRectMake(14, updatesTop, updatesWidth, heading);
    self.updatesStatus.frame = CGRectMake(14, CGRectGetMaxY(self.updatesHeading.frame) + 4, updatesWidth, statusHeight);
}

@end
