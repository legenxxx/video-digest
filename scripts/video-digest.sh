#!/usr/bin/env bash
#
# video-digest — turn a video into a searchable text digest.
#
# For each input video it produces a single Markdown digest containing:
#   • spoken-word transcript      (faster-whisper, optional)
#   • contact-sheet montages      (ffmpeg tile grids covering the whole clip)
#   • on-screen text via OCR      (unique lines, plus extracted URLs and @handles)
#
# Everything is local. No network calls, no accounts, no telemetry.
#
# Usage:  video-digest.sh [options] <video> [video...]
# Help:   video-digest.sh --help
#
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
VERSION="1.0.0"

# ---- defaults -----------------------------------------------------------------
OUT_ROOT="./video-digest-out"
OCR_FPS="2"            # frames per second sampled for OCR
FRAME_WIDTH="640"      # px, downscale width for OCR frames
MONTAGE_WIDTH="480"    # px, downscale width inside montage tiles
TILE="3x3"             # montage grid
MONTAGE_FRAMES="90"    # total frames spread across the whole clip
OCR_ENGINE="auto"      # auto | vision | tesseract | none
WHISPER_MODEL="small"
WHISPER_PYTHON=""      # auto-detected if empty
LANG_HINT=""
DO_TRANSCRIPT=1
DO_OCR=1
DO_MONTAGE=1
FORCE=0
QUIET=0

log()  { [ "$QUIET" -eq 1 ] || printf '%s\n' "$*" >&2; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  cat >&2 <<EOF

Options:
  -o, --out DIR          output root directory (default: ${OUT_ROOT})
      --fps N            OCR frame sampling rate (default: ${OCR_FPS})
      --frame-width PX   downscale width for OCR frames (default: ${FRAME_WIDTH})
      --montage-frames N frames spread across the clip in montages (default: ${MONTAGE_FRAMES})
      --tile CxR         montage grid, e.g. 3x3 (default: ${TILE})
      --ocr-engine E     auto | vision | tesseract | none (default: ${OCR_ENGINE})
      --whisper-model M  faster-whisper model: tiny|base|small|medium (default: ${WHISPER_MODEL})
      --whisper-python P python interpreter that has faster-whisper (default: auto)
      --lang CODE        transcript language hint, e.g. en, sk (default: auto-detect)
      --no-transcript    skip the transcript stage
      --no-ocr           skip the on-screen-text (OCR) stage
      --no-montage       skip the contact-sheet stage
      --force            re-run stages even if already completed
  -q, --quiet            only print the final digest path
  -h, --help             show this help
  -V, --version          print version

Examples:
  video-digest.sh clip.mp4
  video-digest.sh --lang en --out ~/digests *.mp4
  video-digest.sh --no-transcript --ocr-engine tesseract talk.mov
EOF
}

# ---- arg parsing --------------------------------------------------------------
VIDEOS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -o|--out)            OUT_ROOT="$2"; shift 2 ;;
    --fps)               OCR_FPS="$2"; shift 2 ;;
    --frame-width)       FRAME_WIDTH="$2"; shift 2 ;;
    --montage-frames)    MONTAGE_FRAMES="$2"; shift 2 ;;
    --tile)              TILE="$2"; shift 2 ;;
    --ocr-engine)        OCR_ENGINE="$2"; shift 2 ;;
    --whisper-model)     WHISPER_MODEL="$2"; shift 2 ;;
    --whisper-python)    WHISPER_PYTHON="$2"; shift 2 ;;
    --lang)              LANG_HINT="$2"; shift 2 ;;
    --no-transcript)     DO_TRANSCRIPT=0; shift ;;
    --no-ocr)            DO_OCR=0; shift ;;
    --no-montage)        DO_MONTAGE=0; shift ;;
    --force)             FORCE=1; shift ;;
    -q|--quiet)          QUIET=1; shift ;;
    -h|--help)           usage; exit 0 ;;
    -V|--version)        printf 'video-digest %s\n' "$VERSION"; exit 0 ;;
    --)                  shift; while [ $# -gt 0 ]; do VIDEOS+=("$1"); shift; done ;;
    -*)                  die "unknown option: $1 (try --help)" ;;
    *)                   VIDEOS+=("$1"); shift ;;
  esac
done

[ "${#VIDEOS[@]}" -gt 0 ] || { usage; exit 1; }
command -v ffmpeg  >/dev/null 2>&1 || die "ffmpeg not found. See references/setup.md"
command -v ffprobe >/dev/null 2>&1 || die "ffprobe not found. See references/setup.md"

# ---- helpers ------------------------------------------------------------------
slugify() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9._-]/_/g'; }

probe_duration() { ffprobe -v error -show_entries format=duration -of default=nk=1:nw=1 "$1" 2>/dev/null || echo ""; }

