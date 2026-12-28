// Token gate: a member key in, a short-lived Google access token out.
// Secrets: GOOGLE = {client_id, client_secret, accounts:{alias: refresh_token}}
//          MEMBERS = {name: sha256_hex_of_key}
const json = (body, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });

async function sha256(text) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Mirror of the board in a Google Sheet (view only: the board stays the source of truth).
const cell = (v) => {
  let s = String(v ?? "");
  if (/^[=+\-@]/.test(s)) s = "'" + s;
  return '"' + s.replaceAll('"', '""') + '"';
};

export function boardCsv(entries, found = [], added = new Map(), folders = {}, meta = new Map(), durations = {}) {
  const rows = [["Video", "Status", "By", "Channel", "YouTube link", "Updated (UTC)", "Added by", "Folder (view only)", "Niche", "Duration", "Repo"]];
  const open = (name) => (folders[name] ? "https://drive.google.com/drive/folders/" + folders[name] : "");
  const hms = (ms) => {
    if (!ms) return "";
    const s = Math.round(ms / 1000);
    return [Math.floor(s / 3600), Math.floor(s / 60) % 60, s % 60].map((n) => String(n).padStart(2, "0")).join(":");
  };
  const extra = (name) => [meta.get("m:" + name)?.niche, hms(durations[name] || meta.get("m:" + name)?.duration), meta.get("m:" + name)?.repo];
  for (const [id, e] of entries) rows.push([id.slice(2), e.status, e.name || e.by, e.channel, e.link, e.at, added.get("a:" + id.slice(2)), open(id.slice(2)), ...extra(id.slice(2))]);
  // Videos in storage that nobody has taken yet.
  for (const name of found) if (!entries.has("v:" + name)) rows.push([name, "NEW", "", "", "", "", added.get("a:" + name), open(name), ...extra(name)]);
  return rows.map((r) => r.map(cell).join(",")).join("\r\n");
}

async function accessToken(google, alias) {
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "refresh_token",
      client_id: google.client_id,
      client_secret: google.client_secret,
      refresh_token: google.accounts[alias],
    }),
  });
  if (!res.ok) throw new Error("token " + alias + " " + res.status);
  return (await res.json()).access_token;
}

async function driveList(token, q) {
  const files = [];
  let page = "";
  do {
    const url = "https://www.googleapis.com/drive/v3/files?" + new URLSearchParams({
      q: q + " and trashed=false", fields: "nextPageToken,files(id,name,parents,videoMediaMetadata/durationMillis)", pageSize: "1000", pageToken: page,
    });
    const res = await fetch(url, { headers: { authorization: `Bearer ${token}` } });
    if (!res.ok) throw new Error("list " + res.status);
    const data = await res.json();
    files.push(...data.files);
    page = data.nextPageToken || "";
  } while (page);
  return files;
}

// Video folders that hold a FINAL.mp4, across all drives: name -> folder id.
async function findVideos(env) {
  const google = JSON.parse(env.GOOGLE);
  const folder = "mimeType='application/vnd.google-apps.folder'";
  const folders = {};
  const durations = {};
  for (const alias of Object.keys(google.accounts)) {
    const token = await accessToken(google, alias);
    const [root] = await driveList(token, `${folder} and name='EMERGE-CENTRAL'`);
    if (!root) continue;
    const [videos] = await driveList(token, `${folder} and name='videos' and '${root.id}' in parents`);
    if (!videos) continue;
    const dirs = await driveList(token, `${folder} and '${videos.id}' in parents`);
    const finals = await driveList(token, "name='FINAL.mp4'");
    const withVideo = new Map(finals.flatMap((f) => (f.parents || []).map((p) => [p, Number(f.videoMediaMetadata?.durationMillis) || 0])));
    for (const d of dirs) {
      if (d.name === "_TEMPLATE" || !withVideo.has(d.id)) continue;
      folders[d.name] = d.id;
      if (withVideo.get(d.id)) durations[d.name] = withVideo.get(d.id);
    }
  }
  const sorted = (o) => Object.fromEntries(Object.keys(o).sort().map((n) => [n, o[n]]));
  return { folders: sorted(folders), durations: sorted(durations) };
}

async function syncSheet(env, store) {
  if (!env.SHEET_ID) return;
  const token = await accessToken(JSON.parse(env.GOOGLE), "gdrive1");
  const res = await fetch(`https://www.googleapis.com/upload/drive/v3/files/${env.SHEET_ID}?uploadType=media`, {
    method: "PATCH",
    headers: { authorization: `Bearer ${token}`, "content-type": "text/csv" },
    body: boardCsv(await store.list({ prefix: "v:" }), await store.get("found"), await store.list({ prefix: "a:" }), await store.get("folders"), await store.list({ prefix: "m:" }), await store.get("durations")),
  });
  if (!res.ok) throw new Error("sheet " + res.status);
}

