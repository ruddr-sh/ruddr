"""A PC made of software, for look.py: a virtual machine on a GitHub runner,
its screen, its keys and its mouse from outside it, as a person has them, and
a way to ask the Windows inside (inside.ps1)."""
import collections
import http.server
import json
import pathlib
import queue
import socket
import subprocess
import threading
import time
import urllib.parse


class Failed(Exception):
    """What the look waited for didn't come, in words for its report."""


def until(seconds, holds, every=1.0):
    """What [holds] gives once it's true, or what it gave last, asked for
    [seconds] at most."""
    ends = time.monotonic() + seconds
    while True:
        got = holds()
        if got or time.monotonic() > ends:
            return got
        time.sleep(every)


def processor(virtualization):
    """The machine's processor: the runner's own, with what Windows runs
    quicker by as a guest, and with virtualization of its own or not, as a PC's
    firmware turns it on or off."""
    told = pathlib.Path('/proc/cpuinfo').read_text()
    own = 'svm' if ' svm' in told else 'vmx'
    parts = [
        'host', 'hv_relaxed', 'hv_vapic', 'hv_spinlocks=0x1fff', 'hv_vpindex',
        'hv_time', 'hv_synic', 'hv_stimer', f'{own}={"on" if virtualization else "off"}',
    ]
    return ','.join(parts)


class Machine:
    """The PC, on from its making until [off], or until its Windows shuts
    down."""

    def __init__(self, work, disk, discs=(), virtualization=False, memory=9216):
        self.path = work / 'qmp'
        self.path.unlink(missing_ok=True)
        self.began = time.monotonic()
        command = [
            'qemu-system-x86_64', '-name', 'windows-10',
            '-machine', 'q35,accel=kvm', '-cpu', processor(virtualization),
            '-smp', '4,sockets=1,cores=4,threads=1', '-m', str(memory),
            '-rtc', 'base=utc', '-display', 'none', '-vga', 'std',
            '-serial', 'none', '-monitor', 'none',
            '-qmp', f'unix:{self.path},server=on,wait=off',
            '-netdev', 'user,id=net', '-device', 'e1000e,netdev=net',
            '-device', 'qemu-xhci', '-device', 'usb-tablet',
            # What it writes is lost if the runner goes, and so is all else.
            '-drive', f'file={disk},if=none,id=disk,format=qcow2,cache=unsafe,discard=unmap',
            # The disk first: an empty one starts nothing, and the disc is next.
            '-device', 'ide-hd,drive=disk,bus=ide.0,bootindex=0,rotation_rate=1',
        ]
        for at, disc in enumerate(discs, start=1):
            command += [
                '-drive', f'file={disc},if=none,id=disc{at},media=cdrom,readonly=on',
                '-device', f'ide-cd,drive=disc{at},bus=ide.{at},bootindex={at}',
            ]
        self.log = open(work / 'qemu.log', 'ab')
        self.log.write((' '.join(command) + '\n').encode())
        self.log.flush()
        self.process = subprocess.Popen(command, stdout=self.log, stderr=self.log)
        self.resets = []
        self.replies = queue.Queue()
        self.asking = threading.Lock()
        self.wire = self._connect()
        threading.Thread(target=self._read, daemon=True).start()
        self.call('qmp_capabilities')

    def _connect(self):
        def tried():
            if self.process.poll() is not None:
                raise Failed(f'the machine never started: QEMU ended with {self.process.returncode}')
            wire = socket.socket(socket.AF_UNIX)
            try:
                wire.connect(str(self.path))
                return wire
            except OSError:
                wire.close()
                return None

        wire = until(30, tried, every=0.2)
        if not wire:
            raise Failed("the machine never started: QEMU doesn't answer")
        return wire

    def _read(self):
        try:
            with self.wire.makefile('r', encoding='utf-8') as lines:
                for line in lines:
                    said = json.loads(line)
                    if said.get('event') == 'RESET':
                        self.resets.append(time.monotonic())
                    elif 'return' in said or 'error' in said:
                        self.replies.put(said)
        except OSError:
            pass
        self.replies.put({'error': {'desc': 'the machine has gone'}})

    def call(self, name, **arguments):
        with self.asking:
            asked = {'execute': name}
            if arguments:
                asked['arguments'] = arguments
            try:
                self.wire.sendall((json.dumps(asked) + '\n').encode())
                said = self.replies.get(timeout=60)
            except (OSError, queue.Empty) as wrong:
                raise Failed(f'the machine took no {name}: {wrong!r}') from wrong
        if 'error' in said:
            raise Failed(f"the machine took no {name}: {said['error'].get('desc')}")
        return said['return']

    @property
    def on(self):
        return self.process.poll() is None

    def draw(self, to):
        """Its screen, whatever stands on it, Windows' own prompt and its
        start among them."""
        self.call('screendump', filename=str(to), format='png')
        head = to.read_bytes()[:24]
        self.width = int.from_bytes(head[16:20], 'big')
        self.height = int.from_bytes(head[20:24], 'big')

    def click(self, x, y):
        """Moves the mouse to [x], [y] of the screen drawn last, and
        presses."""
        self.call('input-send-event', events=[
            {'type': 'abs', 'data': {'axis': axis, 'value': round(at * 0x7FFF / (size - 1))}}
            for axis, at, size in (('x', x, self.width), ('y', y, self.height))
        ])
        for down in True, False:
            time.sleep(0.2)
            self.call('input-send-event', events=[
                {'type': 'btn', 'data': {'button': 'left', 'down': down}}])

    def press(self, *keys):
        """Presses [keys] together, by QEMU's names for them."""
        self.call('send-key', keys=[{'type': 'qcode', 'data': key} for key in keys])

    def went_off(self, seconds):
        """Whether its Windows shut it down within [seconds]."""
        try:
            self.process.wait(seconds)
            return True
        except subprocess.TimeoutExpired:
            return False

    def off(self):
        """Off, as by its switch, where it isn't."""
        if self.on:
            self.process.kill()
            self.process.wait()
        self.wire.close()
        self.log.close()


