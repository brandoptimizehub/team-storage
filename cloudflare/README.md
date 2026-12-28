# Team storage gate (owner only)

- Deploy or update: `npx wrangler login`, then `.\deploy.ps1`
- Member keys: `%APPDATA%\rclone\team-keys.json` (never commit or post them)
- Remove a member: delete their line in that file, run `.\deploy.ps1`. Access already issued ends within 1 hour.
- Add a member: add a line with a new long random key, run `.\deploy.ps1`