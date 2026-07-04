# Setup

video-digest needs one required tool and two optional backends. Run the checker
any time to see your status:

```bash
scripts/check-deps.sh
```

## Required — ffmpeg

Used for every stage (frame extraction, montages, audio extraction).

```bash
# macOS
brew install ffmpeg
# Debian / Ubuntu
sudo apt install ffmpeg
# Windows (winget)
winget install Gyan.FFmpeg
```

Verify: `ffmpeg -version` and `ffprobe -version`.

## Optional — transcript (faster-whisper)

Gives you the spoken-word transcript. Skip it with `--no-transcript`.

```bash
pip install faster-whisper          # into your active environment, or
pipx install faster-whisper         # isolated
```

Notes:
- The first run for a given model downloads it once (cached under
  `~/.cache/huggingface`). After that it works offline.
- Models: `tiny` `base` `small` `medium` (add `.en` for English-only, e.g.
  `base.en`) — bigger = more accurate and slower. Default is `small`.
- If faster-whisper lives in a virtualenv, either run from that env or pass
  `--whisper-python /path/to/venv/bin/python`. The tool also auto-detects
  `./.venv`, `./venv`, and `$VIRTUAL_ENV`.

## Optional — OCR (on-screen text)

Two engines; `--ocr-engine auto` (default) picks the best available.

### macOS Vision (default on macOS, zero install)

Uses Apple's on-device Vision framework via the bundled `scripts/ocr_vision.swift`.
It only needs the Xcode command-line tools (which provide `swift`/`swiftc`):

```bash
xcode-select --install
```

Nothing else to install — it runs fully offline and is usually more accurate on
UI/screen text than tesseract.

### tesseract (cross-platform)

```bash
# macOS
brew install tesseract
# Debian / Ubuntu
sudo apt install tesseract-ocr
```

Force it with `--ocr-engine tesseract`. Add language data packs (e.g.
`tesseract-ocr-slk`) for non-English text.

## Nothing to install for the skill itself

The scripts are plain bash + one Python file + one Swift file. Clone the repo (or
drop it in your agent's skills directory) and run `scripts/video-digest.sh`.
