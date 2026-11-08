#!/usr/bin/env python3
"""Runs a coordinator's members in hc terminals of this worktree, with mail files.

Usage:
  team.py start <role> <agent> <first message>
  team.py send [--fyi] <role> <message>
  team.py mail <role>
  team.py await [minutes, default 30]
  team.py status
  team.py rest <role>
  team.py land <role> <patch> <commit message> [--tests <role> <patch>] [--reviewed <sha256>]
               [--with <role> <patch> [--tests <role> <patch>] [--reviewed <sha256>]]...
  team.py stop <role>

Agents: opus-max, opus-xhigh, astra and terra (AGENTS below).

`start` launches the agent in an hc terminal named after the role, through a
login shell (hc's own PATH lacks ~/.local/bin), with the first message in its
argv, so nothing is typed into a booting agent. The terminal is a child of the
coordinator's, outlives it, and joins the coordinator's herdr space.

`send` types one line into a member with `hc send`. It refuses a blocked member,
whose screen needs reading first, and a working Codex member, which may not take
a line mid-turn. With `--fyi` the line asks for no work, so a turn that ends
without mail after it is no stall.

`mail` is the member's: it checks `.fidelity/mail/<role>.md` and sends its text
to the coordinator with `hc send`. The file stays whether or not the send gets
through, and `await` finds it either way.

`await` waits through `hc wait --children any` until a member needs the
coordinator. It exits 0 on new mail, printing it; 2 when a member's terminal is
gone or in error; 3 at the timeout, with each member's state; 5 when a member is
blocked; 6 when a member's turn ended without mail; 7 when a message reached the
coordinator while it worked. Run it as a background call, so that its exit wakes
the coordinator.

`land` stages exactly a member's unit patch, commits and pushes it, then sends
the member `committed <unit> as <sha>`. `--tests` takes the unit's tests from a
second member's patch, in place of the first patch's, and that member gets the
line too. `--with` adds another member's unit to the same commit, for units
that pass their gate only together, such as a server unit that adds a kind and
the app unit that reads it; `--tests` and `--reviewed` belong to the unit named
before them. It refuses a patch written after its member's last mail, a patch
whose sha256 does not start with its `--reviewed`, a test patch that changes
anything but tests, and an index that already holds staged changes.

`rest` sends `/compact` to a member that isn't working. `stop` kills and removes
a member's terminal once its role is done for the branch.
"""

import hashlib
import json
import os
import subprocess
import sys
import time
from pathlib import Path

CODEX = ['codex', '--no-daemon', '-c', 'check_for_update_on_startup=false']
AGENTS = {
    'opus-max': ['claude', '--model', 'opus', '--effort', 'max', '--permission-mode', 'auto'],
    'opus-xhigh': ['claude', '--model', 'opus', '--effort', 'xhigh', '--permission-mode', 'auto'],
    'astra': CODEX + ['-m', 'gpt-6-astra', '-c', 'model_reasoning_effort=xhigh'],
    'terra': CODEX + ['-m', 'gpt-6.1-terra', '-c', 'model_reasoning_effort=xhigh'],
}
MAIL_FIRST = ('done:', 'question:', 'blocked:')
MAIL_MAX_LINES = 11


def root():
    top = subprocess.run(['git', 'rev-parse', '--show-toplevel'], capture_output=True, text=True)
    if top.returncode:
        fail('run team.py inside the worktree')
    return Path(top.stdout.strip())


ROOT = root()
FIDELITY = ROOT / '.fidelity'
MAIL = FIDELITY / 'mail'
ROSTER = FIDELITY / 'team.json'


def fail(message, code=1):
    print(f'team: {message}', file=sys.stderr)
    sys.exit(code)


def load():
    if ROSTER.exists():
        return json.loads(ROSTER.read_text())
    return {'coordinator': None, 'members': {}}


