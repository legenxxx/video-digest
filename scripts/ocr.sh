#!/usr/bin/env bash
#
# ocr.sh — extract on-screen text from a video via frame OCR.
#
# Samples frames (default 2 fps), OCRs each, then aggregates the UNIQUE
# non-trivial lines and pulls out URLs and @handles. Writes a structured file:
#
#     ## urls
#     ...
#     ## handles
#     ...
#     ## text
#     ...
#
# OCR engine (auto-detected, override with --engine):
#   • vision    — macOS Vision framework (on-device, zero install)   [default on macOS]
#   • tesseract — cross-platform, needs `tesseract` on PATH
#   • none      — skip OCR, emit empty sections
#
# Usage: ocr.sh --out FILE [--fps 2] [--width 640] [--engine auto] <video>
#
set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FPS="2"; WIDTH="640"; ENGINE="auto"; OUT=""; VIDEO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --fps)    FPS="$2"; shift 2 ;;
    --width)  WIDTH="$2"; shift 2 ;;
    --engine) ENGINE="$2"; shift 2 ;;
    --out)    OUT="$2"; shift 2 ;;
    -*)       printf 'ocr: unknown option %s\n' "$1" >&2; exit 2 ;;
    *)        VIDEO="$1"; shift ;;
  esac
done
[ -n "$VIDEO" ] || { printf 'ocr: no video given\n' >&2; exit 2; }
[ -n "$OUT" ]   || { printf 'ocr: --out required\n' >&2; exit 2; }
[ -f "$VIDEO" ] || { printf 'ocr: not a file: %s\n' "$VIDEO" >&2; exit 2; }

# ---- pick engine --------------------------------------------------------------
resolve_engine() {
  case "$ENGINE" in
    vision|tesseract|none) printf '%s' "$ENGINE"; return ;;
  esac
  # auto
  if [ "$(uname -s)" = "Darwin" ] && command -v swiftc >/dev/null 2>&1; then
    printf 'vision'
  elif command -v tesseract >/dev/null 2>&1; then
    printf 'tesseract'
  else
    printf 'none'
  fi
}
ENGINE="$(resolve_engine)"

write_empty() {
  { printf '## urls\n\n## handles\n\n## text\n'; } > "$OUT"
}

if [ "$ENGINE" = "none" ]; then
  printf 'ocr: no OCR engine available (install tesseract, or run on macOS). Skipping.\n' >&2
  write_empty; exit 0
fi

# ---- extract frames -----------------------------------------------------------
WORK="$(mktemp -d "${TMPDIR:-/tmp}/video-digest-ocr.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
ffmpeg -nostdin -v error -i "$VIDEO" -vf "fps=${FPS},scale=${WIDTH}:-1" -q:v 4 "$WORK/f_%05d.jpg" 2>/dev/null || true
fcount="$(find "$WORK" -name 'f_*.jpg' | wc -l | tr -d ' ')"
if [ "$fcount" -eq 0 ]; then
  printf 'ocr: no frames extracted from %s\n' "$VIDEO" >&2
  write_empty; exit 0
fi

RAW="$WORK/_raw.txt"; : > "$RAW"

# ---- run OCR ------------------------------------------------------------------
if [ "$ENGINE" = "vision" ]; then
  BIN="${TMPDIR:-/tmp}/video-digest-cache/ocr_vision"
  mkdir -p "$(dirname "$BIN")"
  if [ ! -x "$BIN" ] || [ "$SCRIPT_DIR/ocr_vision.swift" -nt "$BIN" ]; then
    swiftc -O "$SCRIPT_DIR/ocr_vision.swift" -o "$BIN" 2>/dev/null \
      || { printf 'ocr: swiftc failed; falling back.\n' >&2; ENGINE="fallback"; }
  fi
  if [ "$ENGINE" = "vision" ]; then
    # one binary invocation per xargs batch; output is "<path>\t<text>"
    find "$WORK" -name 'f_*.jpg' | sort | xargs "$BIN" 2>/dev/null | cut -f2- >> "$RAW"
  fi
fi

if [ "$ENGINE" = "tesseract" ] || [ "$ENGINE" = "fallback" ]; then
  command -v tesseract >/dev/null 2>&1 || { printf 'ocr: tesseract not found\n' >&2; write_empty; exit 0; }
  find "$WORK" -name 'f_*.jpg' | sort \
    | xargs -P 4 -I{} sh -c 'tesseract "$1" stdout 2>/dev/null | tr "\n" " "; echo' _ {} >> "$RAW"
fi

# ---- aggregate ----------------------------------------------------------------
# unique, non-trivial lines (>= 2 word chars), trimmed
uniqlines="$(sed 's/^[[:space:]]*//; s/[[:space:]]*$//' "$RAW" \
  | grep -E '[[:alnum:]]{2,}' \
  | sort -u || true)"

urls="$(printf '%s\n' "$uniqlines" \
  | grep -ohiE 'https?://[a-z0-9./_%+-]+|www\.[a-z0-9./_%+-]+|[a-z0-9][a-z0-9-]+\.(com|io|ai|dev|app|co|studio|net|org|sh|xyz|me)([/][a-z0-9./_%+-]*)?' \
  | sort -u || true)"

handles="$(printf '%s\n' "$uniqlines" \
  | grep -ohiE '@[a-z0-9._]{2,}' \
  | sort -u || true)"

{
  printf '## urls\n'
  [ -n "$urls" ] && printf '%s\n' "$urls"
  printf '## handles\n'
  [ -n "$handles" ] && printf '%s\n' "$handles"
  printf '## text\n'
  [ -n "$uniqlines" ] && printf '%s\n' "$uniqlines"
} > "$OUT"

printf 'ocr: %s frames, engine=%s → %s\n' "$fcount" "$ENGINE" "$OUT" >&2
