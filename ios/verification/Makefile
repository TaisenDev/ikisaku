TARGET := iphone:clang:16.5:8.0
ARCHS := armv7
include $(THEOS)/makefiles/common.mk
TOOL_NAME = IkisakuStoreCheck
IkisakuStoreCheck_FILES = StoreHarness.m ../Sources/Data/IKStore.m ../Sources/Domain/IKLibraryPreferences.m
IkisakuStoreCheck_FRAMEWORKS = Foundation
IkisakuStoreCheck_LIBRARIES = sqlite3
IkisakuStoreCheck_CFLAGS = -fobjc-arc -I../Sources/Data -I../Sources/Domain
include $(THEOS_MAKE_PATH)/tool.mk
