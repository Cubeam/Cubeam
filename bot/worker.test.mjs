// node --test bot/*.test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { afterEach, beforeEach, test } from "node:test";
import { ABOUT, dress, NAME, UPDATES } from "./profile.mjs";
import door from "./door/worker.js";
import worker from "./worker.js";

const env = { BOT_TOKEN: "1:t", BOT_NAME: "sinov_bot", OWNER: "77", HOOK_SECRET: "maxfiy" };
const real = globalThis.fetch;
let calls, replies, count;

beforeEach(() => {
  calls = [];
  replies = {};
  count = 500;
  globalThis.fetch = async (url, init) => {
    const method = url.split("/").pop();
    calls.push({ method, ...(init.body instanceof FormData ? Object.fromEntries(init.body) : JSON.parse(init.body)) });
    return Response.json(replies[method] ?? { ok: true, result: { message_id: ++count } });
  };
});
afterEach(() => { globalThis.fetch = real; });

const post = (path, body, headers = {}, e = env) =>
  worker.fetch(new Request("https://x.dev" + path, { method: "POST", headers, body: typeof body === "string" ? body : JSON.stringify(body) }), e);
const app = (text, e) => post("/fikr", { text }, {}, e);
const telegram = (message, secret = env.HOOK_SECRET) => post("/telegram", { message }, { "x-telegram-bot-api-secret-token": secret });
const aziz = { id: 42, first_name: "Aziz", username: "aziz", language_code: "uz" };
const friend = (m, from = aziz) => ({ message_id: 9, chat: { id: from.id, type: "private" }, from, ...m });
const owner = (m) => ({ message_id: 10, chat: { id: 77, type: "private" }, from: { id: 77, first_name: "Egasi" }, ...m });

test("feedback arrives letter for letter, and its link is answered", async () => {
  const text = "#cubeam Xato\n\nDisk xaritasi oçilmayapti + 100% <b>\n\nCubeam 0.7.1, macOS 27.3";
  const { reply } = await (await app(text)).json();
  assert.equal(calls[0].text, text);
  assert.equal(calls[0].chat_id, "77");
  const start = new URL(reply).searchParams.get("start");
  assert.match(reply, /^https:\/\/t\.me\/sinov_bot\?start=/);
  assert.match(start, /^[\w-]{1,64}$/);

  await telegram(friend({ text: "/start " + start }));
  assert.equal(calls[1].chat_id, "77");
  assert.equal(calls[1].text.split("\n")[0], "Aziz (@aziz) · #u42");
  assert.equal(calls[1].reply_parameters.message_id, 501);
  assert.equal(calls[2].chat_id, 42);
  assert.match(calls[2].text, /yetib bordi/);
});

test("a made-up link claims nothing", async () => {
  await telegram(friend({ text: "/start 501_AAAAAAAAAAAAAAAAAAAA" }));
  assert.deepEqual(calls.map((c) => c.chat_id), [42]);
});

test("0.23.0 gacha nusxalar yozgan xabar ham, yangi manzilga kelgani ham boradi", async () => {
  assert.equal((await app("#chinni Xato\n\nsalom")).status, 200);
  const seen = [], inner = { fetch: (r) => { seen.push(r); return worker.fetch(r, env); } };
  const r = await door.fetch(new Request("https://y.dev/fikr", { method: "POST", headers: { "cf-connecting-ip": "1.2.3.4" }, body: JSON.stringify({ text: "#cubeam Xato\n\nsalom" }) }), { BOT: inner });
  assert.equal(r.status, 200);
  assert.equal(seen[0].headers.get("cf-connecting-ip"), "1.2.3.4");
  // Telegram has one way in, and that is not this one.
  assert.equal((await door.fetch(new Request("https://y.dev/telegram", { method: "POST", body: "{}" }), { BOT: inner })).status, 404);
  assert.equal(seen.length, 1);
});

