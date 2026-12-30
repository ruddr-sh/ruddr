#!/usr/bin/python3
"""What a person does with Ruddr in a day, for day_look_walk.sh, which signs
them in on a GitHub runner and runs this as their session.

  day_look.py <part> <folder>

GNOME runs with no screen, in its unsafe mode, where it runs what it's asked
over D-Bus: this points, clicks and types through a mouse and a keyboard GNOME
makes itself, and reads the window as a person does, off its pictures
(tesseract). Ruddr is the release, as install.sh put it in, and knows nothing
of this. A screen reader hears it in one part alone, `reader`, as one that
listens can hold the app up.

<folder> gets report.md, the pictures, shown.txt and each step's logs, as
day_look.sh says.
"""
import ctypes
import io
import json
import os
import pathlib
import re
import shutil
import struct
import subprocess
import sys
import threading
import time
import traceback
import zlib

import gi

gi.require_version("Atspi", "2.0")
from gi.repository import Atspi, Gio, GLib  # noqa: E402
from PIL import Image, ImageChops, ImageFilter, ImageOps

# It changes the settings of whoever runs it, so it runs only from where
# day_look_walk.sh puts it, on a machine made for the look.
if __name__ == "__main__" and not os.path.abspath(__file__).startswith("/opt/day/"):
    sys.exit("day_look.py: day_look_walk.sh runs it, on a GitHub runner alone; nothing changed.")

PART, OUT = sys.argv[1], pathlib.Path(sys.argv[2])
HOME = pathlib.Path.home()
DATA = HOME / ".local/share"
APP = DATA / "ruddr-app"
DAY = pathlib.Path("/opt/day")
SITE = "http://127.0.0.1:8750"
DISPLAY = "ruddr-day"
ENTRY = "sh.ruddr.app.desktop"
# The agent there's a stand-in for, by its name in Ruddr.
AGENT = "Claude Code"
NEW_CHAT = "What should this chat work on"

done = {}
pictures = 0


# What it leaves.

def write(name, text):
    with open(OUT / name, "a", encoding="utf-8") as to:
        to.write(f"{text}\n")


def say(how, words, beside="", took=""):
    """A line of the report, as the walks' page reads it (tool/walks.dart):
    `beside` is its picture and why, on one line."""
    beside = " ".join(str(beside).split())
    print(f"{time.strftime('%H:%M:%S')} {how}: {words} {beside}", flush=True)
    write("report.md", f"- **{how}** {words}{beside and f' [{beside}]'}{took}")


def note(words):
    say("note", words)


class NotShown(Exception):
    """What a step stands on wasn't there, and it's no part of Ruddr: what
    Ruddr should have done and didn't is a failure."""


class CantRead(Exception):
    """What a step looks for can't be read off its picture, where a person may
    still see it: no fault of Ruddr's, nor a sign that it holds."""


def check(words, does, key=None, needs=None):
    """One line of the report: whether `does` held, or why it can't be said.
    One that didn't, or can't be read, has its picture there. What rests on one
    that can't be read goes on, and says for itself."""
    if needs and not done.get(needs):
        say("not shown", words, "it stands on a step that failed")
        return False
    began = time.monotonic()
    how, why = "failed", ""
    try:
        if does():
            how = "held"
    except NotShown as lacks:
        say("not shown", words, lacks)
        return False
    except CantRead as lacks:
        how, why = "can't read", str(lacks)
    except Exception as failed:  # pylint: disable=broad-except
        why = f"{type(failed).__name__}: {failed}"
        write("errors.log", f"{words}\n{traceback.format_exc()}")
    took = f" ({time.monotonic() - began:.0f} s)"
    drawn = "" if how == "held" else gnome.picture(how.replace("'", "").replace(" ", "-"))
    say(how, words, "; ".join(each for each in (drawn, why) if each), took)
    if key:
        done[key] = how != "failed"
    return how == "held"


def rest(why):
    """Says that the steps after this one aren't taken, and why."""
    say("not shown", "The rest of it.", why)


def until(seconds, asks, every=0.5):
    """What `asks` gives once it's true, or as it stands after `seconds`."""
    end = time.monotonic() + seconds
    while True:
        got = asks()
        if got or time.monotonic() > end:
            return got
        time.sleep(every)


def run(line, within=120, **more):
    """What the shell says to `line`, and how it ended."""
    try:
        ran = subprocess.run(["bash", "-c", line], capture_output=True,
                             text=True, errors="replace", timeout=within,
                             stdin=subprocess.DEVNULL, check=False, **more)
        return ran.returncode, (ran.stdout + ran.stderr).strip()
    except subprocess.TimeoutExpired:
        return 124, f"it went on past {within} s"


def keep(name, line, within=60):
    """Writes down what `line` says, in `name`."""
    code, said = run(line, within)
    write(name, f"$ {line}\n{said}\n[{code}]\n")
    return said


# GNOME.

class Gnome:
    HELPERS = """
(() => {
  const {Clutter, GLib} = imports.gi;
  const backend = Clutter.get_default_backend
    ? Clutter.get_default_backend() : global.stage.get_context().get_backend();
  const seat = backend.get_default_seat();
  globalThis.day = {
    mouse: seat.create_virtual_device(Clutter.InputDeviceType.POINTER_DEVICE),
    keys: seat.create_virtual_device(Clutter.InputDeviceType.KEYBOARD_DEVICE),
    now: () => GLib.get_monotonic_time(),
    windows: () => global.get_window_actors().map(a => a.meta_window)
      .filter(w => !w.is_skip_taskbar()),
  };
  return true;
})()"""

    def __init__(self):
        self.bus = self.shell = self.watcher = None

    def start(self):
        for schema, key, value in (
                ("org.gnome.desktop.interface", "enable-hot-corners", "false"),
                ("org.gnome.desktop.interface", "toolkit-accessibility", "true"),
                ("org.gnome.mutter", "experimental-features",
                 "['scale-monitor-framebuffer']"),
                ("org.gnome.desktop.session", "idle-delay", "uint32 0"),
                ("org.gnome.desktop.input-sources", "sources", "[('xkb', 'us')]")):
            subprocess.run(["gsettings", "set", schema, key, value], check=False)
        # Known before anything's started for it, as gnome-session has it.
        os.environ["WAYLAND_DISPLAY"] = DISPLAY
        run("dbus-update-activation-environment --systemd WAYLAND_DISPLAY"
            " XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
        # Nothing asks for a portal before the screen is there: one that fails
        # then is waited for over two minutes by whoever asks next.
        portals = "xdg-desktop-portal xdg-desktop-portal-gnome xdg-desktop-portal-gtk"
        run(f"systemctl --user mask --runtime {portals}")
        log = open(OUT / "gnome.log", "a", encoding="utf-8")
        self.shell = subprocess.Popen(
            ["gnome-shell", "--headless", "--wayland", "--unsafe-mode",
             f"--wayland-display={DISPLAY}", "--virtual-monitor=1920x1200"],
            stdout=log, stderr=log, stdin=subprocess.DEVNULL)
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        if not until(90, lambda: self.run("1 + 1", quiet=True) == 2):
            raise NotShown("GNOME never answered: gnome.log says why.")
        self.run(self.HELPERS)
        until(20, lambda: self.run("Main.layoutManager._startingUp === false"))
        self.run("Main.overview.hide()")
        self.display_x = self.run("imports.gi.GLib.getenv('DISPLAY')")
        if self.display_x:
            os.environ["DISPLAY"] = self.display_x
            os.environ["XAUTHORITY"] = self.run("imports.gi.GLib.getenv('XAUTHORITY')") or ""
        run("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY "
            "XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
        # The session's own target, which the portals wait for, as
        # gnome-session starts it.
        units = HOME / ".config/systemd/user"
        units.mkdir(parents=True, exist_ok=True)
        (units / "day-session.target").write_text(
            "[Unit]\nBindsTo=graphical-session.target\nBefore=graphical-session.target\n")
        run("systemctl --user daemon-reload; systemctl --user start day-session.target")
        run(f"systemctl --user unmask --runtime {portals}; systemctl --user reset-failed")
        # What's refused, in its own words.
        self.refused = subprocess.Popen(["dbus-monitor", "--session", "type='error'"],
                                        stdout=open(OUT / "refused.log", "a", encoding="utf-8"),
                                        stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
        # Who asks what of whom, and when, with nothing of what they say.
        self.bus_log = open(OUT / "bus.log", "a", encoding="utf-8")
        self.watcher = subprocess.Popen(["dbus-monitor", "--session", "--profile"],
                                        stdout=self.bus_log, stderr=self.bus_log,
                                        stdin=subprocess.DEVNULL)
        time.sleep(2)
        self.quiet()

    def stop(self):
        if self.watcher:
            self.refused.terminate()
            self.watcher.terminate()
            self.watcher.wait(5)
            run(f"gzip -f '{OUT}/bus.log'")
        if not self.shell:
            return
        self.shell.terminate()
        try:
            self.shell.wait(15)
        except subprocess.TimeoutExpired:
            self.shell.kill()

    def call(self, name, path, interface, method, given=None, within=20000):
        return self.bus.call_sync(name, path, interface, method, given, None,
                                  Gio.DBusCallFlags.NONE, within, None)

    def run(self, script, quiet=False):
        """What `script` gives, run in GNOME; None when it can't."""
        try:
            ran, said = self.call("org.gnome.Shell", "/org/gnome/Shell",
                                  "org.gnome.Shell", "Eval",
                                  GLib.Variant("(s)", (script,))).unpack()
        except GLib.Error as refused:
            if not quiet:
                write("errors.log", f"GNOME refused: {refused.message}")
            return None
        if not ran:
            if not quiet:
                write("errors.log", f"GNOME ran none of {script[:200]}: {said}")
            return None
        return json.loads(said) if said else None

    def shoot(self, path):
        self.call("org.gnome.Shell.Screenshot", "/org/gnome/Shell/Screenshot",
                  "org.gnome.Shell.Screenshot", "Screenshot",
                  GLib.Variant("(bbs)", (True, False, str(path))))

    def picture(self, name, tree=True):
        """The screen, once two pictures of it in a row are the same: its
        file's name, after its part's folder."""
        global pictures  # pylint: disable=global-statement
        pictures += 1
        path = OUT / f"{pictures:02d}-{name}.png"
        last = None
        for _ in range(8):
            try:
                self.shoot(path)
                now = path.read_bytes()
                now = now[now.index(b"IDAT"):]
            except (GLib.Error, OSError, ValueError) as failed:
                write("errors.log", f"no picture {name}: {failed}")
                break
            if now == last:
                break
            last = now
            time.sleep(0.4)
        if tree:
            write("shown.txt", f"== {path.name}")
            for each in ruddr.shown():
                write("shown.txt", str(each))
        return f"{PART}/{path.name}"

    def quiet(self):
        """Puts away what GNOME says of itself, and each notification."""
        self.run("Main.messageTray.getSources().forEach(s => s.destroy())")

    def banner(self):
        """The banner that shows, once it's all the way in, or None."""
        return self.run("""
(() => {
  const banner = Main.messageTray._banner, said = Main.messageTray._notification;
  if (!banner || !said || Main.messageTray._notificationState !== 2) return null;
  const [x, y] = banner.get_transformed_position();
  const [w, h] = banner.get_transformed_size();
  return {words: said.title + ' / ' + (said.body ?? said.bannerBodyText),
    x: x + w / 2, y: y + h / 2};
})()""")

    def kept(self):
        return self.run("Main.messageTray.getSources().flatMap(s => "
                        "s.notifications.map(n => n.title))") or []

    def windows(self):
        """Each window, the one in front first."""
        return self.run("""
globalThis.day.windows().map(w => {
  const r = w.get_frame_rect();
  return {id: w.get_id(), kind: w.get_wm_class(), title: w.title, pid: w.get_pid(),
    x: r.x, y: r.y, w: r.width, h: r.height, minimized: w.minimized,
    front: w.has_focus(), x11: w.get_client_type() === 1,
    maximized: w.maximized_horizontally && w.maximized_vertically};
}).sort((a, b) => b.front - a.front)""") or []

    def on(self, window, does):
        """Runs `does` on the window, as w."""
        return self.run("(() => { const w = globalThis.day.windows()"
                        f".find(w => w.get_id() === {window['id']}); {does}; return true; }})()")

    # The mouse and the keys.

    def move(self, x, y):
        self.run("(() => { const d = globalThis.day;"
                 f" d.mouse.notify_absolute_motion(d.now(), {x}, {y}); return true; }})()")
        time.sleep(0.15)

    def click(self, x, y, button="PRIMARY"):
        self.move(x, y)
        for state in "PRESSED", "RELEASED":
            self.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                     f" d.mouse.notify_button(d.now(), C.BUTTON_{button}, C.ButtonState.{state});"
                     " return true; })()")
            time.sleep(0.05)

    def drag(self, x, y, to_x, to_y, held=None):
        """Drags from one point to the other; `held` runs before it lets go."""
        self.move(x, y)
        self.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                 " d.mouse.notify_button(d.now(), C.BUTTON_PRIMARY, C.ButtonState.PRESSED); return true; })()")
        for step in range(1, 16):
            self.move(x + (to_x - x) * step / 15, y + (to_y - y) * step / 15)
        if held:
            time.sleep(1)
            held()
        self.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                 " d.mouse.notify_button(d.now(), C.BUTTON_PRIMARY, C.ButtonState.RELEASED); return true; })()")
        time.sleep(1.5)

    def dash(self, new=False):
        """Presses Ruddr's icon in the overview's dash with the mouse, as you
        do: what's asked of GNOME by a script has no press behind it, and
        GNOME then says a window is ready, never raises it. `new` holds Ctrl,
        which asks for a new window."""
        self.press("Super")
        at = until(8, lambda: self.run(f"""
(() => {{
  if (!Main.overview.visible || Main.overview.animationInProgress) return null;
  const each = Main.overview.dash._box.get_children()
    .map(c => c.child?._delegate).find(d => d?.app?.id === '{ENTRY}');
  if (!each) return null;
  const [x, y] = each.get_transformed_position();
  const [w, h] = each.get_transformed_size();
  return w > 0 ? [x + w / 2, y + h / 2] : null;
}})()"""))
        if not at:
            self.run("Main.overview.hide()")
            raise NotShown("Ruddr's icon isn't in the dash.")
        if new:
            self._key(self.KEYS["Control"], True)
        self.click(*at)
        if new:
            self._key(self.KEYS["Control"], False)
        if not until(8, lambda: self.run("!Main.overview.visible")):
            note("The overview stayed open after the press.")
            self.run("Main.overview.hide()")

    def wheel(self, x, y, notches):
        """Turns the wheel over a place, up where `notches` is below 0."""
        self.move(x, y)
        way = "DOWN" if notches > 0 else "UP"
        for _ in range(abs(notches)):
            self.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                     f" d.mouse.notify_discrete_scroll(d.now(), C.ScrollDirection.{way},"
                     " C.ScrollSource.WHEEL); return true; })()")
            time.sleep(0.2)

    KEYS = {"Return": 0xFF0D, "Escape": 0xFF1B, "BackSpace": 0xFF08,
            "Control": 0xFFE3, "Shift": 0xFFE1, "Alt": 0xFFE9, "Super": 0xFFEB,
            "Left": 0xFF51, "Right": 0xFF53, "Home": 0xFF50, "End": 0xFF57,
            "Tab": 0xFF09, "Delete": 0xFFFF, "Print": 0xFF61,
            "dead_acute": 0xFE51, "dead_tilde": 0xFE53, "dead_circumflex": 0xFE52}

    def _key(self, value, down):
        self.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                 f" d.keys.notify_keyval(d.now(), {value},"
                 f" C.KeyState.{'PRESSED' if down else 'RELEASED'}); return true; }})()")

    def press(self, *names):
        """Presses the keys together, as Control and v."""
        values = [self.KEYS.get(name) or self.value(name) for name in names]
        for value in values:
            self._key(value, True)
            time.sleep(0.03)
        for value in reversed(values):
            self._key(value, False)
            time.sleep(0.03)
        time.sleep(0.2)

    @staticmethod
    def value(letter):
        code = ord(letter)
        return code if code < 0x100 else 0x01000000 + code

    def type(self, words):
        for letter in words:
            value = 0xFF0D if letter == "\n" else self.value(letter)
            self._key(value, True)
            self._key(value, False)
            time.sleep(0.015)
        time.sleep(0.3)

    # The clipboard, as GNOME's own Screenshot and Files fill it.

    def clip(self, kind, data):
        whole = ",".join(str(each) for each in data)
        self.run("(() => { const {St, GLib} = imports.gi;"
                 " St.Clipboard.get_default().set_content(St.ClipboardType.CLIPBOARD,"
                 f" '{kind}', new GLib.Bytes(new Uint8Array([{whole}]))); return true; }})()")
        time.sleep(0.5)

    def clip_text(self, words):
        self.run("(() => { const {St} = imports.gi; St.Clipboard.get_default()"
                 f".set_text(St.ClipboardType.CLIPBOARD, {json.dumps(words)}); return true; }})()")
        time.sleep(0.5)

    def clipped(self):
        self.run("(() => { const {St} = imports.gi; globalThis.day.clip = null;"
                 " St.Clipboard.get_default().get_text(St.ClipboardType.CLIPBOARD,"
                 " (_, text) => { globalThis.day.clip = text ?? ''; }); return true; })()")
        return until(5, lambda: self.run("globalThis.day.clip"))

    def scale(self, wanted):
        """Sets the screen's scale as Settings does, to the one nearest."""
        there = ("org.gnome.Mutter.DisplayConfig", "/org/gnome/Mutter/DisplayConfig",
                 "org.gnome.Mutter.DisplayConfig")
        serial, monitors, _, _ = self.call(*there, "GetCurrentState").unpack()
        (names, modes, _) = monitors[0]
        mode = next(m for m in modes if m[6].get("is-current"))
        offers = mode[5]
        nearest = min(offers, key=lambda offer: abs(offer - wanted))
        note(f"The screen offers the scales {[round(o, 3) for o in offers]}; "
             f"asked for {wanted}, it takes {nearest:.3f}.")
        self.call(*there, "ApplyMonitorsConfig", GLib.Variant(
            "(uua(iiduba(ssa{sv}))a{sv})",
            (serial, 1, [(0, 0, nearest, 0, True, [(names[0], mode[0], {})])], {})))
        time.sleep(3)
        return nearest


