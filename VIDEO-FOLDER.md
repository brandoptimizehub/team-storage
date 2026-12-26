# One folder per video (only what YouTube upload needs)

Path: `central:videos/YYYY-MM-DD_CHANNEL_short-title/` (example: `2026-12-26_WS-26_judge-warns-man`)

| File | What it is | Needed |
|---|---|---|
| `FINAL.mp4` | finished video | yes |
| `thumbnail.jpg` | 1280x720, under 2 MB | yes |
| `upload.md` | title, description (with chapters), tags, playlist, visibility, made for kids, altered or synthetic content | yes |
| `captions.srt` | subtitles | optional |

Nothing else goes in the folder: no source video, voice files, scripts or edit files.

New video: `copy central:videos/_TEMPLATE central:videos/<name>`, fill `upload.md`, then add the video and thumbnail.
Never put keys, passwords, config.env or cookies in a folder.
