#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/script/lib/app_bundle.sh"

ACCOUNT="${STOWBAR_SPARKLE_KEYCHAIN_ACCOUNT:-ed25519}"
EXPORT_PATH="${STOWBAR_SPARKLE_PRIVATE_KEY_EXPORT:-}"

(cd "$ROOT_DIR" && swift build >/dev/null)

GENERATE_KEYS_TOOL="$(find_sparkle_tool generate_keys)"
if [[ -z "$GENERATE_KEYS_TOOL" ]]; then
  echo "generate_keys was not found under .build after resolving Sparkle." >&2
  exit 1
fi

if [[ -n "$EXPORT_PATH" ]]; then
  "$GENERATE_KEYS_TOOL" --account "$ACCOUNT" -x "$EXPORT_PATH"
fi

PUBLIC_KEY="$("$GENERATE_KEYS_TOOL" --account "$ACCOUNT" -p | tr -d '\n')"

echo "Sparkle account: $ACCOUNT"
echo "Sparkle public key: $PUBLIC_KEY"
if [[ -n "$EXPORT_PATH" ]]; then
  echo "Exported private key: $EXPORT_PATH"
fi
echo
echo "Suggested environment:"
echo "  export STOWBAR_SPARKLE_KEYCHAIN_ACCOUNT=$ACCOUNT"
echo "  export STOWBAR_SPARKLE_PUBLIC_ED_KEY=$PUBLIC_KEY"
