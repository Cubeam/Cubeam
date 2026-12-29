// What may come in. The app keeps the same rules before anything leaves the Mac (`CubeamCore/Share`); here they are looked at once more,
// because anybody can write to this address. Nothing but these shapes is ever stored, and names of apps come from the public list only.
import known from "./known.json" with { type: "json" };

/** The terms people have agreed to, as numbered in Sharing.swift. An old number stays: a packet of those days may still be on its way. */
export const TERMS = [1];
export const MOST = 1000, HEAVIEST = 200_000;

// The same letters stand in PublicApps.swift, and a test there compares them.
export const WORDS = "agent agents app apps backup backups beta bin browser build builds cache caches canary cli client code common component components config configs container containers content cookies core crash crashes crashpad crashreporter daemon data database databases db debug default desktop dev diagnostics download downloads electron engine extension extensions files framework frameworks gpu group helper helpers host icons ide images index insiders install installer internal jobs kit language launcher library local log logs mac macos main media metrics model models module modules native nightly node os osx package packages plugin plugins preferences prefs preview process prod production profile profiles release renderer reporter resource resources runtime runtimes sandbox server service services session sessions settings setup shared shipit state storage store support sync telemetry temp test theme themes tmp tool tools ui update updater updates user users utility version versions web webview widget worker xpc";
const words = new Set(WORDS.split(" "));

const apps = new Map(), makers = new Set();
for (const line of known) {
  const [ids, names, places] = line.split("\t").map((c, n) => c.split(n ? "|" : ",").filter(Boolean));
  if (!names.length) continue;
  const lower = places.map((p) => p.toLowerCase());
  for (const id of ids) if (!apps.has(id)) apps.set(id, { id, name: names[0], ids, names, places: lower });
  for (const p of lower) {
    const parts = p.split("/");
    if (parts.length === 4 && parts[0] === "library" && ["application support", "caches"].includes(parts[1])) makers.add(parts.slice(0, 3).join("/"));
  }
}
export const app = (id) => apps.get(id);

const shelves = new Set([
  ...["application support", "caches", "httpstorages", "webkit", "containers", "group containers", "application scripts", "preferences", "saved application state", "logs", "cookies", "launchagents"].map((s) => `~/library/${s}`),
  "~/.config", "~/.cache", "~/.local/share", "~/.local/state", "/library/application support", "/library/caches", "/library/logs", "/library/preferences", "/library/launchagents", "/library/launchdaemons",
  "/library/privilegedhelpertools", "/private/var/folders/*/c",
]);

