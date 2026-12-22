#!/usr/bin/env bash

set -euo pipefail

APP_NAME="${APP_NAME:-Stowbar}"
CLI_NAME="${CLI_NAME:-stowbarctl}"
BUNDLE_ID="${BUNDLE_ID:-com.amirbrooks.stowbar}"
MIN_SYSTEM_VERSION="${MIN_SYSTEM_VERSION:-14.0}"
APP_ICON_NAME="${APP_ICON_NAME:-AppIcon}"
SPARKLE_FEED_URL="${STOWBAR_SPARKLE_FEED_URL:-}"
SPARKLE_PUBLIC_ED_KEY="${STOWBAR_SPARKLE_PUBLIC_ED_KEY:-uDulY5jO9AzkJ0meVkh1+KiV9P9Xcat8nAomn82hwv8=}"
SPARKLE_ENABLE_AUTOMATIC_CHECKS="${STOWBAR_SPARKLE_ENABLE_AUTOMATIC_CHECKS:-true}"

default_bundle_version() {
  if [[ -n "${STOWBAR_VERSION:-}" ]]; then
    echo "$STOWBAR_VERSION"
    return
  fi

  if [[ -f "$ROOT_DIR/VERSION" ]]; then
    sed -n '1p' "$ROOT_DIR/VERSION" | tr -d '\r\n'
    return
  fi

  echo "0.1.0"
}

default_bundle_build() {
  if [[ -n "${STOWBAR_BUILD_NUMBER:-}" ]]; then
    echo "$STOWBAR_BUILD_NUMBER"
    return
  fi

  if [[ -f "$ROOT_DIR/BUILD_NUMBER" ]]; then
    sed -n '1p' "$ROOT_DIR/BUILD_NUMBER" | tr -d '\r\n'
    return
  fi

  git -C "$ROOT_DIR" rev-list --count HEAD 2>/dev/null || date +%Y%m%d%H%M
}

sparkle_bool_tag() {
  local lowered
  lowered="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"

  case "$lowered" in
    false|0|no)
      echo "false"
      ;;
    *)
      echo "true"
      ;;
  esac
}

sparkle_plist_entries() {
  if [[ -z "$SPARKLE_FEED_URL" || -z "$SPARKLE_PUBLIC_ED_KEY" ]]; then
    return
  fi

  local automatic_checks_tag
  automatic_checks_tag="$(sparkle_bool_tag "$SPARKLE_ENABLE_AUTOMATIC_CHECKS")"

  cat <<PLIST
  <key>SUEnableAutomaticChecks</key>
  <$automatic_checks_tag/>
  <key>SUFeedURL</key>
  <string>$SPARKLE_FEED_URL</string>
  <key>SUPublicEDKey</key>
  <string>$SPARKLE_PUBLIC_ED_KEY</string>
  <key>SURequireSignedFeed</key>
  <true/>
  <key>SURequireFeedBundleIdentifier</key>
  <true/>
  <key>SUVerifyUpdateBeforeExtraction</key>
  <true/>
  <key>SUAllowsPackageUpdates</key>
  <false/>
PLIST
}

icon_plist_entries() {
  local icon_path="$ROOT_DIR/Resources/$APP_ICON_NAME.icns"
  if [[ ! -f "$icon_path" ]]; then
    return
  fi

  cat <<PLIST
  <key>CFBundleIconFile</key>
  <string>$APP_ICON_NAME</string>
PLIST
}

find_sparkle_tool() {
  local tool_name="$1"

  find "$ROOT_DIR/.build" -type f -path "*/Sparkle/bin/$tool_name" -print -quit 2>/dev/null || true
}

write_info_plist() {
  local info_plist_path="$1"
  local bundle_version="$2"
  local bundle_build="$3"

  mkdir -p "$(dirname "$info_plist_path")"

  cat >"$info_plist_path" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>$bundle_version</string>
  <key>CFBundleVersion</key>
  <string>$bundle_build</string>
  <key>LSUIElement</key>
  <true/>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
$(sparkle_plist_entries)
$(icon_plist_entries)
</dict>
</plist>
PLIST
}