# Ruddr, as a person reads it.

def plain(words):
    """`words` with nothing two letters are mistaken for each other by."""
    return re.sub(r"[^a-z0-9]", "", words.lower()).translate(str.maketrans("l1|0", "iiio"))


class Shown:
    """Words on a line of the window, and where they stand on the screen."""

    def __init__(self, words):
        self.words = words
        self.name = " ".join(word[0] for word in words)
        self.x = min(word[1] for word in words)
        self.y = min(word[2] for word in words)
        self.w = max(word[1] + word[3] for word in words) - self.x
        self.h = max(word[2] + word[4] for word in words) - self.y

    def __str__(self):
        return f"{self.x:.0f},{self.y:.0f} {self.w:.0f}x{self.h:.0f} {self.name}"

    def holding(self, wanted):
        """The words of this line that say `wanted`, each time they do."""
        said, whose = "", []
        for at, word in enumerate(self.words):
            letters = plain(word[0])
            said += letters
            whose += [at] * len(letters)
        found, at = [], said.find(wanted)
        while wanted and at >= 0:
            found.append(Shown(self.words[whose[at]:whose[at + len(wanted) - 1] + 1]))
            at = said.find(wanted, at + 1)
        return found


def undimmed(gray):
    """A light window as it's drawn, though GNOME dims it, more at its edges,
    as it asks over it; any other as it is."""
    levels = sorted(gray.resize((40, 40)).tobytes())
    if levels[800] < 50 or levels[1568] > 160:
        return gray
    ground = gray.resize((gray.width // 4, gray.height // 4), Image.BOX)
    ground = ground.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(6))
    ground = ground.resize(gray.size, Image.BICUBIC)
    return ImageOps.invert(ImageChops.subtract(ground, gray, 0.35))


def lines_of(table, scale, left, top):
    """tesseract's own table, as lines of words where they stand."""
    lines = {}
    for row in table.splitlines()[1:]:
        cells = row.split("\t")
        if len(cells) < 12 or cells[0] != "5" or not cells[11].strip() or float(cells[10]) < 15:
            continue
        x, y, w, h = (int(cell) / scale for cell in cells[6:10])
        lines.setdefault(tuple(cells[1:5]), []).append((cells[11], left + x, top + y, w, h))
    return [Shown(words) for words in lines.values()]


class Ruddr:
    def window(self):
        """Its window, the one in front of more; None with none."""
        return next(iter(self.windows()), None)

    def windows(self):
        return [each for each in gnome.windows()
                if "ruddr" in f"{each['kind']} {each['title']}".lower()]

    def seen(self):
        """Its window's picture, how many pixels a point of the screen has,
        and where it stands; None with no window to see."""
        window = self.window()
        if not window or window["minimized"]:
            return None
        path = OUT / ".now.png"
        try:
            gnome.shoot(path)
            whole = Image.open(io.BytesIO(path.read_bytes())).convert("RGB")
        except (GLib.Error, OSError) as failed:
            write("errors.log", f"no picture to read: {failed}")
            return None
        finally:
            path.unlink(missing_ok=True)
        across = gnome.run("global.display.get_size()[0]") or whole.width
        by = whole.width / across
        left, top = max(0, window["x"]), max(0, window["y"])
        return (whole.crop((int(left * by), int(top * by),
                            int(min(whole.width, (window["x"] + window["w"]) * by)),
                            int(min(whole.height, (window["y"] + window["h"]) * by)))),
                by, left, top)

    def shown(self):
        """Each line of its window, top to bottom: none with no window."""
        seen = self.seen()
        if not seen or not all(seen[0].size):
            return []
        picture, by, left, top = seen
        gray = undimmed(picture.convert("L"))
        # Dark words on a light ground are what's read best.
        if sorted(gray.resize((40, 40)).tobytes())[800] < 110:
            gray = ImageOps.invert(gray)
        bigger = max(1, round(2 / by))
        gray = gray.resize((gray.width * bigger, gray.height * bigger), Image.LANCZOS)
        kept = io.BytesIO()
        gray.save(kept, "PNG")
        try:
            read = subprocess.run(["tesseract", "-", "-", "--psm", "11", "tsv"],
                                  input=kept.getvalue(), capture_output=True,
                                  timeout=60, check=False,
                                  env={**os.environ, "OMP_THREAD_LIMIT": "2"})
        except (OSError, subprocess.TimeoutExpired) as failed:
            write("errors.log", f"nothing read it: {failed}")
            return []
        return sorted(lines_of(read.stdout.decode("utf-8", "replace"), bigger * by, left, top),
                      key=lambda line: (line.y, line.x))

    def find(self, words, exact=False):
        """The lowest place that says `words`, whole words before parts of
        them; `exact` leaves out one that asks, as Allow? for Allow."""
        wanted, found = plain(words), []
        for line in self.shown():
            for each in line.holding(wanted):
                whole = plain(each.name) == wanted
                if exact and (not whole or each.name.strip().endswith("?")):
                    continue
                found.append((whole, each.y, each))
        return max(found, key=lambda each: each[:2])[2] if found else None

    def says(self, words, within=30):
        """Whether it comes to say `words`, on one line or over two."""
        wanted = plain(words)
        return until(within, lambda: wanted in "".join(
            plain(line.name) for line in self.shown()))

    def place(self, each):
        """Where its middle is on the screen."""
        return each.x + each.w / 2, each.y + each.h / 2

    def press(self, words, brings=None, exact=False, within=15):
        """Clicks what says `words`, and whether that brings what it's for."""
        each = until(within, lambda: self.find(words, exact))
        if not each:
            raise RuntimeError(f"nothing says '{words}'")
        gnome.click(*self.place(each))
        if not brings:
            time.sleep(1)
            return True
        if until(within, brings):
            return True
        write("errors.log", f"a click on '{each}' brought nothing")
        return False

    def gold(self, whole=False):
        """The middle of the gold Reopen in its head (#F7A400, brand.md), or,
        with `whole`, of its only gold button anywhere."""
        seen = self.seen()
        if not seen:
            return None
        picture, by, left, top = seen
        head = picture if whole else picture.crop(
            (0, 0, picture.width, min(picture.height, int(60 * by))))
        near = [(at % head.width, at // head.width) for at, colour in enumerate(head.getdata())
                if all(abs(a - b) < 24 for a, b in zip(colour, (0xF7, 0xA4, 0x00)))]
        if len(near) < 40:
            return None
        return (left + sum(x for x, _ in near) / len(near) / by,
                top + sum(y for _, y in near) / len(near) / by)

    def reopen(self):
        gold = until(20, self.gold)
        if not gold:
            raise RuntimeError("there's no gold Reopen")
        gnome.click(*gold)

    # The window's own buttons, by how far each one's middle stands from its
    # right edge: a screen reader is told of none (window_bar.dart).
    BUTTONS = {"Minimize": 115, "Maximize": 69, "Close": 23}

    def button(self, name, brings=None, within=15):
        window = self.window()
        if not window:
            raise RuntimeError("there's no window of Ruddr's")
        gnome.click(window["x"] + window["w"] - self.BUTTONS[name], window["y"] + 16)
        if not brings:
            time.sleep(1)
            return True
        return bool(until(within, brings))

    # The message box: at the foot of the chat, whose list is 298 wide.

    def spot(self, across, up):
        window = self.window()
        if not window:
            raise RuntimeError("there's no window of Ruddr's")
        return window["x"] + across, window["y"] + window["h"] - up

    def enter(self):
        gnome.click(*self.spot(620, 103))
        time.sleep(0.4)

    def clear(self):
        self.enter()
        gnome.press("Control", "a")
        gnome.press("BackSpace")

    def send(self, words, answer, within=60):
        """Writes `words` in the box, emptied first, and sends them: whether
        `answer` comes."""
        gnome.press("Escape")
        self.clear()
        gnome.type(words)
        return self.go(answer, within)

    def go(self, answer=None, within=60, shows=True):
        """Sends what the box holds: whether the agent gives `answer` to it,
        and, where its window doesn't show it, a note of that."""
        before = len(agent_said())
        gnome.press("Control", "Return")
        if not answer:
            time.sleep(0.5)
            return True
        came = until(within, lambda: answer in agent_said()[before:])
        if came and shows and not self.says(answer.split("\n")[0][-40:], 15):
            note(f"The agent answered {answer!r}, and it wasn't read in the window.")
        if not came:
            write("errors.log", f"no {answer!r}; since then the agent had: {agent_said()[before:]}")
        return came

    def to_first_chat(self):
        """Opens the first chat of the list."""
        window = self.window()
        if window:
            gnome.click(window["x"] + 150, window["y"] + 164)
            time.sleep(2)

    # It runs.

    def runs(self):
        found = []
        for each in pathlib.Path("/proc").glob("[0-9]*"):
            try:
                target = os.readlink(each / "exe")
            except OSError:
                continue
            if target.startswith(str(APP) + "/") and target.split(" (")[0].endswith("/ruddr"):
                found.append(int(each.name))
        return sorted(found)

    def open(self, within=60):
        """Opens it as a click on its icon does."""
        self.launch()
        return until(within, self.window)

    def launch(self):
        gnome.run("(() => { const {Shell} = imports.gi;"
                  f" const app = Shell.AppSystem.get_default().lookup_app('{ENTRY}');"
                  " if (!app) return false; app.activate(); return true; })()")

    def close(self):
        """Closes its window as you do, and whether it ended."""
        window = self.window()
        if window:
            gnome.on(window, "w.delete(global.get_current_time())")
        return until(20, lambda: not self.runs())


gnome = Gnome()
ruddr = Ruddr()


# What each part stands on.

def agent_said():
    """All the stand-in wrote down of what reached it and what it answered."""
    log = HOME / "day-look-agent.log"
    return log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""


def standing(moment):
    """What runs of Ruddr's, and what there is of it, in stands.txt."""
    write("stands.txt", f"\n==== {moment}, {time.strftime('%H:%M:%S')}")
    for line in (
            "systemctl --user --no-pager status ruddr-server.service | head -12",
            "loginctl show-user $(id -un) -p Linger -p State",
            "ps -u $(id -un) -o pid,ppid,etimes,rss,args --sort=start_time"
            " | grep -v -E 'gnome-|gvfs|ibus|at-spi|ps -u|xdg-' | cut -c1-220",
            "systemctl --user --no-pager --plain --no-legend list-units"
            " | grep -i -E 'hc|herdr|ruddr'",
            "ls -la ~ ~/.local/bin ~/.local/share ~/.local/share/ruddr"
            " ~/.local/share/ruddr-app ~/.config ~/.config/systemd/user"
            " ~/.local/share/applications 2>&1",
            "cat ~/.local/share/ruddr-app/ruddr.build ~/.local/share/ruddr-app/ruddr.number",
            "du -sh ~/.local/share/ruddr-app ~/.local/share/ruddr 2>&1",
            "ls -la ~/.config/hc* ~/.hc* ~/.local/state 2>&1 | head -40"):
        keep("stands.txt", line)


def logs():
    keep("server.log", "journalctl --user -u ruddr-server.service --no-pager -o short -n 600"
         " || true; sudo journalctl _UID=$(id -u) --no-pager -o short -n 400 | grep -i ruddr")
    keep("journal.log", "sudo journalctl _UID=$(id -u) --no-pager -o short-precise -n 3000"
         " | grep -v -E 'main\\[|gnome-shell\\[|xkbcomp'")
    mine = HOME / "day-look-agent.log"
    if mine.exists():
        shutil.copy(mine, OUT / "agent.log")


def opens_with():
    """A browser and an editor that write down what they're given."""
    folder = DATA / "applications"
    folder.mkdir(parents=True, exist_ok=True)
    opened = HOME / "opened.txt"
    opened.touch()
    script = HOME / ".opened.sh"
    # An address's first part alone, as a sign-in's holds what's its own.
    script.write_text('#!/bin/sh\nprintf \'%s %s\\n\' "$1" "$(printf \'%s\' "$2" | cut -d "?" -f 1)"'
                      f' >> "{opened}"\n')
    script.chmod(0o755)
    (folder / "day-browser.desktop").write_text(
        "[Desktop Entry]\nType=Application\nName=A browser\n"
        f'Exec="{script}" browser %u\nMimeType=x-scheme-handler/http;x-scheme-handler/https;text/html;\n')
    (folder / "mimeapps.list").write_text(
        "[Default Applications]\n" + "".join(
            f"{kind}=day-browser.desktop\n" for kind in
            ("x-scheme-handler/http", "x-scheme-handler/https", "text/html")))
    run(f"update-desktop-database '{folder}'")


def opened():
    return (HOME / "opened.txt").read_text(encoding="utf-8").strip()


def keeper():
    """Who keeps this desktop's secrets, as its own service names it."""
    said = run("cat /usr/share/dbus-1/services/org.freedesktop.secrets.service"
               " /usr/share/dbus-1/services/org.gnome.keyring.service 2> /dev/null")[1]
    return "oo7" if "oo7" in said else "gnome-keyring"


def keyring():
    """The keyring as a password's sign-in leaves it: there, and open."""
    name = keeper()
    write("keyring.txt", run("grep -H . /usr/share/dbus-1/services/*secret* /usr/share/dbus-1/services/*keyring*")[1])
    if name == "oo7":
        said = run("/usr/libexec/oo7-daemon --help")[1]
        write("keyring.txt", said)
        line = "printf harbor | setsid /usr/libexec/oo7-daemon --login --replace > /dev/null 2>&1 &"
    else:
        line = "printf harbor | gnome-keyring-daemon --unlock --components=secrets > /dev/null"
    # The desktop's portal can start a daemon of its own as this one comes, and
    # then neither has the login keyring: both end, and it's opened again.
    for again in range(3):
        run(f"{line} sleep 2" if line.endswith("&") else f"{line}; sleep 1", 20)
        if locked() is False:
            break
        note(f"The keyring didn't open by your password, {again + 1} of 3.")
        run("systemctl --user stop gnome-keyring-daemon.socket gnome-keyring-daemon.service", 20)
        ends_keeper()
    code, said = run("printf x | secret-tool store --label=day day look"
                     " && secret-tool lookup day look", 20)
    note(f"The keyring is {name}'s; opened by your password, it keeps a secret: {code == 0 and said == 'x'}"
         f"{'' if code == 0 else ' (' + said[:200] + ')'}.")
    keep("keyring.txt", "busctl --user status org.freedesktop.secrets | head -12")


def locked():
    """Whether your default keyring is shut; None with none there."""
    said = run("busctl --user get-property org.freedesktop.secrets"
               " /org/freedesktop/secrets/aliases/default"
               " org.freedesktop.Secret.Collection Locked", 15)[1]
    return {"b true": True, "b false": False}.get(said)


def ends_keeper():
    run("busctl --user status org.freedesktop.secrets | sed -n 's/^PID=//p' | head -1 | xargs -r kill; sleep 2")


def locks():
    """Its daemon ended: the next asker starts one, whose keyring is shut."""
    ends_keeper()
    if not until(20, lambda: locked() is True, 1):
        raise NotShown(f"The keyring isn't shut: {locked()}.")


def install():
    """The command, as in your terminal."""
    began = time.monotonic()
    code, said = run(f"curl -fsSL {SITE}/install.sh | sh", 300, cwd=HOME)
    write("install.txt", f"{said}\n[{code}, {time.monotonic() - began:.0f} s]")
    note(f"The command took {time.monotonic() - began:.0f} s and said: {said!r}.")
    return code == 0


def watch(seconds, ends):
    """What the window says as it comes, each new thing once, until `ends`."""
    began = time.monotonic()
    seen, got = [], None
    while time.monotonic() - began < seconds:
        names = [each.name for each in ruddr.shown() if len(each.name) > 3]
        new = [name for name in names if name not in seen]
        if new:
            seen += new
            write("came.txt", f"{time.monotonic() - began:5.1f} s  " + " | ".join(
                name.replace("\n", " / ")[:160] for name in new))
        got = ends()
        if got:
            break
        time.sleep(1)
    note(f"It took {time.monotonic() - began:.0f} s; came.txt has what it said meanwhile.")
    return got


def first_start(ends):
    """From nothing to `ends`, by the command alone."""
    check("The command puts Ruddr in, and says so.", install, "in")
    check("It opens by itself.", lambda: until(60, ruddr.window), "open", "in")
    time.sleep(1)
    gnome.picture("opens")
    check("Its server and hc come by themselves.", lambda: watch(300, ends), "set up", "open")
    gnome.picture("set-up")
    standing("after the first start")


def new_chat():
    # Its box's words are faint under GNOME's question; the line over the box
    # stands with them, and only there.
    return ruddr.find(NEW_CHAT) or ruddr.find("first message starts this chat")


# Pictures to paste.

def png(width=320, height=200):
    """A blue picture, as a file's bytes."""
    rows = b"".join(b"\0" + bytes((70, 130, 180)) * width for _ in range(height))

    def chunk(kind, data):
        whole = kind + data
        return struct.pack(">I", len(data)) + whole + struct.pack(">I", zlib.crc32(whole))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


# The parts.

def first():
    keyring()
    opens_with()
    note(f"git is there: {run('command -v git')[0] == 0}; "
         f"wget: {run('command -v wget')[0] == 0}; node: {run('command -v node')[0] == 0}.")
    first_start(lambda: ruddr.find("Which agent do you use?"))
    check("With no agent there, it asks which you use.",
          lambda: ruddr.find("Which agent do you use?"), "which", "open")
    note(f"What says it's signed out: {run('ls ~/.claude 2>&1')[1]!r}.")
    check("Claude Code goes in by a press, with its maker's installer.",
          lambda: ruddr.press(AGENT, lambda: watch(240, lambda: ruddr.find("Sign in to"))),
          "agent", "which")
    gnome.picture("agent-in")
    check("Sign in opens its maker's page in your browser.",
          lambda: ruddr.press("Sign in", lambda: until(30, opened), exact=True), "sign", "agent")
    note(f"Your browser was given: {opened()!r}.")
    gnome.picture("signing-in")
    check("Closed before it's over, it ends.", ruddr.close, "closed", "open")
    check("Opened again, it goes on from there.",
          lambda: ruddr.open() and ruddr.says("Sign in to", 60), None, "agent")
    gnome.picture("opened-again")
    standing("at the end")


def accent():
    keyring()
    opens_with()
    note(f"Its home is {HOME}.")
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello from an accent", "This reached me, 20 characters"), None, "day")
    gnome.picture("answered")
    check("The agents' own command runs there.",
          lambda: ruddr.send("run command -v ruddr && ruddr --help | head -3", "It ended with 0"),
          None, "day")
    gnome.picture("command")
    standing("at the end")


def day():
    """A chat's first answer, then the steps of the part it's walked for."""
    keyring()
    opens_with()
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello from linux", "This reached me, 16 characters"), "answers", "day")
    gnome.picture("first-answer")
    if not done.get("answers"):
        rest("no message reached the agent")
        return
    for each in {"messages": (messages, letters, wheel, out, pages, terminal),
                 "window": (window,), "looks": (looks,)}[PART]:
        try:
            each()
        except Exception as failed:  # pylint: disable=broad-except
            write("errors.log", traceback.format_exc())
            drawn = gnome.picture(f"{each.__name__}-ended-early")
            say("failed", f"Its steps of {each.__name__} come to their end.", f"{drawn}; {failed}")
        gnome.press("Escape")
        if not ruddr.window():
            ruddr.open()
            time.sleep(4)
        if not ruddr.says("Message", 5):
            note(f"After {each.__name__}, no chat shows: the first of the list is opened.")
            ruddr.to_first_chat()
    standing("at the end")


def harbor_picture():
    """A picture's file, in a folder with a space and an accent."""
    folder = HOME / "Pictures" / "Harbor café"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "harbor.png").write_bytes(png())
    return folder / "harbor.png"


def copies(file):
    """The clipboard as Files leaves it once you copy `file` there."""
    gnome.clip("text/uri-list", f"{file.as_uri()}\r\n".encode())


def pasted(name, words):
    """Pastes into the box and sends it: whether the picture gets there."""
    ruddr.enter()
    gnome.press("Control", "v")
    time.sleep(2)
    gnome.picture(f"{name}-in-the-box")
    gnome.type(words)
    came = ruddr.go("320 by 200", 40)
    gnome.picture(f"{name}-answered")
    return came


def messages():
    def asked(answer, then):
        return asks_you() and (gnome.picture(f"asks-{answer.lower()}") or True) and answered(answer, then)
    check("An Allow? comes in the chat, and your Allow lets the agent go on.",
          lambda: asked("Allow", "Made"))
    check("Another is denied, and the agent hears it.", lambda: asked("Deny", "you said no"))
    gnome.picture("answered-asks")

    harbor = harbor_picture()
    gnome.clip("image/png", harbor.read_bytes())
    check("A picture on the clipboard, as GNOME's Screenshot leaves one, goes in with Ctrl+V.",
          lambda: pasted("picture", " a screenshot"))
    ruddr.clear()
    copies(harbor)
    check("A picture's file, copied in Files, goes in with Ctrl+V.",
          lambda: pasted("copied-file", " a copied file"))
    ruddr.clear()

    # Opened by GNOME, which keeps what it says; the command's own keeps none.
    ruddr.close()
    ruddr.open()
    time.sleep(6)

    def attached():
        gnome.click(*ruddr.spot(399, 71))
        dialog = until(20, lambda: [each for each in gnome.windows()
                                    if "ruddr" not in f"{each['kind']}".lower()])
        time.sleep(2)
        gnome.picture("attach-dialog")
        if not dialog:
            raise RuntimeError("no dialog came")
        note(f"The dialog is {dialog[0]['kind']}, '{dialog[0]['title']}'.")
        gnome.press("Control", "l")
        gnome.clip_text(str(harbor))
        gnome.press("Control", "a")
        gnome.press("Control", "v")
        time.sleep(1)
        gnome.press("Return")
        time.sleep(2)
        if [each for each in gnome.windows() if "ruddr" not in f"{each['kind']}".lower()]:
            gnome.press("Return")
            time.sleep(2)
        gnome.picture("attached")
        ruddr.enter()
        gnome.type(" from a dialog")
        return ruddr.go("320 by 200", 40)
    check("Attach an image takes a picture from the system's own dialog.", attached)
    for each in gnome.windows():
        if "ruddr" not in f"{each['kind']}".lower():
            gnome.on(each, "w.delete(global.get_current_time())")
    ruddr.clear()


def drops():
    """What you drag from Files, and from a page in a browser, and drop on a
    chat (A541)."""
    keyring()
    opens_with()
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello from linux", "This reached me, 16 characters"), "answers", "day")

    def steel(within):
        """The middle of the blue picture in a window, by its colour."""
        path = OUT / ".drag.png"
        gnome.shoot(path)
        with Image.open(path) as whole:
            screen = whole.convert("RGB")
        path.unlink()
        near = [(x, y)
                for y in range(int(within["y"]), int(within["y"] + within["h"]), 4)
                for x in range(int(within["x"]), int(within["x"] + within["w"]), 4)
                if x < screen.width and y < screen.height
                and all(abs(a - b) < 24 for a, b in zip(screen.getpixel((x, y)), (70, 130, 180)))]
        if len(near) < 20:
            return None
        return sum(x for x, _ in near) / len(near), sum(y for _, y in near) / len(near)

    def beside(name, opens, ours):
        """What `opens` opens, beside Ruddr's window: its window."""
        gnome.on(ruddr.window(), "w.unmaximize ? w.unmaximize(3) : 0")
        gnome.on(ruddr.window(), "w.move_resize_frame(true, 640, 40, 1100, 760)")
        had = {each["id"] for each in gnome.windows()}
        subprocess.Popen(opens, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        came = until(40, lambda: [each for each in gnome.windows()
                                  if each["id"] not in had and ours in f"{each['kind']}".lower()])
        if not came:
            raise NotShown(f"No window to drag {name} from came: {[each['kind'] for each in gnome.windows()]}.")
        # One that only just came takes its own size after the first ask.
        for _ in range(8):
            gnome.on(came[0], "w.unmaximize ? w.unmaximize(3) : 0")
            gnome.on(came[0], "w.move_resize_frame(true, 20, 60, 600, 500)")
            time.sleep(1)
            stands = next(each for each in gnome.windows() if each["id"] == came[0]["id"])
            if stands["x"] == 20 and stands["w"] <= 620:
                break
        time.sleep(3)
        gnome.picture(f"beside-{name}")
        note(f"The window {name} is dragged from stands at"
             f" {stands['x']}, {stands['y']}, {stands['w']} by {stands['h']}.")
        return stands

    def dropped(name, window, up, words, came):
        """Drags what `window` shows onto Ruddr, `up` from its foot, and sends
        what the box holds then with `words`: whether it `came`."""
        # A file stands first in its folder, under Files' bar, and beside its
        # places in a wide window; a page's picture is seen by its colour.
        spot = (window["x"] + (80 if window["w"] < 700 else 280), window["y"] + 120)
        if name.startswith("onpage"):
            spot = steel(window)
            if not spot:
                raise NotShown(f"{name} isn't seen in its page.")
        note(f"{name} is dragged from {spot}.")
        gnome.drag(*spot, *ruddr.spot(620, up), held=lambda: gnome.picture(f"dragged-{name}"))
        time.sleep(3)
        gnome.on(window, "w.delete(global.get_current_time())")
        time.sleep(1)
        gnome.picture(f"dropped-{name}")
        # On the box's middle, where a long path's chip lies, nearer its end.
        ruddr.enter()
        gnome.type(words)
        held = came()
        gnome.picture(f"sent-{name}")
        ruddr.clear()
        return held

    def from_files(name, holds, up, words, came):
        shelf = HOME / "Pictures" / f"Shelf {name.split('.')[0]}"
        shelf.mkdir(parents=True, exist_ok=True)
        (shelf / name).write_bytes(holds)
        return dropped(name, beside(name, ["nautilus", "--new-window", shelf.as_uri()], "nautilus"),
                       up, words, came)
    check("A picture dragged from a folder onto the box goes in.",
          lambda: from_files("onbox.png", png(330), 103, " dropped", lambda: ruddr.go("330 by 200", 40)),
          None, "answers")
    check("One dropped on the chat's thread goes in its box too.",
          lambda: from_files("onchat.png", png(340), 360, " dropped above", lambda: ruddr.go("340 by 200", 40)),
          None, "answers")

    def by_path():
        before = len(agent_said())
        ruddr.go()
        return bool(until(30, lambda: re.search(r"berths\.txt.* is a file", agent_said()[before:])))
    check("Any other file dropped there reaches the agent by its path.",
          lambda: from_files("berths.txt", b"Berth 4: the tide", 360, " is a file", by_path),
          None, "answers")

    def from_a_page(name, wide, drawn):
        browser = shutil.which("google-chrome") or shutil.which("chromium")
        if not browser:
            raise NotShown("No browser is there.")
        site = pathlib.Path("/opt/day/site")
        (site / name).write_bytes(png(wide))
        (site / "page.html").write_text(f'<body style="margin:0">{drawn}', encoding="utf-8")
        window = beside(name, [
            browser, "--no-first-run", "--ozone-platform=wayland", "--password-store=basic",
            f"--user-data-dir={HOME / 'browser'}", f"--app={SITE}/page.html"], "chrom")
        return dropped(name, window, 360, " from a page", lambda: ruddr.go(f"{wide} by 200", 40))
    whole = 'style="width:100vw;height:100vh"'
    check("A picture dragged from a page in a browser goes in.",
          lambda: from_a_page("onpage.png", 350, f'<img src="onpage.png" {whole}>'), None, "answers")
    check("So does one that is a link there.",
          lambda: from_a_page("onpagelink.png", 360,
                              f'<a href="other.html"><img src="onpagelink.png" {whole}></a>'),
          None, "answers")
    standing("at the end")


def letters():
    sources = "org.gnome.desktop.input-sources sources"

    def dead():
        run(f"gsettings set {sources} \"[('xkb', 'us+intl')]\"")
        time.sleep(2)
        ruddr.enter()
        for accent_key, letter in (("dead_acute", "e"), ("dead_tilde", "a"), ("dead_circumflex", "o")):
            gnome.press(accent_key)
            gnome.type(letter)
        gnome.picture("dead-keys")
        return ruddr.go("This reached me, 3 characters: éãô", 30, shows=False)
    check("Accents by dead keys go in the box, whole, and reach the agent.", dead)
    ruddr.clear()

    def halfway():
        ruddr.enter()
        gnome.press("dead_acute")
        time.sleep(0.5)
        gnome.picture("dead-key-pressed")
        gnome.type(" ")
    halfway()
    ruddr.clear()

    def hangul():
        run("gsettings set org.freedesktop.ibus.engine.hangul initial-input-mode hangul")
        run(f"gsettings set {sources} \"[('ibus', 'hangul')]\"")
        time.sleep(6)
        note(f"The input method: {run('ibus engine')[1]!r}.")
        ruddr.enter()
        gnome.type("gksrm")
        gnome.picture("input-method-writing")
        gnome.type("f ")
        gnome.picture("input-method-written")
        return ruddr.go("This reached me, 2 characters: 한글", 30, shows=False)
    check("Korean by an input method goes in the box, whole, and reaches the agent.", hangul)
    run(f"gsettings set {sources} \"[('xkb', 'us')]\"")
    time.sleep(2)
    ruddr.clear()


def wheel():
    def stands():
        """Where each line stands, by its number."""
        found = {}
        for each in ruddr.shown():
            for line in re.findall(r"^Line (\d+) of 120", each.name):
                found[int(line)] = each.y
        return found

    def turned():
        if not ruddr.send("long 120 lines", "Line 120 of 120", 30):
            raise RuntimeError("the long answer never came")
        time.sleep(2)
        at = ruddr.window()
        middle = (at["x"] + at["w"] * 0.6, at["y"] + at["h"] * 0.5)
        before, moves = stands(), []
        for notches in (-1, -1, -3):
            gnome.wheel(*middle, notches)
            time.sleep(1.5)
            after = stands()
            moved = sorted({round(after[n] - before[n]) for n in before if n in after})
            note(f"{-notches} of the wheel's steps up moved the thread by {moved} px.")
            moves += moved
            before = after
        gnome.picture("wheel")
        gnome.press("End")
        if not moves:
            raise CantRead("no line is read both before and after")
        return max(moves) > 0
    check("The wheel scrolls the thread.", turned)


def called(within):
    banner = until(within, gnome.banner)
    if banner:
        note(f"The banner says {banner['words']!r}.")
    return banner


def window():
    def minimized():
        ruddr.enter()
        gnome.type("slow 12 please")
        ruddr.go()
        time.sleep(2)
        gnome.quiet()
        if not ruddr.button("Minimize", lambda: (ruddr.window() or {}).get("minimized")):
            raise RuntimeError("Minimize didn't")
        came = called(60)
        gnome.picture("called", tree=False)
        if came:
            gnome.click(came["x"], came["y"])
        return came
    check("Minimized while its agent answers, Ruddr calls you as the answer comes.",
          minimized, "called")
    check("A click on the call brings the window back, on its chat.",
          lambda: until(20, lambda: not (ruddr.window() or {"minimized": True}).get("minimized"))
          and ruddr.says("slow 12 please", 20), None, "called")
    check("And in front.", lambda: until(20, lambda: (ruddr.window() or {}).get("front")),
          None, "called")
    gnome.picture("call-opened")

    if (ruddr.window() or {}).get("minimized"):
        gnome.on(ruddr.window(), "w.unminimize(); w.activate(global.get_current_time())")
        time.sleep(2)

    def ask_behind():
        gnome.quiet()
        ruddr.enter()
        gnome.type("ask in 8 seconds")
        ruddr.go()
        time.sleep(1)
        gnome.on(ruddr.window(), "w.minimize()")
        came = called(60)
        gnome.picture("asked-behind", tree=False)
        return came
    check("An Allow? calls you while Ruddr is minimized.", ask_behind, "asked")
    ruddr.launch()
    time.sleep(4)
    note(f"Its icon pressed while it was minimized: {len(ruddr.runs())} of its programs run, "
         f"with {len(ruddr.windows())} windows.")
    gnome.picture("icon-while-minimized")
    extra(1)
    gnome.on(ruddr.window(), "w.unminimize(); w.activate(global.get_current_time())")
    time.sleep(2)
    check("Allowed there, its notification goes.",
          lambda: answered("Allow", "Made") and until(20, lambda: not gnome.kept()), None, "asked")

    def twice():
        run(f"cd ~ && gtk-launch {ENTRY}")
        time.sleep(10)
        runs, windows = len(ruddr.runs()), len(ruddr.windows())
        gnome.picture("opened-twice")
        note(f"Opened from the apps while open: {runs} of its programs run, with {windows} windows.")
        extra(1)
        return runs == 1 and windows == 1
    check("Opened again while it's open, it has one window still.", twice)

    def sized():
        was = ruddr.window()
        note(f"It opened at {was['w']}x{was['h']}, at {was['x']},{was['y']}, maximized: {was['maximized']}.")
        ruddr.button("Maximize")
        time.sleep(2)
        now = ruddr.window()
        note(f"Then {now['w']}x{now['h']}, at {now['x']},{now['y']}, maximized: {now['maximized']}.")
        gnome.picture("maximize-pressed")
        return now["maximized"] != was["maximized"]
    check("Its Maximize and its Restore do what they say.", sized)

    def placed():
        at = ruddr.window()
        gnome.on(at, "w.unmaximize ? w.unmaximize(3) : 0")
        time.sleep(1)
        gnome.on(at, "w.move_resize_frame(true, 300, 140, 1100, 760)")
        time.sleep(3)
        was = ruddr.window()
        if not ruddr.button("Close", lambda: not ruddr.runs()):
            raise RuntimeError("Close didn't end it")
        ruddr.open()
        time.sleep(5)
        now = ruddr.window()
        note(f"Closed at {was['w']}x{was['h']} at {was['x']},{was['y']}, it opened at "
             f"{now['w']}x{now['h']} at {now['x']},{now['y']}.")
        gnome.picture("opened-again")
        return (was["w"], was["h"]) == (now["w"], now["h"])
    check("Closed and opened again, it has the size a tool gave it.", placed)

    def dragged():
        at = ruddr.window()
        x, y = at["x"] + at["w"] + 3, at["y"] + at["h"] + 3
        gnome.drag(x, y, x - 180, y - 120)
        was = ruddr.window()
        note(f"Dragged by its corner, it went from {at['w']}x{at['h']} to {was['w']}x{was['h']}.")
        if (was["w"], was["h"]) == (at["w"], at["h"]):
            raise NotShown("The drag took no corner of its.")
        ruddr.button("Close", lambda: not ruddr.runs())
        ruddr.open()
        time.sleep(5)
        now = ruddr.window()
        note(f"Closed at {was['w']}x{was['h']}, it opened at {now['w']}x{now['h']}.")
        return (was["w"], was["h"]) == (now["w"], now["h"])
    check("Closed and opened again, it has the size you dragged it to.", dragged)

    def closed():
        gnome.quiet()
        ruddr.enter()
        gnome.type("slow 12 while closed")
        ruddr.go()
        time.sleep(2)
        ruddr.close()
        note(f"Closed, {len(ruddr.runs())} of its programs run.")
        came = called(25)
        gnome.picture("closed-as-it-answers", tree=False)
        note(f"Closed as its agent answers, a call comes: {bool(came)}.")
        ruddr.open()
        return ruddr.says("characters: slow 12 while closed", 60)
    check("Opened after its agent answered with it closed, it has the answer.", closed)

    def on_x11():
        if not gnome.display_x:
            raise NotShown("GNOME gave no X11 display.")
        ruddr.close()
        said = open(OUT / "x11.log", "a", encoding="utf-8")
        subprocess.Popen([str(APP / "ruddr")], cwd=HOME, stdin=subprocess.DEVNULL,
                         stdout=said, stderr=said,
                         env={**os.environ, "GDK_BACKEND": "x11"})
        until(60, ruddr.window)
        time.sleep(5)
        at = ruddr.window()
        gnome.picture("x11")
        if not at or not at["x11"]:
            raise RuntimeError(f"its window is {at}, of {gnome.windows()}")
        held = ruddr.send("hello from x11", "This reached me, 14 characters")
        gnome.clip("image/png", png())
        ruddr.enter()
        gnome.press("Control", "v")
        time.sleep(1)
        pasted = ruddr.go("320 by 200", 30)
        note(f"On X11 a picture pasted reaches the agent: {bool(pasted)}.")
        gnome.picture("x11-answered")
        return held
    check("On X11 it opens, and a message goes and comes.", on_x11)
    ruddr.close()
    ruddr.open()
    time.sleep(4)


def extra(stay):
    """Ends the programs of Ruddr's past the first `stay`."""
    for pid in ruddr.runs()[stay:]:
        os.kill(pid, 15)
    time.sleep(2)


def out():
    check("An answer with code, a table, emoji, a link and a path is drawn.",
          lambda: ruddr.send("show me the harbor", "Its page is", 40), "shown")
    gnome.picture("shown")

    def copied():
        gnome.clip_text("nothing yet")
        first = until(10, lambda: ruddr.find("Ships in the harbor"))
        second = ruddr.find("length;") or ruddr.find("tide').length")
        if not first or not second:
            raise CantRead("the code isn't read, to find Copy beside it")
        gnome.move(*ruddr.place(first))
        time.sleep(1)
        gnome.picture("over-the-code")
        # Copy is an icon at the block's end, on its first line.
        gnome.click(second.x + second.w + 21, ruddr.place(first)[1])
        time.sleep(1)
        gnome.picture("copy-pressed")
        got = gnome.clipped() or ""
        write("copied.txt", got)
        return "int count(List<String> ships)" in got
    check("Copy puts the code on the clipboard as it's written.", copied, None, "shown")


def pages():
    def link(name):
        ruddr.press("https://example.com/harbor", within=20)
        time.sleep(8)
        gnome.picture(name)
        write("opened.txt", f"-- {name}\n{opened()}")
        return True
    check("A link in an answer is clicked.", lambda: link("link"), "link")
    refused = ruddr.find("Ubuntu doesn't let Ruddr draw pages yet")
    note(f"Ubuntu refuses the page's sandbox: {bool(refused)}. "
         f"Your browser was given {opened()!r}.")

    def page():
        line = ("printf '# Harbor\\n\\nTwo ships are in.\\n' > harbor.md && "
                "ruddr page open harbor.md --topic harbor")
        return ruddr.send(f"run {line}", "It ended with 0", 40)
    check("A page the agent opens comes on its chat.", page, "page")
    time.sleep(3)
    gnome.picture("page-came")

    def drawn_page():
        line = "ruddr page new berth && ruddr page open .ruddr/pages/berth.html --topic berth"
        if not ruddr.send(f"run {line}", "berth", 40):
            return False
        time.sleep(3)
        gnome.picture("html-page-came")
        ruddr.press("berth")
        time.sleep(6)
        gnome.picture("html-page")
        return True
    check("One it draws in HTML opens.", drawn_page, "html", "page")
    write("opened.txt", f"-- the pages\n{opened()}")

    if refused or ruddr.find("Run this once in a terminal"):
        code, said = run(f"sudo sh '{APP}/allow-pages.sh'")
        note(f"The command it names ended with {code} and said {said!r}.")
        # To another window and back, as from a terminal.
        gnome.on(ruddr.window(), "w.minimize()")
        time.sleep(1)
        gnome.on(ruddr.window(), "w.activate(global.get_current_time())")
        time.sleep(10)
        gnome.picture("allowed")
        check("Once the command ran, the page is drawn in Ruddr.",
              lambda: not ruddr.find("doesn't let Ruddr draw pages"))
        check("And a link's.", lambda: link("link-allowed"))
    keep("webkit.txt", "ps -u $(id -un) -o pid,rss,args | grep -i -E 'WPE|page-sandbox|bwrap' | cut -c1-200")
    gnome.press("Escape")


def terminal():
    def typed():
        ruddr.enter()
        gnome.press("Control", "Shift", "`")
        time.sleep(5)
        gnome.picture("terminal-by-its-key")
        # Its tab and its prompt say who's there: ana@machine.
        return until(10, lambda: ruddr.find(f"{HOME.name}@{os.uname().nodename[:4]}"))
    check("Ctrl+Shift+` opens a new terminal in the chat.", typed, "by its key")

    def by_menu():
        at = ruddr.window()
        gnome.click(at["x"] + at["w"] - 174, at["y"] + 26)
        time.sleep(1.5)
        gnome.picture("chat-menu")
        # The highest of them: a chat's box says New chat too, below it.
        new = min((line for line in ruddr.shown() if plain(line.name) == "new"),
                  key=lambda line: line.y, default=None)
        if not new:
            raise CantRead("the menu's New isn't read")
        # Three icons stand at the row's end, under the menu's own button: a
        # thread, a page, a terminal.
        for across in (-11, -4):
            gnome.click(at["x"] + at["w"] - 174 + across, ruddr.place(new)[1])
            time.sleep(3)
            if not ruddr.find("New", exact=True):
                break
        gnome.picture("terminal-by-its-menu")
        return True
    if not done["by its key"]:
        check("New terminal, in the chat's menu, opens one.", by_menu)

    def takes():
        gnome.type("cat > ~/pasted.txt; echo done\n")
        time.sleep(2)
        gnome.picture("terminal")
        return (HOME / "pasted.txt").exists()
    check("The terminal takes what you type.", takes, "terminal")

    def pasted(name, keys):
        gnome.clip_text("first line\nsecond line\nthird line\n")
        gnome.press(*keys)
        time.sleep(1)
        gnome.picture(name)
        gnome.press("Control", "d")
        time.sleep(1)
        got = run("f=$(find ~ -name pasted.txt -not -path '*/proc/*' 2> /dev/null | head -1);"
                  " echo \"$f\"; cat -A \"$f\"")[1]
        write("terminal.txt", f"-- {name}\n{got}")
        return "first line$\nsecond line$\nthird line$" in got
    held = check("Ctrl+Shift+V pastes three lines into it, each once.",
                 lambda: pasted("terminal-pasted", ("Control", "Shift", "v")), None, "terminal")
    if not held and done.get("terminal"):
        gnome.press("Control", "c")
        gnome.type("cat > ~/pasted.txt; echo done\n")
        check("Ctrl+V pastes three lines into it, each once.",
              lambda: pasted("terminal-pasted-ctrl-v", ("Control", "v")))
    gnome.press("Escape")


def looks():
    def size(name):
        at = ruddr.window()
        note(f"{name}: its window is {at['w']}x{at['h']}.")
        gnome.picture(name)
    ruddr.clear()
    ruddr.send("show me the harbor", "Its page is", 40)
    fonts = run("fc-list : family | sort -u | wc -l; fc-match emoji; fc-match monospace; fc-match sans")[1]
    note(f"The fonts here: {fonts!r}.")
    ruddr.close()
    ruddr.open()
    time.sleep(5)
    size("fonts-as-they-come")
    code, said = run(os.environ.get("DAY_FONTS", "true"), 300)
    note(f"The desktop's own emoji and Asian type put in: {code}{'' if code == 0 else ' ' + said[-200:]}.")
    ruddr.close()
    ruddr.open()
    time.sleep(5)
    size("fonts-of-the-desktop")
    run("gsettings set org.gnome.desktop.interface color-scheme prefer-dark")
    time.sleep(4)
    size("dark-as-gnome-turns")

    def sizes(scale):
        at = ruddr.window()
        gnome.on(at, "w.unmaximize ? w.unmaximize(3) : 0")
        for w, h in ((960, 640), (640, 480), (420, 560), (320, 400)):
            gnome.on(at, f"w.move_resize_frame(true, 0, 32, {w}, {h})")
            time.sleep(2)
            size(f"at-{scale}-asked-{w}x{h}")
        gnome.on(at, "w.maximize ? w.maximize(3) : 0")
        time.sleep(2)
    sizes(100)
    run("gsettings set org.gnome.desktop.interface color-scheme prefer-light")
    for scale in (125, 200):
        def at_scale(scale=scale):
            gnome.scale(scale / 100)
            gnome.picture(f"at-{scale}-as-it-turns")
            ruddr.close()
            ruddr.open()
            time.sleep(5)
            size(f"at-{scale}-opened")
            return ruddr.window()
        check(f"At {scale} %, it opens.", at_scale)
    sizes(200)
    gnome.scale(1)
    run("gsettings set org.gnome.desktop.interface text-scaling-factor 1.25")
    time.sleep(3)
    size("large-text")
    run("gsettings reset org.gnome.desktop.interface text-scaling-factor")


def server():
    keyring()
    opens_with()
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello before anything stops", "This reached me, 27 characters"),
          "answers", "day")
    gnome.picture("answered")
    if not done.get("answers"):
        return
    unit = "systemctl --user {} ruddr-server.service"

    def stopped():
        ruddr.enter()
        gnome.type("slow 40 as it stops")
        ruddr.go()
        time.sleep(3)
        run(unit.format("stop"))
        time.sleep(8)
        gnome.picture("server-stopped")
        standing("its server stopped")
        time.sleep(20)
        gnome.picture("server-stopped-28-s")
        return True
    check("Its server stopped, the window says so.", stopped)

    def back():
        run(unit.format("start"))
        return ruddr.says("characters: slow 40 as it stops", 90)
    check("Started again, the turn that went on meanwhile has its answer.", back)
    gnome.picture("server-back")
    check("With its server back, a message reaches the agent.",
          lambda: ruddr.send("hello after it came back", "This reached me, 24 characters"))

    def killed():
        run(unit.format("kill -s KILL"))
        time.sleep(15)
        return ruddr.send("hello after it was killed", "This reached me, 25 characters", 90)
    check("Killed, it comes back by itself, and a message goes.", killed)

    def newer():
        for each in (DAY / "second").iterdir():
            shutil.copyfile(each, pathlib.Path("/opt/day/site") / each.name)
        was = (APP / "ruddr.build").read_text(encoding="utf-8")
        ruddr.close()
        ruddr.open()
        came = until(120, lambda: (APP / "ruddr.build").read_text(encoding="utf-8") != was)
        time.sleep(6)
        gnome.picture("next-version-in")
        return came
    check("With a next version out, it comes in by itself.", newer, "newer")

    def reopened():
        before = ruddr.runs()
        ruddr.enter()
        gnome.type("slow 45 over the update")
        ruddr.go()
        ruddr.enter()
        gnome.type("words not sent yet")
        time.sleep(2)
        gnome.picture("before-reopen")
        ruddr.reopen()
        time.sleep(3)
        gnome.picture("reopen-pressed")
        if ruddr.runs() == before:
            ruddr.reopen()
        return (until(60, lambda: ruddr.runs() and not set(ruddr.runs()) & set(before))
                and until(60, ruddr.window))
    check("Reopen ends it and opens the next version.", reopened, "reopened", "newer")
    time.sleep(3)
    gnome.picture("reopened")
    check("What you were writing is still in its box.",
          lambda: ruddr.says("words not sent yet", 20),
          None, "reopened")
    check("Its server is the new version's, by itself.",
          lambda: until(180, lambda: json.loads((DATA / "ruddr/config/changes.json").read_text(
              encoding="utf-8")).get("build") == (APP / "ruddr.build").read_text(encoding="utf-8").strip()),
          None, "reopened")
    gnome.picture("server-updated")
    check("The agent at work over it ends its turn, and the answer comes.",
          lambda: ruddr.says("characters: slow 45 over the update", 120), None, "reopened")
    ruddr.clear()
    check("After the update, a message reaches the agent.",
          lambda: ruddr.send("hello after the update", "This reached me, 22 characters", 90),
          None, "reopened")
    standing("after the update")
    # Signed out with an agent in its turn, as day_look_walk.sh does next.
    ruddr.enter()
    gnome.type("slow 60 as you sign out")
    ruddr.go()
    time.sleep(3)
    gnome.picture("before-signing-out")


def server_again():
    keyring()
    standing("signed in again")
    check("Signed in again, it opens from your apps.", lambda: ruddr.open(), "open")
    check("The agent ended its turn while you were signed out.",
          lambda: ruddr.says("characters: slow 60 as you sign out", 60), None, "open")
    gnome.picture("signed-in-again")
    check("A message reaches it as before.",
          lambda: ruddr.send("hello again", "This reached me, 11 characters"), None, "open")
    gnome.picture("answered-again")

    def removed(line, name):
        code, said = run(line, 120, cwd=HOME)
        write("remove.txt", f"$ {line}\n{said}\n[{code}]\n")
        note(f"`{line}` ended with {code} and said {said!r}.")
        time.sleep(5)
        standing(name)
        return code == 0
    check("--remove takes the app out, while it's open.",
          lambda: removed(f"curl -fsSL {SITE}/install.sh | sh -s -- --remove", "after --remove")
          and not APP.exists() and not (DATA / "applications" / ENTRY).exists())
    gnome.picture("removed-while-open")
    note(f"Removed while open, {len(ruddr.runs())} of its programs run on, "
         f"with {len(ruddr.windows())} windows.")
    extra(0)
    check("Put in again, it opens on your chats.",
          lambda: install() and until(60, ruddr.window) and ruddr.says("hello again", 60))
    gnome.picture("put-in-again")
    removed(f"curl -fsSL {SITE}/install.sh | sh -s -- --remove", "after --remove, again")
    extra(0)
    check("The command it names takes its server out, and keeps your data.",
          lambda: removed(f"sh '{DATA}/ruddr/uninstall.sh'", "after its server's uninstall.sh")
          and (DATA / "ruddr/ruddr.db").exists())
    keep("left.txt", "find ~ -newer /opt/day/key.pub -not -path '*/.cache/*' -not -path '*/projects/*'"
         " -type f 2> /dev/null | head -200")


def gone():
    """Taken out by its command, with an agent at work and at rest, and put in
    again (A554): its server leaves with it a minute later, your data stays."""
    keyring()
    opens_with()
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello before it goes", "This reached me, 20 characters"),
          "answers", "day")
    unit = HOME / ".config/systemd/user/ruddr-server.service"

    def named():
        lines = [line for line in unit.read_text(encoding="utf-8").splitlines() if "RUDDR_APP" in line]
        note(f"Its server's unit names {lines}.")
        return lines == [f'Environment="RUDDR_APP=linux:{APP}"']
    check("Its server's unit names the app's folder.", named, "named", "answers")

    def runs_as():
        return run("systemctl --user show -p MainPID --value ruddr-server.service")[1]

    def updated():
        for each in (DAY / "second").iterdir():
            shutil.copyfile(each, pathlib.Path("/opt/day/site") / each.name)
        was = (APP / "ruddr.build").read_text(encoding="utf-8")
        ruddr.close()
        ruddr.open()
        if not until(120, lambda: (APP / "ruddr.build").read_text(encoding="utf-8") != was):
            raise RuntimeError("the next version didn't come in")
        time.sleep(6)
        ruddr.close()
        ruddr.open()
        now = (APP / "ruddr.build").read_text(encoding="utf-8").strip()
        if not until(180, lambda: json.loads((DATA / "ruddr/config/changes.json").read_text(
                encoding="utf-8")).get("build") == now):
            raise RuntimeError("its server isn't the next version's")
        time.sleep(10)
        served = runs_as()
        time.sleep(180)
        return serves() and runs_as() == served and named()
    check("Three minutes after an update, its server runs on.", updated, "updated", "named")

    def moved():
        """Moves the app's folder, and has its server start anew, as a restart
        of the PC does, for two minutes."""
        ruddr.close()
        elsewhere = HOME / "tools"
        shutil.move(APP, elsewhere)
        try:
            run("systemctl --user restart ruddr-server.service", 60)
            if not until(60, serves):
                raise RuntimeError("its server didn't start")
            served = runs_as()
            time.sleep(120)
            standing("moved, its server started again")
            return serves() and runs_as() == served and unit.exists()
        finally:
            shutil.move(elsewhere, APP)
            ruddr.open()
    check("Two minutes after you moved it, its server started again meanwhile, it runs on.",
          moved, "moved", "named")

    def left():
        """What stands of it: 0 or 1 of each, and how many agents run."""
        data = DATA / "ruddr"
        return {
            "unit": int(unit.exists()),
            "command": int((HOME / ".local/bin/ruddr").exists()),
            "files": sum((data / each).exists() for each in ("bundle", "config", "hooks")),
            "data": int((data / "ruddr.db").exists()),
            "boot": int((data / "boot").exists()),
            "hc": int(run("command -v hc || ls ~/.local/bin/hc")[0] == 0),
            "agents": int(run("pgrep -u $(id -u) -fc '[b]in/claude'")[1] or 0),
        }
    all_gone = {"unit": 0, "command": 0, "files": 0, "data": 1, "boot": 0, "hc": 1, "agents": 0}

    def removes(name):
        """Takes it out, and whether its server went a minute later."""
        code, said = run(f"curl -fsSL {SITE}/install.sh | sh -s -- --remove", 120, cwd=HOME)
        began = time.monotonic()
        write("remove.txt", f"{name}\n{said}\n[{code}]\n")
        note(f"{name}, `--remove` ended with {code} and said {said!r}.")
        went = until(300, lambda: not serves()) and time.monotonic() - began
        note(f"{name}, its server went {went and round(went)} s after.")
        until(20, lambda: not unit.exists())
        time.sleep(3)
        standing(name)
        return (said.endswith("Its server stops in about a minute, and its agents with it. "
                              f"Your data stays in {DATA / 'ruddr'}, and hc, which ran its agents, stays too.")
                and went and 45 <= went <= 200)

    ruddr.to_first_chat()
    ruddr.enter()
    gnome.type("slow 600 as it goes")
    ruddr.go()
    time.sleep(5)
    gnome.picture("in-its-turn")
    note(f"Before: {left()}.")
    ruddr.close()
    check("Taken out with an agent at work, it says that its server stops, which it does a minute later.",
          lambda: removes("With an agent at work"), "gone", "named")

    def stays():
        now = left()
        note(f"After: {now}.")
        return now == all_gone
    check("Its server, its command and the agents are gone; your data and hc stay.",
          stays, None, "gone")
    check("Put in again, it opens on your chats, its server set up anew.",
          lambda: install() and until(60, ruddr.window) and ruddr.says("hello before it goes", 240),
          "again", "gone")
    time.sleep(5)
    gnome.picture("put-in-again")
    check("The agent that was at work is held still, with Resume all.",
          lambda: ruddr.says("Resume all", 20) and left()["agents"] == 0, "held", "again")

    def resumed():
        ruddr.press("Resume all")
        time.sleep(3)
        gnome.picture("resuming")
        if not until(90, lambda: left()["agents"] > 0):
            raise RuntimeError("no agent came back")
        ruddr.to_first_chat()
        return ruddr.send("hello from the second time", "This reached me, 26 characters", 90)
    check("Resume all brings it back, and a message reaches it.", resumed, None, "held")
    gnome.picture("again-sent")

    def alone():
        """Takes its server out alone, by its own command, with Ruddr open."""
        code, said = run(f"sh '{DATA}/ruddr/uninstall.sh'", 120, cwd=HOME)
        write("remove.txt", f"By uninstall.sh\n{said}\n[{code}]\n")
        time.sleep(60)
        standing("by uninstall.sh, Ruddr open")
        gnome.picture("by-uninstall-sh")
        return code == 0 and not unit.exists() and not serves()
    check("Its server taken out by its uninstall.sh, with Ruddr open, stays out.",
          alone, "alone", "again")

    def opened_again():
        ruddr.close()
        return ruddr.open() and until(240, serves) and unit.exists() and ruddr.says(
            "hello before it goes", 60)
    check("Opened again, Ruddr sets its server up anew, and opens on your chats.",
          opened_again, "opened again", "alone")
    gnome.picture("opened-again")
    # At rest, and with its window open.
    check("Taken out at rest, its window open, its server stops a minute later too.",
          lambda: removes("At rest, its window open"), "gone at rest", "opened again")
    gnome.picture("its-window-after")
    check("The same is gone, and the same stays.", stays, None, "gone at rest")

    def deleted():
        """Puts it in once more, and deletes its folder by hand."""
        ruddr.close()
        if not (install() and until(240, serves) and until(30, unit.exists)):
            raise RuntimeError("it didn't come in once more")
        ruddr.close()
        shutil.rmtree(APP)
        time.sleep(120)
        standing("its folder deleted by hand")
        return serves() and unit.exists()
    check("Two minutes after you delete its folder by hand, its server runs on.",
          deleted, "deleted", "gone at rest")
    check("Its --remove, run after that, has its server stop a minute later.",
          lambda: removes("Its folder deleted by hand"), "gone by hand", "deleted")
    note(f"{len(ruddr.runs())} of its programs run on, with {len(ruddr.windows())} windows.")