def save(roster):
    FIDELITY.mkdir(parents=True, exist_ok=True)
    temporary = ROSTER.with_suffix('.tmp')
    temporary.write_text(json.dumps(roster, indent=2) + '\n')
    temporary.replace(ROSTER)


def member(roster, role):
    found = roster['members'].get(role)
    if not found:
        fail(f'no member {role}; the team is {", ".join(roster["members"]) or "empty"}')
    return found


def hc(*args, check=True):
    result = subprocess.run(['hc', *args], capture_output=True, text=True)
    if check and result.returncode:
        fail(f'hc {args[0]} failed: {(result.stderr or result.stdout).strip()}')
    return result


def terminal(address):
    """The terminal's record, or None once it is gone."""
    result = hc('get', address, '--json', check=False)
    if result.returncode:
        return None
    return json.loads(result.stdout)


def status_of(record):
    status = (record or {}).get('status') or {}
    return status.get('state'), status.get('msg')


def mail_path(role):
    return MAIL / f'{role}.md'


def mail_time(role):
    path = mail_path(role)
    return path.stat().st_mtime if path.exists() else 0.0


def start(role, agent, message):
    if agent not in AGENTS:
        fail(f'unknown agent {agent}; use one of {", ".join(AGENTS)}')
    coordinator = os.environ.get('HC_TERMINAL_ID')
    if not coordinator:
        fail('start members from the coordinator\'s own hc terminal, so they report to it')
    roster = load()
    if role in roster['members'] and terminal(roster['members'][role]['address']):
        fail(f'{role} is already running as {roster["members"][role]["address"]}')

    command = list(AGENTS[agent])
    if command[0] == 'claude':
        command += ['-n', role]
    labels = [f'team.role={role}']
    space = ((terminal(coordinator) or {}).get('labels') or {}).get('herdr.space')
    if space:
        labels.append(f'herdr.space={space}')
    argv = ['run', '--bg', '--json', '--name', role, '--cwd', str(ROOT), '--outlive-parent']
    for label in labels:
        argv += ['--label', label]
    argv += ['/bin/bash', '-lic', 'exec "$0" "$@"', *command, message]
    launched = json.loads(hc(*argv).stdout)

    name_tab(launched['address'], role)
    roster['coordinator'] = coordinator
    roster['members'][role] = {
        'address': launched['address'],
        'agent': agent,
        'line': time.time(),
        'turn': launched.get('turn', 0),
        'seen': mail_time(role),
    }
    save(roster)
    MAIL.mkdir(parents=True, exist_ok=True)
    print(f'{role} started as {launched["address"]} ({agent})')


def herdr_app():
    """The herdr app's CLI, when the owner runs it: on PATH, or Windows' install seen from WSL."""
    import glob
    import shutil
    found = shutil.which('kestrel-app')
    if found:
        return found
    installs = glob.glob('/mnt/c/Users/*/AppData/Local/Programs/kestrel-app/kestrel-app.exe')
    return installs[0] if installs else None


def name_tab(address, role):
    """Names the herdr tab that shows the member after its role. Best effort: herdr may be closed."""
    app = herdr_app()
    if not app:
        return
    for _ in range(10):
        listed = subprocess.run([app, 'ls'], capture_output=True, text=True)
        try:
            spaces = json.loads(listed.stdout.replace('\r', '')).get('spaces', [])
        except json.JSONDecodeError:
            return
        for space in spaces:
            for tab in space.get('tabs', []):
                if any(t.get('terminal', '').endswith('/' + address) for t in tab.get('terminals', [])):
                    subprocess.run([app, 'do', 'tab.rename', '--id', tab['id'], '--name', role], capture_output=True)
                    return
        time.sleep(0.5)