// Remember the list only once the sheet has it, so a failed write is retried.
async function syncSheetAfter(env, store, found, folders, durations) {
  const previous = await store.get("found");
  const previousFolders = await store.get("folders");
  const previousDurations = await store.get("durations");
  await store.put("found", found);
  await store.put("folders", folders);
  await store.put("durations", durations);
  try {
    await syncSheet(env, store);
  } catch (error) {
    await store.put("found", previous || []);
    await store.put("folders", previousFolders || {});
    await store.put("durations", previousDurations || {});
    throw error;
  }
}

// Which key was accepted from which network. Never blocks the request if it fails.
async function note(env, request, member, name) {
  try {
    await env.BOARD.get(env.BOARD.idFromName("main")).fetch("https://board/seen", {
      method: "POST",
      body: JSON.stringify({
        member,
        name: String(name || "").slice(0, 40),
        ip: request.headers.get("cf-connecting-ip") || "",
        country: request.headers.get("cf-ipcountry") || "",
      }),
    });
  } catch {}
}

// One shared board for all PCs. A Durable Object runs one instance, so two agents cannot take the same video.
export class Board {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.env = env;
  }
  async fetch(request) {
    const store = this.ctx.storage;
    // Internal path: the public /board route only ever forwards to "/".
    if (new URL(request.url).pathname === "/seen") {
      const seen = await request.json();
      const key = `s:${seen.member}|${seen.ip}`;
      const old = await store.get(key);
      const at = new Date().toISOString();
      await store.put(key, { ...seen, name: seen.name || old?.name || "", first: old?.first || at, last: at });
      return json({ ok: true });
    }
    const { member, name, action, video, link, channel, hash, found, folders, durations, niche, repo, duration } = await request.json();
    // Sent only by the timer below; members cannot reach it.
    if (action === "scan" && member === "timer") {
      if (JSON.stringify([found, folders, durations]) !== JSON.stringify([await store.get("found"), await store.get("folders"), await store.get("durations")])) {
        await syncSheetAfter(this.env, store, found, folders, durations);
      }
      return json({ ok: true, found: found.length });
    }
    if (action === "seen") {
      if (member !== "owner") return json({ error: "not_allowed" }, 409);
      return json([...(await store.list({ prefix: "s:" })).values()]);
    }
    if (action === "list") return json(Object.fromEntries(await store.list({ prefix: "v:" })));
    if (!video || video.length > 200) return json({ error: "video_name_needed" }, 400);
    // Every change says which team member (or agent) made it.
    const who = String(name || "").trim();
    if (!/^[\p{L}\p{M}\p{N} _.-]{2,40}$/u.test(who)) return json({ error: "name_needed" }, 400);
    // "add" is a new upload; "meta" fills niche, repo and length of a video already in storage.
    if (action === "add" || action === "meta") {
      if (action === "add") await store.put("a:" + video, who);
      const short = (v) => String(v || "").trim().slice(0, 60);
      // Length in ms from the uploading PC, shown until Drive reports its own.
      const ms = Number(duration) > 0 && Number(duration) < 864e5 ? Math.round(Number(duration)) : 0;
      if (niche || repo || ms) {
        const old = await store.get("m:" + video);
        // A member may change their own upload; on any other video they only fill what is empty.
        const own = action === "add" || member === "owner" || (await store.get("a:" + video)) === who;
        const pick = (next, prev) => (own ? next || prev : prev || next);
        await store.put("m:" + video, { niche: pick(short(niche), old?.niche) || "", repo: pick(short(repo), old?.repo) || "", duration: pick(ms, old?.duration) || 0 });
      }
      await syncSheet(this.env, store).catch(() => {});
      return json({ ok: true, video, name: who });
    }
    const id = "v:" + video;
    const now = await store.get(id);
    const mine = !now || (now.by === member && (!now.name || now.name === who)) || member === "owner";
    if (action === "release") {
      if (!now) return json({ ok: true });
      if (!mine || (now.status !== "TAKEN" && member !== "owner")) return json({ error: "not_allowed", ...now }, 409);
      await store.delete(id);
      await syncSheet(this.env, store).catch(() => {});
      return json({ ok: true });
    }
    if (action !== "take" && action !== "done") return json({ error: "bad_action" }, 400);
    if (!mine || (action === "take" && now && now.status !== "TAKEN")) return json({ error: "taken", ...now }, 409);
    // Same file under another folder name counts as the same video.
    const print = String(hash || now?.hash || "").toLowerCase();
    if (!/^[0-9a-f]{32}$/.test(print)) return json({ error: "fingerprint_needed" }, 400);
    for (const [other, e] of await store.list({ prefix: "v:" })) {
      if (other !== id && e.hash === print) return json({ error: "same_video", video: other.slice(2), ...e }, 409);
    }
    // Enforce valid YouTube URL, channel name, unique link, and owner-channel locks on done.
    const url = String(link || now?.link || "").trim();
    const chan = String(channel || now?.channel || "").trim();
    if (action === "done") {
      if (!/^https?:\/\/(www\.|m\.)?(youtube\.com\/|youtu\.be\/)/i.test(url)) {
        return json({ error: "youtube_link_needed" }, 400);
      }
      if (!chan) {
        return json({ error: "channel_needed" }, 400);
      }
      const normUrl = url.replace(/\/+$/, "").toLowerCase();
      for (const [other, e] of await store.list({ prefix: "v:" })) {
        if (other !== id && e.link && String(e.link).trim().replace(/\/+$/, "").toLowerCase() === normUrl) {
          return json({ error: "duplicate_link", video: other.slice(2), link: e.link }, 409);
        }
      }
      if (member !== "owner" && this.env.OWNER_CHANNELS) {
        const locked = new Set(String(this.env.OWNER_CHANNELS).split(",").map((s) => s.trim().toUpperCase()).filter(Boolean));
        const token = chan.split(/[\s_-]+/)[0].toUpperCase();
        const prefix = chan.match(/^[A-Za-z]+-?\d+/)?.[0].toUpperCase() || token;
        if (locked.has(chan.toUpperCase()) || locked.has(token) || locked.has(prefix)) {
          return json({ error: "channel_locked", channel: chan }, 403);
        }
      }
    }
    const status = action === "take" ? "TAKEN" : "UPLOADED";
    const entry = { by: member, name: who, status, at: new Date().toISOString(), hash: print };
    if (action === "done") Object.assign(entry, { link: url, channel: chan });
    await store.put(id, entry);
    await syncSheet(this.env, store).catch(() => {});
    return json({ ok: true, ...entry });
  }
}

