// Carries feedback from the app to its author in Telegram, and the author's answers back. Runs on Cloudflare Workers.
// A copy of what people write goes into a closed database (`schema.sql`), so that it can be read and summed up later: `read.mjs`. Nothing anybody writes is logged.
// Who sent it is kept only for threats and insults, and only from people who were told so: the author opens it for one message at a time, with the button under it.
// The database is never in the way: when it is down, messages still go through. Who to answer is read from the message being answered.
// Secrets: BOT_TOKEN, BOT_NAME, OWNER (the author's chat) and HOOK_SECRET. `setup.mjs` puts them in.
import { ABOUT, UPDATES } from "./profile.mjs";

const MOST = 2600; // the app's own limit and the lines it adds
const FIRST_LINE = /^#(?:cubeam|chinni) [^\n#·]{1,40}$/; // versions up to 0.23.0 write the second one
const PERSON = / · #u(\d{1,16})$/;
const JOURNAL_BYTES = 110_000; // the app sends no more than 100 000
const PICTURES = 3;
const PICTURE_BYTES = 1_500_000; // the app makes them no bigger
const CAPTIONED = ["photo", "video", "animation", "document", "audio", "voice"];
const MEDIA = [...CAPTIONED, "video_note", "sticker", "location", "contact"];
/** An address and a journal go after 90 days. The database can be wound back for 7 of them, so they are taken out before that. */
const ADDRESS_DAYS = 82;
const WHO = { reply_markup: { inline_keyboard: [[{ text: "Yuboruvçi", callback_data: "who" }]] } };

export default {
  async fetch(request, env) {
    if (!env.BOT_TOKEN || !env.OWNER || !env.HOOK_SECRET) return say(503);
    const path = new URL(request.url).pathname;
    if (request.method !== "POST") return say(404);
    if (path === "/fikr") return fromApp(request, env);
    if (path === "/rasm") return pictures(request, env);
    if (path === "/jurnal") return journal(request, env);
    if (path === "/telegram") return fromTelegram(request, env);
    return say(404);
  },
  /** Once a day. */
  async scheduled(_, env) { await upkeep(env); },
};

// MARK: From the app

async function fromApp(request, env) {
  if (Number(request.headers.get("content-length") ?? 0) > 20_000) return say(413);
  const address = request.headers.get("cf-connecting-ip");
  if (await isTooOften(address, env)) return say(429);
  let text, notice;
  try { ({ text, notice } = await request.json()); } catch { return say(400); }
  if (typeof text !== "string" || text.length > MOST) return say(400);
  text = text.trim();
  // The first line is where the author's answers look for a person, so nobody else may write it freely.
  const [first, ...rest] = text.split("\n");
  if (!FIRST_LINE.test(first) || !rest.join("").trim()) return say(400);

  if (await isBarred(env, { ip: address })) return say(403);
  const sent = await call(env, "sendMessage", { chat_id: env.OWNER, text, link_preview_options: { is_disabled: true }, ...WHO });
  if (!sent.ok) return say(502);
  const id = sent.result.message_id;
  // Versions before 0.21 did not say that the address is kept, so from them it is not.
  const isTold = Number.isInteger(notice) && notice >= 1;
  await keep(env, { id, source: "app", text, notice: isTold, ...(isTold && { ip: address }) });
  return Response.json({ reply: `https://t.me/${env.BOT_NAME}?start=${id}_${await seal(env, id)}` });
}

/** Counted by Cloudflare for a minute and then forgotten. */
async function isTooOften(address, env) {
  for (const [limit, key] of [[env.PER_PERSON, address ?? "?"], [env.ALTOGETHER, "all"]]) {
    if (limit && !(await limit.limit({ key })).success) return true;
  }
  return false;
}

/**
 * The pictures of a message that is already there, as an answer to it. They come after the words and apart from them: whatever happens here, the words have arrived.
 * They go on to Telegram and are kept nowhere else. The database only learns how many there were.
 */
