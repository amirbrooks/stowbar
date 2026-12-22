#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INDEX_PATH="$ROOT_DIR/site/index.html"
STYLES_PATH="$ROOT_DIR/site/styles.css"
ICON_PATH="$ROOT_DIR/site/assets/icon.svg"
SOCIAL_CARD_PATH="$ROOT_DIR/site/assets/social-card.png"

test -f "$INDEX_PATH"
test -f "$STYLES_PATH"
test -f "$ICON_PATH"
test -f "$SOCIAL_CARD_PATH"

rg -q '<main' "$INDEX_PATH"
rg -q '<html lang="en">' "$INDEX_PATH"
rg -q 'name="viewport"' "$INDEX_PATH"
rg -q 'rel="canonical" href="https://stowbar.app/"' "$INDEX_PATH"
rg -q 'property="og:image"' "$INDEX_PATH"
rg -q 'name="twitter:card"' "$INDEX_PATH"
rg -q 'rel="icon"' "$INDEX_PATH"

social_card_dimensions="$(/usr/bin/sips -g pixelWidth -g pixelHeight "$SOCIAL_CARD_PATH" 2>/dev/null)"
rg -q 'pixelWidth: 1200' <<<"$social_card_dimensions"
rg -q 'pixelHeight: 630' <<<"$social_card_dimensions"
rg -q '<header' "$INDEX_PATH"
rg -q '<footer' "$INDEX_PATH"
rg -q 'Download for macOS' "$INDEX_PATH"
rg -q 'View source' "$INDEX_PATH"
rg -q 'No account' "$INDEX_PATH"
rg -q 'aria-label="Control Option Command V"' "$INDEX_PATH"
rg -q ':focus-visible' "$STYLES_PATH"
rg -q 'prefers-reduced-motion' "$STYLES_PATH"
rg -q 'prefers-color-scheme: dark' "$STYLES_PATH"
rg -q 'prefers-contrast: more' "$STYLES_PATH"

h1_count="$(rg -o '<h1\b' "$INDEX_PATH" | wc -l | tr -d '[:space:]')"
if [[ "$h1_count" != "1" ]]; then
  echo "The product page must contain exactly one h1." >&2
  exit 1
fi

if rg -q -i '<(script|form|iframe)\b' "$INDEX_PATH"; then
  echo "The static product page must not add scripts, forms, or frames." >&2
  exit 1
fi

external_urls="$(rg -o 'https://[^"[:space:]]+' "$INDEX_PATH" || true)"
unexpected_urls="$(rg -v '^(https://github\.com/amirbrooks/stowbar($|/)|https://github\.com/sponsors/amirbrooks$|https://stowbar\.app/($|assets/))' <<<"$external_urls" || true)"
if [[ -n "$unexpected_urls" ]]; then
  echo "The product page contains an unexpected external URL:" >&2
  printf '%s\n' "$unexpected_urls" >&2
  exit 1
fi

if rg -i 'checkout|license key|subscription|founder|\$[0-9]+' "$ROOT_DIR/site"; then
  echo "The free product page contains commercial language." >&2
  exit 1
fi

echo "Static site checks passed."
