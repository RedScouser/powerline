PROJECT      := Powerline.xcodeproj
SCHEME       := Powerline
DERIVED      := build
DEBUG_APP    := $(DERIVED)/Build/Products/Debug/Powerline.app
RELEASE_APP  := $(DERIVED)/Build/Products/Release/Powerline.app
XCB          := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) -destination 'platform=macOS,arch=arm64'
SNAPSHOT_DIR := $(CURDIR)/Snapshots
# Усі власні застосунки власника живуть у /Applications/My.
INSTALL_DIR  := /Applications/My

.PHONY: gen build test snapshots run install check icon release

gen:
	xcodegen generate --quiet

$(PROJECT): project.yml
	xcodegen generate --quiet

build: $(PROJECT)
	@mkdir -p $(DERIVED)
	@set -o pipefail; $(XCB) -configuration Debug build 2>&1 | tee $(DERIVED)/last-build.log | grep -E "(error|warning):|BUILD (SUCCEEDED|FAILED)" || true
	@grep -q "BUILD SUCCEEDED" $(DERIVED)/last-build.log

test: $(PROJECT)
	@mkdir -p $(DERIVED)
	@set -o pipefail; $(XCB) test 2>&1 | tee $(DERIVED)/last-test.log | grep -E "error:|✘|✔ Test run|Test run with|\*\* TEST" || true
	@grep -q "\*\* TEST SUCCEEDED \*\*" $(DERIVED)/last-test.log

# PNG-знімки поповера пишуться прямо в Snapshots/ (файли перезаписуються, нічого не видаляється).
snapshots: $(PROJECT)
	@mkdir -p "$(SNAPSHOT_DIR)" $(DERIVED)
	@TEST_RUNNER_POWERLINE_SNAPSHOT_DIR="$(SNAPSHOT_DIR)" $(XCB) test -only-testing:PowerlineTests/LocalizedTests 2>&1 | tee $(DERIVED)/last-snapshots.log | grep -E "error:|✘|\*\* TEST" || true
	@grep -q "\*\* TEST SUCCEEDED \*\*" $(DERIVED)/last-snapshots.log
	@ls "$(SNAPSHOT_DIR)"

run: build
	@pkill -f "Products/Debug/Powerline.app/Contents/MacOS/Powerline" || true
	open "$(DEBUG_APP)"

# Стару версію не видаляємо, а кладемо в Кошик системною утилітою `trash`.
install: $(PROJECT)
	@set -o pipefail; $(XCB) -configuration Release build 2>&1 | tail -3
	@pkill -f "$(INSTALL_DIR)/Powerline.app/Contents/MacOS/Powerline" || true
	mkdir -p "$(INSTALL_DIR)"
	@if [ -d "$(INSTALL_DIR)/Powerline.app" ]; then trash "$(INSTALL_DIR)/Powerline.app"; fi
	ditto "$(RELEASE_APP)" "$(INSTALL_DIR)/Powerline.app"
	open "$(INSTALL_DIR)/Powerline.app"

# Універсальна збірка (Apple silicon + Intel) у DMG для GitHub Releases: build/release/Powerline-<версія>.dmg
VERSION      := $(shell grep MARKETING_VERSION project.yml | head -1 | sed 's/.*"\(.*\)".*/\1/')
RELEASE_DIR  := $(DERIVED)/release
DMG          := $(RELEASE_DIR)/Powerline-$(VERSION).dmg

release: $(PROJECT)
	@set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) -configuration Release \
		-destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build 2>&1 | tail -1
	@lipo -archs "$(RELEASE_APP)/Contents/MacOS/Powerline"
	@if [ -d "$(RELEASE_DIR)" ]; then trash "$(RELEASE_DIR)"; fi
	mkdir -p "$(RELEASE_DIR)/stage"
	ditto "$(RELEASE_APP)" "$(RELEASE_DIR)/stage/Powerline.app"
	ln -s /Applications "$(RELEASE_DIR)/stage/Applications"
	hdiutil create -volname "Powerline $(VERSION)" -srcfolder "$(RELEASE_DIR)/stage" -ov -format UDZO "$(DMG)" >/dev/null
	@shasum -a 256 "$(DMG)"

icon:
	swift Scripts/render_icon.swift Powerline/Resources/Assets.xcassets/AppIcon.appiconset

check: build test
	@echo "✅ check passed"