async function pictures(request, env) {
  // Every picture needs a length that can be believed, or the whole of it would have to be read first.
  const length = Number(request.headers.get("content-length") ?? 0);
  if (!(length > 0)) return say(411);
  if (length > PICTURES * PICTURE_BYTES + 5_000) return say(413);
  const { id, no } = await belongsTo(request, env);
  if (no) return no;
  // An answer that was lost on the way back brings the same pictures again.
  if ((await ask(env, (db) => db.prepare("SELECT media FROM messages WHERE id = ?").bind(Number(id)).first()))?.media) return say(200);

  let all;
  try { all = (await request.formData()).getAll("rasm"); } catch { return say(400); }
  if (all.length < 1 || all.length > PICTURES || !(await Promise.all(all.map(isPicture))).every(Boolean)) return say(400);
  const form = new FormData();
  form.set("chat_id", String(env.OWNER));
  form.set("reply_parameters", JSON.stringify({ message_id: Number(id), allow_sending_without_reply: true }));
  if (all.length > 1) form.set("media", JSON.stringify(all.map((_, i) => ({ type: "photo", media: `attach://rasm${i}` }))));
  all.forEach((p, i) => form.set(all.length > 1 ? `rasm${i}` : "photo", p, `${i + 1}.jpg`));
  const sent = await call(env, all.length > 1 ? "sendMediaGroup" : "sendPhoto", form);
  if (!sent.ok) return say(502);
  await ask(env, (db) => db.prepare("UPDATE messages SET media = ? WHERE id = ?").bind(all.length > 1 ? `photo ×${all.length}` : "photo", Number(id)).run());
  return say(200);
}

/** Which message something is sent after. Whoever holds the link that the app was given wrote that message. */
async function belongsTo(request, env) {
  const [, id, mark] = /^(\d{1,16})_([\w-]+)$/.exec(request.headers.get("x-fikr") ?? "") ?? [];
  if (!id || !(await same(mark, await seal(env, id)))) return { no: say(403) };
  const address = request.headers.get("cf-connecting-ip");
  if (await isTooOften(address, env)) return { no: say(429) };
  if (await isBarred(env, { ip: address })) return { no: say(403) };
  return { id };
}

/**
 * What Cubeam has done on that Mac, when the person has added it to their message. The names in it were hidden before it was sent (`JournalText.swift`).
 * It lies in the closed database only, for as long as an address does, and Telegram learns no more than that it is there.
 */
async function journal(request, env) {
  if (Number(request.headers.get("content-length") ?? 0) > JOURNAL_BYTES + 20_000) return say(413);
  const { id, no } = await belongsTo(request, env);
  if (no) return no;
  let text;
  try { ({ text } = await request.json()); } catch { return say(400); }
  // Every line begins with its time. Anything else is not from the app.
  if (typeof text !== "string" || !text || bytes(text).length > JOURNAL_BYTES || !text.split("\n").every((l) => /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ [a-z]/.test(l))) return say(400);
  const isKept = await ask(env, (db) => db.prepare("INSERT OR REPLACE INTO journals (id, at, text) VALUES (?, ?, ?)").bind(Number(id), new Date().toISOString(), text).run());
  // Unlike a message it is nowhere else, so the app has to know.
  if (!isKept) return say(502);
  await call(env, "sendMessage", { chat_id: env.OWNER, text: `Işlar jurnali qöşildi, ${text.split("\n").length} qator. Bazada saqlanadi.`, reply_parameters: { message_id: Number(id), allow_sending_without_reply: true } });
  return say(200);
}

/** By its first letters, whatever it says about itself. */
async function isPicture(p) {
  if (typeof p === "string" || p.size > PICTURE_BYTES) return false;
  const [a, b, c] = new Uint8Array(await p.slice(0, 3).arrayBuffer());
  return a === 0xff && b === 0xd8 && c === 0xff;
}

// MARK: From Telegram

