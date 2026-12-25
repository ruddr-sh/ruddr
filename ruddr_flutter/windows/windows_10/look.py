#!/usr/bin/env python3
"""Goes through the restart that putting WSL in needs on a Windows 10, in a
virtual machine of its own, for first_look_restart.sh, which fetches what it's
made from and says what it draws.

    look.py <folder> <work> <update>…

<work> holds windows.iso and the updates, by their names there, in the order
they go in. The Windows is on its own disk there, and goes with the runner."""
import json
import os
import pathlib
import secrets
import shutil
import subprocess
import sys
import threading
import time
import traceback

from machine import Failed, Inside, Machine, until

HERE = pathlib.Path(__file__).resolve().parent
OUT = pathlib.Path(sys.argv[1])
WORK = pathlib.Path(sys.argv[2])
UPDATES = sys.argv[3:]

# GitHub ends the job at 330 minutes, its setup's among them, and what was
# drawn by then is to be kept.
ENDS = 290 * 60


class Report:
    """report.md, in the words of the looks beside this one (look.ps1)."""

    def __init__(self):
        self.failed = 0
        self.file = OUT / 'report.md'
        self.file.write_text("# Ruddr's first start on a Windows 10, through its restart\n")

    def _add(self, line):
        with self.file.open('a') as file:
            file.write(line + '\n')
        print(line, flush=True)

    def part(self, says):
        self._add(f'\n## {says}, from {time.strftime("%H:%M:%S")}\n')

    def note(self, mark, line):
        self._add(f'- **{mark}** {line}')

    def held(self, line, holds):
        """Says whether [line] holds, as [holds] answers."""
        why = ''
        try:
            well = bool(holds())
        except Failed as failed:
            well, why = False, f' ({failed})'
        if not well:
            self.failed += 1
        self.note('held' if well else 'failed', line + why)
        return well


def find(moment, words, whole=False):
    """The smallest thing of [moment]'s that says [words], or that says them
    alone, where [whole]."""
    says = [
        each for each in moment['shown']
        if (each['name'].strip() == words if whole else words in each['name'])
    ]
    return min(says, key=lambda each: each['width'] * each['height'], default=None)


