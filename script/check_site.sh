#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SITE_DIR="$ROOT_DIR/site"
STYLES_PATH="$SITE_DIR/style.css"
SOCIAL_CARD_PATH="$SITE_DIR/assets/social-card.png"
DOWNLOAD_URL="https://github.com/amirbrooks/stowbar/releases/latest/download/Stowbar.dmg"

fail() {
  echo "$1" >&2
  exit 1
}

pages=(index.html download/index.html command-line/index.html privacy/index.html whats-new/index.html 404.html)

for file in style.css app.js _redirects _headers robots.txt sitemap.xml img/icon-64.png img/icon-256.png fonts/instrument.woff2 fonts/OFL.txt "${pages[@]}"; do
  [[ -f "$SITE_DIR/$file" ]] || fail "The site is missing $file."
done

social_card_dimensions="$(/usr/bin/sips -g pixelWidth -g pixelHeight "$SOCIAL_CARD_PATH" 2>/dev/null)"
rg -q 'pixelWidth: 1200' <<<"$social_card_dimensions"
rg -q 'pixelHeight: 630' <<<"$social_card_dimensions"

for page in "${pages[@]}"; do
  path="$SITE_DIR/$page"
  rg -q '<html lang="en"' "$path" || fail "$page needs a language."
  rg -q '<main' "$path" || fail "$page needs a main element."
  rg -q 'name="viewport"' "$path" || fail "$page needs a viewport."
  rg -q 'name="description"' "$path" || fail "$page needs a description."
  rg -q 'property="og:image"' "$path" || fail "$page needs a social image."

  h1_count="$(rg -o '<h1\b' "$path" | wc -l | tr -d '[:space:]')"
  [[ "$h1_count" == "1" ]] || fail "$page must contain exactly one h1."

  if [[ "$page" != "404.html" ]]; then
    canonical="https://stowbar.app/${page%index.html}"
    rg -q --fixed-strings "<loc>$canonical</loc>" "$SITE_DIR/sitemap.xml" || fail "sitemap.xml is missing $canonical."
    rg -q --fixed-strings "rel=\"canonical\" href=\"$canonical\"" "$path" || fail "$page needs its canonical address."
  fi

  # The security headers block both, so they would silently do nothing online.
  if rg -q '\sstyle="|\son[a-z]+="|<style|<script(?![^>]*\ssrc=)' --pcre2 "$path"; then
    fail "$page has an inline style or script."
  fi

  # The demo runs from the site's own files. Nothing may load from another host.
  if rg -q -i '<iframe\b' "$path"; then
    fail "$page must not contain a frame."
  fi
  if rg -q -U --pcre2 '\ssrc="(https?:)?//|<link(?![^>]*rel="canonical")[^>]*href="(https?:)?//' "$path"; then
    fail "$page loads something from another host."
  fi

  # Every address on the site itself must lead to a file.
  while IFS= read -r target; do
    file="${target%%[?#]*}"
    [[ "$file" == */ ]] && file="${file}index.html"
    [[ -f "$SITE_DIR$file" ]] || fail "$page points to $target, which doesn't exist."
  done < <(rg -o -r '$1' '(?:href|src)="(/[^"]*)"' "$path")
  if rg -n '(href|src)="[^/#h"]' "$path"; then
    fail "$page must use addresses that start with a slash."
  fi

  external_urls="$(rg -o 'https?://[^"&[:space:]<]+' "$path" | rg -v '^http://www\.w3\.org/' || true)"
  unexpected_urls="$(rg -v '^(https://github\.com/amirbrooks/stowbar($|/)|https://github\.com/sponsors/amirbrooks$|https://amirbrooks\.com\.au$|https://example\.com/|https://stowbar\.app/)' <<<"$external_urls" || true)"
  [[ -z "$unexpected_urls" ]] || fail "$page contains an unexpected external URL: $unexpected_urls"
done

rg -q --fixed-strings "$DOWNLOAD_URL" "$SITE_DIR/index.html" || fail "The home page must link to the app itself."
rg -q --fixed-strings "$DOWNLOAD_URL" "$SITE_DIR/download/index.html" || fail "The download page must link to the app itself."

# The site says nothing is sent anywhere, so its script may not make requests.
if rg -n 'fetch\(|XMLHttpRequest|sendBeacon|WebSocket|EventSource|import\(' "$SITE_DIR/app.js"; then
  fail "The site's script must not make network requests."
fi

rg -q "script-src 'self';" "$SITE_DIR/_headers" || fail "The demo needs script-src 'self' in _headers."
rg -q "connect-src 'none';" "$SITE_DIR/_headers" || fail "_headers must block network requests."

rg -q '^/\*$' "$SITE_DIR/_headers" || fail "_headers must cover every page."
rg -q "Content-Security-Policy: default-src 'none';" "$SITE_DIR/_headers" || fail "_headers must start from default-src 'none'."

while IFS= read -r target; do
  [[ -f "$SITE_DIR/${target#/}" ]] || fail "style.css points to $target, which doesn't exist."
done < <(rg -o -r '$1' "url\\(['\"]?([^'\")]+)" "$STYLES_PATH")
if rg -n '@import' "$STYLES_PATH"; then
  fail "style.css must not import another file."
fi

[[ -s "$SITE_DIR/app.js" ]] || fail "app.js is empty."
if command -v node >/dev/null; then
  node --check "$SITE_DIR/app.js" || fail "app.js has a syntax error."
fi

version="$(<"$ROOT_DIR/VERSION")"
rg -q --fixed-strings "Version $version." "$SITE_DIR/download/index.html" || fail "The download page must name version $version."
rg -q --fixed-strings "<h2>$version</h2>" "$SITE_DIR/whats-new/index.html" || fail "What's new must cover version $version."

rg -q ':focus-visible' "$STYLES_PATH"
rg -q 'prefers-reduced-motion' "$STYLES_PATH"
rg -q 'prefers-contrast' "$STYLES_PATH"
rg -q 'color-scheme: light dark' "$STYLES_PATH"

# Prices are looked for in the pages only: "$1" is ordinary code in the script.
if rg -i 'checkout|license key|subscription|founder' "$SITE_DIR" ||
  rg --glob '*.html' '\$[0-9]+' "$SITE_DIR"; then
  fail "The free product page contains commercial language."
fi

echo "Static site checks passed."
