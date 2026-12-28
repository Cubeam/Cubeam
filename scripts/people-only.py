#!/usr/bin/env python3
"""Commit va pull request matnida faqat odam turadi, AI vositasi emas (CLAUDE.md, "Qoidalar").

install      git ilgaklarini shu nusxaga qoʻyadi (hamma worktree uchun bitta)
commit-msg F ilgak: yozilayotgan commitning matni va muallifi
pre-push R   ilgak: yuborilayotgan yangi commitlar va branch nomi
pr           GitHub: pull requestning commitlari, matni, branch nomi va qaysi ilova orqali ochilgani
all          GitHub: hamma branch va tegdagi commitlar, reliz, izoh va koʻrik matni
text F       fayldagi matn (release.sh yangiliklarni chiqarishdan oldin)
claude       Claude Code: commit yoki pull request buyrugʻining matni (.claude/settings.json)
"""
import json, os, re, subprocess, sys, urllib.request

# Commit yozadigan odamlar, git'dagi ismi bilan. Yangi odam kelsa, shu yerga qoʻshiladi.
PEOPLE = ["AlbatrosPromotions"]
# Saytdagi "Merge" tugmasi commitni shu nomdan yozadi. Muallif boʻla olmaydi.
BUTTON = "GitHub"

AI = r"(?:claude|anthropic|chat ?gpt|gpt|openai|codex|gemini|copilot|cursor|devin|aider|windsurf|an? ai)\b"
VERB = "generated|created|written|coded|made|built|assisted|authored"
BY = re.compile(r"\b((?:co-?authored|pair-programmed|signed-off|reviewed|helped|" + VERB + r")-by):[ \t]*([^<\n\r\"'\\]*)", re.I)
MADE = re.compile(r"\b(?:" + VERB + r") (?:with|by|using) \W{0,3}" + AI, re.I)
# Loyiha suhbatining koʻrinmas belgisi va branch nomi: ikkalasi ham pull request sahifasida qoladi.
MARK = re.compile(r"claude-projects-attribution", re.I)
TOOLS = "claude|anthropic|chatgpt|openai|codex|gemini|copilot|cursor|devin|aider|windsurf"
BRANCH = re.compile(rf"(?<![\w./~-])(?:{TOOLS})/[\w.-]+")
# Shu qoidadan oldin yozilgan ikki merge, matnida branch nomi bor. Raqamlar oʻzgarmasin deb qolgan.
OLD = ("0f2d0c3", "a256b0a")
LINK = re.compile(r"https?://(?:claude\.ai/(?:code|chat|share)|chatgpt\.com|chat\.openai\.com|gemini\.google\.com)[^\s)\"'\\]*", re.I)

# Matn yozadigan buyruqlar. Oʻqiydigani (git log, git merge-base, gh api GET) tekshirilmaydi.
WRITES = re.compile(r"\bgit\s+(?:-\S+\s+\S+\s+)*(?:commit|merge)(?![\w-])|\bgh pr (?:create|edit|merge|comment|review)\b"
                    r"|\bgh api\b[^|;&]*\s(?:-X|--method|-f|-F|--field|--raw-field|--input)\b")


def credit(text, rules=(MADE, LINK, MARK, BRANCH)):
    """Matndagi AI imzolari."""
    found = [f"{m[1]}: {m[2].strip()}" for m in BY.finditer(text) if m[2].strip() not in PEOPLE]
    return found + [m[0] for rule in rules for m in rule.finditer(text)]


def branch(name):
    return [f"branch nomi {name}"] if BRANCH.match(name) else []


def git(*args):
    return subprocess.run(["git", *args], stdout=subprocess.PIPE, encoding="utf-8", errors="replace", check=True).stdout


def ident(kind):
    return git("var", f"GIT_{kind}_IDENT").split(" <")[0].strip()


def commits(*revs):
    found = []
    for record in git("log", "--format=%h%x1f%an%x1f%cn%x1f%B%x1e", *revs).split("\x1e"):
        if record.strip():
            sha, author, committer, text = record.strip().split("\x1f")
            if sha.startswith(OLD):
                continue
            wrong = ([f"muallif {author}"] if author not in PEOPLE else [])
            wrong += [f"yozgan {committer}"] if committer not in PEOPLE + [BUTTON] else []
            found += [f"{sha}: {w}" for w in wrong + credit(text)]
    return found


def everything():
    """Serverdagi hamma narsa: `[skip ci]` bilan yoki toʻgʻridan-toʻgʻri yuborilgani ham keyingi yurishda koʻrinadi."""
    found = commits("--all")
    for ref in git("for-each-ref", "--format=%(refname:lstrip=3)", "refs/remotes").split():
        found += branch(ref)
    for tag in git("for-each-ref", "--format=%(refname:short)%1f%(taggername)%1f%(contents)%1e", "refs/tags").split("\x1e"):
        if tag.strip():
            name, tagger, text = tag.strip("\n").split("\x1f")
            found += [f"{name}: teg {w}" for w in ([tagger] if tagger and tagger not in PEOPLE else []) + (credit(text) if tagger else [])]
    return found


