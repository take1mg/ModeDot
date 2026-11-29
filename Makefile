# ModeDot のビルド
# Xcode は外付けSSDにあるので DEVELOPER_DIR を指定する。Xcode プロジェクトは project.yml から XcodeGen で作る（git には入れない）

DEVELOPER_DIR ?= /Volumes/PortableSSD/Applications/Xcode.app/Contents/Developer
export DEVELOPER_DIR

PROJECT = ModeDot.xcodeproj
SCHEME = ModeDot
DERIVED = .build/xcode
DEBUG_APP = $(DERIVED)/Build/Products/Debug/ModeDot.app
RELEASE_APP = $(DERIVED)/Build/Products/Release/ModeDot.app
INSTALLED_APP = /Applications/ModeDot.app

.PHONY: project build run install clean

project:
	xcodegen generate

build: project
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug \
		-derivedDataPath $(DERIVED) -allowProvisioningUpdates build

run: build
	-pkill -x ModeDot
	open "$(DEBUG_APP)"

# ふだん使う版（Release）をアプリケーションフォルダに入れて開き直す
install: project
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-derivedDataPath $(DERIVED) -allowProvisioningUpdates build
	-pkill -x ModeDot
	rm -rf "$(INSTALLED_APP)"
	ditto "$(RELEASE_APP)" "$(INSTALLED_APP)"
	open "$(INSTALLED_APP)"

clean:
	rm -rf .build $(PROJECT)
