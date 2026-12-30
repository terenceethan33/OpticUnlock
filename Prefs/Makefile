TARGET := iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = OpticUnlockPrefs

OpticUnlockPrefs_FILES = OUIRootListController.m
OpticUnlockPrefs_FRAMEWORKS = UIKit AVFoundation Vision
OpticUnlockPrefs_PRIVATE_FRAMEWORKS = Preferences
OpticUnlockPrefs_INSTALL_PATH = /Library/PreferenceBundles
OpticUnlockPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/var/jb/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/var/jb/Library/PreferenceLoader/Preferences/OpticUnlock.plist$(ECHO_END)