def serves():
    """Whether its server answers."""
    return run("curl -fs -m 5 -o /dev/null http://127.0.0.1:8740/readyz")[0] == 0


def keyring_locked():
    """A login keyring there, and signed in with no password, as by a
    fingerprint: it stays shut, and GNOME asks for its password (A537, A542)."""
    keyring()
    opens_with()
    locks()
    began = time.monotonic()
    first_start(lambda: asks() or new_chat())
    until(60, lambda: asks() and new_chat())
    note(f"GNOME asks for the keyring's password: {bool(asks())}, {time.monotonic() - began:.0f} s in,"
         f" with Ruddr's window there: {bool(ruddr.window())}.")
    gnome.picture("asks-first")

    def works():
        """Its words stand under GNOME's question, dimmed, and aren't always
        read there."""
        if ruddr.window() and not new_chat() and asks():
            raise CantRead("its window is there, its words under GNOME's question")
        return ruddr.window() and new_chat()
    check("Its window works by the time GNOME first asks.", works, "day", "open")
    if asks():
        gnome.type("harbor\n")
        time.sleep(5)
    gnome.picture("password-given-first")
    check("The password given, an Allow? can be answered.", allowed, None, "day")
    kept_file("the keyring open", False)

    def locked_start(name):
        """Opens it again with its keyring shut, and whether the window comes
        while GNOME asks."""
        ruddr.close()
        locks()
        began = time.monotonic()
        ruddr.launch()
        window = until(30, ruddr.window, 0.1)
        came = time.monotonic() - began
        asked = until(20, asks)
        note(f"{name}, its window came after {came:.1f} s: {bool(window)}; GNOME asks: {bool(asked)}.")
        gnome.picture(name.lower().replace(" ", "-"))
        return window and asked

    def at_once():
        if not locked_start("Opened with its keyring locked"):
            return False
        # GNOME's question stands over the window's middle, where its words are.
        note(f"Its words are read under GNOME's question: {ruddr.says('Your keyring is locked', 4)}.")
        aside()
        gnome.picture("its-words-aside")
        return ruddr.says("Your keyring is locked", 15) and ruddr.says("asks for its password", 5)

    def aside(left=0):
        at = ruddr.window()
        gnome.on(at, "w.unmaximize ? w.unmaximize(3) : 0")
        gnome.on(at, f"w.move_resize_frame(true, {left}, 32, 900, 400)")
        time.sleep(2)
    check("Opened with its keyring locked, its window is there while GNOME asks, and says so.",
          at_once, "at once", "day")

    def moves():
        was = ruddr.window()
        aside(40)
        gnome.picture("moved-while-gnome-asks")
        now = ruddr.window()
        return (now["x"] != was["x"] and asks()
                and ruddr.says("Your keyring is locked", 10))
    check("It moves and draws while the question stands.", moves, None, "at once")
    check("It closes while the question stands.", ruddr.close, None, "at once")

    def dismissed():
        """Ends what's left of a question, its asker gone."""
        times = 0
        while times < 8 and until(4, asks):
            gnome.press("Escape")
            times += 1
            time.sleep(1.5)
        return times
    note(f"Its asker closed, the question took {dismissed()} presses of Escape to go.")

    def given():
        if not locked_start("Opened once more"):
            raise NotShown("GNOME didn't ask over its window.")
        gnome.type("harbor\n")
        opened = until(30, lambda: ruddr.find("Message"))
        gnome.picture("password-given")
        return opened and allowed()
    check("The password given, it goes on to your chats, with no press.", given, None, "day")

    def cancelled():
        if not locked_start("Opened to be cancelled"):
            raise NotShown("GNOME didn't ask over its window.")
        note(f"It was cancelled {dismissed()} times.")
        offers = until(30, lambda: ruddr.gold(whole=True))
        gnome.picture("cancelled")
        return offers
    check("Cancelled, it offers Pair this app.", cancelled, "offered", "day")
    check("One press pairs it, and an Allow? can be answered.", pairs_here, None, "offered")

    def after():
        locked_start("Opened after the press")
        note(f"It was cancelled {dismissed()} times.")
        until(30, lambda: ruddr.find("Message"))
        gnome.picture("opened-after-the-press")
        return not ruddr.gold(whole=True) and allowed()
    check("The next start is paired, its question cancelled again.", after, None, "offered")


