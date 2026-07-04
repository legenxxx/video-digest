# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and this project adheres
to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] — 2026-07-04

### Added
- Initial release.
- `video-digest.sh` orchestrator: one or many videos → one `digest.md` each.
- Transcript stage via faster-whisper (`transcribe.py`), optional and offline.
- On-screen text stage (`ocr.sh`) with automatic engine selection:
  macOS Vision (`ocr_vision.swift`, zero-install) or tesseract.
- URL and `@handle` extraction from on-screen text.
- Contact-sheet montage stage (`montage.sh`) covering the whole clip.
- Resumable stages with `.done` / cache markers.
- `check-deps.sh` dependency reporter.
- Reference docs (`references/setup.md`, `references/output-format.md`) and a
  reproducible example (`examples/sample-digest/`).
