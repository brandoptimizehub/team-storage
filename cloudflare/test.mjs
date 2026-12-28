import worker from "./worker.js";
import { createHash } from "node:crypto";
const env = {
  MEMBERS: JSON.stringify({ a: createHash("sha256").update("good").digest("hex") }),
  GOOGLE: JSON.stringify({ client_id: "i", client_secret: "s", accounts: { gdrive1: "r" } }),
};
globalThis.fetch = async () => new Response(JSON.stringify({ access_token: "t", expires_in: 3599, token_type: "Bearer" }));
const call = async (body, headers) => {
  const r = await worker.fetch(new Request("https://x/token", { method: "POST", body: new URLSearchParams(body), headers }), env);
  return [r.status, await r.json()];
};
const base = { grant_type: "refresh_token", refresh_token: "gdrive1" };
const checks = {
  formKey: (await call({ ...base, client_secret: "good" }))[0] === 200,
  basicKey: (await call(base, { authorization: "Basic " + btoa("team:good") }))[0] === 200,
  wrongKey: (await call({ ...base, client_secret: "bad" }))[0] === 401,
  noKey: (await call(base))[0] === 401,
  badAlias: (await call({ ...base, refresh_token: "toString", client_secret: "good" }))[0] === 400,
  noLeak: (await call({ ...base, client_secret: "good" }))[1].refresh_token === "gdrive1",
};
console.log(checks);
if (Object.values(checks).includes(false)) process.exit(1);