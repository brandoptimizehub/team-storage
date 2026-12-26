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

The shared board is online, so every PC sees the same thing. Use the folder name as `<video>`.

1. `.\board.ps1 list` shows taken, complete and uploaded videos.
2. `.\board.ps1 take <video>` BEFORE you download. If it says REFUSED, pick another video.
3. After you download it (upload now or later): `.\board.ps1 done <video> -Channel <name>`. It becomes `COMPLETE` and nobody else can take it. The YouTube link is optional: if you have it, add `-Link <youtube link>` (also works later) and it becomes `UPLOADED`.
4. To give a video back: `.\board.ps1 release <video>`
5. Old video already on YouTube: `.\board.ps1 done <video> -File <path to the mp4>` (add `-Link` if you have it)

The board also remembers the video file's fingerprint, so the same file under another name is refused (`same_video`). A re-rendered or edited file counts as a new video.

Do not create mark files in the folders. Never upload a video you have not taken.