class Pc:
    """The PC as its person has it: its screen, their mouse and keys, and what
    Ruddr's window says."""

    def __init__(self, inside, report):
        self.inside = inside
        self.report = report
        self.machine = None
        self.film = OUT / 'film'
        self.film.mkdir()
        self.begin('setup')
        threading.Thread(target=self._film, daemon=True).start()

    def _film(self):
        """The screen every 10 s, where it changed: the restarts too, when
        nothing inside answers."""
        last = None
        while True:
            time.sleep(10)
            machine = self.machine
            if machine is None or not machine.on:
                continue
            try:
                machine.draw(WORK / 'now.png')
                now = (WORK / 'now.png').read_bytes()
                if now != last:
                    (self.film / f'{time.strftime("%H%M%S")}.png').write_bytes(now)
                last = now
            except (Failed, OSError):
                continue

    def begin(self, part):
        self.part = part
        self.drawn = 0
        self.way = []
        self.over = []

    def turn_on(self, disk, discs=(), virtualization=False, seconds=900):
        """On, until its person signed in."""
        self.inside.goes()
        self.machine = Machine(WORK, disk, discs, virtualization)
        self.signs_in(seconds)

    def signs_in(self, seconds):
        self.inside.comes('person', seconds)
        self.inside.comes('system', 300)

    def opens(self):
        """Whether Ruddr's window comes, opened as from Start."""
        return self.person('Open-Ruddr', 120) == 'True'

    def turn_off(self):
        """Off as by its switch, or by Windows where it answers."""
        try:
            self.inside.ask('shutdown.exe /s /t 0', 'system', 30)
        except Failed:
            pass
        if not self.machine.went_off(600):
            self.report.note('note', "Windows didn't shut down in 10 minutes, and the PC was switched off.")
        self.machine.off()

    def person(self, words, seconds=60):
        return self.inside.ask(words, 'person', seconds)

    def windows(self, words, seconds=120):
        return self.inside.ask(words, 'system', seconds)

    def moment(self):
        return json.loads(self.person('Get-Moment', 120))

    def save(self, what, moment=None):
        """Draws the screen, and writes what Ruddr's window says then."""
        self.drawn += 1
        name = f'{self.part}-{self.drawn}-{what}'
        self.machine.draw(OUT / f'{name}.png')
        said = [each['name'].replace('\n', ' ') for each in (moment or {'shown': []})['shown']]
        with (OUT / 'shown.txt').open('a') as file:
            file.write(f'== {name}, {time.strftime("%H:%M:%S")}\n' + '\n'.join(said) + '\n\n')

    def look(self):
        """What Ruddr's window says now, drawn where it's at another stop, or
        another window came over it."""
        moment = self.moment()
        stop = moment['stop']
        if stop and (not self.way or self.way[-1] != stop):
            self.way.append(stop)
            self.save(stop, moment)
        for each in moment['over']:
            if each not in self.over:
                self.over.append(each)
                self.save('over', moment)
        return moment

    def comes_to(self, *stops, seconds):
        """Follows Ruddr's window until it's at one of [stops], and says which.
        One that says something couldn't be done, or that never comes there,
        is drawn."""
        ends = time.monotonic() + seconds
        while True:
            moment = self.look()
            if moment['stop'] in stops:
                return moment['stop']
            wrong = next((each['name'] for each in moment['shown'] if "couldn't" in each['name']), None)
            if wrong:
                self.save('failed', moment)
                raise Failed(f'it says: {wrong}')
            if time.monotonic() > ends:
                self.save('not-there', moment)
                raise Failed(f"not at {' or '.join(stops)} in {seconds} s, by {', '.join(self.way) or 'none'}")
            time.sleep(1)

    def click(self, words, whole=False):
        """Clicks what says [words] in Ruddr's window, whether or not it's
        there in 20 s."""
        there = until(20, lambda: find(self.moment(), words, whole))
        if not there:
            return False
        self.machine.draw(WORK / 'clicked.png')
        self.machine.click(there['x'] + there['width'] / 2, there['y'] + there['height'] / 2)
        return True

    def prompt(self):
        return self.windows('Test-Prompt') == 'True'

    def restarts(self, does):
        """Whether [does] restarts the PC."""
        resets = len(self.machine.resets)
        if does() is False or not until(300, lambda: len(self.machine.resets) > resets):
            self.save('no-restart')
            return False
        self.inside.goes()
        return True


def make_disc(port):
    """The look's own disc: the setup's answers, what runs inside, Ruddr's
    package, and the updates."""
    root = WORK / 'disc'
    look = root / 'look'
    look.mkdir(parents=True)
    answers = (HERE / 'autounattend.xml').read_text()
    # A password no one is told.
    (root / 'autounattend.xml').write_text(answers.replace('@PASSWORD@', f'Aa1{secrets.token_hex(12)}'))
    for name in 'start.cmd', 'ready.cmd':
        (look / name).write_text((HERE / name).read_text(), newline='\r\n')
    shutil.copy(HERE / 'inside.ps1', look)
    shutil.copy(HERE.parent / 'look.ps1', look)
    for name in 'Ruddr.msix', 'Ruddr.cer':
        shutil.copy(OUT / name, look)
    (look / 'where.txt').write_text(f'http://10.0.2.2:{port}\n')
    (root / 'updates').mkdir()
    for name in UPDATES:
        (root / 'updates' / name).hardlink_to(WORK / name)
    disc = WORK / 'look.iso'
    subprocess.run(
        ['xorriso', '-as', 'mkisofs', '-quiet', '-iso-level', '3', '-J', '-joliet-long',
         '-V', 'RUDDRLOOK', '-o', disc, root], check=True)
    return disc


