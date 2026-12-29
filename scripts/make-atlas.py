#!/usr/bin/env python3
"""The atlas: by which inner names an app goes, and which folders it keeps that do not bear them.
make-atlas.py <cask.json> <seals.tsv> [out.tsv]
  cask.json   the public list of Homebrew (homebrew-cask, BSD 2-Clause): https://formulae.brew.sh/api/cask.json
  seals.tsv   what the apps say themselves, read from downloads whose Apple seal is whole and none of which was ever run. One bundle a line:
              name in the list, name, team, inner names (its own first), folders. Made and kept outside of this repository; "-" does without it.
Writes Sources/CubeamCore/Origin/AtlasText.swift, or a table for a look with a third argument.
And from the same list which apps are public at all, for the data people agree to send: Sources/CubeamCore/Share/PublicText.swift for the app
and share/known.json for the server. That list proves nothing about whose a file is, so it is kept apart from the atlas."""
import json, re, sys, collections, os, datetime
inner = re.compile(r'(?:[A-Z0-9]{10}\.)?((?:[a-z][a-z0-9-]*)(?:\.[a-z0-9_-]+)+)$', re.I)
ends = re.compile(r'(\.(plist|savedState|binarycookies|sfl\*?\d?|ShipIt|LSSharedFileList|helper|Helper))+$')
madeBySystem = ("Preferences", "Saved Application State", "HTTPStorages", "Caches", "Containers", "WebKit", "Cookies", "Application Scripts", "Application Support")
hosts = {"com.github", "io.github", "com.gitlab", "com.electron", "org.chromium", "com.apple"}
def strings(x):
    if isinstance(x, str): return [x]
    if isinstance(x, list): return [s for y in x for s in strings(y)]
    return []
def isTold(p):
    """Whether a folder an app is said to keep, from the home folder on, says anything beyond its inner name."""
    parts = p.split("/")
    if "com.apple." in p or "CrashReporter" in p or "DiagnosticReports" in p or "ByHost" in p: return False
    if parts[0] == "Library":
        if len(parts) < 2 or parts[1] in ("Containers", "Group Containers", "Application Scripts", "LaunchAgents", "Mobile Documents", "Cookies", "WebKit", "HTTPStorages", "Saved Application State") or len(parts) == 2 and parts[1] in madeBySystem + ("Logs",): return False
    elif not parts[0].startswith(".") or p in (".config", ".cache", ".local", ".local/share"): return False
    return not ("*" in p[:-1] or p.endswith("*") and len(parts[-1]) < 5)
# Kits that many apps are built with: their names are nobody's.
kits = ("com.tcltk.", "org.sparkle-project.", "com.electron.mantle", "com.electron.reactive", "com.github.electron", "com.github.squirrel", "org.cocoapods.", "org.chromium.chromium.helper", "com.crashlytics.", "org.mozilla.crashreporter", "com.oracle.java", "net.java.", "com.install4j.installations")
casks = json.load(open(sys.argv[1]))
table = len(sys.argv) > 3 and sys.argv[3]
class Seal:
    def __init__(self, line): self.cask, self.name, self.team, ids, places = line.rstrip("\n").split("\t"); self.ids = [i.rstrip("/") for i in ids.split(",")]; self.places = [p for p in places.split("|") if p]
