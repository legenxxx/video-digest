# Output format

For every input video, video-digest creates one folder under the output root
(default `./video-digest-out/`), named after a slug of the video's filename:

```
video-digest-out/
└── my_clip/
    ├── digest.md          ← the thing you read
    ├── transcript.txt      ← raw transcript (also embedded in digest.md)
    ├── ocr.txt             ← structured OCR sections (see below)
    └── montage/
        ├── montage_01.jpg  ← 3×3 contact sheets spanning the clip
        ├── montage_02.jpg
        └── .done           ← resume marker
```

## digest.md

A self-contained Markdown summary:

- **Header table** — source filename, duration, montage count, generation date.
- **Transcript** — the spoken words as one block.
- **Links on screen** — de-duplicated URLs found by OCR.
- **Handles on screen** — de-duplicated `@handles` found by OCR.
- **On-screen text (unique)** — every unique non-trivial text line, fenced.

Because it's plain Markdown, a folder of digests is trivially searchable with
`grep`, `ripgrep`, or any notes app that indexes Markdown.

## ocr.txt

An intermediate, machine-sliceable file with three sections. `digest.md` is
assembled from it, but you can parse it directly too:

```
## urls
https://example.com
## handles
@videodigest
## text
video-digest test https://example.com @videodigest
```

## Resumability

Each stage writes a marker (`montage/.done`) or a file (`ocr.txt`,
`transcript.txt`). Re-running the same command skips finished stages, so you can
interrupt a large batch and resume it, or add `--force` to redo everything.

## Batch archives

Point `--out` at a permanent location to build a growing catalogue:

```bash
video-digest.sh --out ~/Media/digests ~/Downloads/*.mp4
rg "stripe|pricing" ~/Media/digests    # search across everything you've digested
```