def make_disk(name, over=None):
    """An empty disk, or one that starts as [over] is and leaves it so."""
    disk = WORK / name
    told = ['-b', str(over), '-F', 'qcow2', str(disk)] if over else [str(disk), '64G']
    subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', *told], check=True)
    return disk


def can_nest():
    """Whether the runner lets a machine on it have machines of its own."""
    for kind in 'kvm_amd', 'kvm_intel':
        told = pathlib.Path(f'/sys/module/{kind}/parameters/nested')
        if told.exists():
            return told.read_text().strip() in ('1', 'Y')
    return False


def windows_goes_in(disk):
    PC.begin('setup')
    REPORT.part('Windows 10 goes in')
    PC.turn_on(disk, [WORK / 'windows.iso', make_disc(INSIDE.port)], seconds=60 * 60)
    REPORT.note('held', 'Windows 10 is in, and harbor signed in, by itself.')
    REPORT.note('note', f"It's {PC.windows('Get-Pc')}.")
    # Windows' own offers to a new person would stand over Ruddr.
    PC.person(r'''
$keys = @{
  UserProfileEngagement  = 'ScoobeSystemSettingEnabled'
  ContentDeliveryManager = 'SubscribedContent-310093Enabled'
}
foreach ($key in $keys.Keys) {
  $path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\$key"
  if (-not (Test-Path $path)) { New-Item $path | Out-Null }
  Set-ItemProperty $path $keys[$key] 0 -Type DWord
}''')
    PC.windows(r'Add-Trust C:\look\Ruddr.cer')
    PC.person(r'Install-Ruddr C:\look\Ruddr.msix', 300)
    REPORT.note('note', f"Ruddr is the build of {PC.person('Get-Content (Join-Path $installed.InstallLocation ruddr.build)')}.")


def is_too_old():
    """A Windows 10 as it came, before the update that has it put WSL in."""
    PC.begin('old')
    REPORT.part('A Windows 10 from before November 2022')
    if not REPORT.held('Ruddr says Update Windows first, with nothing to press.', lambda: (
            PC.opens() and PC.comes_to('old-windows', seconds=60)
            and not find(PC.moment(), 'Install WSL'))):
        return
    REPORT.held("Its Windows Update opens Windows' own page of it.", lambda: (
        PC.click('Windows Update') and until(30, lambda: 'Settings' in PC.person('Get-Windows'))))
    time.sleep(5)
    PC.save('windows-update')


def is_updated():
    """Has the updates in, as Windows Update would, and Ruddr go on."""
    PC.begin('updated')
    REPORT.part('Windows 10 brought up to date')
    for name in UPDATES:
        began = time.monotonic()
        code = PC.windows(f"Install-Update '{name}'", 90 * 60)
        REPORT.note('note', f'{name} went in with {code}, in {(time.monotonic() - began) / 60:.0f} minutes.')
    if not PC.restarts(lambda: PC.person('shutdown.exe /r /t 2')):
        raise Failed("Windows didn't restart, for its updates")
    PC.signs_in(3600)
    REPORT.note('note', f"It's {PC.windows('Get-Pc')}.")
    if not REPORT.held('Opened again, Ruddr goes on from there, with Install WSL.', lambda: (
            PC.opens() and PC.comes_to('needs-wsl', seconds=120)
            and find(PC.moment(), 'Install WSL'))):
        raise Failed('Ruddr has no Install WSL to go on by')
    PC.turn_off()
    # The room they took is the next disks'.
    for disc in 'windows.iso', 'look.iso':
        (WORK / disc).unlink()