seals = [] if sys.argv[2] == "-" else [Seal(l) for l in open(sys.argv[2])]
plain = lambda x: re.sub("[^a-z0-9]", "", x.lower())
base = lambda token: token.split("@")[0]
class App:
    def __init__(self, c):
        self.cask, self.seals = c["token"], [s for s in sealed[c["token"]]]
        self.proven = {i for s in self.seals for i in s.ids}
        names, self.listed, self.quits, self.places = [], set(), set(), {}
        for a in c["artifacts"]:
            for k, v in a.items():
                if k == "app": names += [x.rsplit("/", 1)[-1][:-4] for x in (x if isinstance(x, str) else x.get("target", "") for x in v) if x.endswith(".app")]
                if k not in ("zap", "uninstall"): continue
                for kk, vv in ((kk, vv) for d in v for kk, vv in d.items()):
                    if kk == "quit": self.quits |= {s.lower() for s in strings(vv) if inner.match(s)}
                    if k == "zap" and kk in ("trash", "delete"):
                        for z in strings(vv): self.keep(z)
        # An app that comes with an installer is told by the name of the list and by its seal.
        self.isInstalled = not names
        self.names = list(dict.fromkeys(names + [s.name for s in self.seals] + ([] if names else c["name"][:1])))
        self.listed = {i for i in self.listed | self.quits if not i.startswith("com.apple.") and not i.startswith(kits)}
        for s in self.seals:
            self.places.update({p.lower(): p for p in s.places if ".." not in p})
    def keep(self, z):
        if not z.startswith("~/") or "\ufffd" in z: return
        p = z[2:].rstrip("/"); parts = p.split("/"); isRecent = "sharedfilelist" in p
        if len(parts) == 3 and parts[0] == "Library" and parts[1] in madeBySystem or isRecent:
            m = inner.match(ends.sub("", parts[-1].rstrip("*").rstrip(".")))
            if m and not m.group(1).lower().startswith("com.apple."):
                if isRecent or parts[1] in ("Preferences", "Saved Application State", "HTTPStorages", "Containers"): self.listed.add(m.group(1).lower())
                return
        if isTold(p): self.places.setdefault(p.lower(), p)
    def bears(self, i):
        last = plain(i.split(".")[-1])
        return any(len(plain(n)) > 3 and (plain(n) in plain(i) or len(last) > 3 and last in plain(n)) for n in self.names)
    @property
    def word(self): return self.names[0].lower().split()[0]
sealed, main, carried = collections.defaultdict(list), collections.defaultdict(set), collections.defaultdict(set)
for s in seals:
    sealed[s.cask].append(s); main[s.ids[0]].add(s.cask)
    for i in s.ids: carried[i].add(s.ids[0])
rows = [a for a in map(App, casks) if a.names]
seen = collections.defaultdict(list)
for r in rows:
    for i in r.listed | r.proven: seen[i].append(r)
def owns(i, r):
    """A name in the list of one app may be another app's own. An app's seal decides, then the names."""
    def isOther(i): return r.cask not in main[i] if r.seals else base(r.cask) not in map(base, main[i]) or bool(r.quits) and i not in r.quits
    if i in main: return not isOther(i)
    # A part that several apps carry inside is none's.
    if i in r.proven: return len(carried[i]) == 1
    if i in carried: return False
    parts = i.split(".")
    for n in range(len(parts) - 1, 1, -1):
        up = ".".join(parts[:n])
        if up in main and isOther(up): return False
    bearing = [x for x in seen[i] if x.bears(i)]
    if bearing: return r in bearing and len({x.word for x in bearing}) == 1
    # It says nothing of the app's name, and no seal speaks for it: "flox" quits the helper of Nix.
    if r.isInstalled: return parts[1] == plain(r.word) and len({base(x.cask) for x in seen[i]}) == 1
    return len({x.word for x in seen[i]}) == 1
# Several editions under one inner name are one entry. An edition of another name (Chrome Beta, Firefox Nightly) is an app of its own, whatever parts both name.
for r in rows:
    r.ids = {i for i in r.listed | r.proven if owns(i, r)} | {s.ids[0] for s in r.seals}
    r.chief = {s.ids[0] for s in r.seals} or r.ids & r.quits or r.ids
entries, at = [], {}
for r in rows:
    if not r.ids: continue
    e = dict(chief=set(r.chief), rows=[r])
    for o in {id(at[i]): at[i] for i in sorted(r.chief) if i in at}.values():
        e["chief"] |= o["chief"]; e["rows"] = o["rows"] + e["rows"]; entries.remove(o)
    entries.append(e)
    for i in e["chief"]: at[i] = e
said = collections.Counter(i for e in entries for i in set().union(*(r.ids for r in e["rows"])))
for e in entries:
    # What two of them name is the one's whose own name it is, or none's: the updater all of Chrome's editions bring.
    ids = {i for r in e["rows"] for i in r.ids if i in e["chief"] or i not in at and said[i] == 1}
    # The shortest ones speak for their helpers too.
    e["ids"] = {i for i in ids if i in e["chief"] or not any(i != j and i.startswith(j + ".") for j in ids)}
    e["names"] = list(dict.fromkeys(n for r in e["rows"] for n in r.names)); e["teams"] = {s.team for r in e["rows"] for s in r.seals}
    e["places"] = {k: v for r in reversed(e["rows"]) for k, v in r.places.items()}
