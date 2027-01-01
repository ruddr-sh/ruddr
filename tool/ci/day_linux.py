#!/usr/bin/env python3
"""A release walked on fresh Linux systems, on a PC of ours (S954): a person's
first install of Ruddr, its update, its removal, and the systems that lack or
refuse something, which no machine of GitHub's walks. Each walk has a system of
its own, with systemd and one plain person, in a podman container.

    tool/ci/day_linux.py <release> <before> <folder>
        [--only '<system>, <walk>']... [--within <seconds>] [--again]
    tool/ci/day_linux.py --list [<before>]
    tool/ci/day_linux.py clean

<release> and <before> are folders with a release's Linux app in each,
Ruddr-linux-x64.tar.gz, in linux/ as tool/ci/release_here.sh leaves it, or
beside the rest as GitHub hands it out. With none before it, <before> is
`none`, and no update is walked. <folder>, new, or with --again in the place of
an earlier walk's, gets:

    page.md   whether the release holds, what each system came to, and a table
              of every step (tool/walks.dart), what couldn't be tried in it too
    walked    in one line, the systems that held, for the release's record
    archive.sha256
              the sum of the release's archive that was walked
    <system>, <walk>/
      report.md   the walk's steps, as tool/walks.dart reads them
      screen.txt  what the person typed and read, word for word

It ends with 0 where all of it held, and with 1 where a step failed or a walk
didn't come to its end, a system that couldn't be fetched among them. A walk
still going after <seconds>, 1200 unless you say, ends there, and the next
one starts. All of them take about two hours.

The app is asked for what it needs and put in by its own install.sh, from the
release's files, signed by a key made here and thrown away; its server is put
in by the command the app runs at its first start. No window of the app opens.

Each release is told from the other by its own files: the app by its number and
its commit, and the server by the program that runs and the build it says it
is of, so one that stayed where another belongs is seen.

One container goes at a time, with 2 CPUs and 3 GB of memory at most, as each
system's image has while it's made, and nothing of this PC in it but the
release's files, to read alone. Each container goes as its walk ends, or that
walk doesn't hold. `clean` takes out the rest: the systems' images, 5 GB with
all of them, and any container that a walk stopped with no warning left. It
knows them by the label that all of it bears, sh.ruddr.walk, never by a name,
and ends with 1 where something stays. A base image that a walk fetched has no
name of its own from then on, so podman takes it with the system made from it;
one that was here before stays.

One call goes at a time: while a walk or a cleaning goes on, another is refused,
with the first one's pid, changes nothing, and ends with 75.

It needs podman, openssl, and dart for the page.

For tests: RUDDR_WALK_LOCK names another file for one call to hold."""

import codecs
import fcntl
import functools
import hashlib
import io
import os
import pty
import re
import select
import shutil
import signal
import sqlite3
import struct
import subprocess
import sys
import tarfile
import tempfile
import termios
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ARCHIVE = "Ruddr-linux-x64.tar.gz"
OURS = "ruddr-walk"
LABEL = "sh.ruddr.walk"
# The one place, whatever the rest of the environment says.
LOCK = os.environ.get("RUDDR_WALK_LOCK") or f"/tmp/{OURS}-{os.getuid()}.lock"
UNIT = "ruddr-server.service"
DATA = '"$HOME/.local/share/ruddr"'
APP = '"$HOME/.local/share/ruddr-app"'
ENTRY = '"$HOME/.local/share/applications/sh.ruddr.app.desktop"'
MEMORY = ["--memory", "3g", "--memory-swap", "3g"]
LIMITS = [*MEMORY, "--cpus", "2", "--pids-limit", "4096"]
# A build has no --cpus: 2 CPUs' time in each tenth of a second.
BUILD_LIMITS = [*MEMORY, "--cpu-period", "100000", "--cpu-quota", "200000"]

SYSTEMS = {
    "Ubuntu 26.04": "docker.io/library/ubuntu:26.04",
    "Ubuntu 24.04": "docker.io/library/ubuntu:24.04",
    "Ubuntu 22.04": "docker.io/library/ubuntu:22.04",
    "Debian 13": "docker.io/library/debian:13",
    "Debian 12": "docker.io/library/debian:12",
    "Fedora 45": "registry.fedoraproject.org/fedora:45",
    "Ubuntu 20.04": "docker.io/library/ubuntu:20.04",
}

# polkit says yes to a person who turns their own lingering on. It doesn't
# start in a container with its unit's sandbox.
POLKIT = """[Service]
PrivateDevices=no
PrivateNetwork=no
PrivateTmp=no
PrivateUsers=no
PrivateIPC=no
ProtectControlGroups=no
ProtectHome=no
ProtectHostname=no
ProtectKernelLogs=no
ProtectKernelModules=no
ProtectKernelTunables=no
ProtectSystem=no
ProtectClock=no
ProtectProc=default
RestrictNamespaces=no
RestrictRealtime=no
RestrictSUIDSGID=no
RestrictAddressFamilies=
LockPersonality=no
MemoryDenyWriteExecute=no
NoNewPrivileges=no
SystemCallFilter=
SystemCallArchitectures=
IPAddressDeny=
DeviceAllow=
DevicePolicy=auto
"""

FEDORA = """FROM {base}
RUN dnf install -y systemd systemd-pam dbus-daemon polkit sudo passwd \\
      procps-ng iproute util-linux && dnf clean all
"""

DEBIAN = """FROM {base}
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends systemd \\
      systemd-sysv dbus dbus-user-session libpam-systemd {polkit} sudo procps \\
      iproute2 ca-certificates perl-base tzdata && \\
    apt-get clean && rm -rf /var/lib/apt/lists/*
"""

STARTS = """RUN mkdir -p {folder} && printf '{sandbox}' > {folder}/container.conf
CMD ["/sbin/init"]
"""