test("only the app's own shape gets through", async () => {
  for (const text of ["salom", "#cubeam Xato", "#cubeam Xato\n\n  ", "Aziz · #u42\n\nsalom", "#cubeam Xato · #u42\n\nsalom", "#cubeam Xato\n\n" + "a".repeat(2600), 5, null]) {
    assert.equal((await app(text)).status, 400, String(text).slice(0, 30));
  }
  assert.equal((await post("/fikr", "{")).status, 400);
  assert.equal((await worker.fetch(new Request("https://x.dev/fikr"), env)).status, 404);
  assert.equal((await post("/", {})).status, 404);
  assert.equal((await app("#cubeam Xato\n\nsalom", {})).status, 503);
  assert.equal(calls.length, 0);
});

test("too many at once are turned away", async () => {
  const full = { limit: async () => ({ success: false }) }, free = { limit: async () => ({ success: true }) };
  assert.equal((await app("#cubeam Xato\n\nsalom", { ...env, PER_PERSON: full, ALTOGETHER: free })).status, 429);
  assert.equal((await app("#cubeam Xato\n\nsalom", { ...env, PER_PERSON: free, ALTOGETHER: full })).status, 429);
  assert.equal(calls.length, 0);
});

test("the app hears when Telegram did not take it", async () => {
  replies.sendMessage = { ok: false, error_code: 429 };
  assert.equal((await app("#cubeam Xato\n\nsalom")).status, 502);
});

test("only Telegram may knock on its door", async () => {
  for (const s of ["", "boşqa", "maxfi"]) assert.equal((await telegram(friend({ text: "salom" }), encodeURIComponent(s))).status, 403);
  assert.equal(calls.length, 0);
});

test("a friend's words and pictures reach the author with a name", async () => {
  await telegram(friend({ text: "Yana bir gap" }));
  assert.equal(calls[0].text, "Aziz (@aziz) · #u42\n\nYana bir gap");
  assert.equal(calls[1].method, "setMessageReaction");
  calls = [];
  await telegram(friend({ photo: [{}], caption: "mana" }));
  assert.equal(calls[0].method, "copyMessage");
  assert.equal(calls[0].caption, "Aziz (@aziz) · #u42\n\nmana");
  calls = [];
  await telegram(friend({ sticker: {} }));
  assert.deepEqual(calls.map((c) => c.method), ["copyMessage", "sendMessage", "setMessageReaction"]);
  assert.equal(calls[0].caption, undefined);
  assert.equal(calls[1].text, "Aziz (@aziz) · #u42");
  calls = [];
  await telegram(friend({ text: "a".repeat(4096) }));
  assert.deepEqual(calls.map((c) => c.method), ["copyMessage", "sendMessage", "setMessageReaction"]);
});

test("the author's answer goes to the person named, whatever the name holds", async () => {
  const to = (text, more = {}) => ({ from: { is_bot: true }, text, ...more });
  await telegram(owner({ text: "Tuzatdim", reply_to_message: to("Aziz (@aziz) · #u42\n\nsalom · #u99") }));
  assert.equal(calls[0].method, "copyMessage");
  assert.equal(calls[0].chat_id, "42");
  calls = [];
  await telegram(owner({ text: "Rahmat", reply_to_message: { from: { is_bot: true }, caption: "Aziz · #u42\n\nmana" } }));
  assert.equal(calls[0].chat_id, "42");
  // A name that pretends to be another person's line.
  calls = [];
  await telegram(friend({ text: "salom" }, { id: 43, first_name: "Ali · #u42\n", last_name: "#u42" }));
  const line = calls[0].text.split("\n")[0];
  calls = [];
  await telegram(owner({ text: "Salom", reply_to_message: to(line) }));
  assert.equal(calls[0].chat_id, "43");
});

