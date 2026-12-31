TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = OpticUnlockPrefs
OpticUnlockPrefs_FILES = OUIRootListController.m
OpticUnlockPrefs_CFLAGS = -fobjc-arc
OpticUnlockPrefs_FRAMEWORKS = UIKit
OpticUnlockPrefs_LDFLAGS = -undefined dynamic_lookup
OpticUnlockPrefs_INSTALL_PATH = /Library/PreferenceBundles
OpticUnlockPrefs_BUNDLE_INSTALL_PATH = /Library/PreferenceBundles

include $(THEOS_MAKE_PATH)/bundle.mk
