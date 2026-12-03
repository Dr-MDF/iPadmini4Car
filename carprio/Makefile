TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
include $(THEOS)/makefiles/common.mk
TOOL_NAME = carprio
carprio_FILES = main.c
carprio_FRAMEWORKS = CoreFoundation
carprio_CODESIGN_FLAGS = -Sentitlements.plist
carprio_INSTALL_PATH = /usr/local/bin
include $(THEOS_MAKE_PATH)/tool.mk
