TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = setprio
setprio_FILES = main.c
setprio_CODESIGN_FLAGS = -Sentitlements.plist
setprio_INSTALL_PATH = /usr/local/bin
include $(THEOS_MAKE_PATH)/tool.mk
