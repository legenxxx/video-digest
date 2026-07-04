# Contributing

Thanks for your interest in improving **video-digest**. Issues and pull requests
are welcome.

## Development setup

```bash
git clone https://github.com/legenxxx/video-digest.git
cd video-digest
scripts/check-deps.sh          # verify ffmpeg (+ optional faster-whisper / OCR)
```

Dependencies:

- **ffmpeg** (required) — `brew install ffmpeg` / `apt install ffmpeg`
- **faster-whisper** (optional, transcript) — `pip install faster-whisper`
- **OCR** (optional) — macOS Vision needs only `swiftc` (Xcode CLT); Linux needs
  `tesseract-ocr`

See [`references/setup.md`](references/setup.md) for details.

## Smoke test

Before opening a PR, confirm the bundled example still reproduces:

```bash
scripts/video-digest.sh --montage-frames 9 examples/sample-digest/sample.mp4
# → ./video-digest-out/sample/digest.md with transcript, one URL, one @handle, one montage
```

CI runs this on every push (see `.github/workflows/ci.yml`).

## Conventions

- Shell: `bash`, portable to macOS `bash` 3.2 and Linux. Keep scripts
  location-independent (derive `SCRIPT_DIR` from `BASH_SOURCE`) and quote
  expansions.
- Every script stays runnable on its own and **resumable** (skip completed work).
- No network calls, no telemetry, no accounts — this tool is local-first.
- Update `CHANGELOG.md` and the docs (`README.md`, `SKILL.md`, `references/`)
  when behavior changes.

## Repo topics

For discovery, this repo should carry the topics:
`video`, `transcription`, `ocr`, `ffmpeg`, `whisper`, `faster-whisper`,
`agent-skill`, `claude-skill`, `cli`, `offline`, `local-first`, `macos`,
`tesseract`.

## A note on `.dev/`

The `.dev/` directory is gitignored and holds the maintainer's private working
notes. Don't add project files there.
