"""The PC of a day with Ruddr on a phone (day_look.py): a server, hc's core
and a stand-in agent of its own, in one folder, by pc.sh; and what a person's
desktop does while they hold their phone, by the desk's calls.
"""
import json
import os
import pathlib
import queue
import sqlite3
import subprocess
import threading
import time
import uuid

from day_phone import NotShown, until

PC_SH = os.environ.get("DAY_PC_SH", "pc.sh")
LONG = 1200


class Pc:
    def __init__(self, folder, port, out):
        self.folder, self.port, self.out = pathlib.Path(folder), port, pathlib.Path(out)
        self.home = self.folder / "home"
        self.desk = None
        self.told = {}
        self.events = queue.Queue()
        self.offer = None
        self.asked = 0

    def sh(self, *words, within=300):
        ran = subprocess.run([PC_SH, words[0], str(self.folder), *map(str, words[1:])], capture_output=True,
                             text=True, errors="replace", timeout=within, stdin=subprocess.DEVNULL, check=False)
        said = (ran.stdout + ran.stderr).strip()
        self.write(f"$ pc.sh {' '.join(map(str, words))}\n{said}\n[{ran.returncode}]")
        if ran.returncode:
            raise NotShown(f"pc.sh {words[0]}: {said[-400:]}")
        return said

    def write(self, words):
        with open(self.out / "desk.log", "a", encoding="utf-8") as to:
            to.write(f"{time.strftime('%H:%M:%S')} {words}\n")

    def sits_down(self):
        """Opens the desk; its first line pairs it, as the app on a PC does."""
        self.desk = subprocess.Popen([PC_SH, "desk", str(self.folder)], stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, text=True,
                                     stderr=open(self.out / "desk.log", "a", encoding="utf-8"))
        threading.Thread(target=self._hears, daemon=True).start()

    def gets_up(self):
        if self.desk:
            self.desk.stdin.close()
            try:
                self.desk.wait(10)
            except subprocess.TimeoutExpired:
                self.desk.terminate()
            self.desk = None

    def _hears(self):
        for line in self.desk.stdout:
            self.write(line.strip())
            try:
                told = json.loads(line)
            except ValueError:
                continue
            if "id" in told:
                self.told[told["id"]] = told
            else:
                if told["event"] == "offer":
                    self.offer = told
                self.events.put(told)

    def ask(self, does, within=60, **more):
        if not self.desk or self.desk.poll() is not None:
            self.sits_down()
        self.asked += 1
        mine = self.asked
        self.write(f"> {does} {more}")
        self.desk.stdin.write(json.dumps({"id": mine, "do": does, **more}) + "\n")
        self.desk.stdin.flush()
        if not until(within, lambda: mine in self.told, 0.1):
            raise NotShown(f"the PC's {does} had no answer in {within} s")
        if "error" in self.told[mine]:
            raise NotShown(f"the PC's {does} was refused: {self.told[mine]['error']}")
        return self.told[mine]["told"]

    def shows_a_code(self, at=("127.0.0.1",)):
        """Opens Pair a phone, and gives the code it shows."""
        self.offer = None
        self.ask("pair", at=list(at))
        if not until(30, lambda: self.offer, 0.1):
            raise NotShown("Pair a phone showed no code")
        return self.offer

    def log(self):
        kept = self.home / "day-look-agent.log"
        return kept.read_text(encoding="utf-8").splitlines() if kept.exists() else []

    def times_read(self, words):
        """How often the agent answered a message holding `words`."""
        return sum(" answered " in line and words in line for line in self.log())

    def agent_read(self, words, within=0):
        return until(within, lambda: self.times_read(words))

    def rows(self, sql):
        """What the server keeps, read beside it."""
        kept = sqlite3.connect(f"file:{self.folder / 'data/ruddr/ruddr.db'}?mode=ro", uri=True)
        kept.row_factory = sqlite3.Row
        try:
            return [dict(row) for row in kept.execute(sql)]
        finally:
            kept.close()

    def asked_last(self):
        """The last Allow? that waits, as a push of it keeps it (PushNote.swift), and its id."""
        call = self.rows("select * from call where type = 'approval' order by id desc limit 1")
        if not call:
            raise NotShown("no Allow? waits")
        call = call[0]
        return {"type": "approval", "chatId": str(call["chatId"]), "approvalId": call["approvalId"],
                "callId": str(call["id"]), "posted": str(call["at"])}, call["id"]

    def grows(self, project, turns=1500):
        """Puts `turns` turns, two messages each, before what a project's chat holds."""
        self.sh("server", "stop")
        folder = str(self.home / project)
        kept = [path for path in (self.home / ".claude/projects").glob("*/*.jsonl")
                if f'"cwd":"{folder}"' in path.read_text(encoding="utf-8")[:2000]]
        if not kept:
            raise NotShown(f"{project}'s chat has no record")
        lines = kept[0].read_text(encoding="utf-8").splitlines()
        rows = [json.loads(line) for line in lines]
        yours, its, ends = (next(row for row in rows if row["type"] == kind) for kind in ("user", "assistant", "system"))
        words = "The ebb leaves the harbour an hour after the bell, and the ferries wait on it.".split()
        at = time.time() - 60 * 60 * 48
        grown = []

        def row(like, message, after):
            nonlocal at
            at += after
            made = {**json.loads(json.dumps(like)), "uuid": str(uuid.uuid4()),
                    "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S.000Z", time.gmtime(at))}
            if message:
                made["message"].update(message)
            grown.append(json.dumps(made, ensure_ascii=False, separators=(",", ":")))
        for turn in range(turns):
            said = " ".join(words[(turn * 5 + n) % len(words)] for n in range(20 + turn * 7 % 90))
            code = "\n\n```dart\nint tide(int hour) => hour * 6;\n```" if turn % 9 == 0 else ""
            row(yours, {"content": f"tide {turn + 1}: {' '.join(words[:6 + turn % 9])}"}, 70)
            row(its, {"id": f"msg_{uuid.uuid4().hex[:24]}",
                      "content": [{"type": "text", "text": f"**Tide {turn + 1}** {said}{code}"}]}, 9)
            row(ends, None, 1)
        kept[0].write_text("\n".join(grown + lines) + "\n", encoding="utf-8")
        self.sh("server", "start")

    def seeds(self):
        """The projects on the PC, and what the agent is asked to run there."""
        def git(folder, line):
            subprocess.run(["bash", "-c", line], cwd=folder, check=True, capture_output=True,
                           env={**os.environ, "HOME": str(self.home), "GIT_CONFIG_GLOBAL": str(self.home / ".gitconfig")})
        for name in "harbor", "tide":
            folder = self.home / name
            (folder / "lib").mkdir(parents=True, exist_ok=True)
            (folder / "README.md").write_text(
                f"# {name}\n\nA made-up project, its ships in [the list](lib/tides.dart).\n", encoding="utf-8")
            (folder / "lib/berths.dart").write_text(
                "const berths = 4;\n\nint free(int taken) {\n  return berths - taken;\n}\n", encoding="utf-8")
            tides = [f"int tide{n}(int hour) => hour * {n % 7} + {n};" for n in range(LONG)]
            (folder / "lib/tides.dart").write_text("\n".join(tides) + "\n", encoding="utf-8")
            git(folder, "git init -q -b main; git add .; git commit -qm Start; git checkout -qb tides")
            for n in range(20, LONG, 60):
                tides[n] = f"int tide{n}(int hour) => hour * {n % 7} - {n}; // the ebb"
                tides[n + 1] = f"int tide{n + 1}(int hour, {{int berth = 0}}) => hour + berth;"
            (folder / "lib/tides.dart").write_text("\n".join(tides) + "\n", encoding="utf-8")
            git(folder, "git commit -qam 'Count the ebb'; git checkout -q main")
        day = self.home / "day"
        day.mkdir(exist_ok=True)
        (day / "decision.sh").write_text(DECISION, encoding="utf-8")
        lines = "\n\n".join(
            f"## Pier {n}\n\nThe crew counts each crate on pier {n} before the tide turns, and "
            f"a lamp marks the quay for boats that come late from the far shore." for n in range(1, 13))
        (day / "page.sh").write_text(PAGE.replace("LINES", lines), encoding="utf-8")
        (day / "drawn.sh").write_text(DRAWN, encoding="utf-8")
        (day / "review.sh").write_text("ruddr review open --branch tides\n", encoding="utf-8")

    def fills(self):
        """The PC as it stands before the phone comes: two projects, two chats."""
        self.seeds()
        self.ask("claim")
        self.ask("name", words="Harbor PC")
        self.ask("project", folder=str(self.home / "harbor"), name="harbor")
        self.ask("project", folder=str(self.home / "tide"), name="tide")
        chat = self.ask("start", 120, folder=str(self.home / "harbor"), words="hello from the PC")
        self.ask("start", 120, folder=str(self.home / "tide"), words="tell me the tides")
        if not self.agent_read("hello from the PC", 90):
            raise NotShown("the agent on the PC never answered: day-look-agent.log")
        return chat


DECISION = """ruddr decision open --topic ferries --waits <<'MD'
# How are the ferries listed?

The list shows ten, and the rest come as you scroll.

## A. By size {rec}

The largest first.

## B. By name

As in the harbor book.
MD
"""

PAGE = """mkdir -p .ruddr/pages
cat > .ruddr/pages/piers.md <<'MD'
# The piers, one by one

What the crew found on each this week.

LINES
MD
ruddr page open .ruddr/pages/piers.md --topic piers
"""

DRAWN = """mkdir -p .ruddr/pages
cat > .ruddr/pages/harbour.html <<'HTML'
<!doctype html><title>Harbour</title>
<main><section id="s" data-states="list map"><h1>The harbour</h1>
<p>The list leads and the map follows.</p>
<p>Ferries come by size, the largest first.</p></section></main>
HTML
ruddr page open .ruddr/pages/harbour.html --topic harbour
"""
