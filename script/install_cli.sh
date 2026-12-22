#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_DIR="${STOWBAR_INSTALL_BIN_DIR:-$HOME/.local/bin}"
WRAPPER_PATH="$INSTALL_DIR/stowbarctl"

mkdir -p "$INSTALL_DIR"

# Replace the file itself. Writing through a link here would overwrite whatever it points to.
rm -f "$WRAPPER_PATH"

{
  echo '#!/usr/bin/env bash'
  echo 'set -euo pipefail'
  printf 'root_dir=%q\n' "$ROOT_DIR"
  cat <<'EOF'

candidates=(
  "${STOWBAR_CLI_PATH:-}"
)

if [[ "${STOWBAR_USE_DEV_CLI:-0}" == "1" ]]; then
  candidates+=(
    "$root_dir/dist/bin/stowbarctl"
    "$root_dir/dist/Stowbar.app/Contents/MacOS/stowbarctl"
    "$root_dir/dist/release/Stowbar.app/Contents/MacOS/stowbarctl"
  )
fi

candidates+=(
  "/Applications/Stowbar.app/Contents/MacOS/stowbarctl"
  "$HOME/Applications/Stowbar.app/Contents/MacOS/stowbarctl"
)

for candidate in "${candidates[@]}"; do
  if [[ -n "$candidate" && -x "$candidate" ]]; then
    exec "$candidate" "$@"
  fi
done

echo "stowbarctl was not found. Install Stowbar, set STOWBAR_CLI_PATH, or set STOWBAR_USE_DEV_CLI=1 for repo-local build output." >&2
exit 1
EOF
} >"$WRAPPER_PATH"

chmod +x "$WRAPPER_PATH"

echo "Installed stowbarctl wrapper at $WRAPPER_PATH"
