ARCHS = arm64
TARGET = iphone:clang:latest:12.0
INSTALL_TARGET_PROCESSES = MobileSMS
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = NOVASMShield
NOVASMShield_FILES = Tweak.xm
NOVASMShield_FRAMEWORKS = UIKit Foundation
NOVASMShield_LIBRARIES = sqlite3
NOVASMShield_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
include $(THEOS_MAKE_PATH)/tweak.mk
