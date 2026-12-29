#!/usr/bin/python3
"""A stand-in for Claude Code in the walks of a day with Ruddr, on GitHub's
runners alone: Windows' (its WSL), Linux's and the Mac's.

It's put at ~/.local/bin/claude and asks nobody anything: it takes what Ruddr
types into its terminal, says over OSC 7501 what it's doing, runs the hooks its
--settings name, and writes its transcript as Claude Code does. It's signed in,
but while ~/.day-look/out is there: its own sign-in then opens a made-up page in
your browser, and waits for ~/.day-look/back, as for you there. What it does
goes by the message's words:

  ask ...        asks to run `touch notes.txt` first, by its Allow? hook
  ask in <n> ... asks so after <n> seconds
  slow <n> ...   answers after <n> seconds
  show ...       answers with code, a table, emoji, a link and a file's path
  write ...      the same, having written that file first, by a call of its own
  page ...       draws a page and puts it on the chat, by `ruddr page`
  run <line>     runs the shell's line, and answers with what it said
  long <n> ...   answers with that many lines
  anything else  answers after 2 seconds with what reached it, each image's
                 path, size and first bytes among it

~/day-look-agent.log holds each piece of input it read, as it came, and each
answer it gave.
"""
import datetime
import json
import os
import re
import select
import shutil
import struct
import subprocess
import sys
import termios
import time
import tty
import uuid

VERSION = "2.1.358"
MODEL = "claude-haiku-5-5"
HOME = os.path.expanduser("~")
RULE = "\u2500" * 60


def log(line):
    with open(os.path.join(HOME, "day-look-agent.log"), "a", encoding="utf-8") as to:
        to.write(f"{datetime.datetime.now():%H:%M:%S} {os.getpid()} {line}\n")


def now():
    at = datetime.datetime.now(datetime.timezone.utc)
    return at.strftime("%Y-%m-%dT%H:%M:%S.") + f"{at.microsecond // 1000:03d}Z"


def option(name):
    if name in sys.argv:
        return sys.argv[sys.argv.index(name) + 1]
    return None


def talk():
    """What `claude -p` answers Ruddr's own questions, on JSON lines."""
    models = [
        {"value": value, "resolvedModel": model, "displayName": name,
         "supportsEffort": True, "supportedEffortLevels": ["low", "medium", "high"]}
        for value, model, name in [
            ("default", "claude-opus-5-6", "Default (recommended)"),
            ("opus", "claude-opus-5-6", "Opus 5.6"),
            ("haiku", MODEL, "Haiku 5.5"),
        ]
    ]
    answers = {
        "initialize": {"models": models, "commands": []},
        "get_usage": {"rate_limits_available": True, "rate_limits": {
            "five_hour": None,
            "seven_day": {"utilization": 25, "resets_at": "2027-01-20T20:00:00.000000+00:00"},
            "model_scoped": []}},
    }
    for line in sys.stdin:
        try:
            asked = json.loads(line)
        except ValueError:
            continue
        if asked.get("type") != "control_request":
            continue
        subtype = asked.get("request", {}).get("subtype")
        print(json.dumps({"type": "control_response", "response": {
            "subtype": "success", "request_id": asked["request_id"],
            "response": answers.get(subtype, {"skills": []})}}), flush=True)


