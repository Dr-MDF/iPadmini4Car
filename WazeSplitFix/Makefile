TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = Waze

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WazeSplitFix
WazeSplitFix_FILES = Tweak.x
WazeSplitFix_CFLAGS = -fobjc-arc
WazeSplitFix_FRAMEWORKS = UIKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
