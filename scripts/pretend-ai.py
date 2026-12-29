#!/usr/bin/env python3
"""Stands in for Claude, OpenAI and Gemini on this Mac, so the assistant can be tried without a key and without paying:
  scripts/pretend-ai.py 8787 &   then   CUBEAM_AI_URL=http://127.0.0.1:8787 CUBEAM_AI=claude CUBEAM_SANDBOX=/path .build/debug/Cubeam
Any key works except one that ends in "bad". A question with "xato" in it gets an error, one with "begona" names things that were never offered."""
import json, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

WORDS = {
    "U": dict(
        disk="Avval qayta yiğiladigan narsalar ketadi, keyin eski videoni özingiz körib çiqasiz.", head="70 GB böş qilamiz", next=["Öyin uçun kerak", "Videoga tegma"],
        cache=("Qayta yiğiladigan keşlarni tozalaş", "Ilovalar kerak bölsa ularni özi qayta yaratadi, heç narsa yöqolmaydi."),
        big=("Eski katta fayllarni köriş", "Uzoq vaqt oçilmagan. Kerakli bölsa, taşqi diskka köçiring."),
        apps=("Işlatilmayotgan ilovalar", "Qoldiqlari bilan ketadi, keyin qayta örnatsa böladi."),
        slow="Xotira toraygan, şuning uçun Mac uni diskka köçirib işlayapti. Bir ilovani yopib, unutilgan serverni töxtatsangiz, yengillaşadi.",
        quit=("Eng köp xotira olganini yopiş", "Oçiq sahifalarini keyin tiklaydi."), stop=("Unutilgan serverni töxtatiş", "Uç kundan beri heç kim ulanmagan."),
        wait=("Kun oxirida Macʼni qayta yoqing", "Diskka köçirilgan xotira şunda butunlay böşaydi.")),
    "R": dict(
        disk="Начнём с того, что собирается заново, а старое видео посмотрите сами.", head="Освободим до 70 ГБ", next=["Это для игры", "Видео не трогай"],
        cache=("Очистить кэши, которые соберутся снова", "Приложения создадут их сами, ничего не потеряется."),
        big=("Посмотреть старые большие файлы", "Давно не открывали. Если нужны, перенесите на внешний диск."),
        apps=("Приложения без дела", "Уйдут вместе с остатками, потом можно поставить снова."),
        slow="Памяти не хватает, поэтому Mac переносит её на диск. Закройте одно приложение и остановите забытый сервер, станет легче.",
        quit=("Закрыть самое тяжёлое приложение", "Открытые страницы оно потом восстановит."), stop=("Остановить забытый сервер", "Три дня к нему никто не подключался."),
        wait=("Вечером перезагрузите Mac", "Так перенесённая на диск память освободится целиком.")),
    "E": dict(
        disk="We start with what can be rebuilt, then you look at the old video yourself.", head="Letʼs get to 70 GB free", next=["It is for a game", "Leave the video alone"],
        cache=("Clear caches that rebuild themselves", "Apps make them again when needed; nothing is lost."),
        big=("Look at old large files", "Not opened for a long time. Move them to an external disk if you need them."),
        apps=("Apps you do not use", "They go with their leftovers and can be installed again."),
        slow="Memory is short, so the Mac keeps moving it to the disk. Closing one app and stopping a forgotten server will help.",
        quit=("Close the heaviest app", "It brings its open pages back later."), stop=("Stop the forgotten server", "Nobody has connected for three days."),
        wait=("Restart the Mac this evening", "That frees all the memory that was moved to the disk.")),
}


def plan(message):
    """The message is plain lines: the facts as "id: what, figures", the question in quotes, and "Answer in …" at the end."""
    lines = message.split("\n")
    w = WORDS[lines[-1].removeprefix("Answer in ")[0]]
    rows = {i: rest for i, _, rest in (l.partition(": ") for l in lines[lines.index("Facts:") + 1:]) if rest and i != "Question"}
    ids = lambda start, word: [i for i, r in rows.items() if i[0] == start and i[1:2] in "_0123456789" and word in r]
    step = lambda kind, words, what: dict(kind=kind, title=words[0], why=words[1], ids=what)
    if "load" in rows:
        steps = [step("quit", w["quit"], ids("p", "can quit")[:1]), step("stop", w["stop"], ids("s", "server")), step("advice", w["wait"], ["-"])]
        answer, goal = w["slow"], 0
    else:
        steps = [step("clean", w["cache"], ids("j", "safe") + ids("d", "safe") + ids("w", "safe")), step("clean", w["big"], ids("f", "look")[:2]), step("clean", w["apps"], ids("a", "app")[:2])]
        answer, goal = w["disk"], 70
    if "begona" in lines[-2].lower():
        steps[0]["ids"] += ["j99", "/Users", "disk"]
    return dict(goal_gb=goal, headline=w["head"] if goal else "", answer=answer, steps=[s for s in steps if s["ids"]], next=w["next"] if goal else [])


class Pretend(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def reply(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(data))); self.end_headers()
        self.wfile.write(data)

    def key(self): return self.headers.get("x-api-key") or self.headers.get("x-goog-api-key") or (self.headers.get("Authorization") or "").removeprefix("Bearer ")

    def refused(self):
        if not self.key().endswith("bad"): return False
        self.reply(401, {"error": {"type": "authentication_error", "code": "authentication", "message": "invalid key"}})
        return True

    def do_GET(self):
        time.sleep(0.6)
        if not self.refused(): self.reply(200, {"data": []})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.refused(): return
        kind = self.path.rsplit("/", 1)[-1]
        message = body["messages"][0]["content"] if kind == "messages" else body["input"]
        if "xato" in message.rsplit("Question: ", 1)[-1].lower(): return self.reply(529 if kind == "messages" else 503, {"error": {"type": "overloaded_error"}})
        answer, asked = json.dumps(plan(message), ensure_ascii=False), len(json.dumps(body)) // 3
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.end_headers()

        def say(e):
            self.wfile.write(f"data: {json.dumps(e, ensure_ascii=False)}\n\n".encode()); self.wfile.flush()
        try:
            if kind == "messages": say({"type": "message_start", "message": {"usage": {"input_tokens": asked}}})
            time.sleep(PAUSE)
            for i in range(0, len(answer), 9):
                part = answer[i:i + 9]
                say({"messages": {"type": "content_block_delta", "delta": {"type": "text_delta", "text": part}}, "responses": {"type": "response.output_text.delta", "delta": part},
                     "interactions": {"event_type": "step.delta", "delta": {"type": "text", "text": part}}}[kind])
                time.sleep(0.02)
            say({"messages": {"type": "message_delta", "delta": {"stop_reason": "end_turn"}, "usage": {"output_tokens": 900}},
                 "responses": {"type": "response.completed", "response": {"usage": {"input_tokens": asked, "output_tokens": 900}}},
                 "interactions": {"event_type": "interaction.completed", "interaction": {"status": "completed", "usage": {"total_input_tokens": asked, "total_output_tokens": 500, "total_thought_tokens": 400}}}}[kind])
        except (BrokenPipeError, ConnectionResetError): pass


PAUSE = float(sys.argv[2]) if len(sys.argv) > 2 else 2.5
ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 8787), Pretend).serve_forever()
