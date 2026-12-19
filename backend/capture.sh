#!/usr/bin/env bash
# capture.sh — secure screenshot capture, crop, clipboard, save & cleanup for Circle to Search.
# All runtime files stay inside $XDG_RUNTIME_DIR/circle-search (0700, in RAM).
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
  printf 'ERR\t%s\n' "$1" >&2
  exit "${2:-70}"
}

RUNTIME="${XDG_RUNTIME_DIR:-}"
if [ -z "$RUNTIME" ] || [ ! -d "$RUNTIME" ] || [ ! -O "$RUNTIME" ]; then
  die "XDG_RUNTIME_DIR missing or not owned by user" 70
fi
RT="$RUNTIME/circle-search"
[ ! -L "$RT" ] || die "runtime path is a symlink" 70
mkdir -p "$RT"
[ -d "$RT" ] && [ -O "$RT" ] || die "cannot initialize runtime dir" 70
chmod 700 "$RT"

assert_in_rt() {
  local p real_p real_rt
  p="$1"
  [ -f "$p" ] || die "file not found: $p" 66
  real_p="$(realpath -e "$p")"
  real_rt="$(realpath -e "$RT")"
  case "$real_p" in
    "$real_rt"/*) ;;
    *) die "refusing path outside runtime dir" 65 ;;
  esac
}

case "${1:-}" in
  shot)
    out="${2:-}"
    if [ -n "$out" ] && ! [[ "$out" =~ ^[A-Za-z0-9._:-]{1,64}$ ]]; then
      die "invalid output name" 64
    fi
    shot_file="$RT/shot-$(date +%s%N)-$$.png"
    if [ -n "$out" ]; then
      grim -l 0 -o "$out" "$shot_file"
    else
      grim -l 0 "$shot_file"
    fi
    printf '%s\n' "$shot_file"
    ;;

  crop)
    [ $# -ge 7 ] || die "usage: capture.sh crop <shot> <x> <y> <w> <h> (<scale>|<view_w> <view_h>)" 64
    shot="$2"
    assert_in_rt "$shot"
    read -r img_w img_h <<<"$(magick identify -format '%w %h' "$shot")"
    if [ $# -ge 8 ]; then
      read -r px py pw ph <<<"$(python3 -I "$SCRIPT_DIR/geometry.py" crop-bounds-view "$3" "$4" "$5" "$6" "$7" "$8" "$img_w" "$img_h")"
    else
      read -r px py pw ph <<<"$(python3 -I "$SCRIPT_DIR/geometry.py" crop-bounds "$3" "$4" "$5" "$6" "$7" "$img_w" "$img_h")"
    fi
    crop_file="$RT/crop-$(date +%s%N)-$$.png"
    magick "$shot" -crop "${pw}x${ph}+${px}+${py}" +repage "$crop_file"
    printf '%s\n' "$crop_file"
    ;;

  copy-image)
    [ $# -ge 2 ] || die "usage: capture.sh copy-image <png>" 64
    assert_in_rt "$2"
    wl-copy --type image/png < "$2" >/dev/null 2>&1 &
    printf 'OK\n'
    ;;

  copy-text)
    wl-copy >/dev/null 2>&1
    printf 'OK\n'
    ;;

  save-image)
    [ $# -ge 2 ] || die "usage: capture.sh save-image <png>" 64
    assert_in_rt "$2"
    dest_dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
    mkdir -p "$dest_dir"
    dest="$dest_dir/circle-search-$(date +%Y%m%d-%H%M%S).png"
    cp -- "$2" "$dest"
    printf '%s\n' "$dest"
    ;;

  clean)
    shift
    if [ $# -gt 0 ]; then
      for f in "$@"; do
        [ -n "$f" ] || continue
        [ -f "$f" ] || continue
        assert_in_rt "$f"
        rm -f -- "$f"
      done
    else
      rm -f -- "$RT"/shot*.png "$RT"/crop*.png "$RT"/ai_resized.png
    fi
    ;;

  check)
    missing=0
    for bin in grim magick wl-copy wtype python3 omarchy-launch-browser omarchy-launch-webapp; do
      if ! command -v "$bin" >/dev/null 2>&1; then
        printf 'MISSING\t%s\n' "$bin"
        missing=1
      fi
    done
    [ "$missing" = 1 ] || printf 'OK\n'
    ;;

  *)
    die "usage: capture.sh shot|crop|copy-image|copy-text|save-image|clean|check" 64
    ;;
esac
