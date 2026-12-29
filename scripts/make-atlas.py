#!/usr/bin/env python3
"""The atlas: which folders an app keeps that do not bear its inner name. Made from the public list of Homebrew (homebrew-cask, BSD 2-Clause).
make-atlas.py <cask.json> [out.tsv]       the list: https://formulae.brew.sh/api/cask.json
Writes Sources/CubeamCore/Origin/AtlasText.swift, or a table for a look with a second argument.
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
casks = json.load(open(sys.argv[1]))
rows = []
for c in casks:
    names, ids, zap = [], set(), []
    for a in c["artifacts"]:
        for k, v in a.items():
            if k == "app":
                for x in v:
                    x = x if isinstance(x, str) else x.get("target", "")
                    if x.endswith(".app"): names.append(x.rsplit("/", 1)[-1][:-4])
            if k in ("zap", "uninstall"):
                for d in v:
                    for kk, vv in d.items():
                        if kk in ("quit",): ids |= {s.lower() for s in strings(vv) if inner.match(s)}
                        if k == "zap" and kk in ("trash", "delete"): zap += strings(vv)
    if not names or not zap: continue
    places = set()
    for z in zap:
        if not z.startswith("~/"): continue
        p = z[2:].rstrip("/"); parts = p.split("/"); last = parts[-1]; bare = ends.sub("", last.rstrip("*").rstrip("."))
        if len(parts) > 2 and parts[0] == "Library" and parts[1] in madeBySystem and len(parts) == 3 or "sharedfilelist" in p:
            m = inner.match(bare)
            if m and not m.group(1).lower().startswith("com.apple."):
                i = m.group(1).lower()
                if parts[1] in ("Preferences", "Saved Application State", "HTTPStorages") or "sharedfilelist" in p: ids.add(i)
                continue
        if not isTold(p): continue
        places.add(p)
    ids = {i for i in ids if not i.startswith("com.apple.")}
    # The shortest ones speak for their helpers too.
    ids = {i for i in ids if not any(i != j and i.startswith(j + ".") for j in ids)}
    if ids: rows.append([names, ids, places, c["token"]])
# A name in the list of one app that is another app's own, or a kit's that many are built with, names no app here.
word = lambda r: r[0][0].lower().split()[0]
seen = collections.defaultdict(set)
for r in rows:
    for i in r[1]: seen[i].add(word(r))
plain = lambda x: re.sub("[^a-z0-9]", "", x.lower())
def bears(i, r): return any(len(plain(n)) > 3 and (plain(n) in plain(i) or len(plain(i.split(".")[-1])) > 3 and plain(i.split(".")[-1]) in plain(n)) for n in r[0])
theirs = collections.defaultdict(set)
for r in rows:
    for i in r[1]:
        if bears(i, r): theirs[i].add(word(r))
# Named in several lists: it is the app's whose name it bears.
def keeps(i, r): return len(seen[i]) == 1 or theirs[i] == {word(r)}
rows = [[r[0], {i for i in r[1] if keeps(i, r)}, r[2], r[3]] for r in rows]
# Several editions of one app under one inner name are one entry.
by = {}
for n, ids, p, t in rows:
    if not ids: continue
    k = tuple(sorted(ids)); o = by.setdefault(k, [[], set()]); o[0] += [x for x in n if x not in o[0]]; o[1] |= p
lines = ["\t".join([",".join(k), "|".join(n), "|".join(sorted(p, key=lambda x: (x.lower(), x)))]) for k, (n, p) in sorted(by.items())]
if len(sys.argv) > 2: open(sys.argv[2], "w").write("\n".join(lines) + "\n")
else:
    out, quotes = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../Sources/CubeamCore/Origin/AtlasText.swift"), '"' * 3
    with open(out, "w") as f:
        f.write("\n".join([f"// Made by scripts/make-atlas.py on {datetime.date.today()}. Do not edit by hand.",
            "// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt).",
            "enum AtlasText {", "    /// Inner names, names of the app, folders from the home folder on.", "    static let all = #" + quotes, *lines, quotes + "#", "}", ""]))
print(len(lines), "apps,", sum(len(p) for _, p in by.values()), "places")

# Which apps are public at all: every inner name the list speaks of, also those that several apps are named with.
def public():
    named, rows = {}, collections.defaultdict(list)
    for k in by:
        for i in k: named[i] = by[k]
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
if len(sys.argv) < 3:
    here = os.path.dirname(os.path.abspath(__file__)); rest = public()
    with open(os.path.join(here, "../Sources/CubeamCore/Share/PublicText.swift"), "w") as f:
        f.write("\n".join([f"// Made by scripts/make-atlas.py on {datetime.date.today()}. Do not edit by hand.",
            "// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt).",
            "enum PublicText {", "    /// Apps that are public but not in the atlas, written like there. Only for naming them in the data that is sent.", "    static let rest = #" + quotes, *rest, quotes + "#", "}", ""]))
    with open(os.path.join(here, "../share/known.json"), "w") as f: json.dump(lines + rest, f, ensure_ascii=False, indent=0)
    print(sum(len(r.split("\t")[0].split(",")) for r in rest), "more public names")
