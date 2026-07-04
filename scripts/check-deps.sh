#!/usr/bin/env bash
#
# check-deps.sh — report which video-digest dependencies are available
# and how to install anything missing. Exits 0 if the core (ffmpeg) is present.
#
set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ok="  ✓"; no="  ✗"
have() { command -v "$1" >/dev/null 2>&1; }

printf '\nvideo-digest — dependency check\n'
printf '%s\n' "--------------------------------"

# Core -------------------------------------------------------------------------
if have ffmpeg && have ffprobe; then
  printf '%s ffmpeg / ffprobe        (required)      %s\n' "$ok" "$(ffmpeg -version | head -1 | awk '{print $3}')"
  CORE=0
else
  printf '%s ffmpeg / ffprobe        (required)      install: brew install ffmpeg  |  apt install ffmpeg\n' "$no"
  CORE=1
fi

# Transcript -------------------------------------------------------------------
PY="$(python3 "$SCRIPT_DIR/transcribe.py" --print-python 2>/dev/null || true)"
[ -n "$PY" ] || PY="$("$SCRIPT_DIR/transcribe.py" --print-python 2>/dev/null || true)"
if [ -n "$PY" ]; then
  printf '%s faster-whisper          (transcript)    %s\n' "$ok" "$PY"
else
  printf '%s faster-whisper          (transcript)    install: pip install faster-whisper\n' "$no"
fi

# OCR --------------------------------------------------------------------------
if [ "$(uname -s)" = "Darwin" ] && have swiftc; then
  printf '%s macOS Vision (swiftc)   (OCR, default)  on-device, no install needed\n' "$ok"
elif have tesseract; then
  printf '%s tesseract               (OCR)           %s\n' "$ok" "$(tesseract --version 2>&1 | head -1)"
else
  printf '%s OCR engine              (OCR)           install: brew install tesseract  |  apt install tesseract-ocr\n' "$no"
fi

printf '\n'
[ "$CORE" -eq 0 ] || { printf 'Core dependency (ffmpeg) missing — see references/setup.md\n\n'; exit 1; }
printf 'Core ready. Missing optional tools only reduce features (transcript / OCR).\n\n'