async function fromTelegram(request, env) {
  if (!(await same(request.headers.get("x-telegram-bot-api-secret-token") ?? "", env.HOOK_SECRET))) return say(403);
  const { message: m, callback_query: press } = await request.json();
  if (press) { await pressed(press, env); return say(200); }
  if (!m || m.chat?.type !== "private" || !m.from) return say(200);
  const done = String(m.chat.id) === String(env.OWNER) ? await answer(m, env) : await pass(m, env);
  // Telegram brings the message again after an error on the way.
  return say(done ? 200 : 500);
}

/** A friend's message goes to the author, with a line that says who wrote it. */
async function pass(m, env) {
  const t = words(m.from.language_code), header = `${name(m.from)} · #u${m.from.id}`;
  const { id: person, username } = m.from;
  if (await isBarred(env, { person })) { await call(env, "sendMessage", { chat_id: m.chat.id, text: t.barred }); return true; }
  const start = /^\/start(?:\s+(\d+)_([\w-]+))?/.exec(m.text ?? "");
  if (start) {
    const [, id, mark] = start;
    // Whoever holds the link the app was given wrote that feedback.
    const isAuthor = id && (await same(mark, await seal(env, id)));
    if (isAuthor) {
      const told = await call(env, "sendMessage", {
        chat_id: env.OWNER, text: `${header}\n\nŞu fikrni yozgan odam. Javob beriş uçun şu xabarga javob yozing.`,
        reply_parameters: { message_id: Number(id), allow_sending_without_reply: true },
      });
      if (lost(told)) return false;
    }
    const greeted = await call(env, "sendMessage", { chat_id: m.chat.id, text: `${isAuthor ? t.linked : t.hello}\n\n${t.notice}` });
    if (greeted.ok) await ask(env, (db) => db.prepare("INSERT OR IGNORE INTO told VALUES (?)").bind(person).run());
    return true;
  }

  let sent;
  const caption = m.caption ? `${header}\n\n${m.caption}` : header;
  if (m.text && header.length + m.text.length < 4000) {
    sent = await call(env, "sendMessage", { chat_id: env.OWNER, text: `${header}\n\n${m.text}`, link_preview_options: { is_disabled: true }, ...WHO });
  } else {
    const fits = CAPTIONED.some((k) => m[k]) && caption.length <= 1000;
    sent = await call(env, "copyMessage", { chat_id: env.OWNER, from_chat_id: m.chat.id, message_id: m.message_id, ...(fits && { caption, ...WHO }) });
    // A sticker has no room for a name, so the name follows it.
    if (sent.ok && !fits) {
      sent = await call(env, "sendMessage", { chat_id: env.OWNER, text: header, reply_parameters: { message_id: sent.result.message_id, allow_sending_without_reply: true }, ...WHO });
    }
  }
  if (lost(sent)) return false;
  if (!sent.ok) { await call(env, "sendMessage", { chat_id: m.chat.id, text: t.failed }); return true; }
  // Whoever began before the greeting spoke of it is told now, and only the next message is kept with a name.
  const isTold = !!(await ask(env, (db) => db.prepare("SELECT 1 AS yes FROM told WHERE person = ?").bind(person).first()));
  const isKept = await keep(env, { id: sent.result.message_id, source: "telegram", text: m.text ?? m.caption ?? "", media: MEDIA.find((k) => m[k]), notice: isTold, ...(isTold && { person, name: name({ ...m.from, username: "" }), username }) });
  await thumb(m, env);
  if (isKept && !isTold && (await call(env, "sendMessage", { chat_id: m.chat.id, text: t.notice })).ok) await ask(env, (db) => db.prepare("INSERT OR IGNORE INTO told VALUES (?)").bind(person).run());
  return true;
}

