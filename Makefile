.PHONY: all build release dist edit clean run reset find log
XCODEBUILD = xcodebuild -workspace Jitouch.xcworkspace -scheme Application -derivedDataPath DerivedData
APP = DerivedData/Build/Products/Debug/Jitouch Debug.app
DMG = Jitouch.dmg

all: dist

# Debug build: "Jitouch Debug.app", bundle ID app.jitouch.Jitouch.debug.
# Signing is configured in Config/Local.xcconfig, see README.md.
build:
	@$(XCODEBUILD) -configuration Debug build

# Release build: "Jitouch.app", bundle ID app.jitouch.Jitouch.
release:
	@$(XCODEBUILD) -configuration Release build

dist: release
	@rm -f $(DMG)
	@npm exec -y appdmg appdmg.json $(DMG)

deps:
	pod install

edit: deps
	open Jitouch.xcworkspace

clean:
	@rm -f $(DMG)
	@$(XCODEBUILD) -configuration Debug clean
	@$(XCODEBUILD) -configuration Release clean

run: build
	open "$(APP)"
	$(MAKE) log

reset:
	killall "Jitouch Debug" ; tccutil reset Accessibility app.jitouch.Jitouch.debug

find:
	mdfind "kMDItemCFBundleIdentifier == *Jitouch*"

log:
	/usr/bin/log stream --info --predicate 'subsystem BEGINSWITH "app.jitouch.Jitouch"' --style compact