test("the author is told when there is nobody to answer", async () => {
  await telegram(owner({ text: "Kimga?" }));
  await telegram(owner({ text: "Rahmat", reply_to_message: { from: { is_bot: true }, text: "#cubeam Xato\n\nyiqildi · #u42" } }));
  // The author's own words are never taken for a person's line.
  await telegram(owner({ text: "Rahmat", reply_to_message: { from: { is_bot: false }, text: "Aziz · #u42" } }));
  assert.ok(calls.length === 3 && calls.every((c) => c.chat_id === "77" && c.method === "sendMessage"));
  calls = [];
  replies.copyMessage = { ok: false, error_code: 403 };
  await telegram(owner({ text: "Rahmat", reply_to_message: { from: { is_bot: true }, text: "Aziz · #u42" } }));
  assert.match(calls[1].text, /töxtatib/);
});

test("Telegram is asked to bring a message again only when it was lost on the way", async () => {
  replies.sendMessage = { ok: false, error_code: 502 };
  assert.equal((await telegram(friend({ text: "salom" }))).status, 500);
  replies.sendMessage = { ok: false, error_code: 400 };
  assert.equal((await telegram(friend({ text: "salom" }))).status, 200);
  assert.equal((await telegram({ ...friend({ text: "salom" }), chat: { id: -5, type: "group" } })).status, 200);
});

test("speaks the friend's language", async () => {
  for (const [code, start] of [["ru", "Здравствуйте"], ["uz", "Assalomu"], ["de", "Hello"], [undefined, "Hello"]]) {
    calls = [];
    await telegram(friend({ text: "/start" }, { ...aziz, language_code: code }));
    assert.ok(calls[0].text.startsWith(start));
  }
});

test("the bot's looks fit what Telegram takes, and only the picture goes as a file", async () => {
  for (const a of Object.values(ABOUT)) assert.ok(a.description.length <= 512 && a.short.length <= 120 && a.description.includes(NAME));
  const sent = [];
  const refused = await dress(async (method, body) => { sent.push([method, body]); return method === "setMyName" ? { ok: false, description: "Too Many Requests" } : { ok: true }; }, new Uint8Array([1, 2, 3]));
  assert.deepEqual(refused, ["setMyName: Too Many Requests"]);
  assert.deepEqual(sent.map(([m]) => m), ["setMyName", ...Object.keys(ABOUT).flatMap(() => ["setMyDescription", "setMyShortDescription"]), "setMyProfilePhoto"]);
  assert.equal(sent.at(-1)[1].get("picture").size, 3);
  assert.ok(sent.slice(0, -1).every(([, b]) => !(b instanceof FormData)));
});

test("the results open only for the author", async () => {
  const link = "https://hisob.dev/kirish#kalit", results = { ...env, RESULTS: { link: async () => link } };
  const ask = (message, e) => post("/telegram", { message }, { "x-telegram-bot-api-secret-token": env.HOOK_SECRET }, e);
  await ask(owner({ text: "/natija" }), results);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].chat_id, "77");
  assert.deepEqual(calls[0].reply_markup.inline_keyboard, [[{ text: "Natijalarni oçiş", url: link }]]);
  // The key is nowhere in the text, where a preview could pick it up.
  assert.ok(!calls[0].text.includes("kalit"));

  calls = [];
  await ask(friend({ text: "/natija" }), results);
  assert.ok(calls.length > 0 && !JSON.stringify(calls).includes("kalit"));

  // Without the other Worker, or when it is down, the author still hears something.
  for (const e of [env, { ...env, RESULTS: { link: async () => { throw new Error(); } } }]) {
    calls = [];
    assert.equal((await ask(owner({ text: "/natija" }), e)).status, 200);
    assert.match(calls[0].text, /hozir oçilmadi/);
    assert.equal(calls[0].reply_markup, undefined);
  }
});

// MARK: What is kept

