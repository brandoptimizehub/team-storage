# One folder per video

Path: `central:videos/YYYY-MM-DD_CHANNEL_short-title/` (example: `2026-12-26_WS-26_judge-warns-man`)

| Item | What goes in it |
|---|---|
| `00_info.md` | channel, title, owner, status, source link, permission to use, YouTube link |
| `01_source/` | original video and audio |
| `02_transcript/` | transcript text and timing files |
| `03_script/` | script, hook, chapter plan |
| `04_voice/` | narration audio and its text |
| `05_edit/` | edit/layout files, cuts, mutes, blurs, extra clips and images |
| `06_final/` | FINAL.mp4, preview, captions |
| `07_thumbnail/` | thumbnail and its working files |
| `08_upload/` | title, description, tags, chapters |
| `09_checks/` | quality, privacy and copyright notes |

Status: idea, source, script, voice, edit, review, ready, uploaded.

New video: `copy central:videos/_TEMPLATE central:videos/<name> --create-empty-src-dirs`
Then update `00_info.md` at every stage. Never put keys, passwords, config.env or cookies in a folder.
