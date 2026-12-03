TARGET := iphone:clang:15.6:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = Waze

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PhoneGPS
PhoneGPS_FILES = Tweak.x
PhoneGPS_CFLAGS = -fobjc-arc
PhoneGPS_FRAMEWORKS = CoreLocation

include $(THEOS_MAKE_PATH)/tweak.mk