embed_sparkle_framework() {
  local sparkle_source="$1/Sparkle.framework"
  local app_bundle="$2"
  local frameworks_dir="$app_bundle/Contents/Frameworks"
  local pinned_version bundled_version

  # Only the copy this build linked. An older one elsewhere under .build could have known faults.
  pinned_version="$(sed -n 's/.*"version" : "\([^"]*\)".*/\1/p' "$ROOT_DIR/Package.resolved")"
  bundled_version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$sparkle_source/Resources/Info.plist" 2>/dev/null || true)"
  if [[ -z "$pinned_version" || "$bundled_version" != "$pinned_version" ]]; then
    echo "Expected Sparkle $pinned_version at $sparkle_source. Delete .build and try again." >&2
    return 1
  fi

  mkdir -p "$frameworks_dir"
  rm -rf "$frameworks_dir/Sparkle.framework"
  /usr/bin/ditto "$sparkle_source" "$frameworks_dir/Sparkle.framework"
  chmod -R a+rX "$frameworks_dir/Sparkle.framework"

  local sparkle_license
  sparkle_license="$(find "$ROOT_DIR/.build" -type f -path "*/artifacts/sparkle/Sparkle/LICENSE" -print -quit 2>/dev/null || true)"
  if [[ -z "$sparkle_license" ]]; then
    echo "Sparkle's LICENSE was not found under .build, so the bundle cannot carry its notice." >&2
    return 1
  fi
  cp "$sparkle_license" "$app_bundle/Contents/Resources/Sparkle-LICENSE.txt"
}

stage_app_bundle() {
  local configuration="${1:-debug}"
  local app_bundle="$2"
  local cli_binary_path="${3:-}"
  local bundle_version="$4"
  local bundle_build="$5"
  local build_bin_path="${6:-}"

  local contents_dir="$app_bundle/Contents"
  local macos_dir="$contents_dir/MacOS"
  local resources_dir="$contents_dir/Resources"
  local info_plist="$contents_dir/Info.plist"
  local bundled_cli_path="$macos_dir/$CLI_NAME"

  if [[ -z "$build_bin_path" ]]; then
    build_bin_path="$(swift build -c "$configuration" --show-bin-path)"
  fi

  if [[ ! -x "$build_bin_path/$APP_NAME" || ! -x "$build_bin_path/$CLI_NAME" ]]; then
    echo "Expected release binaries were not found in $build_bin_path." >&2
    return 1
  fi

  rm -rf "$app_bundle"
  mkdir -p "$macos_dir"
  mkdir -p "$resources_dir"
  cp "$build_bin_path/$APP_NAME" "$macos_dir/$APP_NAME"
  chmod +x "$macos_dir/$APP_NAME"
  cp "$build_bin_path/$CLI_NAME" "$bundled_cli_path"
  chmod +x "$bundled_cli_path"

  if [[ -f "$ROOT_DIR/Resources/$APP_ICON_NAME.icns" ]]; then
    cp "$ROOT_DIR/Resources/$APP_ICON_NAME.icns" "$resources_dir/$APP_ICON_NAME.icns"
  fi

  write_info_plist "$info_plist" "$bundle_version" "$bundle_build"
  embed_sparkle_framework "$build_bin_path" "$app_bundle"
  ensure_runtime_rpaths "$app_bundle"

  if [[ -n "$cli_binary_path" ]]; then
    mkdir -p "$(dirname "$cli_binary_path")"
    cp "$build_bin_path/$CLI_NAME" "$cli_binary_path"
    chmod +x "$cli_binary_path"
  fi
}

ensure_runtime_rpaths() {
  local app_bundle="$1"
  local main_binary="$app_bundle/Contents/MacOS/$APP_NAME"
  local frameworks_rpath="@executable_path/../Frameworks"

  if ! /usr/bin/otool -l "$main_binary" | /usr/bin/grep -Fq "$frameworks_rpath"; then
    /usr/bin/install_name_tool -add_rpath "$frameworks_rpath" "$main_binary"
  fi
}

sign_app_bundle() {
  local app_bundle="$1"
  local identity="$2"
  local main_binary="$app_bundle/Contents/MacOS/$APP_NAME"
  local bundled_cli="$app_bundle/Contents/MacOS/$CLI_NAME"
  local sparkle="$app_bundle/Contents/Frameworks/Sparkle.framework"
  local -a bundle_sign_args=(--force --sign "$identity")

  xattr -cr "$app_bundle" 2>/dev/null || true

  sign_plain_item() {
    local path="$1"
    local -a sign_args=(--force --sign "$identity")

    if [[ -e "$path" ]]; then
      if [[ "$identity" != "-" ]]; then
        sign_args+=(--timestamp --options runtime)
      fi

      /usr/bin/codesign \
        "${sign_args[@]}" \
        "$path"
    fi
  }

  if [[ -f "$bundled_cli" ]]; then
    sign_plain_item "$bundled_cli"
  fi

  if [[ -f "$main_binary" ]]; then
    sign_plain_item "$main_binary"
  fi

  if [[ -d "$sparkle" ]]; then
    find "$sparkle" -type f -print0 | while IFS= read -r -d '' file; do
      if /usr/bin/file "$file" | /usr/bin/grep -q "Mach-O"; then
        sign_plain_item "$file"
      fi
    done

    sign_plain_item "$sparkle/Versions/B/Sparkle"
    sign_plain_item "$sparkle/Versions/B/Autoupdate"
    sign_plain_item "$sparkle/Versions/B/Updater.app/Contents/MacOS/Updater"
    sign_plain_item "$sparkle/Versions/B/Updater.app"
    sign_plain_item "$sparkle/Versions/B/XPCServices/Downloader.xpc/Contents/MacOS/Downloader"
    sign_plain_item "$sparkle/Versions/B/XPCServices/Downloader.xpc"
    sign_plain_item "$sparkle/Versions/B/XPCServices/Installer.xpc/Contents/MacOS/Installer"
    sign_plain_item "$sparkle/Versions/B/XPCServices/Installer.xpc"
    sign_plain_item "$sparkle/Versions/B"
    sign_plain_item "$sparkle"
  fi

  if [[ "$identity" != "-" ]]; then
    bundle_sign_args+=(--timestamp --options runtime)
  fi

  /usr/bin/codesign \
    "${bundle_sign_args[@]}" \
    "$app_bundle"
}

adhoc_sign_app_bundle() {
  local app_bundle="$1"

  sign_app_bundle "$app_bundle" "-"
}
