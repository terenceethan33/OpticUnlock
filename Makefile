TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless
ARCHS = arm64 arm64e

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = OpticUnlock

OpticUnlock_FILES = Tweak.x
OpticUnlock_CFLAGS = -fobjc-arc
OpticUnlock_FRAMEWORKS = UIKit AVFoundation Vision CoreImage

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