Ask = collections.namedtuple('Ask', 'number words')


class Inside:
    """What runs in its Windows for the look: inside.ps1, once as each one
    signed in and once as Windows itself, `system`. Each asks here what to
    do, runs it, and says what came of it.

    A start of either is one of its own, by the name it gives itself: what's
    asked after a restart never goes to one from before it."""

    def __init__(self):
        self.changed = threading.Condition()
        self.starts = {}
        self.gone = set()
        self.asks = {}
        self.answers = {}
        self.number = 0
        inside = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = 'HTTP/1.1'

            def do_GET(self):
                self._answer(inside._next(**self._named()))

            def do_POST(self):
                said = self.rfile.read(int(self.headers.get('Content-Length', 0)))
                inside._said(said.decode('utf-8', 'replace'), **self._named())
                self._answer(None)

            def _named(self):
                return dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(self.path).query))

            def _answer(self, ask):
                body = ask.words.encode() if ask else b''
                try:
                    self.send_response(200 if ask else 204)
                    if ask:
                        self.send_header('Number', str(ask.number))
                    self.send_header('Content-Length', str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                except OSError:
                    self.close_connection = True

            def log_message(self, *_):
                pass

        class Server(http.server.ThreadingHTTPServer):
            daemon_threads = True

            def handle_error(self, request, client_address):
                pass

        # The machine reaches the runner's own 127.0.0.1 at 10.0.2.2, and
        # nobody else reaches it there.
        server = Server(('127.0.0.1', 0), Handler)
        self.port = server.server_address[1]
        threading.Thread(target=server.serve_forever, daemon=True).start()

    def _next(self, who, start, **_):
        with self.changed:
            if start not in self.gone and self.starts.get(who) != start:
                self.starts[who] = start
                self.asks.pop(who, None)
                self.changed.notify_all()
            self.changed.wait_for(
                lambda: who in self.asks or self.starts.get(who) != start, timeout=20)
            return self.asks.pop(who, None) if self.starts.get(who) == start else None

    def _said(self, words, number, did, **_):
        with self.changed:
            self.answers[int(number)] = (did == 'said', words.strip())
            self.changed.notify_all()

    def goes(self):
        """Those there now go with their Windows, as it restarts or was
        switched off: only a start past them is there again."""
        with self.changed:
            self.gone.update(self.starts.values())
            self.starts.clear()
            self.asks.clear()
            self.changed.notify_all()

    def comes(self, who, seconds):
        """Waits until [who] is there."""
        with self.changed:
            came = self.changed.wait_for(lambda: who in self.starts, timeout=seconds)
        if not came:
            raise Failed(f'nobody answers there as {who}, after {seconds} s')

    def ask(self, words, who, seconds=60):
        """What [words], PowerShell, says there, run as [who]."""
        with self.changed:
            self.number += 1
            number = self.number
            self.asks[who] = Ask(number, words)
            self.changed.notify_all()
            came = self.changed.wait_for(lambda: number in self.answers, timeout=seconds)
            if not came:
                if self.asks.get(who, Ask(None, None)).number == number:
                    del self.asks[who]
                raise Failed(f'no answer in {seconds} s, as {who}, to: {words.strip().splitlines()[0]}')
            well, said = self.answers.pop(number)
        if not well:
            raise Failed(f'{said} (as {who}: {words.strip().splitlines()[0]})')
        return said