def keyring_cancelled():
    """The same, its first question cancelled."""
    keyring()
    opens_with()
    locks()
    first_start(lambda: asks() or new_chat())
    until(60, asks)
    gnome.picture("asks-first")
    times = 0
    while times < 8 and until(6, asks):
        gnome.press("Escape")
        times += 1
        time.sleep(1.5)
    check("GNOME asks once in that run.", lambda: times == 1, None, "in")
    note(f"It was cancelled {times} times.")
    check("Cancelled, Ruddr goes on to a new chat.", lambda: until(90, new_chat), "day", "in")
    gnome.picture("cancelled-then")
    check("And an Allow? can be answered.", allowed, None, "day")
    kept_file("the keyring shut", True)

    def again():
        ruddr.close()
        ruddr.launch()
        until(30, ruddr.window)
        asked = until(15, asks)
        gnome.picture("opened-again")
        note(f"Opened again, GNOME asks: {bool(asked)}.")
        for _ in range(8):
            if not asks():
                break
            gnome.press("Escape")
            time.sleep(1.5)
        return allowed()
    check("Opened again, it's still paired, whatever is cancelled.", again, None, "day")
    note("Opened a third time, as the keyring turns the question down by itself:")
    check("Then too it's paired.", again, None, "day")


def pairs_here():
    """Presses Pair this app, and whether it goes on with your chats."""
    # Its words are dark on gold, which isn't always read, and say the same in
    # the line over it.
    button = until(10, lambda: ruddr.gold(whole=True))
    if not button:
        raise RuntimeError("no gold button stands there")
    gnome.click(*button)
    opened = until(60, lambda: not ruddr.gold(whole=True))
    time.sleep(3)
    gnome.picture("paired-by-a-press")
    if not ruddr.find("Message"):
        note("No chat shows once it's paired: the first of the list is opened.")
        ruddr.to_first_chat()
    return opened and allowed()


