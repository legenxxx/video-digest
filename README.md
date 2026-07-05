<div align="center">

# 🎬 video-digest

**Turn any video into a searchable text digest — transcript, on-screen text & links, and contact-sheet montages — in one command.**

Runs 100% locally. No API keys, no uploads, no accounts.

[![CI](https://github.com/legenxxx/video-digest/actions/workflows/ci.yml/badge.svg)](https://github.com/legenxxx/video-digest/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-black.svg)](LICENSE)
[![Agent Skill](https://img.shields.io/badge/Agent-Skill-black)](https://agentskills.io)
![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Linux-black)
![Python](https://img.shields.io/badge/python-3.9%2B-black?logo=python&logoColor=white)
![Offline](https://img.shields.io/badge/offline-no%20cloud-black)
![PRs welcome](https://img.shields.io/badge/PRs-welcome-black)

</div>

---

You have a folder of clips — reels, talks, tutorials, screen recordings — and no
time to watch them. `video-digest` reads each one and writes a single Markdown
file you can skim, `grep`, or feed to an LLM:

```text
# Digest — sample.mp4

## Transcript
This is a video digest test, visit example.com for details.

## Links on screen
- https://example.com

## Handles on screen
- @videodigest

## On-screen text (unique)
video-digest test https://example.com @videodigest
```

Plus a `montage/` folder of contact sheets so you can see the whole clip at a glance:

<p align="center">
  <img src="examples/sample-digest/montage/montage_01.jpg" alt="Contact-sheet montage covering the whole clip; each row is a different point in the timeline" width="620">
  <br><sub>A contact sheet from the example clip — each row is a different point in the timeline.</sub>
</p>

## Why

- **Search your video like text.** A folder of digests is just Markdown — `rg "pricing"` across a hundred clips.
- **Never lose the link that flashed on screen.** OCR pulls out every URL and `@handle`.
- **See a clip without watching it.** Montages tile the whole timeline into a few images.
- **Private by design.** Everything runs on your machine. Nothing is uploaded.

## Install

The only hard requirement is **ffmpeg**. Transcript and OCR are optional and
degrade gracefully.

```bash
git clone https://github.com/legenxxx/video-digest.git
cd video-digest
scripts/check-deps.sh          # tells you what's installed and how to get the rest
```

<details>
<summary>Dependencies at a glance</summary>

| Tool | For | Install |
|---|---|---|
| **ffmpeg** (required) | frames, montages, audio | `brew install ffmpeg` · `apt install ffmpeg` |
| **faster-whisper** (optional) | transcript | `pip install faster-whisper` |
| **OCR** (optional) | on-screen text | macOS: built-in Vision (nothing to install) · Linux: `apt install tesseract-ocr` |

Full details in [`references/setup.md`](references/setup.md).
</details>

## Usage

```bash
# one video → ./video-digest-out/clip/digest.md
scripts/video-digest.sh clip.mp4

# a whole folder into a permanent archive
scripts/video-digest.sh --out ~/Media/digests ~/Downloads/*.mp4

# hint the language, skip the transcript, or force an OCR engine
scripts/video-digest.sh --lang en talk.mov
scripts/video-digest.sh --no-transcript reel.mp4
scripts/video-digest.sh --ocr-engine tesseract screen.mkv
```

See every flag with `scripts/video-digest.sh --help`.

## How it works

Three small, independent stages, each runnable on its own and **resumable**
(finished work is cached and skipped on re-runs):

| Stage | Script | Engine |
|---|---|---|
| Contact-sheet montages | `scripts/montage.sh` | `ffmpeg` tile filter |
| On-screen text (+ URLs/@handles) | `scripts/ocr.sh` | macOS Vision *(default)* or tesseract |
| Spoken transcript | `scripts/transcribe.py` | faster-whisper |

The orchestrator rebuilds `digest.md` from whatever stages are present, so a
partial run still gives you something useful. Output layout is documented in
[`references/output-format.md`](references/output-format.md).

## Use it as an agent skill

`video-digest` ships as a self-describing [Agent Skill](https://agentskills.io)
(`SKILL.md` with `name` + `description` frontmatter). Drop the folder into your
agent's skills directory (for Claude Code: `~/.claude/skills/video-digest/`) and
your agent can invoke it whenever it needs to know what's inside a video.

## Example

[`examples/sample-digest/`](examples/sample-digest/) contains a tiny generated
clip and the digest it produces. Reproduce it end-to-end (output lands in
`./video-digest-out/sample/`; the transcript line requires faster-whisper
installed, and the generated-date will differ):

```bash
scripts/video-digest.sh --montage-frames 9 examples/sample-digest/sample.mp4
```

## Roadmap

- [ ] Optional per-clip one-paragraph summary (LLM-agnostic hook)
- [ ] SRT/VTT subtitle export from the transcript
- [ ] JSON output mode for programmatic pipelines
- [ ] Windows PowerShell entry point

Ideas and PRs are welcome — see [`CHANGELOG.md`](CHANGELOG.md).

## License

[MIT](LICENSE) © 2026 Lukáš Slešár