# ---- per-video pipeline -------------------------------------------------------
process_one() {
  local video="$1"
  [ -f "$video" ] || { warn "not a file, skipping: $video"; return 0; }

  local base slug outdir
  base="$(basename -- "$video")"
  slug="$(slugify "${base%.*}")"
  outdir="${OUT_ROOT%/}/$slug"
  mkdir -p "$outdir"

  log "▶ $base"
  log "  → $outdir"

  local dur; dur="$(probe_duration "$video")"; [ -n "$dur" ] || dur="0"

  # 1) montages ---------------------------------------------------------------
  if [ "$DO_MONTAGE" -eq 1 ]; then
    if [ "$FORCE" -eq 1 ] || [ ! -f "$outdir/montage/.done" ]; then
      log "  • montage"
      "$SCRIPT_DIR/montage.sh" \
        --tile "$TILE" --width "$MONTAGE_WIDTH" --frames "$MONTAGE_FRAMES" \
        --out "$outdir/montage" "$video" || warn "montage stage failed"
    else
      log "  • montage (cached)"
    fi
  fi

  # 2) OCR --------------------------------------------------------------------
  if [ "$DO_OCR" -eq 1 ]; then
    if [ "$FORCE" -eq 1 ] || [ ! -f "$outdir/ocr.txt" ]; then
      log "  • on-screen text (OCR: $OCR_ENGINE)"
      "$SCRIPT_DIR/ocr.sh" \
        --fps "$OCR_FPS" --width "$FRAME_WIDTH" --engine "$OCR_ENGINE" \
        --out "$outdir/ocr.txt" "$video" || warn "OCR stage failed"
    else
      log "  • on-screen text (cached)"
    fi
  fi

  # 3) transcript -------------------------------------------------------------
  if [ "$DO_TRANSCRIPT" -eq 1 ]; then
    if [ "$FORCE" -eq 1 ] || [ ! -f "$outdir/transcript.txt" ]; then
      log "  • transcript (faster-whisper: $WHISPER_MODEL)"
      local py="$WHISPER_PYTHON"
      [ -n "$py" ] || py="$("$SCRIPT_DIR/transcribe.py" --print-python 2>/dev/null || true)"
      [ -n "$py" ] || py="python3"
      if "$py" "$SCRIPT_DIR/transcribe.py" \
            --model "$WHISPER_MODEL" \
            ${LANG_HINT:+--lang "$LANG_HINT"} \
            --output "$outdir/transcript.txt" \
            "$video" >/dev/null 2>"$outdir/.transcript.err"; then
        :
      else
        warn "transcript unavailable ($(tr '\n' ' ' <"$outdir/.transcript.err" | tail -c 200))"
        printf '(no transcript — faster-whisper not available or no speech detected)\n' \
          > "$outdir/transcript.txt"
      fi
      rm -f "$outdir/.transcript.err"
    else
      log "  • transcript (cached)"
    fi
  fi

  # 4) assemble digest --------------------------------------------------------
  assemble_digest "$video" "$outdir" "$base" "$dur"
  log "  ✓ $outdir/digest.md"
  printf '%s\n' "$outdir/digest.md"
}

assemble_digest() {
  local video="$1" outdir="$2" base="$3" dur="$4"
  local digest="$outdir/digest.md"
  local dur_h; dur_h="$(awk -v d="$dur" 'BEGIN{d=int(d+0.5); printf "%d:%02d", d/60, d%60}')"

  local transcript="(skipped)"
  [ -f "$outdir/transcript.txt" ] && transcript="$(cat "$outdir/transcript.txt")"

  # OCR sections (ocr.sh writes a structured file we can slice)
  local urls handles screen_text
  urls="$(sed -n '/^## urls$/,/^## /p' "$outdir/ocr.txt" 2>/dev/null | sed '1d;/^## /d' | grep -v '^$' || true)"
  handles="$(sed -n '/^## handles$/,/^## /p' "$outdir/ocr.txt" 2>/dev/null | sed '1d;/^## /d' | grep -v '^$' || true)"
  screen_text="$(sed -n '/^## text$/,$p' "$outdir/ocr.txt" 2>/dev/null | sed '1d' | grep -v '^$' || true)"

  local montage_count=0
  [ -d "$outdir/montage" ] && montage_count="$(find "$outdir/montage" -name '*.jpg' | wc -l | tr -d ' ')"

  {
    printf '# Digest — %s\n\n' "$base"
    printf '> Generated by [video-digest](https://github.com/legenxxx/video-digest). Local, offline.\n\n'
    printf '| field | value |\n|---|---|\n'
    printf '| source | `%s` |\n' "$base"
    printf '| duration | %s |\n' "$dur_h"
    printf '| montages | %s contact sheet(s) in `montage/` |\n' "$montage_count"
    printf '| generated | %s |\n\n' "$(date '+%Y-%m-%d %H:%M')"

    printf '## Transcript\n\n%s\n\n' "$transcript"

    printf '## Links on screen\n\n'
    if [ -n "$urls" ]; then printf '%s\n' "$urls" | sed 's/^/- /'; else printf '_none detected_\n'; fi
    printf '\n'

    printf '## Handles on screen\n\n'
    if [ -n "$handles" ]; then printf '%s\n' "$handles" | sed 's/^/- /'; else printf '_none detected_\n'; fi
    printf '\n'

    printf '## On-screen text (unique)\n\n'
    if [ -n "$screen_text" ]; then printf '```\n%s\n```\n' "$screen_text"; else printf '_none detected_\n'; fi
    printf '\n'
  } > "$digest"
}

# ---- run ----------------------------------------------------------------------
log "video-digest v${VERSION} — ${#VIDEOS[@]} video(s)"
for v in "${VIDEOS[@]}"; do
  process_one "$v"
done
