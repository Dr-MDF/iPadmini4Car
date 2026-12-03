TARGET := iphone:clang:15.6:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = CarHome
CarHome_FILES = main.m CHAppDelegate.m CHRootViewController.m CHMedia.m CHSystem.m CHStore.m CHFillSlider.m CHShortcutGrid.m CHNav.m CHLang.m
CarHome_FRAMEWORKS = UIKit AVKit IOKit Contacts ContactsUI
CarHome_LIBRARIES = sqlite3
CarHome_CFLAGS = -fobjc-arc
CarHome_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk
