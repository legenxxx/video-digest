#!/usr/bin/env python3
"""
transcribe.py — speech-to-text for a local audio/video file using faster-whisper.

Fully local and offline. No API keys, no accounts, no uploads.

Usage:
    transcribe.py [--model small] [--lang en] [--output FILE] <audio_or_video>

Install the backend once (any of the below):
    pip install faster-whisper          # into your active environment
    pipx install faster-whisper         # isolated

Then either run this script with that interpreter, or point video-digest.sh at it
via --whisper-python /path/to/python.

Exit codes: 0 ok · 2 bad args · 3 backend missing · 4 no speech · 5 ffmpeg/runtime error
"""
from __future__ import annotations  # keep type hints lazy so this runs on Python 3.9

import argparse
import os
import subprocess
import sys
import tempfile


def find_python_with_backend() -> str:
    """Return a python interpreter that can import faster_whisper, or "" if none.

    Checks the current interpreter and common project-local virtualenvs only —
    never a hard-coded personal path.
    """
    candidates = [sys.executable]
    venv = os.environ.get("VIRTUAL_ENV")
    if venv:
        candidates.append(os.path.join(venv, "bin", "python"))
    for rel in (".venv/bin/python", "venv/bin/python"):
        candidates.append(os.path.abspath(rel))
    seen = set()
    for py in candidates:
        if not py or py in seen or not os.path.exists(py):
            continue
        seen.add(py)
        try:
            r = subprocess.run(
                [py, "-c", "import faster_whisper"],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            if r.returncode == 0:
                return py
        except Exception:
            pass
    return ""


def extract_audio(src: str) -> str:
    wav = os.path.join(tempfile.gettempdir(), f"video-digest-{os.getpid()}.wav")
    subprocess.run(
        ["ffmpeg", "-y", "-i", src, "-vn", "-ac", "1", "-ar", "16000", wav],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True,
    )
    return wav


def transcribe(src: str, model_name: str, lang: str | None) -> str:
    from faster_whisper import WhisperModel  # imported late so --print-python works without it

    wav = extract_audio(src)
    try:
        model = WhisperModel(
            model_name, device="cpu", compute_type="int8",
            cpu_threads=max(2, os.cpu_count() or 4),
        )
        segments, _info = model.transcribe(wav, language=lang, vad_filter=True)
        return " ".join(seg.text.strip() for seg in segments).strip()
    finally:
        if os.path.exists(wav):
            os.remove(wav)


def main() -> int:
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("input", nargs="?")
    ap.add_argument("--model", default="small")
    ap.add_argument("--lang", default=None)
    ap.add_argument("--output", default=None)
    ap.add_argument("--print-python", action="store_true",
                    help="print a python interpreter that has faster-whisper, then exit")
    args = ap.parse_args()

    if args.print_python:
        py = find_python_with_backend()
        if py:
            print(py)
            return 0
        return 1

    if not args.input:
        print("transcribe: no input file", file=sys.stderr)
        return 2
    if not os.path.isfile(args.input):
        print(f"transcribe: not a file: {args.input}", file=sys.stderr)
        return 2

    try:
        import faster_whisper  # noqa: F401
    except ImportError:
        print("transcribe: faster-whisper not installed in this interpreter "
              "(pip install faster-whisper)", file=sys.stderr)
        return 3

    try:
        text = transcribe(args.input, args.model, args.lang)
    except subprocess.CalledProcessError:
        print("transcribe: ffmpeg failed to extract audio", file=sys.stderr)
        return 5
    except Exception as exc:  # keep the pipeline resilient
        print(f"transcribe: {exc}", file=sys.stderr)
        return 5

    if not text:
        print("transcribe: no speech detected", file=sys.stderr)
        return 4

    if args.output:
        with open(args.output, "w", encoding="utf-8") as fh:
            fh.write(text + "\n")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
