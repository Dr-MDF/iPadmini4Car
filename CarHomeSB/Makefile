TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CarHomeSB
CarHomeSB_FILES = Tweak.x
CarHomeSB_CFLAGS = -fobjc-arc
CarHomeSB_FRAMEWORKS = UIKit
CarHomeSB_PRIVATE_FRAMEWORKS = UIKitCore

include $(THEOS_MAKE_PATH)/tweak.mk
