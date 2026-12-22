#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="Stowbar"
CLI_NAME="stowbarctl"
BUNDLE_ID="com.amirbrooks.stowbar"
MIN_SYSTEM_VERSION="14.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/script/lib/app_bundle.sh"
DIST_DIR="$ROOT_DIR/dist"
CLI_DIST_DIR="$DIST_DIR/bin"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$APP_NAME"
CLI_BINARY="$CLI_DIST_DIR/$CLI_NAME"

kill_existing_app() {
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
}

build_app() {
  swift build
}

stage_bundle() {
  stage_app_bundle "debug" "$APP_BUNDLE" "$CLI_BINARY" "$(default_bundle_version)" "$(default_bundle_build)"
  adhoc_sign_app_bundle "$APP_BUNDLE"
}

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

verify_bundle() {
  local info_plist="$APP_BUNDLE/Contents/Info.plist"

  test -x "$APP_BINARY"
  test -x "$CLI_BINARY"
  test -f "$info_plist"
  test -d "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework"
  /usr/bin/plutil -lint "$info_plist" >/dev/null
  /usr/bin/codesign --verify --deep --strict "$APP_BUNDLE"

  for removed_key in StowbarLicenseServiceURL CFBundleURLTypes; do
    if /usr/libexec/PlistBuddy -c "Print :$removed_key" "$info_plist" >/dev/null 2>&1; then
      echo "Packaged app still contains removed Info.plist key: $removed_key" >&2
      return 1
    fi
  done
}

case "$MODE" in
  run)
    ;;
  --debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify)
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac

if [[ "$MODE" != "--verify" && "$MODE" != "verify" ]]; then
  kill_existing_app
fi
build_app
stage_bundle

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    exec /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    exec /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    verify_bundle
    ;;
esac
