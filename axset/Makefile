TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = axset
axset_FILES = main.c
axset_CODESIGN_FLAGS = -Sentitlements.plist
axset_INSTALL_PATH = /usr/local/bin
include $(THEOS_MAKE_PATH)/tool.mk
