TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = setwallpaper
setwallpaper_FILES = main.m
setwallpaper_CFLAGS = -fobjc-arc
setwallpaper_FRAMEWORKS = UIKit
setwallpaper_CODESIGN_FLAGS = -Sentitlements.plist
setwallpaper_INSTALL_PATH = /usr/local/bin
include $(THEOS_MAKE_PATH)/tool.mk