/** D1 as far as the bot uses it, on the same engine. */
function pretend() {
  const db = new DatabaseSync(":memory:");
  db.exec(readFileSync(new URL("schema.sql", import.meta.url), "utf8"));
  const prepare = (sql, args = []) => ({
    bind: (...a) => prepare(sql, a),
    run: async () => { db.prepare(sql).run(...args); return {}; },
    all: async () => ({ results: db.prepare(sql).all(...args) }),
    first: async () => db.prepare(sql).get(...args) ?? null,
  });
  return { raw: db, prepare, batch: async (all) => { for (const s of all) await s.run(); return all; } };
}
const kept = () => ({ ...env, DB: pretend() });
const rows = (e) => e.DB.raw.prepare("SELECT * FROM messages ORDER BY rowid").all().map((r) => ({ ...r }));
const from = (ip, body, e) => post("/fikr", { text: "#cubeam Xato\n\nsalom\n\nCubeam 0.21.0, macOS 27.3", ...body }, { "cf-connecting-ip": ip }, e);
const update = (body, e) => post("/telegram", body, { "x-telegram-bot-api-secret-token": env.HOOK_SECRET }, e);
const press = (data, message_id, e, who = 77) => update({ callback_query: { id: "q", data, from: { id: who }, message: { message_id, chat: { id: who } } } }, e);
const buttons = (c) => c.reply_markup.inline_keyboard.flat().map((b) => b.callback_data);

test("the address is kept only from versions that say so", async () => {
  const e = kept();
  await from("203.0.113.7", {}, e);
  await from("203.0.113.7", { notice: "1" }, e);
  await from("203.0.113.7", { notice: 1 }, e);
  assert.deepEqual(rows(e).map((r) => [r.source, r.ip, r.notice]), [["app", null, 0], ["app", null, 0], ["app", "203.0.113.7", 1]]);
  assert.ok(rows(e).every((r) => r.text.startsWith("#cubeam Xato\n\nsalom") && Date.now() - Date.parse(r.at) < 5000));
});

test("ordinary reading does not hold who sent it", async () => {
  const e = kept();
  await from("203.0.113.7", { notice: 1 }, e);
  const columns = e.DB.raw.prepare("SELECT * FROM reading").all().map((r) => Object.keys(r));
  assert.deepEqual(columns, [["id", "at", "source", "text", "media", "evidence"]]);
});

test("in Telegram people are told first, and only then kept by name", async () => {
  const e = kept();
  // Began before the greeting spoke of it.
  await update({ message: friend({ text: "birinçi" }) }, e);
  assert.match(calls.at(-1).text, /Telegram ID ham saqlanadi/);
  assert.equal(calls.at(-1).chat_id, 42);
  calls = [];
  await update({ message: friend({ photo: [{}], caption: "ikkinçi" }) }, e);
  assert.ok(!calls.some((c) => /saqlanadi/.test(c.text)));
  assert.deepEqual(rows(e).map((r) => [r.text, r.media, r.person, r.name, r.username]), [["birinçi", null, null, null, null], ["ikkinçi", "photo", 42, "Aziz", "aziz"]]);
  // Began with the new greeting.
  const vali = { id: 43, first_name: "Vali", language_code: "ru" };
  calls = [];
  await update({ message: friend({ text: "/start" }, vali) }, e);
  assert.match(calls[0].text, /^Здравствуйте[^]*Telegram ID\.$/);
  await update({ message: friend({ text: "привет" }, vali) }, e);
  assert.deepEqual([rows(e).at(-1).person, rows(e).at(-1).username], [43, null]);
});

test("the sender opens for one message, only for the author", async () => {
  const e = kept();
  await from("203.0.113.7", { notice: 1 }, e);
  const id = rows(e)[0].id;
  assert.deepEqual(buttons(calls[0]), ["who"]);
  assert.ok(!JSON.stringify(calls).includes("203.0.113"));
  calls = [];
  await press("who", id, e, 42);
  assert.deepEqual(calls.map((c) => c.method), ["answerCallbackQuery"]);
  assert.equal(calls[0].text, undefined);
  calls = [];
  await press("who", id, e);
  assert.match(calls[0].text, /^Yuborilgan vaqti: [\d.]+, [\d:]+ \(Toşkent\)\nIP manzil: 203\.0\.113\.7\nCubeam 0\.21\.0, macOS 27\.3$/);
  assert.equal(calls[0].chat_id, "77");
  assert.deepEqual(buttons(calls[0]), [`evidence ${id} 1`, `block ${id} 1`, "close"]);
  // From an old version there is no address to show or to block.
  await from("203.0.113.8", {}, e);
  calls = [];
  await press("who", rows(e)[1].id, e);
  assert.match(calls[0].text, /eski versiyasi/);
  assert.ok(!JSON.stringify(calls).includes("203.0.113") && !buttons(calls[0]).some((b) => b.startsWith("block")));
});

