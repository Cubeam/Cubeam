// Runs the bot on this Mac with a pretend Telegram, to try the app without sending anything to anybody:
//   node bot/pretend.mjs 8788
//   CUBEAM_FEEDBACK_URL=http://127.0.0.1:8788 .build/debug/Cubeam
// Prints what the author would get. FAIL=1 turns everything away, FAIL=rasm only the pictures, FAIL=jurnal only the journal. SAVE=/folder puts the pictures there.
import { writeFileSync } from "node:fs";
import { createServer } from "node:http";
import worker from "./worker.js";

const port = Number(process.argv[2] ?? 8788);
const env = { BOT_TOKEN: "0:sinov", BOT_NAME: "sinov_bot", OWNER: "1", HOOK_SECRET: "sinov", TELEGRAM: `http://127.0.0.1:${port}` };
// Keeps nothing: a journal is only shown, and all else goes as if there were no database.
const statement = (sql, args = []) => ({
  bind: (...a) => statement(sql, a),
  run: async () => { if (/INTO journals/.test(sql)) { if (process.env.FAIL === "jurnal") throw new Error("D1"); console.log(`jurnal\n${args[2]}\n`); } return {}; },
  all: async () => ({ results: [] }),
  first: async () => null,
});
env.DB = { prepare: (sql) => statement(sql), batch: async () => [] };
let count = 0;

createServer(async (req, res) => {
  const parts = [];
  for await (const p of req) parts.push(p);
  const body = Buffer.concat(parts);
  if (req.url.startsWith("/bot0:sinov/")) {
    const method = req.url.split("/").pop(), isForm = req.headers["content-type"]?.startsWith("multipart/");
    if (isForm) {
      const form = await new Response(body, { headers: { "content-type": req.headers["content-type"] } }).formData();
      for (const [key, v] of form) {
        console.log(method, key, typeof v === "string" ? v : `${v.name} ${v.size}`);
        if (typeof v !== "string" && process.env.SAVE) writeFileSync(`${process.env.SAVE}/${count}-${v.name}`, Buffer.from(await v.arrayBuffer()));
      }
    } else console.log(`${method}\n${JSON.parse(body).text}\n`);
    const isTurnedAway = process.env.FAIL === "rasm" ? isForm : process.env.FAIL === "1";
    res.setHeader("content-type", "application/json");
    return res.end(JSON.stringify({ ok: !isTurnedAway, result: { message_id: ++count } }));
  }
  console.log(req.method, req.url, body.length, JSON.stringify(req.headers));
  const answer = await worker.fetch(new Request(`http://127.0.0.1:${port}${req.url}`, { method: req.method, headers: req.headers, ...(body.length && { body }) }), env);
  res.writeHead(answer.status, Object.fromEntries(answer.headers));
  res.end(Buffer.from(await answer.arrayBuffer()));
}).listen(port, "127.0.0.1", () => console.log(`http://127.0.0.1:${port}`));
