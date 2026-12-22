#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Leftover test settings must not decide what gets published.
unset STOWBAR_VERSION STOWBAR_BUILD_NUMBER STOWBAR_SPARKLE_PUBLIC_ED_KEY STOWBAR_SPARKLE_ENABLE_AUTOMATIC_CHECKS \
  STOWBAR_RELEASE_ARCHITECTURES APP_NAME CLI_NAME BUNDLE_ID MIN_SYSTEM_VERSION APP_ICON_NAME \
  "${!GATE_@}"
source "$ROOT_DIR/script/lib/app_bundle.sh"

VERSION="$(default_bundle_version)"
RELEASE_OWNER="${STOWBAR_RELEASE_OWNER:-amirbrooks}"
RELEASE_REPO="${STOWBAR_RELEASE_REPO:-stowbar}"
RELEASE_TAG="${STOWBAR_RELEASE_TAG:-v$VERSION}"
RELEASE_TITLE="${STOWBAR_RELEASE_TITLE:-Stowbar $VERSION}"
RELEASE_NOTES_PATH="${STOWBAR_RELEASE_NOTES_PATH:-$ROOT_DIR/RELEASE_NOTES.md}"
PUBLIC_CONFIRMATION="${STOWBAR_PUBLIC_RELEASE_CONFIRMED:-}"
REPO_FULL_NAME="$RELEASE_OWNER/$RELEASE_REPO"
FEED_URL="https://github.com/$REPO_FULL_NAME/releases/latest/download/appcast.xml"
DOWNLOAD_URL_PREFIX="https://github.com/$REPO_FULL_NAME/releases/download/$RELEASE_TAG/"

require_public_confirmation() {
  if [[ "$PUBLIC_CONFIRMATION" != "PUBLISH PUBLIC STOWBAR" ]]; then
    cat >&2 <<'EOF'
Public publishing is locked.

This script never creates a repository or changes repository visibility. After
the public cutover has been explicitly approved, run it against an already
public repository with:

  STOWBAR_PUBLIC_RELEASE_CONFIRMED="PUBLISH PUBLIC STOWBAR" ./script/publish_release.sh
EOF
    exit 1
  fi
}

require_clean_main_checkout() {
  if [[ -n "$(git -C "$ROOT_DIR" status --porcelain)" ]]; then
    echo "Public releases require a clean checkout." >&2
    exit 1
  fi

  git -C "$ROOT_DIR" fetch --quiet --no-tags origin refs/heads/main

  local head_commit upstream_commit tag_commit origin_url
  head_commit="$(git -C "$ROOT_DIR" rev-parse HEAD)"
  upstream_commit="$(git -C "$ROOT_DIR" rev-parse FETCH_HEAD)"
  if [[ "$head_commit" != "$upstream_commit" ]]; then
    echo "Public releases require HEAD to match origin/main exactly." >&2
    exit 1
  fi

  if [[ "$(git -C "$ROOT_DIR" cat-file -t "$RELEASE_TAG" 2>/dev/null || true)" != "tag" ]]; then
    echo "$RELEASE_TAG must be an annotated local tag." >&2
    exit 1
  fi
  tag_commit="$(git -C "$ROOT_DIR" rev-parse "$RELEASE_TAG^{commit}")"
  if [[ "$tag_commit" != "$head_commit" ]]; then
    echo "$RELEASE_TAG does not point to the release commit." >&2
    exit 1
  fi
  if [[ "$(git -C "$ROOT_DIR" ls-remote origin "refs/tags/$RELEASE_TAG^{}" | cut -f 1)" != "$head_commit" ]]; then
    echo "$RELEASE_TAG on origin is missing or does not point to the release commit." >&2
    exit 1
  fi

  origin_url="$(git -C "$ROOT_DIR" remote get-url origin)"
  case "$origin_url" in
    "https://github.com/$REPO_FULL_NAME"|"https://github.com/$REPO_FULL_NAME.git"|"git@github.com:$REPO_FULL_NAME.git") ;;
    *)
      echo "origin does not match github.com/$REPO_FULL_NAME." >&2
      exit 1
      ;;
  esac

  if [[ ! -s "$RELEASE_NOTES_PATH" ]]; then
    echo "Release notes are missing: $RELEASE_NOTES_PATH" >&2
    exit 1
  fi
  if [[ "$(sed -n '1p' "$RELEASE_NOTES_PATH")" != "# Stowbar $VERSION" ]]; then
    echo "Release notes must begin with '# Stowbar $VERSION'." >&2
    exit 1
  fi
}

