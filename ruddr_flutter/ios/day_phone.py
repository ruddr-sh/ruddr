"""The iPhone of day_look.py: a simulator on a Mac, with no window, reached by
SSH alone. It's touched and read by the hand (day_hand/), which reads what
VoiceOver would: what a step can't find there, VoiceOver can't either.

DAY_MAC      ssh's words for the Mac, as `-i key ana@mac`
DAY_FOLDER   the walk's own folder on the Mac, in its home
"""
import json
import os
import re
import shlex
import socket
import subprocess
import time

APP = "sh.ruddr.app"
BOARD = "com.apple.springboard"
MAC = shlex.split(os.environ.get("DAY_MAC", ""))
THERE = os.environ.get("DAY_FOLDER", "ruddr-day")
HAND = int(os.environ.get("DAY_HAND_PORT", "18850"))

# XCUIElement.ElementType, those a walk meets.
KINDS = {0: "any", 1: "other", 2: "app", 3: "group", 4: "window", 5: "sheet", 7: "alert", 8: "dialog",
         9: "button", 19: "keyboard", 20: "key", 21: "nav", 22: "tabs", 40: "switch", 42: "link", 43: "image",
         46: "scroll", 48: "text", 49: "field", 50: "secret", 52: "area", 57: "web", 75: "cell", 45: "search"}


# The keyboard's own, which every field would list.
KEYBOARD = {"Next keyboard\nPortuguês (Brasil)", "Next keyboard", "Dictate", "shift", "Emoji", "done", "Typing Predictions"}


class NotShown(Exception):
    """What a step stands on wasn't there."""


class CantRead(Exception):
    """The script couldn't read what the step shows."""


def until(seconds, asks, every=0.3):
    """What `asks` gives once it's true, or as it stands after `seconds`."""
    end = time.monotonic() + seconds
    while True:
        got = asks()
        if got or time.monotonic() > end:
            return got
        time.sleep(every)


class Node:
    """One thing on the screen, as VoiceOver gets it, in points."""

    def __init__(self, row):
        self.kind = KINDS.get(row["kind"], str(row["kind"]))
        self.depth = row["depth"]
        self.box = tuple(row["box"])
        self.label = row.get("label", "")
        self.value = row.get("value", "")
        self.id = row.get("id", "")
        self.hint = row.get("hint", "")
        self.off = row.get("off", False)
        self.chosen = row.get("chosen", False)
        self.words = "\n".join(filter(None, (self.label, self.value)))

    @property
    def at(self):
        left, top, right, bottom = self.box
        return (left + right) / 2, (top + bottom) / 2

    @property
    def size(self):
        left, top, right, bottom = self.box
        return right - left, bottom - top

    def __str__(self):
        said = " · ".join(filter(None, (
            repr(self.label) if self.label else "", f"= {self.value!r}" if self.value else "",
            f"hint {self.hint!r}" if self.hint else "", "off" if self.off else "",
            "chosen" if self.chosen else "")))
        return f"{'  ' * 0}{self.kind} {said or 'says nothing'} {[round(n) for n in self.box]}"


