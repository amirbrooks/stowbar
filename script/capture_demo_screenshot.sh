#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Stowbar"
CLI_NAME="stowbarctl"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/script/lib/app_bundle.sh"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$APP_NAME"
CLI_BINARY="$DIST_DIR/bin/$CLI_NAME"
SCREENSHOT_DIR="$DIST_DIR/screenshots"
OUTPUT_PATH="${1:-$SCREENSHOT_DIR/stowbar-demo.png}"
KEEP_OPEN="${STOWBAR_SCREENSHOT_KEEP_OPEN:-0}"
APPEARANCE="${STOWBAR_SCREENSHOT_APPEARANCE:-dark}"
SURFACE="${STOWBAR_SCREENSHOT_SURFACE:-shelf}"
APP_LOG="$SCREENSHOT_DIR/stowbar-demo.log"

mkdir -p "$(dirname "$OUTPUT_PATH")"
mkdir -p "$SCREENSHOT_DIR"

build_and_stage() {
  swift build
  stage_app_bundle "debug" "$APP_BUNDLE" "$CLI_BINARY" "$(default_bundle_version)" "$(default_bundle_build)"
  adhoc_sign_app_bundle "$APP_BUNDLE"
}

build_and_stage
rm -f "$OUTPUT_PATH" "$APP_LOG"

capture_args=(
  --stowbar-screenshot-mode
  --stowbar-screenshot-output
  "$OUTPUT_PATH"
)

case "$APPEARANCE" in
  dark)
    ;;
  light)
    capture_args+=(--stowbar-light-appearance)
    ;;
  *)
    echo "STOWBAR_SCREENSHOT_APPEARANCE must be 'light' or 'dark'." >&2
    exit 2
    ;;
esac

case "$SURFACE" in
  shelf|menu|picker)
    capture_args+=(--stowbar-screenshot-surface "$SURFACE")
    ;;
  *)
    echo "STOWBAR_SCREENSHOT_SURFACE must be 'shelf', 'menu' or 'picker'." >&2
    exit 2
    ;;
esac

"$APP_BINARY" "${capture_args[@]}" >"$APP_LOG" 2>&1 &
app_pid=$!

attempts=50
while (( attempts > 0 )) && [[ ! -s "$OUTPUT_PATH" ]]; do
  if ! kill -0 "$app_pid" >/dev/null 2>&1; then
    break
  fi
  sleep 0.2
  attempts=$((attempts - 1))
done

if [[ ! -s "$OUTPUT_PATH" ]]; then
  echo "Stowbar did not produce a demo screenshot." >&2
  sed -n '1,80p' "$APP_LOG" >&2
  kill "$app_pid" >/dev/null 2>&1 || true
  exit 1
fi

if [[ "$KEEP_OPEN" != "1" ]]; then
  kill "$app_pid" >/dev/null 2>&1 || true
  wait "$app_pid" >/dev/null 2>&1 || true
else
  echo "Demo process remains open with PID $app_pid"
fi

echo "Saved screenshot to: $OUTPUT_PATH"