class Agent:
    def __init__(self):
        self.session = option("--resume") or str(uuid.uuid4())
        folder = re.sub(r"[^A-Za-z0-9]", "-", os.getcwd())
        self.transcript = os.path.join(
            HOME, ".claude", "projects", folder, f"{self.session}.jsonl")
        os.makedirs(os.path.dirname(self.transcript), exist_ok=True)
        self.model = option("--model") or MODEL
        if not self.model.startswith("claude-"):
            self.model = {"opus": "claude-opus-5-6"}.get(self.model, MODEL)
        self.given = b""
        self.box = ""
        self.said = []
        self.state = "idle"
        self.start = ""
        self.titled = option("--resume") is not None
        settings = option("--settings")
        try:
            if settings and not settings.startswith("{"):
                with open(settings, encoding="utf-8") as read:
                    settings = read.read()
            self.hooks = json.loads(settings or "{}").get("hooks", {})
        except (OSError, ValueError) as why:
            log(f"no hooks: {why}")
            self.hooks = {}

    # What it shows.

    def out(self, text):
        os.write(1, text.encode("utf-8"))

    def draw(self):
        """Its last words, over its box between two rules, as Claude's."""
        lines = [f"Claude Code v{VERSION}, a stand-in", ""] + self.said[-14:]
        if self.state == "working":
            lines += ["", "\u00b7 Working\u2026 (esc to interrupt)"]
        lines += ["", RULE, f"\u276f {self.box}", RULE, "  ? for shortcuts"]
        self.out("\x1b[2J\x1b[H" + "\r\n".join(line[:110] for line in lines))

    def turn_to(self, state, more=""):
        self.state = state
        self.out(f"\x1b]7501;state={state}:app=claude-code{more}\x07")
        self.record()
        self.draw()

    # What it keeps.

    def record(self):
        """Claude's own record of a running session, by its process."""
        folder = os.path.join(HOME, ".claude", "sessions")
        os.makedirs(folder, exist_ok=True)
        if os.path.exists("/proc/self/stat"):
            with open("/proc/self/stat", encoding="utf-8") as stat:
                self.start = stat.read().rsplit(")", 1)[1].split()[19]
        elif not self.start:
            # Its process's start, as Claude keeps it on a Mac.
            self.start = subprocess.run(
                ["/bin/ps", "-o", "lstart=", "-p", str(os.getpid())],
                env={"LC_ALL": "C", "TZ": "UTC"}, capture_output=True,
                text=True, check=False).stdout.strip()
        path = os.path.join(folder, f"{os.getpid()}.json")
        with open(path + ".part", "w", encoding="utf-8") as to:
            json.dump({"pid": os.getpid(), "sessionId": self.session,
                       "cwd": os.getcwd(), "procStart": self.start,
                       "status": "idle" if self.state == "idle" else "busy"}, to)
        os.replace(path + ".part", path)

    def write(self, line):
        whole = {"isSidechain": False, "sessionId": self.session,
                 "cwd": os.getcwd(), "version": VERSION,
                 "uuid": str(uuid.uuid4()), "timestamp": now(), **line}
        with open(self.transcript, "a", encoding="utf-8") as to:
            to.write(json.dumps(whole, ensure_ascii=False, separators=(",", ":")) + "\n")

    def answer(self, block, stop):
        self.write({"type": "assistant", "message": {
            "model": self.model, "id": f"msg_{uuid.uuid4().hex[:24]}",
            "role": "assistant", "content": [block], "stop_reason": stop,
            "usage": {"input_tokens": 2, "cache_creation_input_tokens": 1200,
                      "cache_read_input_tokens": 36000, "output_tokens": 40}}})

    def hook(self, event, more):
        """What the hook its settings name for $event says."""
        entries = self.hooks.get(event) or []
        if not entries:
            return ""
        command = entries[0]["hooks"][0]["command"]
        given = {"session_id": self.session, "transcript_path": self.transcript,
                 "cwd": os.getcwd(), "hook_event_name": event, **more}
        ran = subprocess.run(["sh", "-c", command], input=json.dumps(given),
                             capture_output=True, text=True, check=False)
        log(f"{event} answered {ran.returncode} {ran.stdout.strip()} {ran.stderr.strip()}")
        return ran.stdout

    # What reaches it.

    def read(self, wait):
        """Reads what was typed within $wait seconds; False once it closed."""
        ready, _, _ = select.select([0], [], [], wait)
        if not ready:
            return True
        got = os.read(0, 65536)
        if not got:
            return False
        log(f"read {got!r}")
        self.given += got
        return True

    def messages(self):
        """Each message whole in what was typed so far: Enter ends one."""
        while self.given:
            if self.given.startswith(b"\x1b[200~"):
                end = self.given.find(b"\x1b[201~")
                if end < 0:
                    return
                self.box += self.given[6:end].decode("utf-8", "replace").replace("\r", "\n")
                self.given = self.given[end + 6:]
            elif self.given.startswith(b"\x1b"):
                answer = re.match(rb"\x1b(?:\[[0-9;?<>]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\)|P[^\x1b]*\x1b\\|.)?",
                                  self.given, re.S)
                self.given = self.given[max(1, answer.end()):]
            elif self.given[:1] in (b"\r", b"\n"):
                self.given = self.given[1:]
                words, self.box = self.box, ""
                if words.strip():
                    yield words
            elif self.given[:1] in (b"\x7f", b"\x08"):
                self.given, self.box = self.given[1:], self.box[:-1]
            elif self.given[:1] in (b"\x03", b"\x15"):
                self.given, self.box = self.given[1:], ""
            else:
                text = re.match(rb"[^\x00-\x1f\x7f]+", self.given)
                if text:
                    self.box += text.group().decode("utf-8", "replace")
                self.given = self.given[text.end() if text else 1:]
            self.draw()

    def images_in(self, words):
        """The images whose paths $words holds, and the words without them."""
        # Ruddr gives each a line of its own: a Mac's holds a space, in
        # Application Support.
        kinds = r"\.(?:png|jpe?g|gif|webp)"
        found = re.findall(rf"(?m)^@?(/.+{kinds})$", words) + re.findall(rf"(?<!\S)@?(/\S+{kinds})", words)
        paths = [path for path in dict.fromkeys(found) if os.path.isfile(path)]
        for path in paths:
            words = re.sub(r"(?<!\S)@?" + re.escape(path) + r"[ \n]?", "", words)
        return paths, words.replace("\u200b", "").strip()

    def turn(self, words):
        """One message of yours, to its answer."""
        paths, said = self.images_in(words)
        marks = " ".join(f"[Image #{n + 1}]" for n in range(len(paths)))
        self.turn_to("working")
        prompt = str(uuid.uuid4())
        content = marks + said
        if paths:
            content = [{"type": "text", "text": marks + said}] + [
                {"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": ""}}
                for _ in paths]
        self.write({"type": "user", "promptId": prompt, "origin": {"kind": "human"},
                    "message": {"role": "user", "content": content}})
        if paths:
            self.write({"type": "user", "promptId": prompt, "isMeta": True, "turnCompanion": True,
                        "message": {"role": "user", "content": [
                            {"type": "text", "text": f"[Image: source: {path}]"} for path in paths]}})
        if not self.titled:
            self.titled = True
            self.write({"type": "ai-title", "aiTitle": " ".join((said or "A picture").split()[:4])})
        self.said += [f"\u276f {line}" for line in (marks + said).split("\n")]
        self.draw()

        if said.startswith("ask"):
            later = re.match(r"ask in (\d+)", said)
            time.sleep(int(later[1]) if later else 0)
            reply = self.ask(prompt)
        elif said.startswith("page"):
            reply = self.page()
        elif said.startswith(("show", "write")):
            os.makedirs("lib", exist_ok=True)
            with open("lib/harbor.dart", "w", encoding="utf-8") as to:
                to.write(SHOWN.split("```dart\n")[1].split("```")[0])
            if said.startswith("write"):
                self.wrote(prompt, os.path.abspath("lib/harbor.dart"))
            time.sleep(2)
            reply = SHOWN
        elif said.startswith("run "):
            ran = subprocess.run(["sh", "-c", said[4:]], capture_output=True,
                                 text=True, check=False)
            log(f"ran {said[4:]!r}: {ran.returncode} {ran.stdout} {ran.stderr}")
            reply = f"It ended with {ran.returncode}: {(ran.stdout + ran.stderr).strip()}"
        elif re.match(r"long \d+", said):
            lines = int(said.split()[1])
            time.sleep(1)
            reply = "\n\n".join(f"Line {n + 1} of {lines}." for n in range(lines))
        else:
            slow = re.match(r"slow (\d+)", said)
            time.sleep(int(slow[1]) if slow else 2)
            some = f" and {len(paths)} image{'s' * (len(paths) > 1)}" if paths else ""
            reply = "\n\n".join([f"This reached me, {len(said)} characters{some}: {said}"]
                                + [self.told_of(path) for path in paths])
        log(f"answered {reply!r}")
        self.answer({"type": "text", "text": reply}, "end_turn")
        self.write({"type": "system", "subtype": "turn_duration", "durationMs": 2000, "isMeta": False})
        self.said += [f"\u25cf {line}" for line in reply.split("\n")]
        self.turn_to("idle")

    def ask(self, prompt):
        """Runs `touch notes.txt` once you allow it, by its Allow? hook."""
        call = f"toolu_{uuid.uuid4().hex[:24]}"
        command = {"command": "touch notes.txt", "description": "Create an empty notes.txt"}
        self.answer({"type": "tool_use", "id": call, "name": "Bash", "input": command}, "tool_use")
        self.turn_to("blocked", ":kind=permission")
        answered = self.hook("PermissionRequest", {"tool_name": "Bash", "tool_input": command})
        allowed = '"behavior":"allow"' in answered
        self.turn_to("working")
        if allowed:
            subprocess.run(["touch", "notes.txt"], check=False)
        self.write({"type": "user", "promptId": prompt, "message": {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": call, "is_error": not allowed,
             "content": "(Bash completed with no output)" if allowed else "Denied from the chat"}]}})
        time.sleep(1)
        return "Made `notes.txt`." if allowed else "I left it: you said no."

    def wrote(self, prompt, path):
        """The call that wrote $path, as its transcript tells it."""
        call = f"toolu_{uuid.uuid4().hex[:24]}"
        with open(path, encoding="utf-8") as read:
            self.answer({"type": "tool_use", "id": call, "name": "Write",
                         "input": {"file_path": path, "content": read.read()}}, "tool_use")
        self.write({"type": "user", "promptId": prompt, "message": {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": call, "is_error": False,
             "content": f"File created successfully at: {path}"}]}})

    @staticmethod
    def page():
        """Draws a page of its own, a site's worth of it, and opens it."""
        ruddr = shutil.which("ruddr") or os.path.join(HOME, ".local", "bin", "ruddr")
        with open("harbor.html", "w", encoding="utf-8") as to:
            to.write(PAGE)
        try:
            ran = subprocess.run([ruddr, "page", "open", "harbor.html", "--topic", "harbor"],
                                 capture_output=True, text=True, check=False)
        except OSError as why:
            return f"No page: {why}"
        log(f"page answered {ran.returncode} {ran.stdout.strip()} {ran.stderr.strip()}")
        return f"The page answered {ran.returncode}: {(ran.stdout + ran.stderr).strip()}"

    @staticmethod
    def told_of(path):
        with open(path, "rb") as read:
            data = read.read()
        size = "of a size I can't read"
        if data[:8] == b"\x89PNG\r\n\x1a\n":
            size = "%d by %d" % struct.unpack(">II", data[16:24])
        return f"An image, `{path}`, {len(data)} bytes, {size}."

    def run(self):
        tty.setraw(0)
        self.out("\x1b[?2004h\x1b]0;Claude Code\x07")
        self.hook("SessionStart", {"source": "resume" if option("--resume") else "startup",
                                   "model": self.model})
        self.turn_to("idle")
        while self.read(1):
            for words in self.messages():
                self.turn(words)


