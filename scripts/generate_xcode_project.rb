#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"

ROOT = File.expand_path("..", __dir__)

APP_SOURCES = %w[
  apps/FanPilotApp/Sources/FanPilotApp.swift
  apps/FanPilotApp/Sources/FanPilotDashboardViewModel.swift
  apps/FanPilotApp/Sources/SettingsWindowView.swift
  apps/FanPilotApp/Sources/StatusMenuContentView.swift
  packages/CoreKit/Sources/CoreKit/Models/DomainTypes.swift
  packages/CoreKit/Sources/CoreKit/Policy/CoolingPolicy.swift
  packages/IPCBridge/Sources/IPCBridge/Client/FanPilotServiceClient.swift
  packages/IPCBridge/Sources/IPCBridge/Models/WireCoder.swift
  packages/IPCBridge/Sources/IPCBridge/Protocols/FanPilotXPCServiceProtocol.swift
  packages/SupportKit/Sources/SupportKit/Config/AppConfigStore.swift
  packages/SupportKit/Sources/SupportKit/Flags/FeatureFlags.swift
  packages/SupportKit/Sources/SupportKit/Localization/AppLocalization.swift
  packages/SupportKit/Sources/SupportKit/Logging/FanPilotLogger.swift
  packages/SupportKit/Sources/SupportKit/Mocks/MockDataFactory.swift
  packages/SupportKit/Sources/SupportKit/Presentation/FanPilotPresentation.swift
  packages/DesignSystem/Sources/DesignSystem/Components/Components.swift
  packages/DesignSystem/Sources/DesignSystem/Tokens/FanPilotTheme.swift
].freeze

DAEMON_SWIFT_SOURCES = %w[
  apps/FanPilotDaemon/Sources/main.swift
  apps/FanPilotDaemon/Sources/FanPilotDaemonService.swift
  packages/CoreKit/Sources/CoreKit/Models/DomainTypes.swift
  packages/CoreKit/Sources/CoreKit/Policy/CoolingPolicy.swift
  packages/IPCBridge/Sources/IPCBridge/Client/FanPilotServiceClient.swift
  packages/IPCBridge/Sources/IPCBridge/Models/WireCoder.swift
  packages/IPCBridge/Sources/IPCBridge/Protocols/FanPilotXPCServiceProtocol.swift
  packages/SupportKit/Sources/SupportKit/Config/AppConfigStore.swift
  packages/SupportKit/Sources/SupportKit/Flags/FeatureFlags.swift
  packages/SupportKit/Sources/SupportKit/Localization/AppLocalization.swift
  packages/SupportKit/Sources/SupportKit/Logging/FanPilotLogger.swift
  packages/SupportKit/Sources/SupportKit/Mocks/MockDataFactory.swift
  packages/SupportKit/Sources/SupportKit/Presentation/FanPilotPresentation.swift
  packages/HardwareKit/Sources/HardwareKit/Bridge/AppleSMCBridgeAdapter.swift
  packages/HardwareKit/Sources/HardwareKit/Controllers/AppleSiliconFanController.swift
  packages/HardwareKit/Sources/HardwareKit/Protocols/HardwareProtocols.swift
  packages/HardwareKit/Sources/HardwareKit/Providers/IORegProvider.swift
  packages/HardwareKit/Sources/HardwareKit/Providers/PowerMetricsProvider.swift
  packages/HardwareKit/Sources/HardwareKit/Providers/PrivateSMCProvider.swift
  packages/HardwareKit/Sources/HardwareKit/Runtime/HardwareProfileRegistry.swift
  packages/HardwareKit/Sources/HardwareKit/Runtime/MonitoringRuntime.swift
  packages/HardwareKit/Sources/HardwareKit/Runtime/ProcessRunner.swift
].freeze

APP_RESOURCES = %w[
  apps/FanPilotApp/Resources/Assets.xcassets
  packages/SupportKit/Sources/SupportKit/Resources/Localizations.json
].freeze

DAEMON_C_SOURCE = "packages/HardwareKit/Sources/AppleSMCBridge/AppleSMCBridge.c"
DAEMON_BRIDGING_HEADER = "apps/FanPilotDaemon/Sources/FanPilotDaemon-Bridging-Header.h"
DAEMON_PLIST = "apps/FanPilotDaemon/Resources/com.combat.FanPilot.daemon.plist"
DAEMON_PUBLIC_HEADER = "packages/HardwareKit/Sources/AppleSMCBridge/include/AppleSMCBridge.h"

APP_SOURCE_GROUP = APP_SOURCES.take(4)
DAEMON_SOURCE_GROUP = %w[
  apps/FanPilotDaemon/Sources/main.swift
  apps/FanPilotDaemon/Sources/FanPilotDaemonService.swift
  apps/FanPilotDaemon/Sources/FanPilotDaemon-Bridging-Header.h
].freeze

PACKAGE_GROUP_FILES = (
  APP_SOURCES.drop(4) +
  DAEMON_SWIFT_SOURCES.drop(2) +
  [DAEMON_C_SOURCE, DAEMON_PUBLIC_HEADER]
).uniq.freeze

