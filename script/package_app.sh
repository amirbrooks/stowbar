#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Stowbar"
CLI_NAME="stowbarctl"
BUNDLE_ID="com.amirbrooks.stowbar"
MIN_SYSTEM_VERSION="14.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/script/lib/app_bundle.sh"

DIST_DIR="$ROOT_DIR/dist/release"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CLI_BINARY="$DIST_DIR/bin/$CLI_NAME"
DMG_ROOT="$DIST_DIR/dmg-root"
RW_DMG="$DIST_DIR/$APP_NAME-tmp.dmg"
VERSION="$(default_bundle_version)"
BUILD_NUMBER="$(default_bundle_build)"
DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
ZIP_PATH="$DIST_DIR/$APP_NAME-$VERSION.zip"
APPCAST_PATH="$DIST_DIR/appcast.xml"
NOTARIZE_ZIP_PATH="$DIST_DIR/$APP_NAME-$VERSION-notarize.zip"
SIGN_IDENTITY="${STOWBAR_SIGN_IDENTITY:--}"
ASC_KEY_PATH="${STOWBAR_ASC_KEY_PATH:-}"
ASC_KEY_ID="${STOWBAR_ASC_KEY_ID:-}"
ASC_ISSUER_ID="${STOWBAR_ASC_ISSUER_ID:-}"
NOTARY_PROFILE="${STOWBAR_NOTARY_PROFILE:-stowbar-notary}"
SHOULD_NOTARIZE="${STOWBAR_NOTARIZE:-auto}"
SPARKLE_PRIVATE_KEY_FILE="${STOWBAR_SPARKLE_PRIVATE_KEY_FILE:-}"
SPARKLE_KEYCHAIN_ACCOUNT="${STOWBAR_SPARKLE_KEYCHAIN_ACCOUNT:-ed25519}"
SPARKLE_DOWNLOAD_URL_PREFIX="${STOWBAR_SPARKLE_DOWNLOAD_URL_PREFIX:-}"
SHOULD_GENERATE_APPCAST="${STOWBAR_GENERATE_APPCAST:-auto}"
RELEASE_ARCHITECTURES="${STOWBAR_RELEASE_ARCHITECTURES:-arm64 x86_64}"
UNIVERSAL_BIN_DIR="$DIST_DIR/universal-bin"
APP_WAS_NOTARIZED=false
DMG_WAS_NOTARIZED=false

require_signing_identity_for_notarization() {
  if [[ "$SHOULD_NOTARIZE" == "true" && "$SIGN_IDENTITY" == "-" ]]; then
    echo "Notarization requires a Developer ID identity. Set STOWBAR_SIGN_IDENTITY." >&2
    exit 1
  fi
}

build_release() {
  local architecture=""
  local scratch_path=""
  local build_bin_path=""
  local -a app_binaries=()
  local -a cli_binaries=()

  rm -f "$APPCAST_PATH"
  rm -rf "$UNIVERSAL_BIN_DIR"
  mkdir -p "$UNIVERSAL_BIN_DIR"

  for architecture in $RELEASE_ARCHITECTURES; do
    case "$architecture" in
      arm64|x86_64) ;;
      *)
        echo "Unsupported release architecture: $architecture" >&2
        exit 1
        ;;
    esac

    scratch_path="$ROOT_DIR/.build/release-$architecture"
    swift build \
      -c release \
      --triple "$architecture-apple-macosx$MIN_SYSTEM_VERSION" \
      --scratch-path "$scratch_path" \
      --disable-automatic-resolution
    build_bin_path="$(swift build \
      -c release \
      --triple "$architecture-apple-macosx$MIN_SYSTEM_VERSION" \
      --scratch-path "$scratch_path" \
      --disable-automatic-resolution \
      --show-bin-path)"
    app_binaries+=("$build_bin_path/$APP_NAME")
    cli_binaries+=("$build_bin_path/$CLI_NAME")
  done

  /usr/bin/lipo -create "${app_binaries[@]}" -output "$UNIVERSAL_BIN_DIR/$APP_NAME"
  /usr/bin/lipo -create "${cli_binaries[@]}" -output "$UNIVERSAL_BIN_DIR/$CLI_NAME"
  chmod +x "$UNIVERSAL_BIN_DIR/$APP_NAME" "$UNIVERSAL_BIN_DIR/$CLI_NAME"
  # Already universal, so either build's copy will do.
  /usr/bin/ditto "$build_bin_path/Sparkle.framework" "$UNIVERSAL_BIN_DIR/Sparkle.framework"
}

package_release_bundle() {
  stage_app_bundle "release" "$APP_BUNDLE" "$CLI_BINARY" "$VERSION" "$BUILD_NUMBER" "$UNIVERSAL_BIN_DIR"
  sign_app_bundle "$APP_BUNDLE" "$SIGN_IDENTITY"
}