/** Whether the public list itself names this folder of the app. */
export function isListed(path, a) {
  const place = path.replace(/^~\//, "").toLowerCase();
  return path.startsWith("~/") && a.places.some((p) => p === place);
}
/** Whether a folder may be stored under this name: it is in the public list, or it is made of the app's own name and common words. */
export function isTemplate(path, a) {
  if (path.length > 200 || path.includes("//")) return false;
  if (isListed(path, a)) return true;
  const cut = path.lastIndexOf("/"), shelf = path.slice(0, cut), last = path.slice(cut + 1), low = shelf.toLowerCase();
  if (cut < 1) return false;
  if (!shelves.has(low) && !(low.startsWith("~/") && makers.has(low.slice(2))) && !(shelf === "~" && last.startsWith("."))) return false;
  let bare = last.replace(/^\./, "").replace(/\.(plist|savedState|binarycookies)$/, "").replace(/^\*\./, "").replace(/^group\./i, "");
  if (!bare) return false;
  return [...a.ids, ...a.names, ...a.ids.map((i) => i.split(".").pop())].some((own) => {
    const rest = after(bare, own);
    // Two looks instead of one expression for both, which took seconds for some thirty letters and a bracket.
    return rest !== null && /^[A-Za-z* ._-]*$/.test(rest) && !/[ ._-]$/.test(rest) && (rest.match(/[A-Za-z]+/g) ?? []).every((w) => words.has(w.toLowerCase()));
  });
}
const isPlain = (c) => /[\p{L}\p{N}]/u.test(c);
/** What is left of a name once the app's own is taken from its beginning. */
function after(name, own) {
  const left = [...own.toLowerCase()].filter(isPlain), all = [...name];
  if (left.length < 3 || words.has(left.join(""))) return null;
  let at = 0;
  for (let n = 0; n < left.length; at++) {
    if (at >= all.length) return null;
    if (isPlain(all[at])) { if (all[at].toLowerCase() !== left[n]) return null; n++; }
    else if (!" -_.".includes(all[at])) return null;
  }
  return all.slice(at).join("");
}

const none = (b) => b === "";
const among = (...all) => (a) => all.includes(a);
const is = (r) => (a) => r.test(a);
const reasons = among("outside", "protected", "missing", "notWorktree", "changed", "running", "notClosed", "permission", "password", "tool", "inUse", "taken", "locked", "other");
const lists = ["junk", "large", "copies", "apps", "agents", "developer"];
const rooms = among(...lists, "freezer");
const version = /^\d{1,8}(\.\d{1,8}){0,3}$/;

/** kind: what `a` and `b` may be, the largest sum, and whether it may count more than once in a packet. */
const T = 1e12;
const kinds = {
  mac: [none, none, 0],
  model: [is(/^(MacBook|Mac|iMac)[A-Za-z0-9 ,.()-]{0,60}$/), none, 0],
  chip: [is(/^Apple M\d{1,2}( (Pro|Max|Ultra))?$/), none, 0],
  memory: [is(/^\d{1,4}$/), none, 0],
  macos: [is(/^\d{2}\.\d{1,2}$/), none, 0],
  disk: [among("128", "256", "512", "1000", "2000", "4000", "8000"), none, 8.2 * T],
  full: [is(/^\d$/), none, 0],
  cubeam: [is(version), none, 0],
  app: [apps.has.bind(apps), none, 0],
  version: [apps.has.bind(apps), is(version), 0],
  folder: [apps.has.bind(apps), (b, a) => isTemplate(b, apps.get(a)), 8 * T],
  others: [among("apps", "folders"), none, 200_000],
  found: [among(...lists), none, 8 * T],
  freed: [rooms, none, 20 * T, true],
  failed: [rooms, reasons, 20 * T, true],
  stuck: [apps.has.bind(apps), reasons, 0, true],
};

/** The packet as it may be stored, or null. A line that does not fit is left out: the list here may be some days older than the app's. */
export function read(packet, now = new Date(), known = TERMS) {
  if (typeof packet !== "object" || packet === null || packet.v !== 1) return null;
  const { id, month, terms } = packet;
  if (!known.includes(terms)) return null;
  if (typeof id !== "string" || !/^[0-9a-f]{32}$/.test(id)) return null;
  // A packet may have waited for the internet over the turn of the month.
  const months = [now, new Date(now - 4 * 86_400_000), new Date(+now + 86_400_000)].map((d) => d.toISOString().slice(0, 7));
  if (!months.includes(month)) return null;
  if (!Array.isArray(packet.facts) || packet.facts.length > MOST) return null;
  const once = new Set(), facts = packet.facts.filter((f) => {
    if (!fits(f)) return false;
    const [kind, a, b] = f;
    // One Mac has one chip, one system, and one version of each app.
    const own = kinds[kind][3] || kind === "folder" ? [kind, a, b] : ["app", "version", "others", "found"].includes(kind) ? [kind, a] : [kind];
    const key = JSON.stringify(own);
    return !once.has(key) && once.add(key);
  });
  return facts.length ? { id, month, terms, facts } : null;
}
function fits(f) {
  if (!Array.isArray(f) || f.length !== 5) return false;
  const [kind, a, b, count, sum] = f, rule = Object.hasOwn(kinds, kind) ? kinds[kind] : null;
  if (!rule || typeof kind !== "string" || typeof a !== "string" || typeof b !== "string" || !rule[0](a) || !rule[1](b, a)) return false;
  return Number.isSafeInteger(count) && Number.isSafeInteger(sum) && sum >= 0 && sum <= rule[2] && count >= 1 && count <= (rule[3] ? 100_000 : 1);
}
