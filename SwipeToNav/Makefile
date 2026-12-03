TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SwipeToNav
SwipeToNav_FILES = Tweak.x
SwipeToNav_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
