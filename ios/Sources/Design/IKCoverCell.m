#import "IKCoverCell.h"
#import "IKImageView.h"
#import "IKManga.h"
#import "IKTheme.h"

static const CGFloat IKCoverRatio = 1.38;

@interface IKCoverCell ()
@property (nonatomic, strong) IKImageView *cover;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, strong) UILabel *details;
@end

@implementation IKCoverCell

+ (CGSize)sizeForWidth:(CGFloat)width {
    CGFloat text = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline].lineHeight * 2
        + [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1].lineHeight;
    return CGSizeMake(width, ceil(width * IKCoverRatio + text + 19));
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _cover = [IKImageView new];
        _cover.backgroundColor = IKHeader();
        _cover.contentMode = UIViewContentModeScaleAspectFill;
        _cover.clipsToBounds = YES;
        _cover.layer.cornerRadius = 7;
        _name = IKLabel([UIFont preferredFontForTextStyle:UIFontTextStyleHeadline], IKText());
        _name.numberOfLines = 2;
        _details = IKLabel([UIFont preferredFontForTextStyle:UIFontTextStyleCaption1], IKMuted());
        [self.contentView addSubview:_cover];
        [self.contentView addSubview:_name];
        [self.contentView addSubview:_details];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}

- (void)showManga:(NSDictionary *)manga library:(BOOL)library {
    self.name.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.details.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    self.name.text = IKString(manga[@"title"]);
    NSInteger unread = [manga[@"unreadCount"] integerValue];
    BOOL priority = library && [manga[@"priority"] boolValue];
    NSString *status = IKStatus(IKString(manga[@"status"]));
    if (library) {
        status = @"Pendiente de actualizar";
        if (unread > 0) status = [NSString stringWithFormat:@"%ld sin leer", (long)unread];
        else if ([manga[@"chapterCount"] integerValue] > 0) status = @"Al día";
    }
    self.details.text = priority ? [@"Prioridad · " stringByAppendingString:status] : status;
    self.details.textColor = priority ? IKAccent() : IKMuted();
    self.accessibilityLabel = self.name.text;
    self.accessibilityValue = self.details.text;
    NSString *path = IKString(manga[@"cover"]);
    if (![self.cover.representedPath isEqualToString:path]) {
        NSUInteger pixels = (NSUInteger)MAX(240, ceil(self.bounds.size.width * IKCoverRatio * [UIScreen mainScreen].scale));
        [self.cover load:path maxPixelSize:pixels];
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width;
    CGFloat coverHeight = floor(width * IKCoverRatio);
    self.cover.frame = CGRectMake(0, 0, width, coverHeight);
    CGFloat titleHeight = ceil(MIN(self.name.font.lineHeight * 2, [self.name sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height));
    self.name.frame = CGRectMake(0, coverHeight + 9, width, titleHeight);
    self.details.frame = CGRectMake(0, CGRectGetMaxY(self.name.frame) + 4, width, ceil(self.details.font.lineHeight));
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self.cover cancel];
    self.cover.image = nil;
}

@end