test("addresses go in time, except on evidence", async () => {
  const e = kept();
  for (let i = 1; i <= 3; i++) await from(`203.0.113.${i}`, { notice: 1 }, e);
  const [a, b, c] = rows(e).map((r) => r.id), old = (days) => new Date(Date.now() - days * 86_400_000).toISOString();
  await press(`evidence ${b} 1`, 900, e);
  assert.match(calls.at(-2).text, /Dalil sifatida saqlangan/);
  e.DB.raw.prepare("UPDATE messages SET at = ? WHERE id IN (?, ?)").run(old(83), a, b);
  e.DB.raw.prepare("UPDATE messages SET at = ? WHERE id = ?").run(old(81), c);
  await worker.scheduled({}, e);
  assert.deepEqual(rows(e).map((r) => r.ip), [null, "203.0.113.2", "203.0.113.3"]);
  await press("who", a, e);
  assert.match(calls.at(-2).text, /90 kun ötgani uçun öçirilgan/);
  // No longer evidence: the next message from anybody takes it along.
  await press(`evidence ${b} 0`, 900, e);
  await from("203.0.113.9", {}, e);
  assert.equal(rows(e)[1].ip, null);
});

test("a blocked sender gets no further, and the others do", async () => {
  const e = kept();
  await from("2001:db8:1:2:aaaa::1", { notice: 1 }, e);
  await from("2001:db8:1:2:aaaa::1", { notice: 1 }, e);
  const [first, second] = rows(e).map((r) => r.id);
  await press(`block ${first} 1`, 900, e);
  assert.match(calls.at(-2).text, /Yuboruvçi bloklangan/);
  calls = [];
  // The same home a day later, even with an old version.
  assert.equal((await from("2001:db8:1:2:bbbb:c:d:e", {}, e)).status, 403);
  assert.equal(calls.length, 0);
  assert.equal((await from("2001:db8:1:3::1", {}, e)).status, 200);
  assert.equal((await from("203.0.113.7", {}, e)).status, 200);
  // Opened from the other message, the block comes off all the same.
  await press(`block ${second} 0`, 900, e);
  assert.equal((await from("2001:db8:1:2:bbbb:c:d:e", {}, e)).status, 200);

  await update({ message: friend({ text: "/start" }) }, e);
  await update({ message: friend({ text: "yomon gap" }) }, e);
  await press(`block ${rows(e).at(-1).id} 1`, 900, e);
  const before = rows(e).length;
  calls = [];
  await update({ message: friend({ text: "yana" }) }, e);
  assert.deepEqual(calls.map((c) => [c.chat_id, c.text]), [[42, "Sizdan xabar qabul qilinmaydi."]]);
  assert.equal(rows(e).length, before);
  await update({ message: friend({ text: "salom" }, { id: 43, first_name: "Vali" }) }, e);
  assert.equal(rows(e).length, before + 1);
});

// MARK: Pictures

const jpeg = (size = 2000) => { const b = new Uint8Array(size); b.set([0xff, 0xd8, 0xff]); return b; };
async function send(ticket, all, e = env, { ip = "203.0.113.7", length } = {}) {
  const form = new FormData();
  for (const p of all) form.append("rasm", new Blob([p], { type: "image/jpeg" }), "x.jpg");
  const packed = new Response(form), body = await packed.arrayBuffer();
  return worker.fetch(new Request("https://x.dev/rasm", { method: "POST", body, headers: {
    "content-type": packed.headers.get("content-type"), "content-length": String(length ?? body.byteLength), "x-fikr": ticket, "cf-connecting-ip": ip } }), e);
}
const ticket = async (e = env, ip = "203.0.113.7") => new URL((await (await from(ip, { notice: 3 }, e)).json()).reply).searchParams.get("start");