/** The author's answer goes to the person named in the message that is being answered. */
async function answer(m, env) {
  const tell = (text) => call(env, "sendMessage", { chat_id: env.OWNER, text, reply_parameters: { message_id: m.message_id, allow_sending_without_reply: true } });
  if (m.text?.startsWith("/start")) { await tell("Hammasi tayyor. Fikrlar şu yerga keladi. Javob beriş uçun odamning xabariga javob yozing."); return true; }
  // Only this chat gets a way in to the results: `share/worker.js` makes it, good for ten minutes and one visit.
  if (/^\/natija(?:@\w+)?$/.test(m.text?.trim() ?? "")) {
    const link = await env.RESULTS?.link().catch(() => null);
    await call(env, "sendMessage", {
      chat_id: env.OWNER, text: link ? "Havola 10 daqiqa va bir marta işlaydi." : "Natijalar hozir oçilmadi. Keyinroq qayta urinib köring.",
      ...(link && { reply_markup: { inline_keyboard: [[{ text: "Natijalarni oçiş", url: link }]] } }),
    });
    return true;
  }
  const to = m.reply_to_message;
  if (!to) { await tell("Kimga javob berişni bilişim uçun uning xabariga javob qilib yozing."); return true; }
  const person = to.from?.is_bot && PERSON.exec((to.text ?? to.caption ?? "").split("\n")[0])?.[1];
  if (!person) { await tell("Bu xabarni yozgan odam Telegramda körinmagan. U Cubeamʼda «Telegramda davom etiş» tugmasini bossa, şu yerda çiqadi va javob bera olasiz."); return true; }
  const sent = await call(env, "copyMessage", { chat_id: person, from_chat_id: m.chat.id, message_id: m.message_id });
  if (lost(sent)) return false;
  if (sent.ok) await thumb(m, env); else await tell(sent.error_code === 403 ? "Yetib bormadi: bu odam botni töxtatib qöygan." : "Yetib bormadi. Boşqa körinişda yuborib köring.");
  return true;
}

// MARK: What is kept

/** Runs `work` on the database. Whatever goes wrong there gives null and stops nothing. */
async function ask(env, work) {
  try { return env.DB ? await work(env.DB) : null; } catch { return null; }
}

const forget = (db) => db.prepare("UPDATE messages SET ip = NULL WHERE ip IS NOT NULL AND evidence = 0 AND at < ?").bind(new Date(Date.now() - ADDRESS_DAYS * 86_400_000).toISOString());

const keep = async (env, m) => !!(await ask(env, (db) => db.batch([
  db.prepare("INSERT INTO messages (id, at, source, text, media, notice, ip, person, name, username) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)")
    .bind(m.id, new Date().toISOString(), m.source, m.text, m.media ?? null, m.notice ? 1 : 0, m.ip ?? null, m.person ?? null, m.name ?? null, m.username ?? null),
  forget(db),
])));

/** The messages for which this sender was blocked. */
async function bars(env, { ip, person }) {
  const all = (await ask(env, (db) => db.prepare("SELECT id, ip, person FROM messages WHERE blocked = 1").all()))?.results ?? [];
  return all.filter((b) => (person && b.person === person) || (ip && b.ip && home(b.ip) === home(ip)));
}
const isBarred = async (env, sender) => (await bars(env, sender)).length > 0;

/** With IPv6 a Mac takes a new address every day, and only the first half stays. */
function home(ip) {
  if (!ip.includes(":")) return ip;
  const [head, tail] = ip.split("::").map((half) => half.split(":").filter(Boolean));
  return (tail ? [...head, ...Array(Math.max(0, 8 - head.length - tail.length)).fill("0"), ...tail] : head).slice(0, 4).join(":");
}