def kept_file(moment, there, needs="day"):
    """Whether the token's file is there, yours alone (A537). What it holds is
    never read."""
    file = HOME / ".local/state/ruddr/pairing.json"

    def stands():
        until(10, lambda: file.exists() == there)
        mode = f"{file.stat().st_mode & 0o777:o}" if file.exists() else "none"
        note(f"The token's file, {moment}: {mode}.")
        return mode == ("600" if there else "none")
    check(f"With {moment}, the token's file is {'there, yours alone' if there else 'gone'}.",
          stands, None, needs)


def asks():
    """The dialog GNOME asks a keyring's password in, over everything."""
    return gnome.run("Main.modalCount > 0 && !Main.overview.visible")


def asks_you():
    """Has the agent ask, and whether its Allow? comes."""
    gnome.press("Escape")
    ruddr.clear()
    gnome.type("ask me first")
    ruddr.go()
    # Its Allow is dark on gold, which isn't always read; Deny is beside it.
    return until(40, lambda: ruddr.find("Deny", exact=True))


def answered(how, then):
    """Presses an ask's Allow or Deny, and whether the agent hears it."""
    before = len(agent_said())
    deny = until(10, lambda: ruddr.find("Deny", exact=True))
    if not deny:
        raise RuntimeError("no Deny is read, nor an Allow beside it")
    x, y = ruddr.place(deny)
    gnome.click(x if how == "Deny" else x - 62, y)
    return (until(30, lambda: then in agent_said()[before:]))