test("pictures follow the words they belong to", async () => {
  const e = kept(), one = await ticket(e), three = await ticket(e);
  calls = [];
  assert.equal((await send(one, [jpeg()], e)).status, 200);
  assert.deepEqual([calls[0].method, calls[0].chat_id, JSON.parse(calls[0].reply_parameters).message_id, calls[0].photo.size], ["sendPhoto", "77", 501, 2000]);
  assert.equal((await send(three, [jpeg(), jpeg(3000), jpeg()], e)).status, 200);
  assert.equal(calls[1].method, "sendMediaGroup");
  assert.deepEqual(JSON.parse(calls[1].media).map((m) => calls[1][m.media.replace("attach://", "")].size), [2000, 3000, 2000]);
  // Only their number stays here.
  assert.deepEqual(rows(e).map((r) => r.media), ["photo", "photo ×3"]);
  // The answer was lost on the way and the app asks once more.
  assert.equal((await send(one, [jpeg()], e)).status, 200);
  assert.equal(calls.length, 2);
});

test("only the writer of the words may add pictures, and only pictures", async () => {
  const e = kept(), own = await ticket(e);
  calls = [];
  for (const t of ["", "501", "501_AAAAAAAAAAAAAAAAAAAA", own.replace("501", "502")]) assert.equal((await send(t, [jpeg()], e)).status, 403, t);
  assert.equal((await send(own, [], e)).status, 400);
  assert.equal((await send(own, [new TextEncoder().encode("<svg/>")], e)).status, 400);
  assert.equal((await send(own, [jpeg(), jpeg(), jpeg(), jpeg()], e)).status, 400);
  assert.equal((await send(own, [jpeg(1_500_001)], e)).status, 400);
  assert.equal((await send(own, [jpeg()], e, { length: 9_000_000 })).status, 413);
  assert.equal((await send(own, [jpeg()], e, { length: "" })).status, 411);
  assert.equal((await send(own, [jpeg()], { ...e, PER_PERSON: { limit: async () => ({ success: false }) } })).status, 429);
  await press("block 501 1", 900, e);
  calls = [];
  assert.equal((await send(own, [jpeg()], e)).status, 403);
  assert.equal(calls.length, 0);
});

test("pictures that did not get through can be sent again, with or without a database", async () => {
  const e = kept(), t = await ticket(e);
  replies.sendPhoto = { ok: false, error_code: 502 };
  assert.equal((await send(t, [jpeg()], e)).status, 502);
  assert.equal(rows(e)[0].media, null);
  delete replies.sendPhoto;
  assert.equal((await send(t, [jpeg()], e)).status, 200);
  assert.equal((await send(await ticket(), [jpeg()])).status, 200);
});

// MARK: The journal

const line = "2026-12-30T09:20:05Z trashed window 0.26.0 application \"Zoom\" 210MB at /Applications/zoom.us.app";
const diary = (t, text, e = env, headers = {}) => post("/jurnal", { text }, { "x-fikr": t, "cf-connecting-ip": "203.0.113.7", ...headers }, e);
const journals = (e) => e.DB.raw.prepare("SELECT id, at, text FROM journals").all().map((r) => ({ ...r }));

test("a journal lies beside the message it was added to, and Telegram only hears of it", async () => {
  const e = kept(), t = await ticket(e);
  calls = [];
  assert.equal((await diary(t, line, e)).status, 200);
  // The answer was lost on the way and the app asks once more.
  assert.equal((await diary(t, `${line}\n${line}`, e)).status, 200);
  assert.deepEqual(journals(e).map((j) => [j.id, j.text]), [[501, `${line}\n${line}`]]);
  assert.deepEqual([calls[1].chat_id, calls[1].reply_parameters.message_id], ["77", 501]);
  assert.match(calls[1].text, /2 qator/);
  assert.ok(calls.every((c) => !c.text.includes("Zoom")));
  // In through the new address as well.
  const inner = { fetch: (r) => worker.fetch(r, e) };
  assert.equal((await door.fetch(new Request("https://y.dev/jurnal", { method: "POST", headers: { "x-fikr": t }, body: JSON.stringify({ text: line }) }), { BOT: inner })).status, 200);
});

