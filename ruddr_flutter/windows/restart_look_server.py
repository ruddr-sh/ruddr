#!/usr/bin/env python3
# The stand-in for Ruddr's server in restart_look.ps1's Ubuntu: a service of
# the person's own that answers Windows on a port, as the server does.
#
#   /         which start of WSL's machine this is, and when it began itself
#   /inside   what it can reach from there: systemd, the internet, C: and
#             Windows' own programs
#
# With a file ~/holds, it holds WSL up from its start as Ruddr's server does
# (ruddr_server/lib/src/machine/wsl_hold.dart): by a wsl.exe of its own that
# waits, for as long as it runs, run again whenever it ends or can't run.
# With none, nothing of it does.
#
# It also keeps, in ~/alive, a file for each start of its own, with the last
# time it still ran, and when each wsl.exe of its own began and why it ended:
# Windows' way to its port could fail while it runs. And it leaves /inside,
# once, on C:, for a port that never answers.
import contextlib
import datetime
import getpass
import http.server
import os
import pathlib
import subprocess
import tempfile
import threading
import time
import urllib.request

SHARED = pathlib.Path('/mnt/c/Users/Public/ruddr-look')
POWERSHELL = '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe'
WSL = '/mnt/c/Windows/System32/wsl.exe'


def now():
    return datetime.datetime.now().strftime('%H:%M:%S')


BOOT = pathlib.Path('/proc/sys/kernel/random/boot_id').read_text()[:8]
STARTED = now()
SELF = f'boot {BOOT}, started {STARTED}'
ALIVE = pathlib.Path.home() / 'alive' / f"{datetime.datetime.now():%H%M%S}.txt"

# What became of each wsl.exe that held WSL up.
holds = []
writing = threading.Lock()


def tried(what):
    try:
        return what()
    except Exception as failed:
        return f'failed, {failed}'


def ran(*command, folder='/'):
    done = subprocess.run(
        command, capture_output=True, text=True, timeout=60, cwd=folder)
    return f'{(done.stdout + done.stderr).strip()} (ended with {done.returncode})'


def reached():
    with urllib.request.urlopen('https://github.com', timeout=20) as answer:
        return f'github.com answers {answer.status}'


def wrote():
    file = SHARED / 'from-ubuntu.txt'
    file.write_text(SELF)
    return f'written and read back: {file.read_text() == SELF}'


def inside():
    up = pathlib.Path('/proc/uptime').read_text().split()[0]
    asked = {
        'itself': lambda: f'{SELF}, asked at {now()}, its machine up {up} s',
        'holding WSL up': lambda: '; '.join(holds) or 'nothing of its own',
        'signed in here': lambda: ran('who'),
        'systemd': lambda: ran('systemctl', 'is-system-running'),
        "the person's systemd":
            lambda: ran('systemctl', '--user', 'is-system-running'),
        'lingers': lambda: ran(
            'loginctl', 'show-user', getpass.getuser(),
            '--property=Linger', '--value'),
        'the internet': reached,
        'a file on C': wrote,
        "harbor's folder on C":
            lambda: f"{len(os.listdir(SHARED.parents[1] / 'harbor'))} names read",
        'a program of Windows': lambda: ran(
            POWERSHELL, '-NoProfile', '-Command',
            '"$(whoami.exe) in session $((Get-Process -Id $PID).SessionId)"',
            folder='/mnt/c/Windows'),
    }
    return '\n'.join(f'{what}: {tried(ask)}' for what, ask in asked.items())


def write_alive():
    # Whole and on the disk each time: WSL can end at any moment.
    with writing:
        part = ALIVE.with_suffix('.part')
        with open(part, 'w') as file:
            file.write('\n  '.join([f'{SELF}, still ran at {now()}', *holds]))
            file.write('\n')
            file.flush()
            os.fsync(file.fileno())
        part.replace(ALIVE)


def keep_alive_file():
    while True:
        write_alive()
        time.sleep(5)


def told(what):
    holds.append(f'{now()} {what}')
    tried(write_alive)


def hold():
    wait = 1
    while True:
        began = time.monotonic()
        told('its wsl.exe starts')
        told(held())
        if time.monotonic() - began >= 60:
            wait = 1
        time.sleep(wait)
        wait = min(wait * 2, 60)


# Runs one wsl.exe that holds WSL up, until it ends, and returns why it did.
def held():
    windows = {'WSL_UTF8': '1', 'WSLENV': 'WSL_UTF8'}
    with tempfile.TemporaryFile() as words:
        try:
            waiting = subprocess.Popen(
                [WSL, '-d', os.environ['LOOK_DISTRO'], '--cd', '/', '--exec',
                 'bash', '-c', 'while read -r -t 20; do :; done',
                 'ruddr-keeps-wsl-up'],
                bufsize=0, stdin=subprocess.PIPE, stdout=words, stderr=words,
                cwd=pathlib.Path(WSL).parents[2],
                env={**os.environ, **windows})
        except OSError as failed:
            return f"its wsl.exe didn't run: {failed}"
        while waiting.poll() is None:
            with contextlib.suppress(BrokenPipeError):
                waiting.stdin.write(b'\n')
            with contextlib.suppress(subprocess.TimeoutExpired):
                waiting.wait(timeout=5)
        words.seek(0)
        said = ' '.join(words.read().decode(errors='replace').split())
        return f'its wsl.exe ended with {waiting.returncode}, "{said}"'


def leave_inside():
    words = inside()
    while True:
        try:
            (SHARED / 'inside.txt').write_text(words)
            return
        except OSError:
            # C: isn't there yet.
            time.sleep(5)


class Answers(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        words = (inside() if self.path == '/inside' else SELF).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain; charset=utf-8')
        self.send_header('Content-Length', str(len(words)))
        self.end_headers()
        self.wfile.write(words)

    def log_message(self, *_):
        pass


if __name__ == '__main__':
    ALIVE.parent.mkdir(exist_ok=True)
    if (pathlib.Path.home() / 'holds').exists():
        threading.Thread(target=tried, args=(hold,), daemon=True).start()
    threading.Thread(target=keep_alive_file, daemon=True).start()
    threading.Thread(target=tried, args=(leave_inside,), daemon=True).start()
    http.server.ThreadingHTTPServer(('127.0.0.1', 18740), Answers).serve_forever()