/** A button under a message in the author's chat: who sent it, evidence, block. */
async function pressed(q, env) {
  const chat_id = env.OWNER, message_id = q.message?.message_id;
  const done = (text) => call(env, "answerCallbackQuery", { callback_query_id: q.id, ...(text && { text, show_alert: true }) });
  if (![q.from?.id, q.message?.chat?.id].every((id) => String(id) === String(env.OWNER))) return done();
  const [what, number, on] = (q.data ?? "").split(" "), id = what === "who" ? message_id : Number(number);
  if (what === "close") {
    // Telegram lets a bot take back only what is younger than two days.
    if (!(await call(env, "deleteMessage", { chat_id, message_id })).ok) await call(env, "editMessageText", { chat_id, message_id, text: "Yopildi." });
    return done();
  }
  const find = () => ask(env, (db) => db.prepare("SELECT * FROM messages WHERE id = ?").bind(id).first());
  let m = await find();
  if (!m) return done("Bu xabar bazada topilmadi yoki baza hozir oçilmadi.");
  if (what === "evidence" || what === "block") {
    const ids = what === "block" && on === "0" ? (await bars(env, m)).map((b) => b.id) : [id];
    const column = what === "block" ? "blocked" : "evidence";
    const changed = await ask(env, (db) => db.batch(ids.map((i) => db.prepare(`UPDATE messages SET ${column} = ? WHERE id = ?`).bind(on === "1" ? 1 : 0, i))));
    m = changed && (await find());
    if (!m) return done("Baza hozir oçilmadi. Keyinroq qayta urinib köring.");
  }
  const card = sender(m, await isBarred(env, m));
  if (what === "who") await call(env, "sendMessage", { chat_id, ...card, reply_parameters: { message_id, allow_sending_without_reply: true } });
  else await call(env, "editMessageText", { chat_id, message_id, ...card });
  return done();
}

function sender(m, isBarred) {
  const at = new Intl.DateTimeFormat("ru", { dateStyle: "short", timeStyle: "medium", timeZone: "Asia/Tashkent" }).format(new Date(m.at));
  const lines = [`Yuborilgan vaqti: ${at} (Toşkent)`];
  if (m.source === "app") {
    lines.push(`IP manzil: ${m.ip ?? (m.notice ? "90 kun ötgani uçun öçirilgan" : "saqlanmagan, Cubeamʼning eski versiyasi")}`);
    // From the lines about the Mac, which the sender may have left out.
    const version = /^Cubeam [\d.]+, macOS [\d.]+$/m.exec(m.text)?.[0];
    if (version) lines.push(version);
  } else if (m.person) lines.push(`Ismi: ${m.name}`, `Username: ${m.username ? "@" + m.username : "yöq"}`, `Telegram ID: ${m.person}`);
  else lines.push("Ismi va Telegram ID saqlanmagan: yuboruvçi bu haqda hali ogohlantirilmagan edi.");
  if (m.evidence) lines.push("Dalil sifatida saqlangan");
  if (isBarred) lines.push("Yuboruvçi bloklangan");
  const button = (text, callback_data) => [{ text, callback_data }];
  return {
    text: lines.join("\n"),
    reply_markup: { inline_keyboard: [
      m.evidence ? button("Dalil belgisini oliş", `evidence ${m.id} 0`) : button("Dalil sifatida saqlaş", `evidence ${m.id} 1`),
      ...(isBarred ? [button("Blokdan çiqariş", `block ${m.id} 0`)] : m.ip || m.person ? [button("Yuboruvçini bloklaş", `block ${m.id} 1`)] : []),
      button("Yopiş", "close"),
    ] },
  };
}

/** Old addresses go. What Telegram knows about the bot follows this code, so that nobody has to type the bot's key again for it. */
async function upkeep(env) {
  const forgot = await ask(env, (db) => forget(db).run());
  await ask(env, (db) => db.prepare("DELETE FROM journals WHERE at < ?").bind(new Date(Date.now() - ADDRESS_DAYS * 86_400_000).toISOString()).run());
  const hook = await call(env, "getWebhookInfo", {}), changed = [];
  if (hook.ok && hook.result.url && !UPDATES.every((u) => hook.result.allowed_updates?.includes(u))) {
    const set = await call(env, "setWebhook", { url: hook.result.url, secret_token: env.HOOK_SECRET, allowed_updates: UPDATES });
    changed.push(`webhook ${set.ok}`);
  }
  for (const [language_code, a] of Object.entries(ABOUT)) {
    for (const [method, key, text] of [["Description", "description", a.description], ["ShortDescription", "short_description", a.short]]) {
      const now = await call(env, `getMy${method}`, { language_code });
      if (now.ok && now.result[key] !== text) changed.push(`${key} ${language_code} ${(await call(env, `setMy${method}`, { [key]: text, language_code })).ok}`);
    }
  }
  // Seen only by whoever is watching at that moment (`wrangler tail`), and about nobody.
  console.log(JSON.stringify({ database: !!forgot, updates: hook.result?.allowed_updates, changed }));
}