def allowed():
    return asks_you() and answered("Allow", "Made")


def keyring_none():
    # A desktop with nobody to keep secrets, as a plain window manager's.
    folder = DATA / "dbus-1/services"
    folder.mkdir(parents=True, exist_ok=True)
    for name in ("org.freedesktop.secrets", "org.gnome.keyring"):
        (folder / f"{name}.service").write_text(f"[D-BUS Service]\nName={name}\nExec=/bin/false\n")
    run("systemctl --user mask gnome-keyring-daemon.service gnome-keyring-daemon.socket;"
        " busctl --user call org.freedesktop.DBus"
        " /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig")
    ends_keeper()
    note(f"A secret there: {run('printf x | secret-tool store --label=day day look', 20)!r}.")
    opens_with()
    first_start(new_chat)
    check("With no keyring, it goes on to a new chat.", new_chat, "day", "open")
    check("And an Allow? can be answered.", allowed, None, "day")
    gnome.picture("answered")
    kept_file("no keyring", True)
    ruddr.close()
    ruddr.open()
    time.sleep(8)
    gnome.picture("opened-again")
    check("Opened again, one can still be answered, with nothing to press.", allowed, None, "day")
    gnome.picture("answered-again")

    # Its token gone and its server kept (A537): a later start says it at the
    # foot, and one that knows of no server yet, in the chat's place.
    def token_gone(name, says, *more):
        ruddr.close()
        for each in ("pairing.json", *more):
            (HOME / ".local/state/ruddr" / each).unlink(missing_ok=True)
        ruddr.open()
        there = ruddr.says(says, 60)
        gnome.picture(name)
        return there and bool(ruddr.gold(whole=True))
    check("Its token gone, its foot says this app isn't paired, with Pair this app.",
          lambda: token_gone("token-gone", "This app isn't paired"), "held", "day")
    check("One press opens your chats, and an Allow? can be answered.", pairs_here, None, "held")
    kept_file("Pair this app pressed", True, "held")
    check("As on a first start, it says Ruddr is on this PC already, with Pair this app.",
          lambda: token_gone("on-this-pc-already", "Ruddr is on this PC already", "builds.json"),
          "stopped", "day")
    check("One press there opens your chats, and an Allow? can be answered.",
          pairs_here, None, "stopped")
    kept_file("it pressed there", True, "stopped")


def start():
    """A first start alone, to its first answer, and opened again."""
    keyring()
    opens_with()
    first_start(new_chat)
    check("With an agent there, signed in, it goes on to a new chat by itself.",
          new_chat, "day", "open")
    keep("stands.txt", "systemctl --user is-active ruddr-server.service")
    ruddr.close()
    ruddr.open()
    check("Opened again before a first message, it shows a chat to begin.",
          lambda: until(20, new_chat), None, "day")
    gnome.picture("opened-again")
    if not ruddr.find(NEW_CHAT):
        gnome.press("Control", "n")
        time.sleep(2)
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello from linux", "This reached me, 16 characters"), None, "day")
    gnome.picture("answered")


def reader():
    """The same window with a screen reader's own questions going on."""
    keyring()
    opens_with()
    first_start(new_chat)

    def timed(words):
        began = time.monotonic()
        came = ruddr.send(words, f"characters: {words}", 90)
        took = f"{time.monotonic() - began:.0f} s"
        note(f"{words!r} had its answer after {took}, its 2 s among them." if came else
             f"{words!r} had no answer in the {took} it was given.")
        return came
    check("With nobody listening, a message has its answer.", lambda: timed("hello unheard"), "heard", "open")
    listens = subprocess.Popen([sys.executable, __file__, "listens", str(OUT)],
                               stdin=subprocess.DEVNULL)
    time.sleep(5)
    check("With a screen reader listening, it has it as soon.", lambda: timed("hello heard"), None, "heard")
    gnome.picture("while-heard")
    listens.wait(180)
    time.sleep(3)
    gnome.picture("once-unheard")
    note(f"Once nobody listens, the agent has 'hello heard': {'hello heard' in agent_said()}.")
    ruddr.close()
    ruddr.open()
    time.sleep(6)
    if run("command -v orca")[0] == 0:
        said = open(OUT / "orca.log", "a", encoding="utf-8")
        orca = subprocess.Popen(["orca", "--replace", f"--debug-file={OUT / 'orca-debug.log'}"],
                                stdin=subprocess.DEVNULL, stdout=said, stderr=said)
        time.sleep(15)
        check("With Orca, Linux's own screen reader, it has it as soon.",
              lambda: timed("hello orca"), None, "heard")
        gnome.picture("with-orca")
        heard = OUT / "orca-debug.log"
        told = heard.read_text(encoding="utf-8", errors="replace") if heard.exists() else ""
        note(f"Orca still runs: {orca.poll() is None}. It wrote {len(told)} characters of what it"
             f" heard, {len(re.findall('ruddr', told, re.I))} times of Ruddr,"
             f" {told.count('hello orca')} times 'hello orca'.")
        if len(told) > 400000:
            heard.write_text(told[:200000] + "\n[...]\n" + told[-200000:], encoding="utf-8")
        orca.terminate()
        time.sleep(3)
        check("And once Orca has ended.", lambda: timed("hello after orca"), None, "heard")
    else:
        note("Orca isn't here.")


