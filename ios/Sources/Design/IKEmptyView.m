#import "IKEmptyView.h"
#import "IKTheme.h"

@implementation IKEmptyView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _heading = IKLabel([UIFont preferredFontForTextStyle:UIFontTextStyleHeadline], IKText());
        _heading.textAlignment = NSTextAlignmentCenter;
        _heading.numberOfLines = 2;
        _heading.accessibilityTraits = UIAccessibilityTraitHeader;

        _message = IKLabel([UIFont preferredFontForTextStyle:UIFontTextStyleBody], IKMuted());
        _message.textAlignment = NSTextAlignmentCenter;
        _message.numberOfLines = 0;

        _button = [UIButton buttonWithType:UIButtonTypeSystem];
        _button.tintColor = IKAccent();
        [_button addTarget:self action:@selector(pressed) forControlEvents:UIControlEventTouchUpInside];

        [self addSubview:_heading];
        [self addSubview:_message];
        [self addSubview:_button];
    }
    return self;
}

- (void)showTitle:(NSString *)title message:(NSString *)message button:(NSString *)button {
    self.heading.text = title;
    self.message.text = message;
    [self.button setTitle:button forState:UIControlStateNormal];
    self.button.hidden = !button.length;
    self.hidden = NO;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.heading.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.message.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    CGFloat width = MAX(0, MIN(472, self.bounds.size.width - 44));
    CGFloat x = (self.bounds.size.width - width) / 2;
    CGFloat heading = ceil([self.heading sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
    CGFloat message = ceil([self.message sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
    CGFloat action = self.button.hidden ? 0 : MAX(44, self.button.titleLabel.font.lineHeight + 18);
    CGFloat height = heading + message + action + 28;
    CGFloat y = MAX(12, (self.bounds.size.height - height) / 2 - 10);
    self.heading.frame = CGRectMake(x, y, width, heading);
    self.message.frame = CGRectMake(x, CGRectGetMaxY(self.heading.frame) + 10, width, message);
    self.button.frame = CGRectMake(x, CGRectGetMaxY(self.message.frame) + 14, width, action);
}

- (void)pressed {
    if (self.action) self.action();
}

@end