// MARK: Small things

const WORDS = {
  uz: {
    hello: "Assalomu alaykum! Cubeam haqida fikringiz, savolingiz yoki ekran rasmi bölsa, şu yerga yuboring.",
    linked: "Assalomu alaykum! Fikringiz yetib bordi. Javob şu yerga keladi. Qöşimça gapingiz yoki ekran rasmi bölsa, yuboravering.",
    failed: "Bu xabarni yetkazib bölmadi. Matn yoki rasm qilib yuborib köring.",
    notice: "Xabarlar saqlanadi va Cubeamʼni yaxşilaş uçun örganiladi. Xavfsizlik uçun yuborilgan vaqt, ismingiz, username va Telegram ID ham saqlanadi.",
    barred: "Sizdan xabar qabul qilinmaydi.",
  },
  ru: {
    hello: "Здравствуйте! Если есть мысли или вопросы о Cubeam либо снимок экрана, отправьте их сюда.",
    linked: "Здравствуйте! Ваш отзыв дошёл. Ответ придёт сюда. Если хотите что-то добавить или показать снимок экрана, отправляйте.",
    failed: "Не получилось передать это сообщение. Попробуйте отправить текстом или картинкой.",
    notice: "Сообщения сохраняются и изучаются, чтобы улучшать Cubeam. В целях безопасности сохраняются также время отправки, ваше имя, username и Telegram ID.",
    barred: "Сообщения от вас не принимаются.",
  },
  en: {
    hello: "Hello! If you have thoughts or questions about Cubeam, or a screenshot, send them here.",
    linked: "Hello! Your feedback has arrived. The answer will come here. If you want to add something or show a screenshot, go ahead.",
    failed: "This message could not be passed on. Try sending it as text or a picture.",
    notice: "Messages are kept and studied to improve Cubeam. For safety, the time, your name, username and Telegram ID are kept too.",
    barred: "Messages from you are not accepted.",
  },
};
const words = (code) => WORDS[(code ?? "").slice(0, 2)] ?? WORDS.en;

/** The name as the person wrote it, without the signs that the line around it is read by. */
function name(from) {
  const full = [from.first_name, from.last_name].filter(Boolean).join(" ").replace(/[\s#·]+/g, " ").trim().slice(0, 60) || "?";
  return from.username ? `${full} (@${from.username})` : full;
}

const thumb = (m, env) => call(env, "setMessageReaction", { chat_id: m.chat.id, message_id: m.message_id, reaction: [{ type: "emoji", emoji: "👍" }] });

async function call(env, method, body) {
  try {
    const isForm = body instanceof FormData;
    const r = await fetch(`${env.TELEGRAM ?? "https://api.telegram.org"}/bot${env.BOT_TOKEN}/${method}`, {
      method: "POST", ...(!isForm && { headers: { "content-type": "application/json" } }), body: isForm ? body : JSON.stringify(body),
    });
    return await r.json();
  } catch { return { ok: false, error_code: 0 }; }
}
/** Worth another try, unlike a refusal. */
const lost = (r) => !r.ok && (r.error_code === 0 || r.error_code === 429 || r.error_code >= 500);

const bytes = (s) => new TextEncoder().encode(s);
async function sign(key, text) {
  const k = await crypto.subtle.importKey("raw", bytes(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return new Uint8Array(await crypto.subtle.sign("HMAC", k, bytes(text)));
}
/** Proves that a link came from here, so that nobody can claim a message by guessing its number. */
async function seal(env, id) {
  return btoa(String.fromCharCode(...(await sign(env.HOOK_SECRET, `fikr ${id}`)).slice(0, 15))).replaceAll("+", "-").replaceAll("/", "_");
}
/** Takes equally long whether the first letter differs or the last. */
async function same(a, b) {
  const [x, y] = await Promise.all([sign("same", a), sign("same", b)]);
  return x.reduce((d, v, i) => d | (v ^ y[i]), 0) === 0;
}
const say = (status) => new Response(null, { status });
