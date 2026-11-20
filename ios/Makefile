TARGET := iphone:clang:16.5:8.0
ARCHS := armv7
include $(THEOS)/makefiles/common.mk
APPLICATION_NAME = Ikisaku
Ikisaku_FILES = Sources/App/main.m \
    Sources/App/IKAppDelegate.m \
    Sources/Domain/IKManga.m \
    Sources/Domain/IKLibraryPreferences.m \
    Sources/Data/IKAPI.m \
    Sources/Data/IKBackupExporter.m \
    Sources/Data/IKStore.m \
    Sources/Data/IKSync.m \
    Sources/Design/IKTheme.m \
    Sources/Design/IKImageView.m \
    Sources/Design/IKEmptyView.m \
    Sources/Design/IKCoverCell.m \
    Sources/Design/IKTableController.m \
    Sources/Features/Activity/IKFeedController.m \
    Sources/Features/Explore/IKCollectionController.m \
    Sources/Features/Explore/IKSourcesController.m \
    Sources/Features/Explore/IKFilterController.m \
    Sources/Features/Explore/IKRepositoriesController.m \
    Sources/Features/Library/IKLibraryController.m \
    Sources/Features/Library/IKLibraryHeader.m \
    Sources/Features/Manga/IKDetailController.m \
    Sources/Features/Reader/IKReaderController.m \
    Sources/Features/Settings/IKAboutController.m \
    Sources/Features/Settings/IKMoreController.m \
    Sources/Features/Settings/IKSettingsChoiceController.m \
    Sources/Features/Settings/IKSettingsController.m
Ikisaku_FILES += ThirdParty/libwebp/src/dec/alpha_dec.c \
    ThirdParty/libwebp/src/dec/buffer_dec.c \
    ThirdParty/libwebp/src/dec/frame_dec.c \
    ThirdParty/libwebp/src/dec/idec_dec.c \
    ThirdParty/libwebp/src/dec/io_dec.c \
    ThirdParty/libwebp/src/dec/quant_dec.c \
    ThirdParty/libwebp/src/dec/tree_dec.c \
    ThirdParty/libwebp/src/dec/vp8_dec.c \
    ThirdParty/libwebp/src/dec/vp8l_dec.c \
    ThirdParty/libwebp/src/dec/webp_dec.c \
    ThirdParty/libwebp/src/dsp/alpha_processing.c \
    ThirdParty/libwebp/src/dsp/cpu.c \
    ThirdParty/libwebp/src/dsp/dec.c \
    ThirdParty/libwebp/src/dsp/dec_clip_tables.c \
    ThirdParty/libwebp/src/dsp/filters.c \
    ThirdParty/libwebp/src/dsp/lossless.c \
    ThirdParty/libwebp/src/dsp/rescaler.c \
    ThirdParty/libwebp/src/dsp/upsampling.c \
    ThirdParty/libwebp/src/dsp/yuv.c \
    ThirdParty/libwebp/src/utils/bit_reader_utils.c \
    ThirdParty/libwebp/src/utils/color_cache_utils.c \
    ThirdParty/libwebp/src/utils/filters_utils.c \
    ThirdParty/libwebp/src/utils/huffman_utils.c \
    ThirdParty/libwebp/src/utils/palette.c \
    ThirdParty/libwebp/src/utils/quant_levels_dec_utils.c \
    ThirdParty/libwebp/src/utils/rescaler_utils.c \
    ThirdParty/libwebp/src/utils/random_utils.c \
    ThirdParty/libwebp/src/utils/thread_utils.c \
    ThirdParty/libwebp/src/utils/utils.c
Ikisaku_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore ImageIO
Ikisaku_LIBRARIES = sqlite3
Ikisaku_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -IThirdParty/libwebp -ISources/App -ISources/Domain -ISources/Data -ISources/Design -ISources/Features/Activity -ISources/Features/Explore -ISources/Features/Library -ISources/Features/Manga -ISources/Features/Reader -ISources/Features/Settings -U__ARM_NEON__
include $(THEOS_MAKE_PATH)/application.mk