require_public_repository() {
  local visibility
  visibility="$(gh repo view "$REPO_FULL_NAME" --json visibility --jq '.visibility')"
  if [[ "$visibility" != "PUBLIC" ]]; then
    echo "$REPO_FULL_NAME is not public. Publishing remains locked." >&2
    exit 1
  fi
}

run_gate() {
  # A clean build, so nothing stale from an earlier one can ship.
  rm -rf "$ROOT_DIR/.build"
  "$ROOT_DIR/script/gate"
  if [[ -n "$(git -C "$ROOT_DIR" status --porcelain)" ]]; then
    echo "The checks changed the checkout. Refusing to publish." >&2
    exit 1
  fi
}

package_release() {
  (
    cd "$ROOT_DIR"
    STOWBAR_NOTARIZE=true \
    STOWBAR_SPARKLE_FEED_URL="$FEED_URL" \
    STOWBAR_SPARKLE_DOWNLOAD_URL_PREFIX="$DOWNLOAD_URL_PREFIX" \
    STOWBAR_GENERATE_APPCAST=true \
    ./script/package_app.sh
  )
}

require_built_value() {
  local key="$1" expected="$2" actual
  actual="$(/usr/bin/plutil -extract "$key" raw "$ROOT_DIR/dist/release/Stowbar.app/Contents/Info.plist")"
  if [[ "$actual" != "$expected" ]]; then
    echo "The built app has $key '$actual' instead of '$expected'. Refusing to publish." >&2
    exit 1
  fi
}

# A wrong feed or key in a published app would cut its users off from every later update.
verify_built_app() {
  require_built_value CFBundleIdentifier com.amirbrooks.stowbar
  require_built_value CFBundleShortVersionString "$VERSION"
  require_built_value CFBundleVersion "$(default_bundle_build)"
  require_built_value SUFeedURL "$FEED_URL"
  require_built_value SUPublicEDKey "$SPARKLE_PUBLIC_ED_KEY"
  require_built_value SURequireSignedFeed true
}

publish_assets() {
  local dmg_path="$ROOT_DIR/dist/release/Stowbar-$VERSION.dmg"
  local zip_path="$ROOT_DIR/dist/release/Stowbar-$VERSION.zip"
  local appcast_path="$ROOT_DIR/dist/release/appcast.xml"
  # The same disk image under a name that never changes, so the website can link
  # straight to releases/latest/download/Stowbar.dmg.
  local stable_dmg_path="$ROOT_DIR/dist/release/Stowbar.dmg"

  if gh release view "$RELEASE_TAG" --repo "$REPO_FULL_NAME" >/dev/null 2>&1; then
    echo "Release $RELEASE_TAG already exists. Refusing to replace published assets." >&2
    exit 1
  fi

  /usr/bin/ditto "$dmg_path" "$stable_dmg_path"

  gh release create "$RELEASE_TAG" "$dmg_path" "$stable_dmg_path" "$zip_path" "$appcast_path" \
    --repo "$REPO_FULL_NAME" \
    --title "$RELEASE_TITLE" \
    --notes-file "$RELEASE_NOTES_PATH" \
    --verify-tag
}

require_public_confirmation
require_clean_main_checkout
require_public_repository
run_gate
package_release
verify_built_app
publish_assets

echo "Published: https://github.com/$REPO_FULL_NAME/releases/tag/$RELEASE_TAG"
echo "Appcast: $FEED_URL"
echo "Direct download: https://github.com/$REPO_FULL_NAME/releases/latest/download/Stowbar.dmg"
