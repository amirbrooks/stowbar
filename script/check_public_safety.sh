#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

tracked_paths="$(git ls-files)"

forbidden_path_pattern='(^|/)(cloudflare|commerce|emails|stripe|resend)(/|$)|(^|/)(\.env($|\.)|wrangler\.(json|jsonc|toml)|[^/]+\.(p8|pem|key)|secrets?\.json)$'
if rg -q -i "$forbidden_path_pattern" <<<"$tracked_paths"; then
  echo "Public repository contains a private/commercial path:" >&2
  rg -i "$forbidden_path_pattern" <<<"$tracked_paths" >&2
  exit 1
fi

secret_pattern='-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----|(^|[^A-Za-z0-9])(sk|rk|pk)_(live|test)_[A-Za-z0-9]{16,}|(^|[^A-Za-z0-9])whsec_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{20,}|(^|[^A-Za-z0-9])gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}'
commercial_pattern='STASHPAD_|STOWBAR_(STRIPE|RESEND|CLOUDFLARE|LICENSE|DOWNLOAD_LINK|ADMIN_TOKEN)|LicenseManager|LicenseStore|LicenseActivationClient|ActivationSettingsSection|UpdateFeedStore|private-releases|updates\.stowbar\.app/(commerce|license|activate)|checkout\.stripe\.com'
signing_identity_pattern='(Developer ID (Application|Installer)|Apple (Development|Distribution)|Mac Developer|3rd Party Mac Developer (Application|Installer)): [^"$]*\([A-Z0-9]{10}\)'
excluded_scanner=':(exclude)script/check_public_safety.sh'

git_contains_pattern() {
  local pattern="$1"
  local revision="${2:-}"
  local status=0
  local -a command=(git grep -I -q -E -e "$pattern")

  if [[ -n "$revision" ]]; then
    command+=("$revision")
  fi
  command+=(-- . "$excluded_scanner")

  set +e
  "${command[@]}"
  status=$?
  set -e

  case "$status" in
    0) return 0 ;;
    1) return 1 ;;
    *)
      echo "Git content scan failed with status $status." >&2
      exit "$status"
      ;;
  esac
}

file_contains_pattern() {
  local pattern="$1"
  local path="$2"
  local status=0

  set +e
  rg -q -e "$pattern" "$path"
  status=$?
  set -e

  case "$status" in
    0) return 0 ;;
    1) return 1 ;;
    *)
      echo "File content scan failed for $path with status $status." >&2
      exit "$status"
      ;;
  esac
}

if git_contains_pattern "$secret_pattern"; then
  echo "Potential credential material exists in the tracked working tree." >&2
  exit 1
fi

if git_contains_pattern "$commercial_pattern"; then
  echo "Commercial or private-service coupling exists in the tracked working tree." >&2
  exit 1
fi

if git_contains_pattern "$signing_identity_pattern"; then
  echo "A personal code-signing identity is hard-coded in the tracked working tree. Read it from STOWBAR_SIGN_IDENTITY instead." >&2
  exit 1
fi

while IFS= read -r untracked_path; do
  [[ -f "$untracked_path" ]] || continue
  [[ "$untracked_path" == "script/check_public_safety.sh" ]] && continue

  if file_contains_pattern "$secret_pattern" "$untracked_path"; then
    echo "Potential credential material exists in untracked file: $untracked_path" >&2
    exit 1
  fi

  if file_contains_pattern "$commercial_pattern" "$untracked_path"; then
    echo "Commercial or private-service coupling exists in untracked file: $untracked_path" >&2
    exit 1
  fi

  if file_contains_pattern "$signing_identity_pattern" "$untracked_path"; then
    echo "A personal code-signing identity is hard-coded in untracked file: $untracked_path" >&2
    exit 1
  fi
done < <(git ls-files --others --exclude-standard)

while IFS= read -r commit; do
  if git_contains_pattern "$secret_pattern" "$commit"; then
    echo "Potential credential material exists in commit $commit." >&2
    exit 1
  fi

  if git_contains_pattern "$commercial_pattern" "$commit"; then
    echo "Commercial or private-service coupling exists in commit $commit." >&2
    exit 1
  fi
done < <(git rev-list --all)

app_bundle="$ROOT_DIR/dist/Stowbar.app"
if [[ -d "$app_bundle" ]]; then
  info_plist="$app_bundle/Contents/Info.plist"
  app_binary="$app_bundle/Contents/MacOS/Stowbar"

  test -f "$info_plist"
  test -x "$app_binary"

  for removed_key in StowbarLicenseServiceURL CFBundleURLTypes; do
    if /usr/libexec/PlistBuddy -c "Print :$removed_key" "$info_plist" >/dev/null 2>&1; then
      echo "Packaged app still contains removed Info.plist key: $removed_key" >&2
      exit 1
    fi
  done

  binary_strings="$(mktemp)"
  trap 'rm -f "$binary_strings"' EXIT
  /usr/bin/strings "$app_binary" >"$binary_strings"
  if rg -q -i 'StowbarLicenseServiceURL|LicenseManager|LicenseActivationClient|updates\.stowbar\.app/(commerce|license|activate)' "$binary_strings"; then
    echo "Packaged app still contains private licensing or commerce references." >&2
    exit 1
  fi
fi

echo "Public repository safety checks passed."
