#!/usr/bin/env bash
#
# montage.sh — build contact-sheet montages that cover a whole video.
#
# Samples N frames evenly across the clip and tiles them into grids
# (default 3x3), so you can read the full visual story of a clip at a glance.
# Resumable: writes a .done marker and skips finished work unless --force.
#
# Usage: montage.sh --out DIR [--tile 3x3] [--width 480] [--frames 90] [--force] <video>
#
set -euo pipefail

OUT=""; TILE="3x3"; WIDTH="480"; FRAMES="90"; FORCE=0; VIDEO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --out)    OUT="$2"; shift 2 ;;
    --tile)   TILE="$2"; shift 2 ;;
    --width)  WIDTH="$2"; shift 2 ;;
    --frames) FRAMES="$2"; shift 2 ;;
    --force)  FORCE=1; shift ;;
    -*)       printf 'montage: unknown option %s\n' "$1" >&2; exit 2 ;;
    *)        VIDEO="$1"; shift ;;
  esac
done

[ -n "$VIDEO" ] || { printf 'montage: no video given\n' >&2; exit 2; }
[ -n "$OUT" ]   || { printf 'montage: --out required\n' >&2; exit 2; }
[ -f "$VIDEO" ] || { printf 'montage: not a file: %s\n' "$VIDEO" >&2; exit 2; }

if [ "$FORCE" -eq 0 ] && [ -f "$OUT/.done" ]; then exit 0; fi
rm -rf "$OUT"; mkdir -p "$OUT"

# duration → sampling fps so the montage spans the entire clip.
# ffprobe may print "" or the literal "N/A" (some MKV/streamed files); force numeric.
dur="$(ffprobe -v error -show_entries format=duration -of default=nk=1:nw=1 "$VIDEO" 2>/dev/null || echo "")"
case "$dur" in ''|*[!0-9.]*) dur="10" ;; esac
# fps = requested frames / duration, floored to a sane minimum. d=d+0 coerces to a number.
fps="$(awk -v f="$FRAMES" -v d="$dur" 'BEGIN{ d=d+0; if(d<=0)d=10; r=f/d; if(r<0.2)r=0.2; printf "%.4f", r }')"

ffmpeg -nostdin -v error -i "$VIDEO" \
  -vf "fps=${fps},scale=${WIDTH}:-1,tile=${TILE}" \
  -q:v 3 "$OUT/montage_%02d.jpg" 2>/dev/null || true

n="$(find "$OUT" -name 'montage_*.jpg' | wc -l | tr -d ' ')"
[ "$n" -gt 0 ] || { printf 'montage: produced 0 sheets for %s\n' "$VIDEO" >&2; exit 1; }
touch "$OUT/.done"
printf 'montage: %s sheet(s) → %s\n' "$n" "$OUT" >&2