SHOWN = """Here is `lib/harbor.dart`, with a few things to look at \U0001F680 \U0001F44B\U0001F3FD \u2705 \U0001F1E7\U0001F1F7.

```dart
/// Ships in the harbor, by name: fi, =>, !=, \u2192.
int count(List<String> ships) => ships.where((ship) => ship != 'tide').length;
```

| Ship | Berth | State |
|---|---|---|
| atlas | 4 | in |
| tide | 11 | out |

Its page is https://example.com/harbor and [the notes](https://example.com/notes)."""


PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>The harbor</title>
<style>
  :root { color-scheme: light dark }
  body { font: 16px/1.5 -apple-system, sans-serif; margin: 32px }
  .bar { height: 1px; background: currentColor; margin: 16px 0 }
  .ships { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px }
  .ships div { border: 1px solid; border-radius: 8px; padding: 16px }
</style></head><body>
<h1 id="top">The harbor at noon</h1>
<p id="first">Ships in: atlas, tide and pier. Caf\u00e9 \u2192 \U0001F6A2</p>
<div class="bar"></div>
<div class="ships"><div>atlas</div><div>tide</div><div>pier</div></div>
<p><a href="https://example.com/harbor">Its own site</a></p>
""" + "".join(f"<p>Berth {n} is free from {n % 24}:00.</p>" for n in range(1, 60)) + "</body></html>"


def signs_in():
    """Its own login: its page in your browser, then until you come back."""
    page = "https://claude.com/cai/oauth/authorize?made=up"
    subprocess.run([os.environ.get("BROWSER", "open"), page], check=False)
    kept = os.path.join(HOME, ".day-look")
    while not os.path.exists(os.path.join(kept, "back")):
        time.sleep(0.2)
    os.remove(os.path.join(kept, "out"))


def main():
    log(f"started {sys.argv[1:]}")
    inside = not os.path.exists(os.path.join(HOME, ".day-look", "out"))
    if "--version" in sys.argv or "-v" in sys.argv:
        print(f"{VERSION} (Claude Code)")
    elif sys.argv[1:3] == ["auth", "status"]:
        print(json.dumps({"loggedIn": inside, "loginExpiresAt":
                          "2027-06-01T00:00:00.000Z" if inside else None}, indent=2))
        sys.exit(0 if inside else 1)
    elif sys.argv[1:3] == ["auth", "login"]:
        signs_in()
    elif "-p" in sys.argv:
        talk()
    elif len(sys.argv) > 1 and not sys.argv[1].startswith("-"):
        print("a stand-in: it does no more than chat", file=sys.stderr)
        sys.exit(1)
    else:
        kept = termios.tcgetattr(0)
        try:
            Agent().run()
        finally:
            termios.tcsetattr(0, termios.TCSADRAIN, kept)


main()