class Phone:
    def __init__(self, device):
        self.device = device
        self.line = None
        self.given = b""

    # The Mac's shell.

    @staticmethod
    def mac(line, within=60, given=None, raw=False):
        """What the Mac's shell says to `line`, and how it ended."""
        try:
            ran = subprocess.run(["ssh", *MAC, line], input=given, capture_output=True, timeout=within,
                                 check=False, stdin=None if given else subprocess.DEVNULL)
        except subprocess.TimeoutExpired:
            return 124, b"" if raw else f"it went on past {within} s"
        if raw:
            return ran.returncode, ran.stdout
        return ran.returncode, ran.stdout.decode("utf-8", "replace").strip()

    def sim(self, *words, within=60, given=None, raw=False):
        """simctl's word on this iPhone: `sim("io", "screenshot", "-")`."""
        line = shlex.join(["xcrun", "simctl", words[0], self.device, *words[1:]])
        return self.mac(f"{line} 2>> {THERE}/simctl.log", within, given, raw)

    # The hand.

    def asks(self, do, within=60, **more):
        """What the hand says to `do`."""
        for again in (False, True):
            try:
                if not self.line:
                    self.line = socket.create_connection(("127.0.0.1", HAND), 5)
                    self.given = b""
                self.line.settimeout(within)
                self.line.sendall(json.dumps({"do": do, **more}).encode() + b"\n")
                while b"\n" not in self.given:
                    piece = self.line.recv(1 << 20)
                    if not piece:
                        raise ConnectionError("the hand let go")
                    self.given += piece
                said, _, self.given = self.given.partition(b"\n")
                told = json.loads(said)
                if "error" in told:
                    raise CantRead(f"the hand's {do}: {told['error']}")
                return told
            except OSError as why:
                self.line = None
                if again:
                    raise CantRead(f"the hand gave nothing to {do}: {why}") from why
                time.sleep(1)
        return {}

    def nodes(self, app=APP):
        return [Node(row) for row in self.asks("tree", app=app)["rows"]]

    def shown(self, app=APP):
        """The things that say something, or take a touch."""
        return [each for each in self.nodes(app)
                if (each.words or each.hint or each.kind in ("button", "field", "area", "link", "switch"))
                and each.kind not in ("app", "window", "key") and each.words not in KEYBOARD]

    def find(self, words, kind=None, last=False, app=APP):
        """The smallest thing whose words match, or the last."""
        found = [each for each in self.shown(app)
                 if re.search(words, each.words or each.hint, re.M)
                 and (kind is None or each.kind in kind.split("|")) and min(each.size) > 0]
        if not found:
            return None
        return found[-1] if last else min(found, key=lambda each: each.size[0] * each.size[1])

    def says(self, words, within=20, **which):
        return until(within, lambda: self.find(words, **which))

    def tap(self, words, within=15, rest=0.7, **which):
        """Taps the thing that says `words`, or a Node."""
        found = words if isinstance(words, Node) else until(within, lambda: self.find(words, **which))
        if not found:
            raise NotShown(f"nothing on the screen says {words!r}")
        self.touch(*found.at, rest=rest)
        return found

    def touch(self, x, y, held=0.0, rest=0.7):
        if held:
            self.asks("press", x=x, y=y, **{"for": held})
        else:
            self.asks("tap", x=x, y=y)
        time.sleep(rest)

    def drag(self, start, end, speed=800, hold=0.02, stay=0.0, rest=0.7):
        """A finger from `start` to `end`, `speed` points a second."""
        self.asks("drag", **{"from": list(start), "to": list(end)}, speed=speed, hold=hold, stay=stay)
        time.sleep(rest)

    def back(self, y=400, rest=0.9):
        """iOS's swipe back, from the left edge."""
        self.drag((1, y), (300, y), speed=1200, rest=rest)

    def types(self, words, app=APP):
        self.asks("type", app=app, words=words, within=90)
        time.sleep(0.3)

    def push(self, title, body, kept, number):
        """A notification as Ruddr's own extension leaves it (PushNote.swift), with the id by which
        Firebase's part takes its tap: a simulator runs no extension."""
        given = {"aps": {"alert": {"title": title, "body": body}, "sound": "default"},
                 "gcm.message_id": f"made-up-{time.time():.0f}", "NotificationId": number,
                 "payload": json.dumps(kept, sort_keys=True)}
        return self.mac(f"cat > {THERE}/push.json && xcrun simctl push {self.device} {APP} {THERE}/push.json",
                        given=json.dumps(given).encode())

    @staticmethod
    def brightest(picture, box):
        """The brightest point of a picture's part, in points, from 0 to 255."""
        from PIL import Image  # pylint: disable=import-outside-toplevel
        with Image.open(picture) as shot:
            part = shot.convert("L").crop(tuple(round(side * shot.width / 402) for side in box))
            return part.getextrema()[1]

    @staticmethod
    def wide(picture):
        """Whether a picture is of the phone on its side."""
        from PIL import Image  # pylint: disable=import-outside-toplevel
        with Image.open(picture) as shot:
            return shot.width > shot.height

    @staticmethod
    def blue(picture, box):
        """Whether a picture's part, in points, is the blue of iOS's own first button, all of it."""
        from PIL import Image  # pylint: disable=import-outside-toplevel
        with Image.open(picture) as shot:
            part = shot.convert("RGB").crop(tuple(round(side * shot.width / 402) for side in box))
            (_, red), (green, _), (blue, _) = part.getextrema()
            return red < 80 and 90 < green and blue > 200

    def picture(self, to, thirds=2):
        """The screen, in the file `to`, at `thirds`/3 of its pixels."""
        import io  # pylint: disable=import-outside-toplevel

        from PIL import Image  # pylint: disable=import-outside-toplevel
        code, png = self.mac(f"xcrun simctl io {self.device} screenshot --type=png {THERE}/shot.png "
                             f"> {THERE}/shot.log 2>&1 && cat {THERE}/shot.png", raw=True)
        if code or not png:
            raise CantRead(f"no picture: simctl ended with {code}")
        with Image.open(io.BytesIO(png)) as shot:
            shot = shot.convert("RGB")
            shot.resize((shot.width * thirds // 6, shot.height * thirds // 6), Image.LANCZOS).save(to)
        return to
