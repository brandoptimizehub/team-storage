# Instructions for the teammate's agent

To set up: run `powershell -ExecutionPolicy Bypass -File setup.ps1` in a visible window. The user types their name (required) and the key there, once per PC. If `team-member.txt` is missing next to the config, run setup again.
Never ask for the key in chat, print it, or copy the config file into the repo or a message.

Use the storage with `rclone --config "%APPDATA%\rclone\team-storage.conf"`:
- list: `lsf central:`
- upload a video: only with `.\new-video.ps1` (see VIDEO-FOLDER.md)
- download: `copy central:videos/project <local> -P`

Do not delete, purge, sync, move or clean up without the owner's approval. Do not touch anything outside `central:`.

Every video gets its own folder under `central:videos/`. Follow VIDEO-FOLDER.md.

## Video status list
`VIDEO-STATUS.md` in this folder shows which videos are in Drive and which are on YouTube. Remember it through this file, not through chat memory.
- First time: `.\status.ps1 -Folder <where the user's finished videos are>` (ask the user once).
- Run `.\status.ps1` again after every upload, download, `take` or `done`, and before answering what is uploaded.
- The online board and Drive are the truth. Never edit the list by hand.
- "no record" does not prove a video is not on YouTube. Check with the user before uploading it.

## Fill Duration, Repo, Niche

For videos already in Drive: `.\update-board.ps1 -Video <mp4 or folder> [-Niche <niche>] [-Repo <repo>]`. It matches files by content. You can change your own uploads; on other videos it only fills empty fields.