def send(role, message, fyi=False):
    roster = load()
    found = member(roster, role)
    record = terminal(found['address'])
    if not record or record.get('state') != 'live':
        fail(f'{role} ({found["address"]}) is gone; start it again with its last mail and task file', 2)
    state, _ = status_of(record)
    if state == 'blocked':
        fail(f'{role} is blocked: read its screen with `hc read --lines 0 {found["address"]}` first', 5)
    if state == 'working' and AGENTS[found['agent']][0] == 'codex':
        fail(f'{role} is working, and Codex may not take a line mid-turn: wait for its turn to end')
    sent = json.loads(hc('send', found['address'], message, '--json').stdout)
    found['line'] = time.time()
    found['turn'] = sent.get('turn', record.get('turn', 0))
    found['seen'] = max(found.get('seen', 0.0), mail_time(role))
    found['fyi'] = fyi
    save(roster)
    note = ', mid-turn: it reads it at its next step' if state == 'working' else ''
    print(f'sent to {role}{note}')


def mail(role):
    path = mail_path(role)
    if not path.exists():
        fail(f'write {path.relative_to(ROOT)} first')
    text = path.read_text().strip()
    lines = text.splitlines()
    if not lines or not lines[0].startswith(MAIL_FIRST):
        fail(f'the first line starts with {", ".join(MAIL_FIRST)}')
    if len(lines) > MAIL_MAX_LINES:
        fail(f'keep the mail to {MAIL_MAX_LINES - 1} lines after the first')
    roster = load()
    coordinator = roster.get('coordinator')
    if not coordinator:
        print('no coordinator on the roster; your mail stays in the file')
        return
    result = hc('send', coordinator, f'{role} mail ({path.relative_to(ROOT)}):\n{text}', check=False)
    if result.returncode:
        print(f'the coordinator did not take it ({(result.stderr or result.stdout).strip()}); '
              'your mail stays in the file, where its watch finds it')
        return
    print('mailed; end your turn now')


def news(roster):
    """The first member that needs the coordinator, as (exit code, text), or None."""
    for role, found in roster['members'].items():
        record = terminal(found['address'])
        if not record or record.get('state') != 'live':
            return 2, f'{role}: {found["address"]} is gone'
        state, message = status_of(record)
        arrived = mail_time(role)
        if arrived > found.get('seen', 0.0) and arrived >= found.get('line', 0.0) - 1:
            found['seen'] = arrived
            save(roster)
            return 0, f'{role} mail:\n{mail_path(role).read_text().strip()}'
        if state == 'blocked':
            return 5, f'{role} is blocked ({message or "no message"}): read `hc read --lines 0 {found["address"]}`'
        if state == 'error':
            return 2, f'{role} reports an error ({message or "no message"}): read its screen'
        if state in ('done', 'idle') and record.get('turn', 0) > found.get('turn', 0) \
                and arrived < found.get('line', 0.0) and not found.get('fyi'):
            found['turn'] = record.get('turn', 0)
            save(roster)
            return 6, f'{role} ended a turn without mail: read `hc read --lines 40 {found["address"]}`'
    return None


def await_mail(minutes):
    deadline = time.time() + minutes * 60
    here = os.environ.get('HC_TERMINAL_ID')
    roster = load()
    if here and roster.get('coordinator') != here:
        # The coordinator moved to another terminal, such as a chat of the
        # app's: the members' mail lines reach it there from now on.
        roster['coordinator'] = here
        save(roster)
    while True:
        roster = load()
        if not roster['members']:
            fail('the team is empty', 3)
        found = news(roster)
        if found:
            print(found[1])
            return found[0]
        left = deadline - time.time()
        if left <= 0:
            status()
            return 3
        began = time.time()
        result = hc('wait', '--children', 'any', '--json', '--timeout', str(int(min(left, 300)) + 1),
                    check=False)
        try:
            waited = json.loads(result.stdout or '{}')
        except json.JSONDecodeError:
            waited = {}
        if waited.get('reason') == 'message':
            found = news(load())
            if found:
                print(found[1])
                return found[0]
            print(f'a message reached you from {waited.get("from") or "someone"}')
            return 7
        if time.time() - began < 1:
            time.sleep(5)  # hc had nothing to wait on; don't spin