def containerfile(system):
    made = FEDORA if system.startswith("Fedora") else DEBIAN
    # Ubuntu's older name for it.
    polkit = "policykit-1" if system in ("Ubuntu 20.04", "Ubuntu 22.04") else "polkitd"
    return made.format(base=SYSTEMS[system], polkit=polkit) + STARTS.format(
        folder="/etc/systemd/system/polkit.service.d", sandbox=POLKIT.replace("\n", "\\n")
    )


class CantGoOn(Exception):
    """Why a walk ends before its end."""


def run(*command, within=300, **more):
    try:
        return subprocess.run(
            command, capture_output=True, text=True, errors="replace", timeout=within, **more
        )
    except subprocess.TimeoutExpired:
        raise CantGoOn(f'{" ".join(command[:2])} went on for {within} s') from None


def podman(*command, **more):
    return run("podman", *command, **more)


def slug(system):
    return f'{OURS}-{system.lower().replace(" ", "-")}'


def image(system):
    """The [system]'s image, made where it isn't there."""
    name, base = slug(system), SYSTEMS[system]
    if podman("image", "exists", name).returncode == 0:
        return name
    fetches = podman("image", "exists", base).returncode != 0
    if fetches:
        fetched = podman("pull", "-q", base, within=900)
        if fetched.returncode:
            raise CantGoOn(f"{base} couldn't be fetched: {last_line(fetched.stderr)}")
    stands = False
    try:
        with tempfile.TemporaryDirectory() as nothing:
            made = podman(
                "build",
                *BUILD_LIMITS,
                "--label",
                f"{LABEL}=1",
                "-t",
                name,
                "-f",
                "-",
                nothing,
                input=containerfile(system),
                within=900,
            )
        stands = made.returncode == 0
    finally:
        if fetches:
            # With no name, it's the image's alone, and goes with it.
            podman("untag" if stands else "rmi", base)
    if not stands:
        raise CantGoOn(f"its image couldn't be made: {last_line(made.stderr)}")
    return name


def last_line(words):
    return (words.strip().splitlines() or ["no word of why"])[-1]


