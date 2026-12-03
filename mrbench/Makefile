TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = mrbench
mrbench_FILES = main.m
mrbench_CFLAGS = -fobjc-arc
mrbench_FRAMEWORKS = Foundation AVFoundation
mrbench_CODESIGN_FLAGS = -Sentitlements.plist
mrbench_INSTALL_PATH = /usr/local/bin
include $(THEOS_MAKE_PATH)/tool.mk
