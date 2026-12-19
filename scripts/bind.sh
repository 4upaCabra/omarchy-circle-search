#!/usr/bin/env bash
# Print or apply Hyprland keybinding for Circle to Search in ~/.config/hypr/bindings.lua
set -euo pipefail

BINDINGS_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/bindings.lua"
KEY_COMBO="${1:-SUPER + SHIFT + S}"
if [ "${1:-}" = "--apply" ]; then
  KEY_COMBO="${2:-SUPER + SHIFT + S}"
fi
LINE="o.bind(\"$KEY_COMBO\", \"Circle to Search\", \"omarchy-shell circlesearch start\") -- sid.circle-search"

if [ "${1:-}" = "--apply" ]; then
  [ -f "$BINDINGS_FILE" ] || { echo "Не найден файл: $BINDINGS_FILE" >&2; exit 1; }
  if grep -q "sid.circle-search" "$BINDINGS_FILE"; then
    echo "Бинд уже добавлен в $BINDINGS_FILE"
    exit 0
  fi
  if grep -v '^[[:space:]]*--' "$BINDINGS_FILE" | grep -qF "\"$KEY_COMBO\""; then
    echo "Комбинация '$KEY_COMBO' уже занята в $BINDINGS_FILE. Передайте другую, например: $0 --apply \"SUPER + ALT + S\"" >&2
    exit 1
  fi
  printf '\n%s\n' "$LINE" >> "$BINDINGS_FILE"
  echo "Добавлено в $BINDINGS_FILE:"
  echo "$LINE"
else
  echo "Строка для $BINDINGS_FILE:"
  echo "$LINE"
  echo ""
  echo "Для автоматического добавления выполните:"
  echo "  $0 --apply"
fi