validate_signature() {
  local architecture=""
  local app_architectures=""
  local cli_architectures=""

  app_architectures="$(/usr/bin/lipo -archs "$APP_BUNDLE/Contents/MacOS/$APP_NAME")"
  cli_architectures="$(/usr/bin/lipo -archs "$APP_BUNDLE/Contents/MacOS/$CLI_NAME")"
  for architecture in $RELEASE_ARCHITECTURES; do
    [[ " $app_architectures " == *" $architecture "* ]] || {
      echo "$APP_NAME is missing the $architecture release slice." >&2
      exit 1
    }
    [[ " $cli_architectures " == *" $architecture "* ]] || {
      echo "$CLI_NAME is missing the $architecture release slice." >&2
      exit 1
    }
  done

  /usr/bin/codesign --verify --strict --verbose=2 "$APP_BUNDLE"
  /usr/bin/codesign -dvvv --entitlements :- "$APP_BUNDLE"
}

can_notarize() {
  [[ "$SIGN_IDENTITY" != "-" ]] || return 1
  has_notary_profile || [[ -f "$ASC_KEY_PATH" && -n "$ASC_KEY_ID" && -n "$ASC_ISSUER_ID" ]]
}

has_notary_profile() {
  [[ -n "$NOTARY_PROFILE" ]] && xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" --output-format json >/dev/null 2>&1
}

notarytool_submit() {
  if has_notary_profile; then
    xcrun notarytool submit \
      "$1" \
      --keychain-profile "$NOTARY_PROFILE" \
      --wait
    return
  fi

  xcrun notarytool submit \
    "$1" \
    --key "$ASC_KEY_PATH" \
    --key-id "$ASC_KEY_ID" \
    --issuer "$ASC_ISSUER_ID" \
    --wait
}

notarize_app_bundle_if_possible() {
  if [[ "$SHOULD_NOTARIZE" == "false" ]]; then
    return
  fi

  if ! can_notarize; then
    if [[ "$SHOULD_NOTARIZE" == "true" ]]; then
      echo "Notarization was forced but neither a usable notarytool profile nor ASC API key credentials were configured." >&2
      exit 1
    fi
    echo "Skipping app notarization. Configure a notarytool keychain profile or set STOWBAR_ASC_KEY_PATH, STOWBAR_ASC_KEY_ID, and STOWBAR_ASC_ISSUER_ID." >&2
    return
  fi

  rm -f "$NOTARIZE_ZIP_PATH"
  /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$NOTARIZE_ZIP_PATH"
  notarytool_submit "$NOTARIZE_ZIP_PATH"
  xcrun stapler staple "$APP_BUNDLE"
  APP_WAS_NOTARIZED=true
  rm -f "$NOTARIZE_ZIP_PATH"
}

create_dmg() {
  rm -rf "$DMG_ROOT" "$RW_DMG" "$DMG_PATH"
  mkdir -p "$DMG_ROOT"
  /usr/bin/ditto "$APP_BUNDLE" "$DMG_ROOT/$APP_NAME.app"
  ln -s /Applications "$DMG_ROOT/Applications"

  /usr/bin/hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_ROOT" \
    -ov \
    -fs HFS+ \
    "$RW_DMG" >/dev/null

  /usr/bin/hdiutil convert "$RW_DMG" -format UDZO -o "$DMG_PATH" >/dev/null
  rm -f "$RW_DMG"
}

sign_dmg() {
  if [[ "$SIGN_IDENTITY" == "-" ]]; then
    /usr/bin/codesign --force --sign - "$DMG_PATH"
    return
  fi

  /usr/bin/codesign \
    --force \
    --timestamp \
    --sign "$SIGN_IDENTITY" \
    "$DMG_PATH"
}

notarize_dmg_if_possible() {
  if [[ "$SHOULD_NOTARIZE" == "false" ]]; then
    return
  fi

  if ! can_notarize; then
    return
  fi

  notarytool_submit "$DMG_PATH"
  xcrun stapler staple "$DMG_PATH"
  DMG_WAS_NOTARIZED=true
}

create_sparkle_zip() {
  rm -f "$ZIP_PATH"
  /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"
}

should_generate_appcast() {
  case "$SHOULD_GENERATE_APPCAST" in
    true|TRUE|1)
      return 0
      ;;
    false|FALSE|0)
      return 1
      ;;
  esac

  [[ -n "$SPARKLE_FEED_URL" && -n "$SPARKLE_PUBLIC_ED_KEY" ]]
}