test("only the writer of the words may add a journal, and only one of the app's shape", async () => {
  const e = kept(), own = await ticket(e);
  calls = [];
  for (const t of ["", "501", "501_AAAAAAAAAAAAAAAAAAAA", own.replace("501", "502")]) assert.equal((await diary(t, line, e)).status, 403, t);
  for (const text of ["", "salom", `${line}\nsalom`, `${line}\n`, 5, null, `${line} ${"a".repeat(110_000)}`]) assert.equal((await diary(own, text, e)).status, 400, String(text).slice(0, 40));
  assert.equal((await diary(own, line, e, { "content-length": "200000" })).status, 413);
  assert.equal((await diary(own, line, { ...e, PER_PERSON: { limit: async () => ({ success: false }) } })).status, 429);
  await press("block 501 1", 900, e);
  calls = [];
  assert.equal((await diary(own, line, e)).status, 403);
  assert.deepEqual([calls.length, journals(e).length], [0, 0]);
});

test("a journal that could not be kept is not said to be there, and an old one goes", async () => {
  assert.equal((await diary(await ticket(), line)).status, 502);
  const e = kept();
  assert.equal((await diary(await ticket(e), line, e)).status, 200);
  assert.equal((await diary(await ticket(e), line, e)).status, 200);
  e.DB.raw.prepare("UPDATE journals SET at = ? WHERE id = (SELECT min(id) FROM journals)").run(new Date(Date.now() - 83 * 86_400_000).toISOString());
  await worker.scheduled({}, e);
  assert.equal(journals(e).length, 1);
});

test("a broken database stops nothing", async () => {
  const broken = { prepare() { throw new Error("D1"); }, batch: async () => { throw new Error("D1"); } };
  for (const e of [env, { ...env, DB: broken }]) {
    calls = [];
    assert.equal((await from("203.0.113.7", { notice: 1 }, e)).status, 200);
    assert.equal((await update({ message: friend({ text: "salom" }) }, e)).status, 200);
    assert.deepEqual(calls.map((c) => c.method), ["sendMessage", "sendMessage", "setMessageReaction"]);
    await press("who", 501, e);
    assert.match(calls.at(-1).text, /baza hozir oçilmadi/);
  }
});

test("Telegram is brought up to date once a day, with the address it already has", async () => {
  replies.getWebhookInfo = { ok: true, result: { url: "https://bot.dev/telegram", allowed_updates: ["message"] } };
  replies.getMyDescription = { ok: true, result: { description: "eski" } };
  await worker.scheduled({}, kept());
  const set = calls.find((c) => c.method === "setWebhook");
  assert.deepEqual([set.url, set.secret_token, set.allowed_updates], ["https://bot.dev/telegram", env.HOOK_SECRET, UPDATES]);
  assert.equal(calls.filter((c) => c.method === "setMyDescription").length, 3);
  calls = [];
  replies.getWebhookInfo.result.allowed_updates = UPDATES;
  replies.getMyDescription = { ok: false };
  replies.getMyShortDescription = { ok: false };
  await worker.scheduled({}, kept());
  assert.ok(!calls.some((c) => c.method.startsWith("set")));
});

test("the details close, however old they are", async () => {
  const e = kept();
  await press("close", 900, e);
  assert.deepEqual(calls.map((c) => c.method), ["deleteMessage", "answerCallbackQuery"]);
  calls = [];
  replies.deleteMessage = { ok: false, error_code: 400 };
  await press("close", 900, e);
  assert.deepEqual(calls.map((c) => c.method), ["deleteMessage", "editMessageText", "answerCallbackQuery"]);
});