DOC_FILES = %w[
  README.md
  Makefile
  .swiftlint.yml
  .swift-format
  docs/ARCHITECTURE.md
  docs/SETUP.md
].freeze

FILE_TYPES = {
  ".swift" => "sourcecode.swift",
  ".c" => "sourcecode.c.c",
  ".h" => "sourcecode.c.h",
  ".plist" => "text.plist.xml",
  ".md" => "net.daringfireball.markdown",
  ".json" => "text.json",
  ".yml" => "text.yaml",
  ".format" => "text.json",
  ".xcassets" => "folder.assetcatalog",
}.freeze

class IDPool
  def initialize
    @value = 1
  end

  def next
    id = format("A1%022X", @value)
    @value += 1
    id
  end
end

def basename(path)
  File.basename(path)
end

def file_type(path)
  FILE_TYPES.fetch(File.extname(path), "text")
end

def quote_array(values, indent)
  values.map { |value| "#{indent}#{value}," }.join("\n")
end

pool = IDPool.new
ids = {}

[
  :root_group,
  :apps_group,
  :app_group,
  :app_sources_group,
  :app_resources_group,
  :daemon_group,
  :daemon_sources_group,
  :daemon_resources_group,
  :packages_group,
  :docs_group,
  :products_group,
  :app_target,
  :daemon_target,
  :project,
  :app_frameworks_phase,
  :daemon_frameworks_phase,
  :app_sources_phase,
  :app_resources_phase,
  :embed_daemon_phase,
  :build_daemon_phase,
  :daemon_dependency_proxy,
  :daemon_target_dependency,
  :app_product,
  :daemon_product,
  :project_debug_config,
  :project_release_config,
  :app_debug_config,
  :app_release_config,
  :daemon_debug_config,
  :daemon_release_config,
  :app_config_list,
  :daemon_config_list,
  :project_config_list,
].each do |key|
  ids[key] = pool.next
end

all_file_paths = (
  APP_SOURCE_GROUP +
  DAEMON_SOURCE_GROUP +
  PACKAGE_GROUP_FILES +
  APP_RESOURCES +
  [DAEMON_PLIST] +
  DOC_FILES
).uniq

file_refs = {}
all_file_paths.each { |path| file_refs[path] = pool.next }

app_source_build_files = {}
APP_SOURCES.each { |path| app_source_build_files[path] = pool.next }

app_resource_build_files = {}
APP_RESOURCES.each { |path| app_resource_build_files[path] = pool.next }

root_children = [
  ids[:apps_group],
  ids[:packages_group],
  ids[:docs_group],
  ids[:products_group],
  file_refs["README.md"],
  file_refs["Makefile"],
  file_refs[".swiftlint.yml"],
  file_refs[".swift-format"],
]

docs_children = [
  file_refs["docs/ARCHITECTURE.md"],
  file_refs["docs/SETUP.md"],
]

packages_children = PACKAGE_GROUP_FILES.map { |path| file_refs[path] }

pbx_build_file_entries = []
APP_SOURCES.each do |path|
  pbx_build_file_entries << "\t\t#{app_source_build_files[path]} /* #{basename(path)} in Sources */ = {isa = PBXBuildFile; fileRef = #{file_refs[path]} /* #{basename(path)} */; };"
end
APP_RESOURCES.each do |path|
  pbx_build_file_entries << "\t\t#{app_resource_build_files[path]} /* #{basename(path)} in Resources */ = {isa = PBXBuildFile; fileRef = #{file_refs[path]} /* #{basename(path)} */; };"
end

pbx_file_ref_entries = all_file_paths.map do |path|
  "\t\t#{file_refs[path]} /* #{basename(path)} */ = {isa = PBXFileReference; lastKnownFileType = #{file_type(path)}; path = #{path}; sourceTree = SOURCE_ROOT; };"
end
pbx_file_ref_entries << "\t\t#{ids[:app_product]} /* FanPilot.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; path = FanPilot.app; sourceTree = BUILT_PRODUCTS_DIR; };"
pbx_file_ref_entries << "\t\t#{ids[:daemon_product]} /* FanPilotDaemon */ = {isa = PBXFileReference; explicitFileType = \"compiled.mach-o.executable\"; path = FanPilotDaemon; sourceTree = BUILT_PRODUCTS_DIR; };"

daemon_build_inputs = (DAEMON_SWIFT_SOURCES + [DAEMON_C_SOURCE, DAEMON_BRIDGING_HEADER, DAEMON_PUBLIC_HEADER]).map do |path|
  "\t\t\t\t\"$(PROJECT_DIR)/#{path}\""
end

daemon_swift_sources_args = DAEMON_SWIFT_SOURCES.map do |path|
  "\"${PROJECT_DIR}/#{path}\""
end.join(" ")

