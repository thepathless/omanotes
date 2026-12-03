#!/usr/bin/env bash
set -euo pipefail

NEWCOMBO="${1:?usage: set-keybind.sh \"SUPER + X\"}"
FILE="$HOME/.config/hypr/bindings.lua"
MARKER='omarchy-shell shell toggle omanotes'

if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found" >&2
  exit 2
fi

if ! grep -qF "$MARKER" "$FILE"; then
  echo "ERROR: OmaNotes keybind line not found in $FILE" >&2
  exit 2
fi

BACKUP="${FILE}.omanotes.bak"
cp "$FILE" "$BACKUP"
trap 'rm -f "$BACKUP" "$FILE.tmp"' EXIT

if ! awk -v marker="$MARKER" -v combo="$NEWCOMBO" '
  BEGIN {
    repl = combo
    gsub(/\\/, "\\\\", repl)
    gsub(/&/, "\\&", repl)
    matched = 0
  }
  index($0, marker) {
    if (sub(/o\.bind\([[:space:]]*["'\''][^"'\'']*["'\'']/, "o.bind(\"" repl "\"")) {
      matched++
    }
  }
  { print }
  END { if (matched == 0) exit 3 }
' "$FILE" > "$FILE.tmp"; then
  echo "ERROR: Could not match o.bind(...) entry for $MARKER in $FILE" >&2
  exit 2
fi
mv "$FILE.tmp" "$FILE"

hyprctl reload >/dev/null

ERRS="$(hyprctl configerrors)"
if [ -n "$ERRS" ]; then
  cp "$BACKUP" "$FILE"
  hyprctl reload >/dev/null
  echo "ERROR: $ERRS" >&2
  exit 1
fi

echo "OK: $NEWCOMBO"