low = lambda x: (x.lower(), x)
def written(e): return "\t".join([",".join(sorted(e["ids"])), "|".join(e["names"]), "|".join(sorted(e["places"].values(), key=low)), next(iter(e["teams"])) if len(e["teams"]) == 1 else ""])
lines = sorted(map(written, entries))
if table: open(table, "w").write("\n".join(lines) + "\n")
else:
    out, quotes = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../Sources/CubeamCore/Origin/AtlasText.swift"), '"' * 3
    with open(out, "w") as f:
        f.write("\n".join([f"// Made by scripts/make-atlas.py on {datetime.date.today()}. Do not edit by hand.",
            "// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt), and from the seals of the apps themselves.",
            "enum AtlasText {", "    /// Inner names, names of the app, folders from the home folder on, the maker's number at Apple where a seal told it.", "    static let all = #" + quotes, *lines, quotes + "#", "}", ""]))
print(len(lines), "apps,", sum(len(e["places"]) for e in entries), "places,", sum(len(e["teams"]) == 1 for e in entries), "with the maker's number")

# Which apps are public at all: every inner name the list speaks of, also those that several apps are named with.
def public():
    named, rows = {}, collections.defaultdict(list)
    for e in entries:
        for i in e["ids"]: named[i] = e
    for c in casks:
        names, ids, places = [], set(), set()
        for a in c["artifacts"]:
            for k, v in a.items():
                if k == "app": names += [x.rsplit("/", 1)[-1][:-4] for x in (x if isinstance(x, str) else x.get("target", "") for x in v) if x.endswith(".app")]
                if k not in ("zap", "uninstall"): continue
                for kk, vv in ((kk, vv) for d in v for kk, vv in d.items()):
                    if kk in ("quit", "signal"): ids |= {m.group(1).lower() for m in map(inner.match, strings(vv)) if m}
                    if kk not in ("trash", "delete", "rmdir"): continue
                    for z in strings(vv):
                        p = z.removeprefix("~/").rstrip("/"); parts = p.split("/")
                        if len(parts) == 3 and parts[0] == "Library" and parts[1] in madeBySystem:
                            m = inner.match(ends.sub("", parts[2].rstrip("*").rstrip(".")))
                            if m: ids.add(m.group(1).lower())
                        if z.startswith("~/") and isTold(p) and not (len(parts) == 3 and parts[1] in madeBySystem and inner.match(ends.sub("", parts[2].rstrip("*").rstrip(".")))): places.add(p)
        # An app that comes with an installer is told by the name of the list alone.
        names = list(dict.fromkeys(names + c["name"][:1]))
        for i in ids:
            if not i.startswith("com.apple.") and i not in named: rows[i].append((names, places, c["token"]))
    def best(i, all):
        """The app whose name it bears, and of its editions the plain one."""
        tail = [plain(x) for x in i.split(".")[1:] if len(plain(x)) > 3]
        return min(all, key=lambda r: (not any(t in plain(n) or len(plain(n)) > 3 and plain(n) in t for n in r[0] for t in tail), "@" in r[2], len(r[2]), r[2]))
    out = {tuple([i]): best(i, all)[:2] for i, all in rows.items()}
    joined = {}
    for (i,), (n, p) in sorted(out.items()): joined.setdefault((tuple(n), tuple(sorted(p, key=lambda x: (x.lower(), x)))), []).append(i)
    return sorted("\t".join([",".join(ids), "|".join(n), "|".join(p)]) for (n, p), ids in joined.items())
if not table:
    here = os.path.dirname(os.path.abspath(__file__)); rest = public()
    with open(os.path.join(here, "../Sources/CubeamCore/Share/PublicText.swift"), "w") as f:
        f.write("\n".join([f"// Made by scripts/make-atlas.py on {datetime.date.today()}. Do not edit by hand.",
            "// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt).",
            "enum PublicText {", "    /// Apps that are public but not in the atlas, written like there. Only for naming them in the data that is sent.", "    static let rest = #" + quotes, *rest, quotes + "#", "}", ""]))
    with open(os.path.join(here, "../share/known.json"), "w") as f: json.dump(lines + rest, f, ensure_ascii=False, indent=0)
    print(sum(len(r.split("\t")[0].split(",")) for r in rest), "more public names")