daemon_build_script = <<~SCRIPT
  set -euo pipefail
  TOOLCHAIN_BIN="${TOOLCHAIN_DIR}/usr/bin"
  CLANG="${TOOLCHAIN_BIN}/clang"
  SWIFTC="${TOOLCHAIN_BIN}/swiftc"
  TARGET_ARCH="${NATIVE_ARCH_ACTUAL:-${CURRENT_ARCH:-$(printf '%s' "${ARCHS}" | awk '{print $1}')}}"
  HEADER_DIR="${PROJECT_DIR}/packages/HardwareKit/Sources/AppleSMCBridge/include"
  BRIDGING_HEADER="${PROJECT_DIR}/#{DAEMON_BRIDGING_HEADER}"
  C_SOURCE="${PROJECT_DIR}/#{DAEMON_C_SOURCE}"
  PRODUCT_PATH="${TARGET_BUILD_DIR}/${EXECUTABLE_NAME}"
  OBJECT_ROOT="${TARGET_TEMP_DIR}/daemon-objects"
  C_OBJECT="${OBJECT_ROOT}/AppleSMCBridge.o"

  mkdir -p "${OBJECT_ROOT}" "${TARGET_BUILD_DIR}"

  "${CLANG}" \
    -arch "${TARGET_ARCH}" \
    -isysroot "${SDKROOT}" \
    -I "${HEADER_DIR}" \
    -c "${C_SOURCE}" \
    -o "${C_OBJECT}"

  "${SWIFTC}" \
    -target "${TARGET_ARCH}-apple-macos${MACOSX_DEPLOYMENT_TARGET}" \
    -sdk "${SDKROOT}" \
    -swift-version 6 \
    -module-name "${PRODUCT_MODULE_NAME}" \
    -import-objc-header "${BRIDGING_HEADER}" \
    -I "${HEADER_DIR}" \
    -Xcc -I -Xcc "${HEADER_DIR}" \
    -F "${BUILT_PRODUCTS_DIR}" \
    -framework IOKit \
    -framework CoreFoundation \
    -o "${PRODUCT_PATH}" \
    #{daemon_swift_sources_args} \
    "${C_OBJECT}"

  chmod 755 "${PRODUCT_PATH}"

  if [ "${CODE_SIGNING_ALLOWED:-NO}" = "YES" ] && [ -n "${EXPANDED_CODE_SIGN_IDENTITY:-}" ]; then
    /usr/bin/codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY}" --timestamp=none "${PRODUCT_PATH}"
  fi
SCRIPT