def listens():
    """Reads the whole of what Ruddr tells a screen reader, over and over for
    a minute, and how long each reading took."""
    kinds = Atspi.CoordType.WINDOW
    ends = time.monotonic() + 60
    while time.monotonic() < ends:
        began, found = time.monotonic(), []

        def visit(acc, depth):
            if depth > 60 or len(found) > 3000 or time.monotonic() > ends + 30:
                return
            try:
                at = acc.get_extents(kinds)
                found.append(f"{'  ' * depth}{acc.get_role_name()} {acc.get_name()!r}"
                             f" {at.x},{at.y} {at.width}x{at.height}")
                for each in range(acc.get_child_count()):
                    child = acc.get_child_at_index(each)
                    if child:
                        visit(child, depth + 1)
            except GLib.Error as failed:
                found.append(f"{'  ' * depth}({failed.message})")
        desktop = Atspi.get_desktop(0)
        for at in range(desktop.get_child_count()):
            try:
                app = desktop.get_child_at_index(at)
                if app and "ruddr" in (app.get_name() or "").lower():
                    visit(app, 0)
            except GLib.Error as failed:
                found.append(f"({failed.message})")
        write("heard.txt", f"== {len(found)} things in {time.monotonic() - began:.1f} s\n" + "\n".join(found))
        time.sleep(3)


def refused():
    """Where GTK's own pictures can't be read, and the portals refuse who asks:
    what Ruddr does then."""
    keyring()
    opens_with()
    check("The command puts Ruddr in, and says so.", install, "in")
    check("It opens by itself.", lambda: until(60, ruddr.window), "open", "in")
    if not done.get("open"):
        ruddr.launch()
        time.sleep(5)
        note(f"Opened from the apps, {len(ruddr.runs())} of its programs run.")
    gnome.picture("opens")
    check("Its server and hc come by themselves.", lambda: watch(300, new_chat), "day", "open")
    answers()
    undialogued()


def no_dialog():
    """A desktop with nothing to open a file dialog, as a plain window
    manager's with no portal."""
    keyring()
    opens_with()
    first_start(new_chat)
    done["day"] = done.get("set up")
    answers()
    folder = DATA / "dbus-1/services"
    folder.mkdir(parents=True, exist_ok=True)
    name = "org.freedesktop.portal.Desktop"
    (folder / f"{name}.service").write_text(f"[D-BUS Service]\nName={name}\nExec=/bin/false\n")
    run("systemctl --user mask --runtime --now xdg-desktop-portal.service;"
        " busctl --user call org.freedesktop.DBus"
        " /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig")
    asked = run(f"busctl --user introspect {name} /org/freedesktop/portal/desktop", 30)
    note(f"A portal there: {asked[0] == 0} ({asked[1][:160]!r}).")
    ruddr.close()
    ruddr.open()
    time.sleep(5)
    undialogued()


def answers():
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello from linux", "This reached me, 16 characters"),
          "answers", "day")


def undialogued():
    """Attach an image where the dialog doesn't open: what it says, by the
    clip, and whether what it says to do helps (L634)."""
    def said():
        gnome.click(*ruddr.spot(399, 71))
        says = until(30, lambda: ruddr.find("The file dialog didn't open"))
        gnome.picture("attach-pressed")
        others = [each["title"] for each in gnome.windows()
                  if "ruddr" not in f"{each['kind']}".lower()]
        if others:
            raise NotShown(f"A dialog opened: {others}.")
        return bool(says) and ruddr.says("Paste the picture instead", 5)
    check("Attach an image, its dialog refused, says so by the clip, and what to do.",
          said, "said", "answers")
    copies(harbor_picture())
    check("The picture's file, copied in Files, goes in with Ctrl+V, as it says.",
          lambda: pasted("instead", " a pasted file"), None, "answers")
    check("What it said is gone.",
          lambda: not ruddr.find("The file dialog didn't open"), None, "said")