def app(thing):
    """Ism yonidagi "with …" belgisi: nima orqali yozilgani."""
    via = (thing.get("performed_via_github_app") or {}).get("slug", "")
    user = thing.get("user") or thing.get("author") or {}
    names = [via] + ([user.get("login", "")] if user.get("type") == "Bot" else [])
    return [f"{n} ilovasi orqali yozilgan" for n in names if re.search(TOOLS, n, re.I)]


def event():
    """GitHubdagi voqea. Begona odamning izohi oʻziniki, undagi matn tekshirilmaydi."""
    e = json.load(open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8"))
    pull = e.get("pull_request")
    thing = e.get("comment") or e.get("review") or e.get("release") or pull or e.get("issue")
    if thing is None:
        return everything()
    found = app(thing)
    if thing is pull:
        found += commits(f"{pull['base']['sha']}..{pull['head']['sha']}") + branch(pull["head"]["ref"])
        # Belgini pull request emas, uning issue shakli aytadi.
        ask = urllib.request.Request(f"{os.environ['GITHUB_API_URL']}/repos/{os.environ['GITHUB_REPOSITORY']}/issues/{pull['number']}")
        if os.environ.get("GH_TOKEN"):
            ask.add_header("Authorization", f"Bearer {os.environ['GH_TOKEN']}")
        with urllib.request.urlopen(ask, timeout=30) as answer:
            found += app(json.load(answer))
    who = (thing.get("user") or thing.get("author") or {}).get("login")
    if thing is pull or who in PEOPLE:
        found += [f"matn: {c}" for c in credit("\n".join(thing.get(k) or "" for k in ("title", "name", "body")))]
    return found


def install():
    common = os.path.abspath(git("rev-parse", "--git-common-dir").strip())
    for name in ("commit-msg", "pre-push"):
        path = os.path.join(common, "hooks", name)
        if os.path.exists(path) and "people-only.py" not in open(path).read():
            sys.exit(f"{path} band, unga tegilmadi")
        with open(path, "w") as f:
            # Eski tarmoqda skript yoʻq: asosiy papkadagisi ishlaydi.
            f.write(f"""#!/bin/sh
s="$(git rev-parse --show-toplevel)/scripts/people-only.py"
[ -f "$s" ] || s="{os.path.dirname(common)}/scripts/people-only.py"
[ -f "$s" ] || exit 0
exec python3 "$s" {name} "$@"
""")
        os.chmod(path, 0o755)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    found = []
    if mode == "install":
        return install()
    if mode == "commit-msg":
        text = open(sys.argv[2], encoding="utf-8", errors="replace").read()
        found = [f"{k} {ident(v)}" for k, v in (("muallif", "AUTHOR"), ("yozgan", "COMMITTER")) if ident(v) not in PEOPLE]
        found += credit(re.split(r"^.*-{8} >8 -{8}.*$", text, flags=re.M)[0])
    elif mode == "pre-push":
        for line in sys.stdin:
            _, sha, there, _ = line.split()
            if set(sha) != {"0"}:
                found += commits(sha, "--not", f"--remotes={sys.argv[2]}") + branch(there.removeprefix("refs/heads/"))
    elif mode in ("pr", "all"):
        found = event()
    elif mode == "text":
        found = credit(open(sys.argv[2], encoding="utf-8").read())
    elif mode == "claude":
        call = json.loads(sys.stdin.buffer.read())
        given = call.get("tool_input", {})
        text = given.get("command") or "\n".join(v for v in given.values() if isinstance(v, str))
        if "command" not in given or WRITES.search(text):
            for name in re.findall(r"--(?:body|notes)-file[ =]+[\"']?([^\s\"']+)", text):
                if os.path.isfile(name):
                    text += "\n" + open(name, encoding="utf-8", errors="replace").read()
            # Buyruqda Macʼdagi branch nomi turishi mumkin, uni ilgak va GitHub tekshiradi.
            found = credit(text, (MADE, LINK, MARK))
    else:
        sys.exit(__doc__)
    if found:
        print("Rad etildi: bu yerda faqat odam turadi, AI vositasi emas.", *dict.fromkeys(found), sep="\n  ", file=sys.stderr)
        print("Tuzatiş: imzo qatorini oling, muallif sifatida buyurgan odamni qoʻying."
              " Yangi odam boʻlsa, scripts/people-only.py dagi PEOPLE ga qoʻşing.", file=sys.stderr)
        sys.exit(2)


main()