def install_wsl():
    """From Install WSL and Windows' own prompt to Restart your PC."""
    REPORT.held('Ruddr opens on what it needs, with Install WSL.', lambda: (
        PC.opens() and PC.comes_to('needs-wsl', seconds=120)))

    def asks():
        return PC.click('Install WSL') and until(60, PC.prompt)

    if REPORT.held("Install WSL brings Windows' own prompt.", asks):
        time.sleep(3)
        PC.save('windows-asks')

        def yes():
            for _ in range(3):
                PC.machine.press('alt', 'y')
                if until(10, lambda: not PC.prompt()):
                    return True
            return False

        if not REPORT.held('It takes a Yes from the keys at once, with no click on it first.', yes):
            PC.save('not-answered')
            # The rest is still to be seen: the next press is given with no
            # prompt.
            PC.windows("Set-Prompts 0 0; & $end")
            PC.comes_to('needs-wsl', seconds=60)
            PC.click('Install WSL')
    came = REPORT.held('Ruddr says Installing WSL, then Restart your PC.', lambda: (
        PC.comes_to('restart', 'which-agent', seconds=1200) == 'restart' and 'installing' in PC.way))
    REPORT.note('note', f"It went by {', '.join(PC.way)}. Now it's {PC.windows('Get-Pc')}; {PC.person('Get-WslKept')}.")
    others = [each for each in PC.over if not each.startswith('consent,')]
    REPORT.held("No window came over Ruddr's.", lambda: not others)
    if others:
        REPORT.note('note', f"Over it: {'; '.join(others)}.")
    return came


# Where Ruddr can end after the restart, by itself.
ENDS_AT = 'which-agent', 'cannot-run-it', 'restart', 'needs-wsl'


def went_on(wanted):
    """Follows Ruddr after the restart, to where it stays, and says what the
    PC has then."""
    PC.way = []
    PC.over = []

    def goes():
        stop = PC.comes_to(*ENDS_AT, seconds=1800)
        if stop in ('restart', 'needs-wsl') and stop != wanted:
            # A stop on its way to another isn't where it ends.
            until(60, lambda: PC.look()['stop'] != stop)
            stop = PC.comes_to(*ENDS_AT, seconds=1800)
        return stop == wanted

    says = {
        'which-agent': 'It goes on by itself to which agent you use.',
        'cannot-run-it': "It says that this PC can't run WSL yet, as its virtualization is off.",
    }[wanted]
    well = REPORT.held(says, goes)
    REPORT.note('note', f"It went by {', '.join(PC.way) or 'no stop'}. Now it's {PC.windows('Get-Pc')}; {PC.person('Get-WslKept')}.")
    if PC.over:
        REPORT.note('note', f"Over it: {'; '.join(PC.over)}.")
    status = PC.person('cmd.exe /c "wsl.exe --status 2>&1 & wsl.exe --version 2>&1"')
    (OUT / f'{PC.part}-wsl.txt').write_text(status + '\n')
    return well


def restarted_by_ruddr(base, nests):
    """The restart by Ruddr's own button, and Ruddr open again after it."""
    PC.begin('button')
    REPORT.part(f"Restarted by Ruddr's button, with virtualization {'on' if nests else 'off'}")
    disk = make_disk('button.qcow2', base)
    PC.turn_on(disk, virtualization=nests)
    if not install_wsl():
        return False
    if not REPORT.held("Ruddr's Restart restarts the PC.", lambda: (
            PC.restarts(lambda: PC.click('Restart', whole=True)))):
        return False
    works = nests
    try:
        PC.signs_in(900)
    except Failed as failed:
        if not nests:
            raise
        # Windows' own hypervisor, which starts under it from now on, may not
        # go in a machine that's this deep.
        PC.save('never-back')
        REPORT.note('note', f'With virtualization, Windows never came back ({failed}): '
                            'the PC is switched off, and on again without it.')
        works = False
        PC.machine.off()
        PC.turn_on(disk, virtualization=False)
    signed_in = time.monotonic()
    REPORT.held('Ruddr opens again by itself.', lambda: until(240, lambda: PC.moment()['window']))
    REPORT.note('note', f'Its window was there {time.monotonic() - signed_in:.0f} s after the sign-in.')
    well = went_on('which-agent' if works else 'cannot-run-it')
    PC.turn_off()
    return works and well