def status():
    roster = load()
    for role, found in roster['members'].items():
        record = terminal(found['address'])
        if not record or record.get('state') != 'live':
            print(f'{role}: {found["address"]} gone')
            continue
        state, message = status_of(record)
        unread = mail_time(role) > found.get('seen', 0.0)
        line = time.strftime('%H:%M', time.localtime(found.get('line', 0)))
        print(f'{role}: {found["address"]} {found["agent"]}, {state or "no status"}'
              f'{": " + message if message else ""}; your last line {line}{", unread mail" if unread else ""}')


def rest(role):
    roster = load()
    found = member(roster, role)
    state, _ = status_of(terminal(found['address']))
    if state in ('working', 'blocked'):
        fail(f'{role} is {state}; rest it once its turn ends')
    # Typed key by key: a send from an agent's terminal reaches the member as a
    # message, which Claude Code doesn't run as a command.
    hc('keys', found['address'], *'/compact')
    time.sleep(1)
    hc('keys', found['address'], 'enter')
    found['line'] = time.time()
    save(roster)
    print(f'{role} compacts now; name its role file and task file in your next line to it')


def stop(role):
    roster = load()
    found = member(roster, role)
    if terminal(found['address']):
        hc('kill', found['address'], check=False)
        hc('rm', found['address'], check=False)
    del roster['members'][role]
    save(roster)
    print(f'{role} stopped')


def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, text=True)


def touched(patch):
    """The paths a patch changes, both sides of a rename included."""
    path = Path(patch).resolve()
    listed = git('apply', '--numstat', '-z', str(path))
    if listed.returncode:
        fail(f'{patch} is no patch git can read: {listed.stderr.strip()}')
    renamed = [line.removeprefix('rename from ') for line in path.read_text(errors='replace').splitlines()
               if line.startswith('rename from ')]
    return [entry.split('\t')[2] for entry in listed.stdout.split('\0') if entry] + renamed


def is_test(name):
    parts = Path(name).parts
    return 'test' in parts or 'integration_test' in parts or name.endswith('_test.dart')