def one_at_a_time():
    """Holds the one lock there is, for as long as this program lives: the system
    lets go of it however it ends. Refused while another walk or cleaning has it."""
    held = open(LOCK, "a")
    try:
        fcntl.flock(held, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return held
    except BlockingIOError:
        # Who has it, by the system's own list: a lock's pid and its file.
        file = f":{os.fstat(held.fileno()).st_ino}"
        with open("/proc/locks") as locks:
            rows = [line.split() for line in locks]
        pids = [row[4] for row in rows if row[1] == "FLOCK" and row[5].endswith(file)]
        print(
            f"day_linux.py: another call of it goes on, pid {', '.join(pids) or 'gone by now'}; "
            "nothing was done",
            file=sys.stderr,
        )
        sys.exit(75)


def clean():
    """Takes out what bears our label. Whether all of it went."""
    left = []

    def take(listed, *command):
        """By its id, each that podman lists, a line of its id and its name."""
        if listed.returncode:
            left.append("")
            print(
                f"day_linux.py: podman lists nothing: {last_line(listed.stderr)}", file=sys.stderr
            )
        for line in listed.stdout.splitlines():
            this, name = line.split(maxsplit=1)
            gone = podman(*command, this)
            if gone.returncode:
                left.append(name)
                print(f"day_linux.py: {name} stays: {last_line(gone.stderr)}", file=sys.stderr)
            else:
                print(name)

    ours = ("--filter", f"label={LABEL}", "--format")
    take(podman("ps", "-a", *ours, "{{.ID}} {{.Names}}"), "rm", "-f", "-t", "3")
    take(podman("network", "ls", *ours, "{{.ID}} {{.Name}}"), "network", "rm")
    take(podman("images", *ours, "{{.ID}} {{.Repository}}"), "rmi")
    return not left


def linux_app(folder):
    for path in (f"{folder}/linux/{ARCHIVE}", f"{folder}/{ARCHIVE}"):
        if os.path.isfile(path):
            return path
    sys.exit(f"day_linux.py: {folder} has no {ARCHIVE}")


# What a server's program runs. Since Dart 3.14 (A379) the program is Dart's own,
# the same in every release, and finds this beside it by its name; one built before
# holds it itself.
CODE = "bundle/lib/libdartaotmain.so"


def sum_of(file):
    return hashlib.file_digest(file, "sha256").hexdigest()


def build_in(changes):
    """The build that a server's changes.json starts with: its commit and number."""
    found = re.match(r'\{"build": "([0-9a-f]+)", "buildNumber": ([0-9]+)', changes)
    return " ".join(found.groups()) if found else "no build"


@functools.lru_cache
def version_of(site, which):
    """What tells [which] release of the [site] from another: its app's commit and
    number, then its server's program, by its sum, and the build that says it's of."""
    with tarfile.open(f"{site}/{which}/{ARCHIVE}") as app:
        named = [app.extractfile(f"ruddr/ruddr.{each}").read() for each in ("build", "number")]
    with tarfile.open(f"{site}/{which}/server.tar.gz") as server:
        held = f"ruddr/{CODE}"
        if held not in server.getnames():
            held = "ruddr/bundle/bin/main"
        program = sum_of(server.extractfile(held))
        changes = server.extractfile("ruddr/config/changes.json").read(200).decode()
    return b" ".join(named).decode().split(), (program, build_in(changes))


class Box:
    """A fresh [system] with a person in it, signed in, for one [walk], which it
    tells in [folder]."""

    def __init__(self, system, walk, site, folder, name="mia", home=None, more=()):
        self.system, self.name, self.home, self.more = system, name, home or f"/home/{name}", more
        # Of this run alone: one that a walk stopped with no warning left has another.
        self.box = f'{slug(system)}-{re.sub("[^a-z]+", "-", walk)}-{os.getpid()}'
        self.folder = os.path.join(folder, f"{system}, {walk}")
        os.makedirs(self.folder)
        self.report = open(f"{self.folder}/report.md", "w")
        self.screen = open(f"{self.folder}/screen.txt", "w")
        self.site, self.desk = site, None
        self.say(f"{system}, {walk}")

    def start(self):
        podman("network", "create", "--ignore", "--label", f"{LABEL}=1", OURS)
        made = podman(
            "run",
            "-d",
            "--name",
            self.box,
            "--hostname",
            "fresh",
            "--systemd=always",
            "--label",
            f"{LABEL}=1",
            "--network",
            OURS,
            *LIMITS,
            *self.more,
            "-v",
            f"{self.site}:/site:ro",
            image(self.system),
        )
        if made.returncode:
            raise CantGoOn(f"it doesn't start: {last_line(made.stderr)}")
        self._own_kernel()
        while podman("exec", self.box, "systemctl", "is-system-running").stdout.strip() not in (
            "running",
            "degraded",
        ):
            time.sleep(0.5)
        self.root(
            f'useradd -m -d "{self.home}" -s /bin/bash {self.name}; '
            f'cp -rn /etc/skel/. "{self.home}/"; chown -R {self.name}: "{self.home}"; '
            f'echo "{self.name} ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/{self.name}'
        )
        self.sign_in()

    def _own_kernel(self):
        """On WSL, a container's kernel is WSL's, by whose name Ruddr tells WSL from a
        Linux of its own, and says other things there: it reads one of its own here."""
        if "microsoft" not in os.uname().release.lower():
            return
        pid = podman("inspect", "-f", "{{.State.Pid}}", self.box).stdout.strip()
        named = podman(
            *("unshare", "nsenter", "-t", pid, "-m", "sh", "-c"),
            "set -e; for file in /proc/sys/kernel/osrelease /proc/version; do "
            'own=/run/walk-$(basename "$file"); '
            "sed 's/-microsoft[^ ]*/-generic/g' \"$file\" > \"$own\"; "
            'mount --bind "$own" "$file"; if grep -i microsoft "$file" >&2; then exit 1; fi; done',
        )
        if named.returncode:
            raise CantGoOn(f"its kernel still says WSL: {last_line(named.stderr)}")

    def end(self, over):
        """Takes its container out, and says in the report whether it came to its end:
        only once nothing of it is left."""
        self.leave_desk()
        try:
            gone = podman("rm", "-f", "-i", "-t", "3", self.box, within=60)
            why = last_line(gone.stderr) if gone.returncode else ""
        except CantGoOn as slow:
            why = str(slow)
        if why:
            self.step("its container goes", "failed", f"{self.box} stays: {why}")
        elif over:
            self.report.write("- **over**\n")
        self.report.close()
        self.screen.close()

    # What the walk tells.

    def say(self, words):
        line = f'{time.strftime("%H:%M:%S")} {words}'
        print(line, flush=True)
        self._show(f"\n### {line}\n")

    def _show(self, words):
        self.screen.write(words)
        self.screen.flush()

    def step(self, words, stand, why=""):
        """One step of the report, in words that each system's walk has alike, with
        [why] beside it where it doesn't hold."""
        why = " ".join(why.split())
        self.report.write(
            f'- **{stand}** {words}{f" [{why}]" if why and stand != "held" else ""}\n'
        )
        self.report.flush()
        self.say(f'{stand:<10} {words}{f" · {why}" if why else ""}')

    def check(self, words, holds, why=""):
        self.step(words, "held" if holds else "failed", why)
        return holds

    def needs(self, words, holds, why=""):
        """A step that nothing after it can do without."""
        if not self.check(words, holds, why):
            raise CantGoOn(f"nothing goes on without this: {words}")

    # What happens in it.

    def root(self, command, shown=False):
        ran = podman("exec", self.box, "sh", "-c", command, within=900)
        words = (ran.stdout + ran.stderr).strip()
        if shown:
            self._show(f"\n[as root, to look] {command}\n{words}\n")
        return words

    def sign_in(self):
        """A desktop's session, that stands beside the terminals."""
        self.desk = subprocess.Popen(
            ["podman", "exec", self.box, "su", "-", self.name, "-c", "sleep infinity"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        number = self.root(f"id -u {self.name}")
        for _ in range(40):
            if (
                podman(
                    "exec", self.box, "systemctl", "is-active", f"user@{number}.service"
                ).stdout.strip()
                == "active"
            ):
                return
            time.sleep(0.25)
        raise CantGoOn("the person has no systemd of their own")

    def leave_desk(self):
        if self.desk:
            self.desk.kill()
            self.desk.wait()
            self.desk = None

    def sign_out(self):
        # Their sessions alone, as a desktop's does: terminate-user takes a
        # lingering person's systemd too, which is a session of its own, a
        # manager's, since systemd 256.
        self.say("the person signs out")
        theirs = (
            "loginctl list-sessions --no-legend | "
            f"awk -v who={self.name} '$3 == who && $6 !~ /^manager/ {{ print $1 }}'"
        )
        self.root(f"{theirs} | xargs -r loginctl terminate-session")
        self.leave_desk()
        time.sleep(25)
        self.root("loginctl list-sessions --no-legend", shown=True)
        left = self.root(theirs)
        self.needs("nobody is signed in any more", not left, f"their sessions: {left}")

    def looks(self, command):
        """What a look of the walk's own finds as the person, on no screen of theirs."""
        self._show(f"\n[a look] {command}\n")
        ran = podman("exec", self.box, "su", "-", self.name, "-c", command)
        words = (ran.stdout + ran.stderr).strip()
        self._show(f"{words}\n")
        return ran.returncode, words

    def types(self, command, answer="n", terminal=True):
        """What the person types in a terminal 100 wide, with their [answer] to
        what it asks, and what the screen shows: its exit and its words."""
        self._show(f"\n$ {command}\n")
        began = time.time()
        line = [
            "podman",
            "exec",
            *(["-it"] if terminal else []),
            self.box,
            "su",
            "-",
            self.name,
            "-c",
            command,
        ]
        code, words = self._in_terminal(line, answer) if terminal else self._unseen(line)
        self._show(f"[ended with {code} after {time.time() - began:.0f} s]\n")
        return code, " ".join(words.split())

    def _in_terminal(self, line, answer):
        pid, screen = pty.fork()
        if pid == 0:
            os.environ["TERM"] = "xterm"
            os.execvp(line[0], line)
        try:
            fcntl.ioctl(screen, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 100, 0, 0))
            words = self._reads(screen, answer)
            return os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), words
        except BaseException:
            os.kill(pid, signal.SIGKILL)
            os.waitpid(pid, 0)
            raise
        finally:
            os.close(screen)

    def _unseen(self, line):
        with subprocess.Popen(
            line, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT
        ) as ran:
            try:
                words = self._reads(ran.stdout.fileno())
                return ran.wait(), words
            except BaseException:
                ran.kill()
                raise

    def _reads(self, source, answer=None):
        """All that comes from [source], shown line by line as it comes, and what came
        of the last line too where it's ended from outside. A line that asks is
        given [answer]."""
        text = codecs.getincrementaldecoder("utf-8")("replace")
        lines, line, told = [], "", 0
        try:
            while True:
                if select.select([source], [], [], 0.2)[0]:
                    try:
                        came = os.read(source, 65536)
                    except OSError:
                        # A terminal whose program ended.
                        came = b""
                    if not came:
                        break
                    *whole, line = (line + text.decode(came)).split("\n")
                    for each in whole:
                        lines.append(as_it_ends(each))
                        self._show(f"{lines[-1]}\n")
                    told = 0 if whole else told
                if answer and re.search(r"(\[y/N\]:?|\[Y/n\]|\(y/N\)) ?$", line[told:]):
                    os.write(source, f"{answer}\n".encode())
                    told = len(line)
        finally:
            if line:
                lines.append(as_it_ends(line))
                self._show(f"{lines[-1]}\n")
        return "\n".join(lines)


# What a terminal takes as its orders and shows nothing of: Fedora's shell tells
# it whose each command is.
ORDERS = re.compile(r"\x1b(?:\][^\x07\x1b]*(?:\x07|\x1b\\)|\[[0-?]*[ -/]*[@-~])")


def as_it_ends(line):
    """A line drawn over itself, as apt's counts, stands as it ends."""
    return ORDERS.sub("", line).rstrip("\r").rsplit("\r", 1)[-1]


# The steps that walks share.


def one_line(which, more=""):
    return (
        f"export RUDDR_RELEASES=file:///site/{which} RUDDR_RELEASE_KEY=/site/key.pub; "
        f"curl -fsSL file:///site/{which}/install.sh | sh{more}"
    )


def has_what_it_needs(box):
    """What a first install adds by the commands it's told, there already, for the
    walks of what follows it."""
    box.root(
        "dnf install -y -q curl openssl tar gzip gtk3"
        if box.system.startswith("Fedora")
        else "apt-get update -qq; DEBIAN_FRONTEND=noninteractive "
        "apt-get install -y -qq curl openssl libgtk-3-0"
    )


def says_unchanged(words):
    """Whether the server's install.sh says so, in any of its versions' words."""
    return "nothing changed" in words.lower() or "the service is as it was" in words


def app_is(box, which):
    """Whether the app there is [which] release's, whole or not."""
    _, named = box.looks(f"cat {APP}/ruddr.build {APP}/ruddr.number")
    return named.split() == version_of(box.site, which)[0]


def app_goes_in(box, words, which="release"):
    """The one line where nothing is lacking, over what's there."""
    code, said = box.types(one_line(which))
    holds = code == 0 and "in your apps" in said and app_is(box, which)
    return box.check(words, holds, said[-300:])


def app_in(
    box,
    which="release",
    says="the one line puts the app in, once what it asks for is added",
):
    """The one line, with what it asks for added by the command it names, as often as it asks."""
    words = ""
    for _ in range(8):
        code, words = box.types(one_line(which))
        if code == 0 and "in your apps" in words:
            break
        if re.search(r"curl: (command )?not found", words):
            adds = (
                "sudo dnf install -y curl"
                if box.system.startswith("Fedora")
                else "sudo apt-get install -y curl"
            )
        elif named := re.search(r"Add it with (sudo .*?), then run this again", words):
            adds = named[1]
        else:
            break
        code, words = box.types(adds, answer="y")
        if code and "apt-get" in adds:
            # A system with no lists of packages yet, as a container is.
            box.types("sudo apt-get update")
            code, words = box.types(adds, answer="y")
        if code:
            break
    box.needs(
        says,
        code == 0 and "in your apps" in words and app_is(box, which),
        words[-300:],
    )


# The very command the app runs at its first start, which nobody sees
# (ruddr_flutter/lib/src/shell/server_setup.dart).
SETS_UP = (
    f'app=$(readlink -f {APP}); cd; RUDDR_APP="linux:$app" '
    'sh "$app/server/install.sh" "$app/server/ruddr.tar.gz"'
)


def server_in(box, words="the app sets its server up"):
    code, said = box.types(
        SETS_UP,
        terminal=False,
    )
    return box.check(words, code == 0, said[-300:])


def answers(box, words, which="release"):
    """Whether the server that runs is [which] release's, and it answers."""
    _, active = box.looks(f"systemctl --user is-active {UNIT}")
    # The server's own question, whether the one of this folder answers.
    code, _ = box.looks(f"cd {DATA} && ./bundle/bin/main --answers {DATA}")
    # What the program that runs runs: the code beside its file, where that's the
    # file it runs from still, else the program itself, wherever its file is by now.
    _, program = box.looks(
        f"p=/proc/$(systemctl --user show -p MainPID --value {UNIT})/exe; "
        f'f=$(readlink "$p"); c=${{f%/bundle/bin/*}}/{CODE}; '
        'if [ "$p" -ef "$f" ] && [ -e "$c" ]; then sha256sum < "$c"; else sha256sum < "$p"; fi'
    )
    _, changes = box.looks(f"head -c 200 {DATA}/config/changes.json")
    there = ((program.split() or [""])[0], build_in(changes))
    due = version_of(box.site, which)[1]
    why = [
        f"its service is {active}" if active != "active" else "",
        f"asked whether it answers, it ended with {code}" if code else "",
        (
            f"what runs is {there[1]}, program {there[0][:12]}, "
            f"where {due[1]}, program {due[0][:12]}, is due"
            if there != due
            else ""
        ),
    ]
    return box.check(words, not any(why), "; ".join(filter(None, why)))


def runs(box):
    return "bundle/bin/main" in box.root(f"ps -u {box.name} -o pid,etimes,rss,args", shown=True)


def left(box):
    """Whether its server is gone, by its service and by the programs there."""
    _, active = box.looks(f"systemctl --user is-active {UNIT}")
    return active in ("inactive", "failed", "unknown") and not runs(box)


def log_of(box):
    box.looks(f"journalctl --user-unit={UNIT} --no-pager -n 60 -o cat")


def chats(box, change=None, then=""):
    """How many chats it has, and their digest, read from a copy out here, as a
    system needs no program for it. With [change], what that does to them with
    the server stopped, first, and what the person does [then], before it starts
    again."""
    path = f"{box.home}/.local/share/ruddr/ruddr.db"
    if change:
        box.looks(f"systemctl --user stop {UNIT}")
    with tempfile.TemporaryDirectory() as folder:
        for end in ("", "-wal", "-shm"):
            podman("cp", f"{box.box}:{path}{end}", f"{folder}/ruddr.db{end}")
        database = sqlite3.connect(f"{folder}/ruddr.db")
        if change:
            change(database)
            database.commit()
        rows = database.execute(
            "select id, name, draft, cwd, projectId, createdAt from chat order by id"
        ).fetchall()
        database.execute("pragma wal_checkpoint(truncate)")
        database.close()
        if change:
            mode = box.root(f'stat -c %a "{path}"; rm -f "{path}-wal" "{path}-shm"').split()[0]
            podman("cp", f"{folder}/ruddr.db", f"{box.box}:{path}")
            box.root(f'chown {box.name}: "{path}"; chmod {mode} "{path}"')
            if then:
                box.looks(then)
            box.looks(f"systemctl --user start {UNIT}")
            for _ in range(120):
                if box.looks(f"cd {DATA} && ./bundle/bin/main --answers {DATA}")[0] == 0:
                    break
                time.sleep(0.5)
    found = f"{len(rows)} chats, {hashlib.sha256(repr(rows).encode()).hexdigest()[:12]}"
    box.say(f"its database: {found}")
    return found


def forty(database):
    database.execute(
        "insert into project (name, folder, palette, createdAt) "
        "values ('harbor', '/home/mia/harbor', 'sea', 1800000000000)"
    )
    project = database.execute("select max(id) from project").fetchone()[0]
    for each in range(40):
        database.execute(
            "insert into chat (agentKind, cwd, createdAt, avatarSeed, name, draft, "
            "draftAt, draftVersion, projectId) "
            "values ('claude', '/home/mia/harbor', ?, ?, ?, ?, 1800000000000, 1, ?)",
            (
                1800000000000 - each * 60000,
                f"seed{each}",
                f"Moor the ferry, {each}",
                f"Draft {each}, with an accent: café",
                project,
            ),
        )


# The walks.


def first(box):
    app_in(box)
    server_in(box)
    answers(box, "its server answers")
    box.check(
        "it stays with nobody signed in",
        "yes" in box.looks("loginctl show-user $USER -p Linger")[1],
    )
    log_of(box)
    code, words = box.types("ruddr --help")
    box.check("`ruddr` answers in a terminal", code == 0, words[-300:])
    # As the app's press does: hc by its maker's installer.
    _, installer = box.looks(f"sed -n 's/^hc\\t[^\\t]*\\t//p' {DATA}/config/installers")
    code, words = box.types(installer or "false")
    there, _ = box.looks("test -x ~/.local/bin/hc || command -v hc")
    box.check("hc goes in by its maker's installer", code == 0 and there == 0, words[-300:])
    app_goes_in(box, "the one line goes over itself")
    server_in(box, "its server goes over itself")
    answers(box, "its server answers after it")
    box.sign_out()
    box.check("its server runs on once they sign out", runs(box))
    box.sign_in()
    answers(box, "its server answers as they sign in again")


def update(box):
    has_what_it_needs(box)
    app_in(box, "before")
    server_in(box, "the version before's server goes in")
    answers(box, "the version before's server answers", "before")
    was = chats(box, change=forty)
    box.needs("the version before runs with 40 chats", was.startswith("40 "), was)
    # A release may need of a Linux what the version before didn't, as a library.
    app_in(box, says="the one line puts the release over it, once what it asks for is added")
    server_in(box, "the app updates its server")
    answers(box, "the release's server answers")
    now = chats(box)
    box.check("every chat is as it was", was == now, f"{was}, then {now}")
    log_of(box)
    code, words = box.types(f"sh {DATA}/install.sh /site/bad/server.tar.gz < /dev/null")
    box.check(
        "an update that doesn't start says so", code != 0 and "didn't start" in words, words[-300:]
    )
    answers(box, "the release answers again after it")
    now = chats(box)
    box.check("every chat is as it was after it", was == now, f"{was}, then {now}")
    goes_back = "install.sh --back puts the version before back"
    if box.looks(f"grep -qe --back {DATA}/install.sh")[0]:
        box.step(goes_back, "not shown", "this release's install.sh has no --back")
        return
    code, words = box.types(f"sh {DATA}/install.sh --back")
    if code and "install.sh --back --data-before goes back" in words:
        # Your data has changed in a way the version before can't read, so it
        # names the other way back, on the data of before the update.
        code, words = box.types(f"sh {DATA}/install.sh --back --data-before")
    box.check(goes_back, code == 0, words[-300:])
    answers(box, "the version before answers once back", "before")
    now = chats(box)
    box.check("every chat is as it was once back", was == now, f"{was}, then {now}")


def backup(box):
    has_what_it_needs(box)
    app_in(box)
    server_in(box)
    # The server's own first one comes after an hour.
    was = chats(
        box, change=forty, then=f"mkdir ~/kept && tar -czf ~/kept/ruddr.tar.gz -C {DATA} ruddr.db"
    )
    less = chats(box, change=lambda database: database.execute("delete from chat where id % 2"))
    box.needs(
        "half of its 40 chats go after a backup",
        was.startswith("40 ") and less.startswith("20 "),
        f"{was}, then {less}",
    )
    code, words = box.types(f"sh {DATA}/restore.sh ~/kept/ruddr.tar.gz")
    box.check("restore.sh puts the backup in place", code == 0, words[-300:])
    answers(box, "its server answers on the backup")
    now = chats(box)
    box.check("every chat of the backup is back", was == now, f"{was}, then {now}")


def removal(box):
    has_what_it_needs(box)
    app_in(box)
    server_in(box)
    answers(box, "its server answers")
    was = chats(box, change=forty)
    code, words = box.types(one_line("release", " -s -- --remove"))
    kept, _ = box.looks(f"test ! -e {APP} && test ! -e {ENTRY}")
    why = f"{'the app or its entry is still there. ' if kept else ''}{words[-300:]}"
    box.check("--remove takes the app and its entry out", code == 0 and kept == 0, why)
    began = time.time()
    while not (gone := left(box)) and time.time() - began < 180:
        time.sleep(5)
    box.check("its server leaves within three minutes", gone)
    app_in(box)
    server_in(box, "its server goes in again over the data that stayed")
    answers(box, "its server answers once in again")
    now = chats(box)
    box.check("every chat is as it was", was == now, f"{was}, then {now}")


def terminal(box):
    """The server alone, by its own install.sh, with its questions."""
    has_what_it_needs(box)
    box.types("mkdir -p ~/Downloads && tar -xzf /site/release/server.tar.gz -C ~/Downloads")
    code, words = box.types("sh ~/Downloads/ruddr/install.sh", answer="y")
    box.check("its server goes in from a terminal, with all it offers", code == 0, words[-300:])
    answers(box, "its server answers")
    code, words = box.types("sh ~/Downloads/ruddr/install.sh")
    box.check("it goes over itself with every offer declined", code == 0, words[-300:])
    answers(box, "its server answers after it")
    code, words = box.types(f"sh {DATA}/uninstall.sh")
    kept, _ = box.looks(f"test ! -e {DATA}/bundle")
    holds = code == 0 and kept == 0 and left(box)
    box.check("uninstall.sh takes it out", holds, words[-300:])


def refused(box):
    has_what_it_needs(box)
    code, words = box.types(one_line("release"))
    box.check(
        "a system that's too old is told so, and nothing changes",
        code != 0 and "this one's C library is older. Nothing changed." in words,
        words[-300:],
    )
    box.check("nothing of the app is left", box.looks(f"test ! -e {APP}/ruddr")[0] == 0)


def no_systemd(box):
    """A person whose systemd isn't there, as after `sudo su`."""
    has_what_it_needs(box)
    app_in(box)
    box.root(
        f"loginctl terminate-user {box.name}; "
        f"systemctl mask --now user@$(id -u {box.name}).service",
        shown=True,
    )
    code, words = box.types(
        SETS_UP,
        terminal=False,
    )
    box.check(
        "its server is refused, and says that nothing changed",
        code != 0 and says_unchanged(words),
        words[-300:],
    )
    box.check("no server is left half in", box.looks(f"test ! -e {DATA}/bundle")[0] == 0)


def no_lingering(box):
    has_what_it_needs(box)
    app_in(box)
    rule = (
        'polkit.addRule(function(a) { if (a.id.indexOf("org.freedesktop.login1.set-") == 0) '
        'return "no"; });'
    )
    box.root(
        f"mkdir -p /etc/polkit-1/rules.d; "
        f"printf '%s\\n' '{rule}' > /etc/polkit-1/rules.d/00-none.rules; "
        "systemctl restart polkit",
        shown=True,
    )
    code, words = box.types(
        SETS_UP,
        terminal=False,
    )
    box.check(
        "its server goes in, and says that it stops as they sign out",
        code == 0 and "loginctl enable-linger" in words,
        words[-300:],
    )
    answers(box, "its server answers")


def full_disk(box):
    has_what_it_needs(box)
    app_in(box)
    server_in(box)
    answers(box, "its server answers")
    box.looks(
        "fallocate -l $(( $(df --output=avail -B1 ~ | tail -1) - 20000000 )) ~/films; df -h ~"
    )
    code, words = box.types(
        SETS_UP,
        terminal=False,
    )
    box.check(
        "an update with no room for it is refused, and says that nothing changed",
        code != 0 and says_unchanged(words),
        words[-300:],
    )
    answers(box, "the server there answers on")
    box.looks("rm ~/films")
    server_in(box, "it goes in once there is room")
    answers(box, "its server answers after it")


def no_network(box):
    has_what_it_needs(box)
    app_in(box)
    cut = podman("network", "disconnect", OURS, box.box)
    box.needs("its network goes", cut.returncode == 0, cut.stderr)
    server_in(box, "the app sets its server up with no network")
    answers(box, "its server answers")
    code, words = box.types("export RUDDR_RELEASE_KEY=/site/key.pub; sh /site/release/install.sh")
    box.check(
        "the one line says that nothing came down, and changes nothing",
        code != 0 and "didn't come down whole" in words and "Nothing changed" in words,
        words[-300:],
    )


# A site that ends each archive halfway, on the system's own address.
CUT = r"""use IO::Socket::INET;
my $s = IO::Socket::INET->new(LocalAddr => "127.0.0.1", LocalPort => 8750,
  Listen => 5, ReuseAddr => 1) or die $!;
while (my $c = $s->accept) {
  my ($p) = <$c> =~ m{GET /(\S+)};
  while (my $h = <$c>) { last if $h =~ /^\r?\n$/ }
  my $n = -s "/site/release/$p";
  open my $f, "<", "/site/release/$p";
  binmode $f;
  read $f, my $b, ($p =~ /gz$/ ? $n / 2 : $n);
  print $c "HTTP/1.1 200 OK\r\nContent-Length: $n\r\nConnection: close\r\n\r\n$b";
  close $c;
}"""


def cut_download(box):
    has_what_it_needs(box)
    app_in(box)
    box.root(f"nohup perl -e '{CUT}' > /dev/null 2>&1 &")
    time.sleep(1)
    was = box.looks(f"cd {APP} && find . -type f -exec sha256sum {{}} + | sort | sha256sum")
    code, words = box.types(
        "export RUDDR_RELEASES=http://127.0.0.1:8750 RUDDR_RELEASE_KEY=/site/key.pub; "
        "sh /site/release/install.sh"
    )
    box.check(
        "a download cut halfway is refused, and says that nothing changed",
        code != 0 and "transfer closed" in words and "Nothing changed" in words,
        words[-300:],
    )
    now = box.looks(f"cd {APP} && find . -type f -exec sha256sum {{}} + | sort | sha256sum")
    box.check("the app there is as it was", was == now)


def another_account(box):
    has_what_it_needs(box)
    app_in(box)
    server_in(box)
    found = chats(box, change=forty)
    box.needs("it has 40 chats", found.startswith("40 "), found)
    # Who asks, then in how many lines of the database they read a chat's name.
    asks = f'id -un; grep -c "Moor the ferry" "{box.home}/.local/share/ruddr/ruddr.db"'
    _, read = box.looks(asks)
    holds = re.fullmatch(rf"{box.name}\s+[1-9]\d*", read)
    box.needs("their own account reads the chats there", holds, read)
    box.root("useradd -m -s /bin/bash bob", shown=True)
    ran = podman("exec", box.box, "su", "-", "bob", "-c", asks)
    words = f"{ran.stdout}{ran.stderr}".strip()
    box.say(f"bob asks the same, and reads: {words}")
    box.needs("another account asks for them", ran.stdout.split()[:1] == ["bob"], words)
    refused_it = ran.stdout.split() == ["bob"] and "Permission denied" in ran.stderr
    box.check("that account is refused the chats", refused_it, words)


WALKS = {
    "first install": first,
    "update": update,
    "removal": removal,
    "backup": backup,
    "from a terminal": terminal,
    "a home with a space and an accent": first,
    "no systemd of theirs": no_systemd,
    "no lingering": no_lingering,
    "full disk": full_disk,
    "no network": no_network,
    "download cut short": cut_download,
    "another account": another_account,
    "too old": refused,
}
# What a walk's system has that the others' haven't.
OWN = {
    "a home with a space and an accent": {"name": "jose", "home": "/home/José Café"},
    "full disk": {"more": ["--tmpfs", "/home/mia:rw,size=1500m,mode=755"]},
}


def walks_of(before):
    """The systems and their walks that a release gets, with a release [before] it
    to update from or none."""
    pairs = []
    for system in SYSTEMS:
        if system == "Ubuntu 20.04":
            pairs.append((system, "too old"))
            continue
        pairs += [
            (system, "first install"),
            *([(system, "update")] if before else []),
            (system, "removal"),
        ]
        if system in ("Ubuntu 24.04", "Fedora 45"):
            pairs += [(system, "backup"), (system, "from a terminal")]
        # What the system lacks or refuses is the same on each: once, on the
        # one most people have.
        if system == "Ubuntu 24.04":
            pairs += [
                (system, walk)
                for walk in WALKS
                if WALKS[walk] in (no_systemd, no_lingering, full_disk, no_network, cut_download)
            ]
            pairs.append((system, "a home with a space and an accent"))
        # Its home folders are open to every account.
        if system == "Debian 12":
            pairs.append((system, "another account"))
    return pairs


# The site, as ruddr.sh and a release's files would serve it.


def make_site(release, before, site):
    """Fills [site], and gives what each release is, by its own number and commit."""
    said = {}
    with tempfile.TemporaryDirectory() as work:
        key = f"{work}/key.pem"
        for made in (
            run("openssl", "ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", key),
            run("openssl", "pkey", "-in", key, "-pubout", "-out", f"{site}/key.pub"),
        ):
            if made.returncode:
                sys.exit(f"day_linux.py: no key was made: {last_line(made.stderr)}")
        for name, folder in (("release", release), ("before", before)):
            if not folder:
                continue
            os.mkdir(f"{site}/{name}")
            archive = shutil.copyfile(linux_app(folder), f"{site}/{name}/{ARCHIVE}")
            signed = run(
                "openssl", "dgst", "-sha256", "-sign", key, "-out", f"{archive}.sig", archive
            )
            if signed.returncode:
                sys.exit(f"day_linux.py: {ARCHIVE} isn't signed: {last_line(signed.stderr)}")
            with tarfile.open(archive) as app:

                def held(path):
                    try:
                        return app.extractfile(f"ruddr/{path}").read()
                    except (KeyError, AttributeError):
                        sys.exit(
                            f"day_linux.py: {linux_app(folder)} isn't Linux's app, whole: "
                            f"it has no {path}"
                        )

                for path, to in (
                    ("install.sh", "install.sh"),
                    ("server/ruddr.tar.gz", "server.tar.gz"),
                ):
                    with open(f"{site}/{name}/{to}", "wb") as file:
                        file.write(held(path))
    os.mkdir(f"{site}/bad")
    ends_as_it_starts(f"{site}/release/server.tar.gz", f"{site}/bad/server.tar.gz")
    run("chmod", "-R", "a+rX", site)
    for name in ("release", "before") if before else ("release",):
        try:
            commit, number = version_of(site, name)[0]
        except (KeyError, AttributeError, ValueError):
            sys.exit(f"day_linux.py: the {name}'s {ARCHIVE} doesn't say which build it is")
        said[name] = f"{commit[:10]}, number {number}"
    return said


def ends_as_it_starts(server, to):
    """Writes [server] to [to] with a program that ends as its service starts it,
    and answers the install's own questions as before."""
    script = b"""#!/bin/sh
case "$1" in --mode) echo "a made-up failure as it starts" >&2; exit 3 ;; esac
exec "$(dirname "$0")/../real/main" "$@"
"""
    with tarfile.open(server) as whole, tarfile.open(to, "w:gz", compresslevel=1) as bad:
        for member in whole:
            data = whole.extractfile(member) if member.isreg() else None
            if member.name == "ruddr/bundle/bin/main":
                ends = tarfile.TarInfo(member.name)
                ends.mode, ends.size = 0o755, len(script)
                bad.addfile(ends, io.BytesIO(script))
                # By its own name still, which it finds its code by, beside lib/.
                member.name = "ruddr/bundle/real/main"
            bad.addfile(member, data)


def walk_one(system, walk, site, folder, within):
    """Walks one, whatever comes of it: its report says how far it got."""

    def too_long(*_):
        raise CantGoOn(f"it still went on after {within} s")

    box = Box(system, walk, site, folder, **OWN.get(walk, {}))
    signal.signal(signal.SIGALRM, too_long)
    signal.alarm(within)
    over = False
    try:
        box.start()
        WALKS[walk](box)
        signal.alarm(0)
        over = True
    except CantGoOn as why:
        signal.alarm(0)
        box.step("the walk comes to its end", "failed", str(why))
    except (OSError, ValueError, IndexError, sqlite3.Error) as error:
        signal.alarm(0)
        box.step("the walk comes to its end", "failed", f"{type(error).__name__}: {error}")
    finally:
        signal.alarm(0)
        box.end(over)


def page(folder, pairs, about):
    """Writes the page and its record. Whether all of it held."""
    with open(f"{folder}/walks.txt", "w") as listed:
        listed.writelines(
            [f"# {line}\n" for line in about] + [f"{system}, {walk}\n" for system, walk in pairs]
        )
    if not os.path.exists(f"{ROOT}/tool/.dart_tool/package_config.json"):
        run("dart", "pub", "get", "--directory", "tool", cwd=ROOT)
    made = run(
        "dart",
        "run",
        "tool/walks.dart",
        "page",
        "--listed",
        os.path.abspath(f"{folder}/walks.txt"),
        os.path.abspath(folder),
        os.path.abspath(f"{folder}/page.md"),
        cwd=ROOT,
    )
    if made.returncode not in (0, 1) or not os.path.exists(f"{folder}/page.md"):
        sys.exit(f"day_linux.py: the page of {folder} was not made: {last_line(made.stderr)}")
    return made.returncode == 0


def main(arguments):
    if arguments[:1] == ["--list"] and len(arguments) <= 2:
        for system, walk in walks_of(arguments[1:] != ["none"]):
            print(f"{system}, {walk}")
        return 0
    # First of all, before it reads, makes or clears anything, its report too.
    held_to_the_end = one_at_a_time()
    if arguments == ["clean"]:
        return 0 if clean() else 1
    only, within, places, again = [], "1200", [], False
    while arguments:
        each = arguments.pop(0)
        if each in ("--only", "--within") and arguments:
            if each == "--only":
                only.append(arguments.pop(0))
            else:
                within = arguments.pop(0)
        elif each == "--again":
            again = True
        else:
            places.append(each)
    if len(places) != 3 or places[0].startswith("-") or not re.fullmatch(r"[1-9]\d{0,4}", within):
        print(
            'usage: day_linux.py <release> <before>|none <folder> [--only "<system>, <walk>"]...\n'
            "         [--within <seconds>] [--again]\n"
            "       day_linux.py --list [none]\n"
            "       day_linux.py clean",
            file=sys.stderr,
        )
        return 2
    release, before, folder = places
    before = None if before == "none" else before
    known = {f"{system}, {walk}": (system, walk) for system, walk in walks_of(before)}
    for each in only:
        if each not in known:
            sys.exit(f'day_linux.py: no walk is "{each}": --list has them')
    pairs = [known[each] for each in only] or list(known.values())
    for each in (release, before):
        if each:
            linux_app(each)
    # A walk stopped from outside takes its container with it.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    if again and os.path.exists(f"{folder}/walks.txt"):
        shutil.rmtree(folder)
    try:
        os.makedirs(folder)
    except FileExistsError:
        sys.exit(f"day_linux.py: {folder} is there already; nothing changed")
    # What a walk's folder is known by, from its start (--again).
    with open(f"{folder}/walks.txt", "w") as listed:
        listed.writelines(f"{system}, {walk}\n" for system, walk in pairs)
    with tempfile.TemporaryDirectory(prefix="ruddr-walk-") as site:
        os.chmod(site, 0o755)
        said = make_site(release, before, site)
        with (
            open(f"{site}/release/{ARCHIVE}", "rb") as archive,
            open(f"{folder}/archive.sha256", "w") as record,
        ):
            record.write(f"{sum_of(archive)}\n")
        about = [
            f"The release walked is of {said['release']}.",
            (
                f"Its updates are from {said['before']}."
                if before
                else "No update was walked: no release before it was given."
            ),
            *(["Not all of its walks were taken, only those named."] if only else []),
            "No window of the app was opened, and no ARM PC was tried.",
        ]
        for system, walk in pairs:
            walk_one(system, walk, site, folder, int(within))
    held = page(folder, pairs, about)
    if held:
        # One that's too old is told so, and has no Ruddr.
        systems = ", ".join(
            dict.fromkeys(
                f"{system} (refused as too old)" if walk == "too old" else system
                for system, walk in pairs
            )
        )
        with open(f"{folder}/walked", "w") as record:
            record.write(
                f"{systems}{'' if before else ', with no update'}{', in part' if only else ''}\n"
            )
    print(f"{'It holds' if held else 'It does not hold'}: {folder}/page.md")
    return 0 if held else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
