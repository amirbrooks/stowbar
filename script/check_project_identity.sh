#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

rg -q 'name: "Stowbar"' Package.swift
rg -q 'com\.amirbrooks\.stowbar' script/lib/app_bundle.sh
rg -q 'https://github\.com/amirbrooks/stowbar' site/index.html
rg -q 'https://stowbar\.app/' site/index.html

if git grep -I -n -E '/Users/|CX33|Coolify|Hetzner' -- . ':(exclude)script/check_project_identity.sh'; then
  echo "Tracked public files contain a machine-specific or deployment-specific reference." >&2
  exit 1
fi

echo "Project identity checks passed."
