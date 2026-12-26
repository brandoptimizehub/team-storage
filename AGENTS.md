# Instructions for the teammate's agent

To set up: run `powershell -ExecutionPolicy Bypass -File setup.ps1` in a visible window. The user types the key there, once per PC.
Never ask for the key in chat, print it, or copy the config file into the repo or a message.

Use the storage with `rclone --config "%APPDATA%\rclone\team-storage.conf"`:
- list: `lsf central:`
- upload: `copy <local> central:videos/project -P`
- download: `copy central:videos/project <local> -P`

Do not delete, purge, sync, move or clean up without the owner's approval. Do not touch anything outside `central:`.

Every video gets its own folder under `central:videos/`. Follow VIDEO-FOLDER.md.