project = <<~PBXPROJ
  // !$*UTF8*$!
  {
  \tarchiveVersion = 1;
  \tclasses = {
  \t};
  \tobjectVersion = 77;
  \tobjects = {

  /* Begin PBXBuildFile section */
  #{pbx_build_file_entries.join("\n")}
  /* End PBXBuildFile section */

  /* Begin PBXFileReference section */
  #{pbx_file_ref_entries.join("\n")}
  /* End PBXFileReference section */

  /* Begin PBXFrameworksBuildPhase section */
  \t\t#{ids[:app_frameworks_phase]} /* Frameworks */ = {
  \t\t\tisa = PBXFrameworksBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t};
  \t\t#{ids[:daemon_frameworks_phase]} /* Frameworks */ = {
  \t\t\tisa = PBXFrameworksBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t};
  /* End PBXFrameworksBuildPhase section */

  /* Begin PBXContainerItemProxy section */
  \t\t#{ids[:daemon_dependency_proxy]} /* PBXContainerItemProxy */ = {
  \t\t\tisa = PBXContainerItemProxy;
  \t\t\tcontainerPortal = #{ids[:project]} /* Project object */;
  \t\t\tproxyType = 1;
  \t\t\tremoteGlobalIDString = #{ids[:daemon_target]};
  \t\t\tremoteInfo = FanPilotDaemon;
  \t\t};
  /* End PBXContainerItemProxy section */

  /* Begin PBXGroup section */
  \t\t#{ids[:root_group]} = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  #{quote_array(root_children.map { |id| "#{id} /* #{id == ids[:apps_group] ? "Apps" : id == ids[:packages_group] ? "Packages" : id == ids[:docs_group] ? "Docs" : id == ids[:products_group] ? "Products" : basename(all_file_paths.find { |path| file_refs[path] == id })} */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:apps_group]} /* Apps */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{ids[:app_group]} /* FanPilotApp */,
  \t\t\t\t#{ids[:daemon_group]} /* FanPilotDaemon */,
  \t\t\t);
  \t\t\tpath = apps;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:app_group]} /* FanPilotApp */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{ids[:app_sources_group]} /* Sources */,
  \t\t\t\t#{ids[:app_resources_group]} /* Resources */,
  \t\t\t);
  \t\t\tpath = FanPilotApp;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:app_sources_group]} /* Sources */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  #{quote_array(APP_SOURCE_GROUP.map { |path| "#{file_refs[path]} /* #{basename(path)} */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\tpath = Sources;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:app_resources_group]} /* Resources */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{file_refs[APP_RESOURCES.first]} /* #{basename(APP_RESOURCES.first)} */,
  \t\t\t);
  \t\t\tpath = Resources;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:daemon_group]} /* FanPilotDaemon */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{ids[:daemon_sources_group]} /* Sources */,
  \t\t\t\t#{ids[:daemon_resources_group]} /* Resources */,
  \t\t\t);
  \t\t\tpath = FanPilotDaemon;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:daemon_sources_group]} /* Sources */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  #{quote_array(DAEMON_SOURCE_GROUP.map { |path| "#{file_refs[path]} /* #{basename(path)} */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\tpath = Sources;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:daemon_resources_group]} /* Resources */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{file_refs[DAEMON_PLIST]} /* #{basename(DAEMON_PLIST)} */,
  \t\t\t);
  \t\t\tpath = Resources;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:packages_group]} /* Packages */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  #{quote_array(packages_children.map { |id| "#{id} /* #{basename(all_file_paths.find { |path| file_refs[path] == id })} */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\tpath = packages;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:docs_group]} /* Docs */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  #{quote_array(docs_children.map { |id| "#{id} /* #{basename(all_file_paths.find { |path| file_refs[path] == id })} */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\tpath = docs;
  \t\t\tsourceTree = "<group>";
  \t\t};
  \t\t#{ids[:products_group]} /* Products */ = {
  \t\t\tisa = PBXGroup;
  \t\t\tchildren = (
  \t\t\t\t#{ids[:app_product]} /* FanPilot.app */,
  \t\t\t\t#{ids[:daemon_product]} /* FanPilotDaemon */,
  \t\t\t);
  \t\t\tname = Products;
  \t\t\tsourceTree = "<group>";
  \t\t};
  /* End PBXGroup section */

  /* Begin PBXNativeTarget section */
  \t\t#{ids[:app_target]} /* FanPilotApp */ = {
  \t\t\tisa = PBXNativeTarget;
  \t\t\tbuildConfigurationList = #{ids[:app_config_list]} /* Build configuration list for PBXNativeTarget "FanPilotApp" */;
  \t\t\tbuildPhases = (
  \t\t\t\t#{ids[:app_sources_phase]} /* Sources */,
  \t\t\t\t#{ids[:app_frameworks_phase]} /* Frameworks */,
  \t\t\t\t#{ids[:embed_daemon_phase]} /* Embed FanPilotDaemon */,
  \t\t\t\t#{ids[:app_resources_phase]} /* Resources */,
  \t\t\t);
  \t\t\tbuildRules = (
  \t\t\t);
  \t\t\tdependencies = (
  \t\t\t\t#{ids[:daemon_target_dependency]} /* PBXTargetDependency */,
  \t\t\t);
  \t\t\tname = FanPilotApp;
  \t\t\tproductName = FanPilot;
  \t\t\tproductReference = #{ids[:app_product]} /* FanPilot.app */;
  \t\t\tproductType = "com.apple.product-type.application";
  \t\t};
  \t\t#{ids[:daemon_target]} /* FanPilotDaemon */ = {
  \t\t\tisa = PBXNativeTarget;
  \t\t\tbuildConfigurationList = #{ids[:daemon_config_list]} /* Build configuration list for PBXNativeTarget "FanPilotDaemon" */;
  \t\t\tbuildPhases = (
  \t\t\t\t#{ids[:build_daemon_phase]} /* Build FanPilotDaemon */,
  \t\t\t\t#{ids[:daemon_frameworks_phase]} /* Frameworks */,
  \t\t\t);
  \t\t\tbuildRules = (
  \t\t\t);
  \t\t\tdependencies = (
  \t\t\t);
  \t\t\tname = FanPilotDaemon;
  \t\t\tproductName = FanPilotDaemon;
  \t\t\tproductReference = #{ids[:daemon_product]} /* FanPilotDaemon */;
  \t\t\tproductType = "com.apple.product-type.tool";
  \t\t};
  /* End PBXNativeTarget section */

  /* Begin PBXProject section */
  \t\t#{ids[:project]} /* Project object */ = {
  \t\t\tisa = PBXProject;
  \t\t\tattributes = {
  \t\t\t\tBuildIndependentTargetsInParallel = 1;
  \t\t\t\tLastSwiftUpdateCheck = 2600;
  \t\t\t\tLastUpgradeCheck = 2600;
  \t\t\t\tTargetAttributes = {
  \t\t\t\t\t#{ids[:app_target]} = {
  \t\t\t\t\t\tCreatedOnToolsVersion = 26.4;
  \t\t\t\t\t};
  \t\t\t\t\t#{ids[:daemon_target]} = {
  \t\t\t\t\t\tCreatedOnToolsVersion = 26.4;
  \t\t\t\t\t};
  \t\t\t\t};
  \t\t\t};
  \t\t\tbuildConfigurationList = #{ids[:project_config_list]} /* Build configuration list for PBXProject "FanPilot" */;
  \t\t\tcompatibilityVersion = "Xcode 16.0";
  \t\t\tdevelopmentRegion = en;
  \t\t\thasScannedForEncodings = 0;
  \t\t\tknownRegions = (
  \t\t\t\ten,
  \t\t\t\tBase,
  \t\t\t\t"zh-Hans",
  \t\t\t);
  \t\t\tmainGroup = #{ids[:root_group]};
  \t\t\tproductRefGroup = #{ids[:products_group]} /* Products */;
  \t\t\tprojectDirPath = "";
  \t\t\tprojectRoot = "";
  \t\t\ttargets = (
  \t\t\t\t#{ids[:app_target]} /* FanPilotApp */,
  \t\t\t\t#{ids[:daemon_target]} /* FanPilotDaemon */,
  \t\t\t);
  \t\t};
  /* End PBXProject section */

  /* Begin PBXShellScriptBuildPhase section */
  \t\t#{ids[:embed_daemon_phase]} /* Embed FanPilotDaemon */ = {
  \t\t\tisa = PBXShellScriptBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  \t\t\t);
  \t\t\tinputFileListPaths = (
  \t\t\t);
  \t\t\tinputPaths = (
  \t\t\t\t"$(BUILT_PRODUCTS_DIR)/FanPilotDaemon",
  \t\t\t\t"$(PROJECT_DIR)/#{DAEMON_PLIST}",
  \t\t\t);
  \t\t\tname = "Embed FanPilotDaemon";
  \t\t\toutputFileListPaths = (
  \t\t\t);
  \t\t\toutputPaths = (
  \t\t\t\t"$(TARGET_BUILD_DIR)/$(FULL_PRODUCT_NAME)/Contents/MacOS/FanPilotDaemon",
  \t\t\t\t"$(TARGET_BUILD_DIR)/$(FULL_PRODUCT_NAME)/Contents/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist",
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t\tshellPath = /bin/sh;
  \t\t\tshellScript = "set -e\\nAPP_BUNDLE=\\\"${TARGET_BUILD_DIR}/${FULL_PRODUCT_NAME}\\\"\\nHELPER_DIR=\\\"${APP_BUNDLE}/Contents/MacOS\\\"\\nDAEMON_DIR=\\\"${APP_BUNDLE}/Contents/Library/LaunchDaemons\\\"\\nmkdir -p \\\"${HELPER_DIR}\\\" \\\"${DAEMON_DIR}\\\"\\ncp \\\"${BUILT_PRODUCTS_DIR}/FanPilotDaemon\\\" \\\"${HELPER_DIR}/FanPilotDaemon\\\"\\nchmod 755 \\\"${HELPER_DIR}/FanPilotDaemon\\\"\\nif [ \\\"${CODE_SIGNING_ALLOWED:-NO}\\\" = \\\"YES\\\" ] && [ -n \\\"${EXPANDED_CODE_SIGN_IDENTITY:-}\\\" ]; then\\n  /usr/bin/codesign --force --sign \\\"${EXPANDED_CODE_SIGN_IDENTITY}\\\" --timestamp=none \\\"${HELPER_DIR}/FanPilotDaemon\\\"\\nfi\\ncp \\\"${PROJECT_DIR}/#{DAEMON_PLIST}\\\" \\\"${DAEMON_DIR}/com.combat.FanPilot.daemon.plist\\\"\\n";
  \t\t\tshowEnvVarsInLog = 0;
  \t\t};
  \t\t#{ids[:build_daemon_phase]} /* Build FanPilotDaemon */ = {
  \t\t\tisa = PBXShellScriptBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  \t\t\t);
  \t\t\tinputFileListPaths = (
  \t\t\t);
  \t\t\tinputPaths = (
#{daemon_build_inputs.join(",\n")}
  \t\t\t);
  \t\t\tname = "Build FanPilotDaemon";
  \t\t\toutputFileListPaths = (
  \t\t\t);
  \t\t\toutputPaths = (
  \t\t\t\t"$(TARGET_BUILD_DIR)/FanPilotDaemon",
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t\tshellPath = /bin/sh;
  \t\t\tshellScript = #{daemon_build_script.dump};
  \t\t\tshowEnvVarsInLog = 0;
  \t\t};
  /* End PBXShellScriptBuildPhase section */

  /* Begin PBXResourcesBuildPhase section */
  \t\t#{ids[:app_resources_phase]} /* Resources */ = {
  \t\t\tisa = PBXResourcesBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  #{quote_array(APP_RESOURCES.map { |path| "#{app_resource_build_files[path]} /* #{basename(path)} in Resources */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t};
  /* End PBXResourcesBuildPhase section */

  /* Begin PBXSourcesBuildPhase section */
  \t\t#{ids[:app_sources_phase]} /* Sources */ = {
  \t\t\tisa = PBXSourcesBuildPhase;
  \t\t\tbuildActionMask = 2147483647;
  \t\t\tfiles = (
  #{quote_array(APP_SOURCES.map { |path| "#{app_source_build_files[path]} /* #{basename(path)} in Sources */" }, "\t\t\t\t")}
  \t\t\t);
  \t\t\trunOnlyForDeploymentPostprocessing = 0;
  \t\t};
  /* End PBXSourcesBuildPhase section */

  /* Begin PBXTargetDependency section */
  \t\t#{ids[:daemon_target_dependency]} /* PBXTargetDependency */ = {
  \t\t\tisa = PBXTargetDependency;
  \t\t\ttarget = #{ids[:daemon_target]} /* FanPilotDaemon */;
  \t\t\ttargetProxy = #{ids[:daemon_dependency_proxy]} /* PBXContainerItemProxy */;
  \t\t};
  /* End PBXTargetDependency section */

  /* Begin XCBuildConfiguration section */
  \t\t#{ids[:project_debug_config]} /* Debug */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tCOPY_PHASE_STRIP = NO;
  \t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;
  \t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;
  \t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Debug;
  \t\t};
  \t\t#{ids[:project_release_config]} /* Release */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tCOPY_PHASE_STRIP = NO;
  \t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
  \t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Release;
  \t\t};
  \t\t#{ids[:app_debug_config]} /* Debug */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
  \t\t\t\tCODE_SIGN_IDENTITY = "$(FANPILOT_CODE_SIGN_IDENTITY)";
  \t\t\t\tCODE_SIGN_STYLE = Manual;
  \t\t\t\tCURRENT_PROJECT_VERSION = 1;
  \t\t\t\tDEVELOPMENT_TEAM = "$(FANPILOT_DEVELOPMENT_TEAM)";
  \t\t\t\tFANPILOT_CODE_SIGN_IDENTITY = "Apple Development";
  \t\t\t\tFANPILOT_DEVELOPMENT_TEAM = "";
  \t\t\t\tGENERATE_INFOPLIST_FILE = NO;
  \t\t\t\tINFOPLIST_FILE = apps/FanPilotApp/Resources/Info.plist;
  \t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"@executable_path/../Frameworks",
  \t\t\t\t);
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tMARKETING_VERSION = 0.2.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.combat.FanPilot;
  \t\t\t\tPRODUCT_NAME = FanPilot;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Debug;
  \t\t};
  \t\t#{ids[:app_release_config]} /* Release */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
  \t\t\t\tCODE_SIGN_IDENTITY = "$(FANPILOT_CODE_SIGN_IDENTITY)";
  \t\t\t\tCODE_SIGN_STYLE = Manual;
  \t\t\t\tCURRENT_PROJECT_VERSION = 1;
  \t\t\t\tDEVELOPMENT_TEAM = "$(FANPILOT_DEVELOPMENT_TEAM)";
  \t\t\t\tFANPILOT_CODE_SIGN_IDENTITY = "Apple Development";
  \t\t\t\tFANPILOT_DEVELOPMENT_TEAM = "";
  \t\t\t\tGENERATE_INFOPLIST_FILE = NO;
  \t\t\t\tINFOPLIST_FILE = apps/FanPilotApp/Resources/Info.plist;
  \t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"@executable_path/../Frameworks",
  \t\t\t\t);
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tMARKETING_VERSION = 0.2.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.combat.FanPilot;
  \t\t\t\tPRODUCT_NAME = FanPilot;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Release;
  \t\t};
  \t\t#{ids[:daemon_debug_config]} /* Debug */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tCODE_SIGN_IDENTITY = "$(FANPILOT_CODE_SIGN_IDENTITY)";
  \t\t\t\tCODE_SIGN_STYLE = Manual;
  \t\t\t\tCURRENT_PROJECT_VERSION = 1;
  \t\t\t\tDEVELOPMENT_TEAM = "$(FANPILOT_DEVELOPMENT_TEAM)";
  \t\t\t\tFANPILOT_CODE_SIGN_IDENTITY = "Apple Development";
  \t\t\t\tFANPILOT_DEVELOPMENT_TEAM = "";
  \t\t\t\tGENERATE_INFOPLIST_FILE = NO;
  \t\t\t\tHEADER_SEARCH_PATHS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"$(PROJECT_DIR)/packages/HardwareKit/Sources/AppleSMCBridge/include",
  \t\t\t\t);
  \t\t\t\tINFOPLIST_FILE = apps/FanPilotDaemon/Resources/Info.plist;
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tMARKETING_VERSION = 0.2.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tOTHER_LDFLAGS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"-framework",
  \t\t\t\t\t"IOKit",
  \t\t\t\t\t"-framework",
  \t\t\t\t\t"CoreFoundation",
  \t\t\t\t);
  \t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.combat.FanPilot.daemon;
  \t\t\t\tPRODUCT_NAME = FanPilotDaemon;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSKIP_INSTALL = YES;
  \t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = #{DAEMON_BRIDGING_HEADER};
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Debug;
  \t\t};
  \t\t#{ids[:daemon_release_config]} /* Release */ = {
  \t\t\tisa = XCBuildConfiguration;
  \t\t\tbuildSettings = {
  \t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
  \t\t\t\tARCHS = arm64;
  \t\t\t\tCODE_SIGN_IDENTITY = "$(FANPILOT_CODE_SIGN_IDENTITY)";
  \t\t\t\tCODE_SIGN_STYLE = Manual;
  \t\t\t\tCURRENT_PROJECT_VERSION = 1;
  \t\t\t\tDEVELOPMENT_TEAM = "$(FANPILOT_DEVELOPMENT_TEAM)";
  \t\t\t\tFANPILOT_CODE_SIGN_IDENTITY = "Apple Development";
  \t\t\t\tFANPILOT_DEVELOPMENT_TEAM = "";
  \t\t\t\tGENERATE_INFOPLIST_FILE = NO;
  \t\t\t\tHEADER_SEARCH_PATHS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"$(PROJECT_DIR)/packages/HardwareKit/Sources/AppleSMCBridge/include",
  \t\t\t\t);
  \t\t\t\tINFOPLIST_FILE = apps/FanPilotDaemon/Resources/Info.plist;
  \t\t\t\tMACOSX_DEPLOYMENT_TARGET = 15.0;
  \t\t\t\tMARKETING_VERSION = 0.2.0;
  \t\t\t\tONLY_ACTIVE_ARCH = YES;
  \t\t\t\tOTHER_LDFLAGS = (
  \t\t\t\t\t"$(inherited)",
  \t\t\t\t\t"-framework",
  \t\t\t\t\t"IOKit",
  \t\t\t\t\t"-framework",
  \t\t\t\t\t"CoreFoundation",
  \t\t\t\t);
  \t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.combat.FanPilot.daemon;
  \t\t\t\tPRODUCT_NAME = FanPilotDaemon;
  \t\t\t\tSDKROOT = macosx;
  \t\t\t\tSKIP_INSTALL = YES;
  \t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = #{DAEMON_BRIDGING_HEADER};
  \t\t\t\tSWIFT_VERSION = 6.0;
  \t\t\t};
  \t\t\tname = Release;
  \t\t};
  /* End XCBuildConfiguration section */

  /* Begin XCConfigurationList section */
  \t\t#{ids[:app_config_list]} /* Build configuration list for PBXNativeTarget "FanPilotApp" */ = {
  \t\t\tisa = XCConfigurationList;
  \t\t\tbuildConfigurations = (
  \t\t\t\t#{ids[:app_debug_config]} /* Debug */,
  \t\t\t\t#{ids[:app_release_config]} /* Release */,
  \t\t\t);
  \t\t\tdefaultConfigurationIsVisible = 0;
  \t\t\tdefaultConfigurationName = Release;
  \t\t};
  \t\t#{ids[:daemon_config_list]} /* Build configuration list for PBXNativeTarget "FanPilotDaemon" */ = {
  \t\t\tisa = XCConfigurationList;
  \t\t\tbuildConfigurations = (
  \t\t\t\t#{ids[:daemon_debug_config]} /* Debug */,
  \t\t\t\t#{ids[:daemon_release_config]} /* Release */,
  \t\t\t);
  \t\t\tdefaultConfigurationIsVisible = 0;
  \t\t\tdefaultConfigurationName = Release;
  \t\t};
  \t\t#{ids[:project_config_list]} /* Build configuration list for PBXProject "FanPilot" */ = {
  \t\t\tisa = XCConfigurationList;
  \t\t\tbuildConfigurations = (
  \t\t\t\t#{ids[:project_debug_config]} /* Debug */,
  \t\t\t\t#{ids[:project_release_config]} /* Release */,
  \t\t\t);
  \t\t\tdefaultConfigurationIsVisible = 0;
  \t\t\tdefaultConfigurationName = Release;
  \t\t};
  /* End XCConfigurationList section */
  \t};
  \trootObject = #{ids[:project]} /* Project object */;
  }