generate_appcast_if_possible() {
  local generate_appcast_tool=""
  local temp_dir=""
  local signing_args=()

  if ! should_generate_appcast; then
    return
  fi

  if [[ -z "$SPARKLE_FEED_URL" || -z "$SPARKLE_PUBLIC_ED_KEY" ]]; then
    echo "Sparkle appcast generation requires STOWBAR_SPARKLE_FEED_URL and STOWBAR_SPARKLE_PUBLIC_ED_KEY." >&2
    exit 1
  fi

  if [[ -z "$SPARKLE_DOWNLOAD_URL_PREFIX" ]]; then
    echo "Sparkle appcast generation requires STOWBAR_SPARKLE_DOWNLOAD_URL_PREFIX." >&2
    exit 1
  fi

  generate_appcast_tool="$(find_sparkle_tool generate_appcast)"
  if [[ -z "$generate_appcast_tool" ]]; then
    echo "generate_appcast was not found under .build. Build the release bundle first so Sparkle tooling is available." >&2
    exit 1
  fi

  if [[ -n "$SPARKLE_PRIVATE_KEY_FILE" ]]; then
    if [[ ! -f "$SPARKLE_PRIVATE_KEY_FILE" ]]; then
      echo "STOWBAR_SPARKLE_PRIVATE_KEY_FILE points to a missing file: $SPARKLE_PRIVATE_KEY_FILE" >&2
      exit 1
    fi
    signing_args=(--ed-key-file "$SPARKLE_PRIVATE_KEY_FILE")
  else
    signing_args=(--account "$SPARKLE_KEYCHAIN_ACCOUNT")
  fi

  temp_dir="$(mktemp -d)"
  trap 'rm -rf "$temp_dir"' RETURN

  cp -f "$ZIP_PATH" "$temp_dir/$(basename "$ZIP_PATH")"
  "$generate_appcast_tool" \
    "${signing_args[@]}" \
    --download-url-prefix "$SPARKLE_DOWNLOAD_URL_PREFIX" \
    --link "$SPARKLE_FEED_URL" \
    "$temp_dir"

  if ! /usr/bin/grep -Eq 'sparkle:edSignature="[^"]+"' "$temp_dir/appcast.xml"; then
    echo "The appcast has no Sparkle signature. The private key does not match SUPublicEDKey." >&2
    exit 1
  fi

  # The app refuses a feed that isn't signed as a whole and named for it.
  if ! /usr/bin/grep -q 'sparkle-signatures:' "$temp_dir/appcast.xml" \
    || ! /usr/bin/grep -Fq "<sparkle:bundleIdentifier>$BUNDLE_ID</sparkle:bundleIdentifier>" "$temp_dir/appcast.xml"; then
    echo "The appcast is not signed as a feed for $BUNDLE_ID, so installed copies would ignore it." >&2
    exit 1
  fi

  cp -f "$temp_dir/appcast.xml" "$APPCAST_PATH"
  rm -rf "$temp_dir"
  trap - RETURN
}

validate_distribution_artifacts() {
  /usr/bin/codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
  /usr/bin/codesign --verify --strict --verbose=2 "$DMG_PATH"
  /usr/bin/hdiutil verify "$DMG_PATH" >/dev/null
  /usr/bin/unzip -t "$ZIP_PATH" >/dev/null

  if [[ "$APP_WAS_NOTARIZED" == "true" ]]; then
    xcrun stapler validate "$APP_BUNDLE"
    /usr/sbin/spctl --assess --type execute --verbose=2 "$APP_BUNDLE"
  fi

  if [[ "$DMG_WAS_NOTARIZED" == "true" ]]; then
    xcrun stapler validate "$DMG_PATH"
    /usr/sbin/spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG_PATH"
  fi

  if [[ "$SHOULD_NOTARIZE" == "true" && ( "$APP_WAS_NOTARIZED" != "true" || "$DMG_WAS_NOTARIZED" != "true" ) ]]; then
    echo "Notarization was required, but the app and DMG did not both pass the notarization path." >&2
    exit 1
  fi
}

report_artifacts() {
  echo "Signed app: $APP_BUNDLE"
  echo "Architectures: $(/usr/bin/lipo -archs "$APP_BUNDLE/Contents/MacOS/$APP_NAME")"
  echo "DMG: $DMG_PATH"
  echo "ZIP: $ZIP_PATH"
  if [[ -f "$APPCAST_PATH" ]]; then
    echo "Appcast: $APPCAST_PATH"
  fi
}

require_signing_identity_for_notarization
build_release
package_release_bundle
validate_signature
notarize_app_bundle_if_possible
create_dmg
sign_dmg
notarize_dmg_if_possible
create_sparkle_zip
generate_appcast_if_possible
validate_distribution_artifacts
report_artifacts
