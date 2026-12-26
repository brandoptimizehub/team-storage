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

## Who is uploading (check before you download)

1. List marks: `lsf -R central:videos --files-only --include "{TAKEN,UPLOADED}_*"`
2. If the folder has a `TAKEN_` or `UPLOADED_` file, do not upload that video.
3. To take it: create `TAKEN_<your-name>.txt` in the folder, then list again. If someone else's mark is older (`lsl`), leave the video to them.
4. After the YouTube upload: create `UPLOADED_<your-name>.txt` containing the YouTube link, the channel and the date.

These mark files are the only extra files allowed in a video folder. Ask the user for their name once. To give a video back, ask the owner to remove the mark.
