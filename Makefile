TARGET := iphone:clang:latest:15.0
ARCHS = arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AppMuteFAB

AppMuteFAB_FILES = Tweak.m MuteManager.m FABController.m Hooks.m
AppMuteFAB_CFLAGS = -fobjc-arc -Wall -Wextra
AppMuteFAB_FRAMEWORKS = UIKit Foundation AVFoundation WebKit CoreGraphics QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