PBXPROJ

app_scheme = <<~XML
  <?xml version="1.0" encoding="UTF-8"?>
  <Scheme
     LastUpgradeVersion = "2600"
     version = "1.7">
     <BuildAction
        parallelizeBuildables = "YES"
        buildImplicitDependencies = "YES">
        <BuildActionEntries>
           <BuildActionEntry
              buildForTesting = "YES"
              buildForRunning = "YES"
              buildForProfiling = "YES"
              buildForArchiving = "YES"
              buildForAnalyzing = "YES">
              <BuildableReference
                 BuildableIdentifier = "primary"
                 BlueprintIdentifier = "#{ids[:app_target]}"
                 BuildableName = "FanPilot.app"
                 BlueprintName = "FanPilotApp"
                 ReferencedContainer = "container:FanPilot.xcodeproj">
              </BuildableReference>
           </BuildActionEntry>
        </BuildActionEntries>
     </BuildAction>
     <TestAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        shouldUseLaunchSchemeArgsEnv = "YES">
        <Testables>
        </Testables>
     </TestAction>
     <LaunchAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        launchStyle = "0"
        useCustomWorkingDirectory = "NO"
        ignoresPersistentStateOnLaunch = "NO"
        debugDocumentVersioning = "YES"
        debugServiceExtension = "internal"
        allowLocationSimulation = "YES">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{ids[:app_target]}"
              BuildableName = "FanPilot.app"
              BlueprintName = "FanPilotApp"
              ReferencedContainer = "container:FanPilot.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
     </LaunchAction>
     <ProfileAction
        buildConfiguration = "Release"
        shouldUseLaunchSchemeArgsEnv = "YES"
        savedToolIdentifier = ""
        useCustomWorkingDirectory = "NO"
        debugDocumentVersioning = "YES">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{ids[:app_target]}"
              BuildableName = "FanPilot.app"
              BlueprintName = "FanPilotApp"
              ReferencedContainer = "container:FanPilot.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
     </ProfileAction>
     <AnalyzeAction
        buildConfiguration = "Debug">
     </AnalyzeAction>
     <ArchiveAction
        buildConfiguration = "Release"
        revealArchiveInOrganizer = "YES">
     </ArchiveAction>
  </Scheme>