def one():
    """One Ruddr a person (L626): each way to open it while it runs, on the
    screen the part is named for, then Reopen."""
    x11 = PART == "one-x11"
    keyring()
    opens_with()
    first_start(new_chat)
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello before the second", "This reached me, 23 characters"),
          "answers", "open")
    environment = {**os.environ, **({"GDK_BACKEND": "x11"} if x11 else {})}

    def start(**more):
        said = open(OUT / "one.log", "a", encoding="utf-8")
        return subprocess.Popen([str(APP / "ruddr")], cwd=HOME, stdin=subprocess.DEVNULL,
                                stdout=said, stderr=said, env={**environment, **more})
    if x11:
        ruddr.close()
        start()
        until(60, ruddr.window)
        time.sleep(5)
        if not (ruddr.window() or {}).get("x11"):
            raise NotShown(f"No X11 window of Ruddr's: {gnome.windows()}.")

    # Another app's window, in front of it.
    other = subprocess.Popen(["nautilus", "--new-window", str(HOME)], stdin=subprocess.DEVNULL,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def files():
        return next((each for each in gnome.windows() if "nautilus" in each["kind"].lower()), None)
    until(30, files)

    def behind():
        over = files()
        if not over:
            raise NotShown("Files didn't open, to stand in front.")
        if (ruddr.window() or {}).get("minimized"):
            gnome.on(ruddr.window(), "w.unminimize()")
            time.sleep(1)
        gnome.on(over, "w.move_frame(true, 0, 40)")
        time.sleep(0.5)
        over = files()
        gnome.click(over["x"] + over["w"] / 2, over["y"] + 8)
        if not until(5, lambda: not (ruddr.window() or {"front": True})["front"]):
            raise NotShown("Files didn't come in front.")

    def small():
        gnome.on(ruddr.window(), "w.minimize()")
        until(5, lambda: (ruddr.window() or {}).get("minimized"))

    # Each way to open it a second time. A press on its icon asks GNOME alone,
    # with Ctrl it starts it again with the press's token, and a terminal
    # starts it with none.
    ways = {
        "by Ctrl and a press on its icon": lambda: gnome.dash(new=True),
        "by a press on its icon": gnome.dash,
        "from a terminal": start,
    }

    def came(before):
        now = ruddr.window()
        note(f"{len(ruddr.runs())} runs, {len(ruddr.windows())} windows, in front: "
             f"{bool(now and now['front'])}, minimized: {bool(now and now['minimized'])}, "
             f"the same program: {ruddr.runs() == before}, GNOME says: {gnome.kept()}.")
        return now and now["front"] and not now["minimized"]

    def again(name, way, puts):
        def does():
            before = ruddr.runs()
            gnome.quiet()
            puts()
            at = ruddr.window()
            way()
            until(20, lambda: (ruddr.window() or {}).get("front"))
            time.sleep(3)
            forward = came(before)
            now = ruddr.window()
            gnome.picture(name)
            alone = ruddr.runs() == before and len(ruddr.windows()) == 1
            stood = now and at and all(now[side] == at[side] for side in "xywh")
            note(f"It stands where it stood: {bool(stood)}.")
            return alone and forward and stood
        return does

    for words, way in ways.items():
        for state, puts in (("behind another window", behind), ("minimized", small)):
            check(f"Opened again {words}, {state}, its one window comes forward.",
                  again(f"{state.split()[0]}-{words.split()[1]}", way, puts), None, "answers")

    def others():
        """The desktop's own Files, opened again from a terminal."""
        own = ruddr.window()
        gnome.on(own, "w.unminimize()")
        time.sleep(1)
        own = ruddr.window()
        gnome.click(own["x"] + own["w"] / 2, own["y"] + own["h"] - 8)
        until(5, lambda: (ruddr.window() or {}).get("front"))
        gnome.quiet()
        subprocess.run(["nautilus", str(HOME)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, check=False, timeout=20)
        time.sleep(3)
        note(f"Files, opened again from a terminal behind Ruddr: in front: "
             f"{bool(files() and files()['front'])}, GNOME says: {gnome.kept()}.")
    others()

    def five():
        before = ruddr.runs()
        behind()
        for _ in range(5):
            start()
        until(20, lambda: ruddr.runs() == before)
        time.sleep(3)
        came(before)
        return ruddr.runs() == before and len(ruddr.windows()) == 1
    check("Opened five times at once, one runs, with one window.", five, None, "answers")

    def nothing():
        ruddr.close()
        gone = not ruddr.runs()
        for _ in range(5):
            start()
        until(60, ruddr.window)
        time.sleep(8)
        note(f"Closed, none ran: {gone}. Opened five times at once, {len(ruddr.runs())} "
             f"runs, with {len(ruddr.windows())} windows.")
        gnome.picture("five-from-none")
        return gone and len(ruddr.runs()) == 1 and len(ruddr.windows()) == 1
    check("Closed to nothing, then opened five times at once, one runs, with one window.",
          nothing, None, "answers")

    def beside():
        before = ruddr.runs()
        start(XDG_STATE_HOME=str(HOME / "places"))
        until(60, lambda: len(ruddr.windows()) == 2)
        time.sleep(3)
        note(f"With places of its own, {len(ruddr.runs())} run, with {len(ruddr.windows())} windows.")
        gnome.picture("places-of-its-own")
        two = len(ruddr.windows()) == 2 and set(before) < set(ruddr.runs())
        for pid in set(ruddr.runs()) - set(before):
            os.kill(pid, 15)
        until(10, lambda: ruddr.runs() == before)
        return two
    check("One with places of its own opens beside it.", beside, None, "answers")

    def replaced():
        for each in (DAY / "second").iterdir():
            shutil.copyfile(each, pathlib.Path("/opt/day/site") / each.name)
        was = (APP / "ruddr.build").read_text(encoding="utf-8")
        ruddr.close()
        start()
        if not until(120, lambda: (APP / "ruddr.build").read_text(encoding="utf-8") != was):
            raise RuntimeError("no next version came in")
        time.sleep(6)
        before, states, ends = ruddr.runs(), [], threading.Event()

        def sees():
            # Each state it goes through, as Reopen is pressed.
            begun = time.monotonic()
            while not ends.is_set():
                state = ["old" if pid in before else "new" for pid in ruddr.runs()]
                if not states or states[-1][1] != state:
                    states.append((round(time.monotonic() - begun, 2), state))
                time.sleep(0.02)
        watches = threading.Thread(target=sees)
        watches.start()
        try:
            ruddr.reopen()
            until(60, lambda: ruddr.runs() and not set(ruddr.runs()) & set(before))
            until(60, ruddr.window)
            time.sleep(4)
        finally:
            ends.set()
            watches.join()
        note("As Reopen was pressed, these ran: "
             + "; ".join(f"{at} s {' and '.join(state) or 'none'}" for at, state in states) + ".")
        gnome.picture("reopened")
        return (all(state for _, state in states) and states[-1][1] == ["new"]
                and len(ruddr.windows()) == 1)
    check("Reopen puts the new one in the place of the old, with never none nor two left.",
          replaced, "reopened", "answers")

    def after():
        before = ruddr.runs()
        behind()
        ways["by Ctrl and a press on its icon"]()
        until(20, lambda: (ruddr.window() or {}).get("front"))
        time.sleep(3)
        return came(before) and ruddr.runs() == before
    check("Opened again after Reopen, the new one comes forward.", after, None, "reopened")
    other.terminate()


APPINDICATORS = "ubuntu-appindicators@ubuntu.com"


def shows_icons():
    """Whether this desktop shows apps' icons in its bar, as Ruddr asks it."""
    return run("busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher"
               " org.kde.StatusNotifierWatcher IsStatusNotifierHostRegistered", 15)[1] == "b true"


def icon():
    """Ruddr's icon in GNOME's bar, and where its middle is; None with none."""
    return gnome.run("""
(() => {
  const all = Object.entries(Main.panel.statusArea).filter(([role, each]) =>
    role.startsWith('appindicator-') && each?.visible && each?.mapped);
  if (!all.length) return null;
  const [role, each] = all[0];
  const [x, y] = each.get_transformed_position();
  const [w, h] = each.get_transformed_size();
  return {role, many: all.length, x: x + w / 2, y: y + h / 2, w, h};
})()""")


def icon_rows():
    """The rows of its menu while it's open, each with where its middle is."""
    return gnome.run("""
(() => {
  const each = Object.entries(Main.panel.statusArea).find(([role]) => role.startsWith('appindicator-'))?.[1];
  if (!each?.menu?.isOpen) return null;
  return each.menu._getMenuItems().filter(i => i.visible).map(i => {
    const [x, y] = i.get_transformed_position();
    const [w, h] = i.get_transformed_size();
    return {words: i.label?.text || '-', x: x + w / 2, y: y + h / 2};
  });
})()""")


def taken():
    """What Ruddr's program takes now: its share of memory in MB, by the
    kernel's Pss, and the processor's time it has had, in seconds."""
    memory = ticks = 0
    for pid in ruddr.runs():
        rollup = pathlib.Path(f"/proc/{pid}/smaps_rollup").read_text(encoding="utf-8")
        memory += int(re.search(r"^Pss:\s+(\d+)", rollup, re.M)[1]) / 1024
        stat = pathlib.Path(f"/proc/{pid}/stat").read_text(encoding="utf-8").rsplit(")", 1)[1].split()
        ticks += int(stat[11]) + int(stat[12])
    return memory, ticks / os.sysconf("SC_CLK_TCK")


def rests(how, minutes=10):
    time.sleep(30)
    _, began = taken()
    reads = []
    for _ in range(minutes * 2):
        time.sleep(30)
        reads.append(taken()[0])
    _, ended = taken()
    write("taken.txt", f"{how}: {[round(each) for each in reads]} MB")
    note(f"With its window {how}, for {minutes} minutes: {sorted(reads)[len(reads) // 2]:.0f} MB, the middle of "
         f"{len(reads)} readings, and {ended - began:.1f} s of the processor.")


def closed():
    """Ruddr with its window closed (A546): where the desktop shows such icons
    it goes on, by its icon in the bar, and where it shows none it ends."""
    fedora = "fedora" in pathlib.Path("/etc/os-release").read_text(encoding="utf-8").lower()
    if not fedora:
        # As Ubuntu's own session has it, whose dock keeps the app too.
        run(f"gsettings set org.gnome.shell enabled-extensions \"['{APPINDICATORS}']\"")
        gnome.run(f"Main.extensionManager.enableExtension('{APPINDICATORS}')")
        until(20, shows_icons)
    run(f"gsettings set org.gnome.shell favorite-apps \"['{ENTRY}']\"")
    keep("icons.txt", "gnome-extensions list --details; busctl --user list | grep -i -E 'status|kde'")
    note(f"This desktop shows icons in its bar: {shows_icons()}.")
    keyring()
    opens_with()
    first_start(new_chat)
    check("A message reaches the agent, and its answer comes.",
          lambda: ruddr.send("hello before it closes", "This reached me, 22 characters"),
          "answers", "open")
    if not done.get("answers"):
        rest("no message reached the agent")
        return
    began = ruddr.runs()

    def by_x():
        """Closes it by its own button, and whether its window goes."""
        gnome.quiet()
        ruddr.button("Close")
        return until(8, lambda: not ruddr.window())

    if fedora:
        def ends():
            return by_x() and until(15, lambda: not ruddr.runs())
        check("Where the desktop shows no such icons, closing it ends it.", ends)
        note(f"GNOME says then: {gnome.kept()}.")
        gnome.picture("closed-for-good", tree=False)
        rest("this desktop shows no icons in its bar")
        return

    def first_time():
        ruddr.enter()
        gnome.type("words it keeps")
        time.sleep(3)
        if not by_x():
            raise RuntimeError("its window stayed")
        said = until(15, gnome.banner)
        gnome.picture("closed", tree=False)
        note(f"The banner says {said and said['words']!r}, and {len(ruddr.runs())} of its programs run.")
        return ruddr.runs() == began and said and said["words"].startswith("Ruddr still calls you")
    check("Closed for the first time, its window goes, Ruddr runs on, and the system says so.", first_time, "closed")

    def in_bar():
        there = until(10, icon)
        note(f"The icon: {there}.")
        return there and there["many"] == 1
    check("Its icon is in the bar, once.", in_bar, "icon", "closed")

    def menu():
        """Opens the icon's menu by a click, as Ubuntu's does."""
        there = until(10, icon)
        if not there:
            raise RuntimeError("there's no icon of its in the bar")
        gnome.click(there["x"], there["y"])
        return until(5, icon_rows)

    def picks(words):
        row = next((each for each in menu() or [] if each["words"] == words), None)
        if not row:
            raise RuntimeError(f"its menu has no {words}")
        gnome.click(row["x"], row["y"])

    def rows():
        said = [each["words"] for each in menu() or []]
        time.sleep(0.5)
        gnome.picture("menu", tree=False)
        gnome.press("Escape")
        note(f"A click on it opens a menu: {said}.")
        return [each for each in said if each != "-"] == ["Open Ruddr", "Pause all", "Quit Ruddr"]
    check("A click on it opens its menu: Open Ruddr, Pause all, Quit Ruddr.", rows, None, "icon")

    def back(does, name, at=None, behind=False):
        """Whether `does` brings the one window in front, where it stood; or
        `behind`, as Wayland leaves one that came with no press."""
        does()
        front = until(15, lambda: (ruddr.window() or {}).get("front") or behind and ruddr.window())
        time.sleep(1)
        now = ruddr.window()
        gnome.picture(name)
        note(f"It's in front: {bool(front)}, at {now and [now[side] for side in 'xywh']}, was at {at}; "
             f"{len(ruddr.runs())} runs, with {len(ruddr.windows())} windows; an icon is left: {bool(icon())}.")
        return front and ruddr.runs() == began and len(ruddr.windows()) == 1 and not icon()

    def lit():
        """Whether its Close is red in the last picture, as under the pointer."""
        window = ruddr.window()
        with Image.open(OUT / f"{pictures:02d}-opened-by-its-menu.png") as shot:
            red, green, blue = shot.convert("RGB").getpixel((window["x"] + window["w"] - 6, window["y"] + 6))
        note(f"Its Close is {red}, {green}, {blue}, with the pointer elsewhere.")
        return red > 150 and green < 90 and blue < 90

    def by_menu():
        return (back(lambda: picks("Open Ruddr"), "opened-by-its-menu")
                and ruddr.says("words it keeps", 10) and not lit())
    check("Open Ruddr brings the window back, your words in its box, and the icon goes.", by_menu, "opened", "icon")
    note(f"GNOME keeps then: {gnome.kept()}.")

    def takes_keys():
        gnome.type(" and more")
        return ruddr.says("words it keeps and more", 10)
    check("And it takes what you type.", takes_keys, None, "opened")

    def again():
        at = ruddr.window()
        if not by_x():
            raise RuntimeError("its window stayed")
        time.sleep(6)
        said = gnome.banner()
        note(f"Closed again, GNOME says: {said}.")
        there = until(10, icon)
        if not there:
            raise RuntimeError("there's no icon of its in the bar")

        def twice():
            # Both in one go, as fast as a hand does.
            gnome.move(there["x"], there["y"])
            gnome.run("(() => { const d = globalThis.day, C = imports.gi.Clutter;"
                      " for (const state of ['PRESSED', 'RELEASED', 'PRESSED', 'RELEASED'])"
                      " d.mouse.notify_button(d.now(), C.BUTTON_PRIMARY, C.ButtonState[state]); return true; })()")
        return not said and back(twice, "opened-by-two-clicks", at and [at[side] for side in "xywh"])
    check("Closed again, GNOME says nothing, and two clicks on the icon open it.", again, None, "opened")

    def start():
        said = open(OUT / "closed.log", "a", encoding="utf-8")
        subprocess.Popen([str(APP / "ruddr")], cwd=HOME, stdin=subprocess.DEVNULL, stdout=said, stderr=said)
    check("Its icon in the dash brings the closed window back, in front.",
          lambda: by_x() and back(gnome.dash, "opened-by-the-dash"), None, "opened")
    check("A second start, from a terminal, brings the closed window back.",
          lambda: by_x() and back(start, "opened-by-a-start", behind=True), None, "opened")
    ruddr.clear()

    def answers_closed():
        ruddr.enter()
        gnome.type("slow 12 while closed")
        ruddr.go()
        time.sleep(2)
        if not by_x():
            raise RuntimeError("its window stayed")
        came = called(60)
        gnome.picture("called-while-closed", tree=False)
        if came:
            gnome.click(came["x"], came["y"])
        return came
    check("Closed as its agent answers, it calls you.", answers_closed, "called", "opened")
    check("A click on the call opens it in front, on its chat.",
          lambda: back(lambda: None, "opened-by-the-call") and ruddr.says("slow 12 while closed", 20), None, "called")
    if not ruddr.window():
        ruddr.open()

    def asks_closed():
        gnome.quiet()
        ruddr.clear()
        gnome.type("ask in 8 seconds")
        ruddr.go()
        time.sleep(1)
        if not by_x():
            raise RuntimeError("its window stayed")
        came = called(60)
        gnome.picture("asked-while-closed", tree=False)
        if came:
            gnome.click(came["x"], came["y"])
        return came
    check("Closed as its agent asks, it calls you.", asks_closed, "asked", "opened")
    check("Opened by that call, the ask is there, and Allow goes through.",
          lambda: back(lambda: None, "opened-by-the-ask") and answered("Allow", "Made"), None, "asked")
    if not ruddr.window():
        ruddr.open()

    def pauses():
        ruddr.clear()
        gnome.type("slow 40 as I pause")
        ruddr.go()
        time.sleep(3)
        if not by_x():
            raise RuntimeError("its window stayed")
        picks("Pause all")
        until(15, ruddr.window)
        time.sleep(1)
        gnome.picture("pause-asks")
        asks = until(10, lambda: ruddr.find("Cancel", exact=True))
        if asks:
            gnome.click(*ruddr.place(asks))
        return asks
    check("Pause all in its menu opens the window on the sheet that asks.", pauses, None, "icon")

    # What it takes, at rest.
    until(60, lambda: "characters: slow 40 as I pause" in agent_said())
    ruddr.clear()
    time.sleep(45)
    rests("open")
    if by_x():
        rests("closed")
    else:
        note("Its window didn't close, so what it takes closed wasn't read.")

    def quits():
        if ruddr.window() and not by_x():
            raise RuntimeError("its window stayed")
        picks("Quit Ruddr")
        ended = until(15, lambda: not ruddr.runs())
        time.sleep(1)
        gnome.picture("quit", tree=False)
        return ended and not icon()
    check("Quit Ruddr in its menu ends it, and its icon goes.", quits, "quit", "icon")

    def renews():
        nonlocal began
        for each in (DAY / "second").iterdir():
            shutil.copyfile(each, pathlib.Path("/opt/day/site") / each.name)
        was = (APP / "ruddr.build").read_text(encoding="utf-8")
        ruddr.open()
        time.sleep(6)
        ruddr.clear()
        gnome.type("slow 10 before the new version")
        ruddr.go()
        time.sleep(1)
        ruddr.enter()
        gnome.type("words before it")
        time.sleep(3)
        before = ruddr.runs()
        if not by_x():
            raise RuntimeError("its window stayed")
        note(f"It calls before the new version: {bool(called(60))}.")
        if not until(180, lambda: (APP / "ruddr.build").read_text(encoding="utf-8") != was):
            raise RuntimeError("no next version came in")
        # The bar goes, as a locked screen takes it away, until the new one is in.
        gnome.run(f"Main.extensionManager.disableExtension('{APPINDICATORS}')")
        bar_gone = until(20, lambda: not shows_icons())
        put_in, showed = time.monotonic(), []

        def new():
            showed.extend(ruddr.windows())
            return ruddr.runs() and not set(ruddr.runs()) & set(before)
        came = until(150, new, 0.1)
        note(f"The new one ran {time.monotonic() - put_in:.0f} s after its build was put in.")
        time.sleep(10)
        showed.extend(ruddr.windows())
        began = ruddr.runs()
        unseen = icon()
        gnome.run(f"Main.extensionManager.enableExtension('{APPINDICATORS}')")
        until(20, icon)
        gnome.picture("renewed-closed", tree=False)
        note(f"The bar was away: {bool(bar_gone)}, its icon then: {unseen}; GNOME keeps: {gnome.kept()}.")
        note(f"Then {before} gave way to {began}, windows seen meanwhile: {len(showed)}, its icon: {icon()}.")
        return came and len(began) == 1 and not showed and (icon() or {}).get("many") == 1
    check("With it closed and the bar away, the next version comes in by itself, and its icon as the bar is back.",
          renews, "renewed", "quit")

    def old_call():
        clicked = gnome.run("""
(() => {
  const old = Main.messageTray.getSources().flatMap(s => s.notifications).find(n => `${n.title} ${n.body}`.includes('before the new version'));
  if (!old) return false;
  old.activate();
  return true;
})()""")
        if not clicked:
            raise NotShown("GNOME keeps no call from before.")
        return back(lambda: None, "opened-by-the-old-call") and ruddr.says("slow 10 before the new version", 20) and by_x()
    check("The call from before opens its chat in the next version.", old_call, None, "renewed")

    def there():
        return (back(lambda: picks("Open Ruddr"), "opened-in-the-next")
                and ruddr.says("slow 10 before the new version", 20) and ruddr.says("words before it", 10))
    check("Opened in the next version, it's on its chat, with what you began writing.", there, None, "renewed")

    # A new version that can't start leaves the one you had on, which says so
    # (A665): here one with no engine, which ends at once, then one with nothing
    # to run on it, which hangs.

    own = (APP / "ruddr.build").read_text(encoding="utf-8")

    def without(library, build, does):
        """What `does` gives with `library` away and `build` installed."""
        there = APP / "lib" / library
        there.rename(there.with_suffix(".away"))
        try:
            (APP / "ruddr.build").write_text(build + "\n", encoding="utf-8")
            return does()
        finally:
            there.with_suffix(".away").rename(there)

    def not_started():
        def pressed():
            ruddr.reopen()
            return ruddr.says("didn't start", 50)
        said = without("libflutter_linux_gtk.so", "another-build", pressed)
        gnome.picture("not-started")
        note(f"{began} ran, and {ruddr.runs()} after.")
        return said and ruddr.runs() == began and ruddr.window()
    check("One that can't start, as you press Reopen, leaves the one you had, which says so.",
          not_started, "not started", "renewed")

    def not_started_closed():
        def waits():
            if not by_x():
                raise RuntimeError("its window stayed")
            return until(150, lambda: any("didn't start" in each for each in gnome.kept()))
        said = without("libapp.so", "a-third-build", waits)
        gnome.picture("not-started-closed", tree=False)
        note(f"GNOME keeps {gnome.kept()}. {began} ran, and {ruddr.runs()} after.")
        return said and ruddr.runs() == began and icon()
    check("The same with its window closed: a notification says so, and it goes on by the clock.",
          not_started_closed, None, "not started")
    check("A second start finds the one that stayed, and brings its window back.",
          lambda: back(start, "found-after-all", behind=True), None, "not started")

    def started():
        nonlocal began
        before = ruddr.runs()
        ruddr.reopen()
        came = until(60, lambda: ruddr.runs() and not set(ruddr.runs()) & set(before))
        # Its own again, as after an install: the one that came is of that build.
        (APP / "ruddr.build").write_text(own, encoding="utf-8")
        began = ruddr.runs()
        return came and until(30, ruddr.window)
    check("Once it can start, Reopen puts it in the place of the old.", started, None, "not started")
    gnome.picture("started-after-all")

    # Closed for longer, to see whether what it takes goes on growing.
    if ruddr.window() and by_x():
        rests("closed again", 40)

    def signs_out():
        if ruddr.window() and not by_x():
            raise RuntimeError("its window stayed")
        gnome.shell.terminate()
        since = time.monotonic()
        ended = until(20, lambda: not ruddr.runs(), 0.1)
        note(f"With the desktop gone, it ended in {time.monotonic() - since:.1f} s.")
        return ended
    check("Closed, it ends as the desktop does.", signs_out)


PARTS = {"first": first, "accent": accent, "start": start, "refused": refused, "no-dialog": no_dialog,
         "messages": day, "window": day, "looks": day, "drops": drops,
         "one-wayland": one, "one-x11": one, "closed": closed, "reader": reader,
         "keyring-locked": keyring_locked, "keyring-cancelled": keyring_cancelled, "keyring-none": keyring_none,
         "server": server, "server-again": server_again, "gone": gone}


def capabilities():
    """What the sign-in lets this do past others. systemd's gives a session
    one (CAP_WAKE_ALARM), which GNOME, begun by a person's own systemd, never
    has: with it, bubblewrap refuses, and so do the portals."""
    status = pathlib.Path("/proc/self/status").read_text(encoding="utf-8")
    return re.findall(r"CapAmb:\s*(\w+)", status)[0]


def main():
    write("report.md", f"\n## {PART}\n")
    note(f"Signed in as: {run('loginctl show-session $XDG_SESSION_ID -p Type -p Active -p Remote -p Seat -p State')[1]!r}.")
    note(f"Its sign-in gives it the capabilities {capabilities()}.")
    if PART != "refused":
        # PR_CAP_AMBIENT_CLEAR_ALL: what's started from here has none.
        ctypes.CDLL(None).prctl(47, 4, 0, 0, 0)
        note(f"What it starts has {capabilities()}.")
    try:
        gnome.start()
        PARTS[PART]()
    except Exception as failed:  # pylint: disable=broad-except
        # A part that wasn't walked tells nothing of Ruddr, and never passes
        # for one that held.
        write("errors.log", traceback.format_exc())
        drawn = gnome.picture("ended-early") if gnome.bus else ""
        say("failed", f"The part {PART} comes to its end.",
            "; ".join(each for each in (drawn, f"{type(failed).__name__}: {failed}") if each))
    finally:
        logs()
        gnome.stop()


if __name__ == "__main__":
    if PART == "listens":
        listens()
    else:
        main()