def closed_before(base, works):
    """Ruddr closed at Restart your PC, and the restart their own."""
    PC.begin('closed')
    REPORT.part('Ruddr closed before the restart, with virtualization off')
    disk = make_disk('closed.qcow2', base)
    PC.turn_on(disk, virtualization=False)
    if not install_wsl():
        return
    closes = 'Get-Ruddr | ForEach-Object { $_.CloseMainWindow() } | Out-Null; Wait-Until 20 { -not (Get-Ruddr) }'
    if PC.person(closes) != 'True':
        raise Failed("Ruddr didn't close")
    if not PC.restarts(lambda: PC.person('shutdown.exe /r /t 2')):
        raise Failed("the PC didn't restart")
    PC.signs_in(900)
    seen = set()

    def stays_away():
        # Its start at sign-in waits 3 minutes, then starts WSL with no window.
        ends = time.monotonic() + 260
        while time.monotonic() < ends:
            seen.update(PC.person('Get-Windows').splitlines())
            if PC.moment()['window']:
                return False
            time.sleep(5)
        return True

    REPORT.held('Nobody asked it to, so Ruddr opens no window by itself, for 260 s.', stays_away)
    PC.save('signed-in')
    REPORT.note('note', f"The windows there meanwhile: {'; '.join(sorted(seen)) or 'none'}.")
    said = PC.person("Get-Content (Join-Path $kept 'sign-in-start.log') -Raw -ErrorAction SilentlyContinue")
    REPORT.note('note', f"Its start at sign-in says: {said.replace(chr(13), '').replace(chr(10), ' / ') or 'nothing'}.")
    REPORT.held('Opened by its person, its window comes.', PC.opens)
    went_on('cannot-run-it')
    PC.turn_off()
    if not works:
        return
    PC.begin('turned-on')
    REPORT.part('Its virtualization turned on, as the PC starts')
    PC.turn_on(disk, virtualization=True)
    REPORT.held('Opened by its person, its window comes.', PC.opens)
    went_on('which-agent')
    PC.turn_off()


def main():
    nests = can_nest()
    REPORT.note('note', f"The runner lets a PC on it have virtualization of its own: {nests}.")
    base = make_disk('windows.qcow2')
    windows_goes_in(base)
    is_too_old()
    is_updated()
    # Both parts start from it, and leave it as it is.
    works = False
    try:
        works = restarted_by_ruddr(base, nests)
    except Failed as failed:
        gives_up(failed)
    closed_before(base, works)


def gives_up(failed):
    """Says what stopped a part, and draws what stood there."""
    REPORT.failed += 1
    REPORT.note('failed', f'The part stopped there: {failed}')
    if PC.machine and PC.machine.on:
        try:
            PC.save('stopped')
        except Failed:
            pass
        PC.machine.off()


def over_time():
    REPORT.note('failed', f'It took more than {ENDS // 60} minutes, and was ended there.')
    if PC.machine:
        PC.machine.process.kill()
    os._exit(1)


if __name__ == '__main__':
    INSIDE = Inside()
    REPORT = Report()
    PC = Pc(INSIDE, REPORT)
    late = threading.Timer(ENDS, over_time)
    late.daemon = True
    late.start()
    try:
        main()
    except Failed as failed:
        gives_up(failed)
    except Exception:
        traceback.print_exc()
        gives_up(traceback.format_exc(limit=-2).strip().replace('\n', ' / '))
    finally:
        if PC.machine and PC.machine.on:
            PC.machine.off()
        shutil.copy(WORK / 'qemu.log', OUT / 'qemu.log')
    sys.exit(1 if REPORT.failed else 0)