XML

daemon_scheme = <<~XML
  <?xml version="1.0" encoding="UTF-8"?>
  <Scheme
     LastUpgradeVersion = "2600"
     version = "1.7">
     <BuildAction
        parallelizeBuildables = "YES"
        buildImplicitDependencies = "YES">
        <BuildActionEntries>
           <BuildActionEntry
              buildForTesting = "YES"
              buildForRunning = "YES"
              buildForProfiling = "YES"
              buildForArchiving = "YES"
              buildForAnalyzing = "YES">
              <BuildableReference
                 BuildableIdentifier = "primary"
                 BlueprintIdentifier = "#{ids[:daemon_target]}"
                 BuildableName = "FanPilotDaemon"
                 BlueprintName = "FanPilotDaemon"
                 ReferencedContainer = "container:FanPilot.xcodeproj">
              </BuildableReference>
           </BuildActionEntry>
        </BuildActionEntries>
     </BuildAction>
     <TestAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        shouldUseLaunchSchemeArgsEnv = "YES">
        <Testables>
        </Testables>
     </TestAction>
     <LaunchAction
        buildConfiguration = "Debug"
        selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
        selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
        launchStyle = "0"
        useCustomWorkingDirectory = "NO"
        ignoresPersistentStateOnLaunch = "NO"
        debugDocumentVersioning = "YES"
        debugServiceExtension = "internal"
        allowLocationSimulation = "NO">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{ids[:daemon_target]}"
              BuildableName = "FanPilotDaemon"
              BlueprintName = "FanPilotDaemon"
              ReferencedContainer = "container:FanPilot.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
     </LaunchAction>
     <ProfileAction
        buildConfiguration = "Release"
        shouldUseLaunchSchemeArgsEnv = "YES"
        savedToolIdentifier = ""
        useCustomWorkingDirectory = "NO"
        debugDocumentVersioning = "YES">
        <BuildableProductRunnable
           runnableDebuggingMode = "0">
           <BuildableReference
              BuildableIdentifier = "primary"
              BlueprintIdentifier = "#{ids[:daemon_target]}"
              BuildableName = "FanPilotDaemon"
              BlueprintName = "FanPilotDaemon"
              ReferencedContainer = "container:FanPilot.xcodeproj">
           </BuildableReference>
        </BuildableProductRunnable>
     </ProfileAction>
     <AnalyzeAction
        buildConfiguration = "Debug">
     </AnalyzeAction>
     <ArchiveAction
        buildConfiguration = "Release"
        revealArchiveInOrganizer = "YES">
     </ArchiveAction>
  </Scheme>
XML

workspace = <<~XML
  <?xml version="1.0" encoding="UTF-8"?>
  <Workspace
     version = "1.0">
     <FileRef
        location = "group:FanPilot.xcodeproj">
     </FileRef>
  </Workspace>
XML

project_workspace = <<~XML
  <?xml version="1.0" encoding="UTF-8"?>
  <Workspace
     version = "1.0">
  </Workspace>
XML

files = {
  File.join(ROOT, "FanPilot.xcodeproj", "project.pbxproj") => project,
  File.join(ROOT, "FanPilot.xcodeproj", "project.xcworkspace", "contents.xcworkspacedata") => project_workspace,
  File.join(ROOT, "FanPilot.xcodeproj", "xcshareddata", "xcschemes", "FanPilotApp.xcscheme") => app_scheme,
  File.join(ROOT, "FanPilot.xcodeproj", "xcshareddata", "xcschemes", "FanPilotDaemon.xcscheme") => daemon_scheme,
  File.join(ROOT, "FanPilot.xcworkspace", "contents.xcworkspacedata") => workspace,
}

files.each do |path, content|
  FileUtils.mkdir_p(File.dirname(path))
  File.write(path, content)
end

puts "Generated FanPilot.xcodeproj and FanPilot.xcworkspace"
