PROJECT_DIR := /Users/dpy/Project/private/FanPilot
SWIFTPM_CACHE := $(PROJECT_DIR)/.swiftpm-cache
MODULE_CACHE := $(PROJECT_DIR)/.build-cache
SWIFTPM_HOME := $(PROJECT_DIR)/.swiftpm-home
DERIVED_DATA := $(PROJECT_DIR)/.derived-data
SOURCE_PACKAGES := $(PROJECT_DIR)/.source-packages
DEVELOPMENT_TEAM ?=
CODE_SIGN_IDENTITY ?= Apple Development
INSTALL_APP_PATH ?= /Applications/FanPilot.app

.PHONY: project test test-core test-support test-hardware test-ipc test-design build-app build-daemon build-app-signed archive-app-dev package-dmg-dev verify-package-dev package-dev install-local install-dev-daemon uninstall-dev-daemon daemon-dev-status signing-identities signing-team

project:
	ruby $(PROJECT_DIR)/scripts/generate_xcode_project.rb

test: test-core test-support test-hardware test-ipc test-design

test-core:
	HOME=$(SWIFTPM_HOME) CLANG_MODULE_CACHE_PATH=$(MODULE_CACHE) swift test --cache-path $(SWIFTPM_CACHE) --manifest-cache local --package-path $(PROJECT_DIR)/packages/CoreKit

test-support:
	HOME=$(SWIFTPM_HOME) CLANG_MODULE_CACHE_PATH=$(MODULE_CACHE) swift test --cache-path $(SWIFTPM_CACHE) --manifest-cache local --package-path $(PROJECT_DIR)/packages/SupportKit

test-hardware:
	HOME=$(SWIFTPM_HOME) CLANG_MODULE_CACHE_PATH=$(MODULE_CACHE) swift test --cache-path $(SWIFTPM_CACHE) --manifest-cache local --package-path $(PROJECT_DIR)/packages/HardwareKit

test-ipc:
	HOME=$(SWIFTPM_HOME) CLANG_MODULE_CACHE_PATH=$(MODULE_CACHE) swift test --cache-path $(SWIFTPM_CACHE) --manifest-cache local --package-path $(PROJECT_DIR)/packages/IPCBridge

test-design:
	HOME=$(SWIFTPM_HOME) CLANG_MODULE_CACHE_PATH=$(MODULE_CACHE) swift test --cache-path $(SWIFTPM_CACHE) --manifest-cache local --package-path $(PROJECT_DIR)/packages/DesignSystem

build-app:
	HOME=$(SWIFTPM_HOME) xcodebuild -project $(PROJECT_DIR)/FanPilot.xcodeproj -scheme FanPilotApp -derivedDataPath $(DERIVED_DATA) -clonedSourcePackagesDirPath $(SOURCE_PACKAGES) CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build

build-daemon:
	HOME=$(SWIFTPM_HOME) xcodebuild -project $(PROJECT_DIR)/FanPilot.xcodeproj -scheme FanPilotDaemon -derivedDataPath $(DERIVED_DATA) -clonedSourcePackagesDirPath $(SOURCE_PACKAGES) CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build

build-app-signed:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" /bin/sh $(PROJECT_DIR)/scripts/build_signed_app.sh

archive-app-dev:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" /bin/sh $(PROJECT_DIR)/scripts/archive_dev_app.sh

package-dmg-dev:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" /bin/sh $(PROJECT_DIR)/scripts/package_dev_dmg.sh

verify-package-dev:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" /bin/sh $(PROJECT_DIR)/scripts/verify_dev_package.sh

package-dev: archive-app-dev package-dmg-dev verify-package-dev

install-local:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" INSTALL_APP_PATH="$(INSTALL_APP_PATH)" $(PROJECT_DIR)/scripts/install_local_app.sh

install-dev-daemon: install-local
	APP_PATH="$(INSTALL_APP_PATH)" $(PROJECT_DIR)/scripts/install_dev_daemon.sh

uninstall-dev-daemon:
	$(PROJECT_DIR)/scripts/uninstall_dev_daemon.sh

daemon-dev-status:
	@echo "==> launchctl 状态"
	@launchctl print system/com.combat.FanPilot.daemon 2>/dev/null || echo "system/com.combat.FanPilot.daemon 当前未运行"
	@echo
	@echo "==> 已安装文件"
	@ls -l /Library/PrivilegedHelperTools/FanPilotDaemon /Library/LaunchDaemons/com.combat.FanPilot.daemon.plist 2>/dev/null || true

signing-identities:
	security find-identity -v -p codesigning || true

signing-team:
	DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="$(CODE_SIGN_IDENTITY)" /bin/sh $(PROJECT_DIR)/scripts/show_signing_team.sh