export default {
  async scheduled(_event, env) {
    const { folders, durations } = await findVideos(env);
    const found = Object.keys(folders);
    const stub = env.BOARD.get(env.BOARD.idFromName("main"));
    await stub.fetch("https://board/", { method: "POST", body: JSON.stringify({ action: "scan", member: "timer", found, folders, durations }) });
  },

  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    if (request.method === "POST" && path === "/board") {
      let body;
      try {
        body = await request.json();
      } catch {
        return json({ error: "bad_request" }, 400);
      }
      const hash = await sha256(String(body.key || ""));
      const found = Object.entries(JSON.parse(env.MEMBERS || "{}")).find(([, h]) => h === hash);
      if (!found) return json({ error: "invalid_client" }, 401);
      const { key, ...rest } = body;
      if (found[0] !== "owner") await note(env, request, found[0], rest.name);
      const stub = env.BOARD.get(env.BOARD.idFromName("main"));
      return stub.fetch("https://board/", { method: "POST", body: JSON.stringify({ ...rest, member: found[0] }) });
    }
    if (request.method !== "POST" || path !== "/token") {
      return json({ error: "not_found" }, 404);
    }
    const form = new URLSearchParams(await request.text());
    let key = form.get("client_secret") || "";
    const auth = request.headers.get("authorization") || "";
    if (!key && auth.startsWith("Basic ")) {
      try {
        const pair = atob(auth.slice(6));
        key = decodeURIComponent(pair.slice(pair.indexOf(":") + 1));
      } catch {
        key = "";
      }
    }
    const members = JSON.parse(env.MEMBERS || "{}");
    const hashed = key ? await sha256(key) : "";
    const member = Object.keys(members).find((m) => members[m] === hashed);
    if (!member) {
      return json({ error: "invalid_client", error_description: "Wrong or removed key" }, 401);
    }
    const google = JSON.parse(env.GOOGLE);
    const alias = form.get("refresh_token") || "";
    if (form.get("grant_type") !== "refresh_token" || !Object.hasOwn(google.accounts, alias)) {
      return json({ error: "invalid_grant" }, 400);
    }
    await note(env, request, member);
    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      body: new URLSearchParams({
        grant_type: "refresh_token",
        client_id: google.client_id,
        client_secret: google.client_secret,
        refresh_token: google.accounts[alias],
      }),
    });
    const data = await res.json();
    if (!res.ok) return json({ error: data.error || "upstream_error" }, 502);
    return json({
      access_token: data.access_token,
      expires_in: data.expires_in,
      token_type: data.token_type,
      refresh_token: alias,
    });
  },
};