def land(units, message):
    """Commits exactly the members' gated units as one commit, pushes it and
    tells the members.

    Each unit is a member's patch. Several land as one commit when none passes
    its gate alone, such as a server unit that adds a kind and the app unit that
    reads it. Each patch must be the one its member reported: a patch written
    after its member's last mail was changed after the gate. With `reviewed`, a
    unit's sha256 must start with the hash its review passed. With `tests`, the
    commit takes every test file of that unit from a second member's patch,
    which may hold nothing else, and none from the unit's own. Nothing is sent
    when a step fails.
    """
    roster = load()
    # Who gets the line: each unit's author goes on to its next unit, and each
    # tests' author has nothing to do.
    recipients = []
    for unit in units:
        recipients.append((unit['role'], unit['patch'], False))
        if unit.get('tests'):
            recipients.append((*unit['tests'], True))
    addresses = [member(roster, author)['address'] for author, _, _ in recipients]
    for author, reported, _ in recipients:
        path = Path(reported)
        if not path.is_file():
            fail(f'no patch at {reported}')
        if not mail_path(author).exists() or path.stat().st_mtime > mail_time(author):
            fail(f'{reported} changed after {author}\'s last mail; land only the patch it reported')
    plans = []
    for unit in units:
        patch, reviewed, tests = unit['patch'], unit.get('reviewed'), unit.get('tests')
        path = Path(patch).resolve()
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if reviewed is None:
            print(f'{patch}: sha256 {digest[:16]}, not checked against a review')
        elif len(reviewed) < 8 or not digest.startswith(reviewed.lower()):
            fail(f'{patch} has sha256 {digest[:16]}, not the reviewed {reviewed}; land what passed, or check the '
                 'change since the review yourself and land without --reviewed')
        replaced = []
        if tests:
            outside = [name for name in touched(tests[1]) if not is_test(name)]
            if outside:
                fail(f'{tests[1]} changes more than tests: {", ".join(outside)}')
            replaced = [name for name in touched(patch) if is_test(name)]
        plans.append((patch, path, tests, replaced))
    if git('diff', '--cached', '--quiet').returncode:
        fail('the index holds staged changes; land stages only the units, so commit or unstage them first')

    for patch, path, tests, replaced in plans:
        applied = git('apply', '--cached', *(f'--exclude={name}' for name in replaced), str(path))
        if applied.returncode:
            git('reset', '--quiet')
            fail(f'{patch} does not apply to HEAD, and the index is unstaged again: {applied.stderr.strip()}')
        if tests:
            applied = git('apply', '--cached', str(Path(tests[1]).resolve()))
            if applied.returncode:
                git('reset', '--quiet')
                fail(f'{tests[1]} does not apply to HEAD, and the index is unstaged again: {applied.stderr.strip()}')
            print(f'{tests[1]}: the unit\'s tests, in place of the {len(replaced)} test files in {patch}')
    committed = git('commit', '--quiet', '--message', message)
    if committed.returncode:
        git('reset', '--quiet')
        fail(f'the commit failed and the index is unstaged again: {(committed.stderr or committed.stdout).strip()}')
    sha = git('rev-parse', '--short', 'HEAD').stdout.strip()
    print(git('show', '--stat', '--format=%h %s (parent %p)', 'HEAD').stdout.rstrip(), flush=True)
    names = ' and '.join(Path(unit['patch']).stem.upper() for unit in units)

    pushed = git('push', '--quiet')
    if pushed.returncode:
        reason = '\n'.join(line for line in pushed.stderr.splitlines() if not line.startswith('hint:'))
        fail(f'{sha} is committed but the push failed: {reason.strip()}\n'
             f'push it, then send {" and ".join(author for author, _, _ in recipients)} '
             f'"committed {names} as {sha}"')

    undelivered = 0
    for (author, _, fyi), address in zip(recipients, addresses):
        result = hc('send', address, f'committed {names} as {sha}', check=False)
        if result.returncode:
            print(f'{author} did not take the line: {(result.stderr or result.stdout).strip()}', file=sys.stderr)
            undelivered += 1
            continue
        found = roster['members'][author]
        found['line'] = time.time()
        found['seen'] = max(found.get('seen', 0.0), mail_time(author))
        found['fyi'] = fyi
    save(roster)
    if undelivered:
        sys.exit(1)


def land_units(role, patch, options):
    """The units a land names: its first, then one per `--with`. `--reviewed`
    and `--tests` belong to the unit named before them."""
    units = [{'role': role, 'patch': patch}]
    while options:
        match options:
            case ['--reviewed', reviewed, *options]:
                units[-1]['reviewed'] = reviewed
            case ['--tests', author, tests, *options]:
                units[-1]['tests'] = (author, tests)
            case ['--with', author, unit, *options]:
                units.append({'role': author, 'patch': unit})
            case _:
                print(__doc__, file=sys.stderr)
                sys.exit(64)
    return units


def main(args):
    match args:
        case ['start', role, agent, message]:
            start(role, agent, message)
        case ['send', '--fyi', role, message]:
            send(role, message, fyi=True)
        case ['send', role, message]:
            send(role, message)
        case ['mail', role]:
            mail(role)
        case ['await']:
            sys.exit(await_mail(30))
        case ['await', minutes]:
            sys.exit(await_mail(int(minutes)))
        case ['status']:
            status()
        case ['rest', role]:
            rest(role)
        case ['land', role, patch, message, *options]:
            land(land_units(role, patch, options), message)
        case ['stop', role]:
            stop(role)
        case _:
            print(__doc__, file=sys.stderr)
            sys.exit(64)


if __name__ == '__main__':
    main(sys.argv[1:])
