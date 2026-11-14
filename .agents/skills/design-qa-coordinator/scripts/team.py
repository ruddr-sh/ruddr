#!/usr/bin/env python3
"""Runs a coordinator's members in hc terminals of this worktree, with mail files.

Usage:
  team.py start <role> <agent> <first message>
  team.py send [--fyi | --unit] <role> <message>
  team.py mail <role>
  team.py await [minutes, default 30]
  team.py status
  team.py rest <role>
  team.py land <role> <patch> <commit message> [--tests <role> <patch>] [--reviewed <sha256>]
               [--with <role> <patch> [--tests <role> <patch>] [--reviewed <sha256>]]...
               [--check <command>] [--keep]
  team.py stop <role>

Agents: opus-max, opus-xhigh, opus-high, astra and terra (AGENTS below).

`start` launches the agent in an hc terminal named after the role, through a
login shell (hc's own PATH lacks ~/.local/bin), with the first message in its
argv, so nothing is typed into a booting agent. The terminal is a child of the
coordinator's, outlives it, and joins the coordinator's herdr space. Claude
members compact at 400k tokens: they carry one unit after another, and every
call reads their whole context again.

`send` types one line into a member with `hc send`. It refuses a blocked member,
whose screen needs reading first, and a working Codex member, which may not take
a line mid-turn. With `--fyi` the line asks for no work, so a member that stays
idle without mail after it is no stall. With `--unit` the line starts a new
unit: an idle Claude member whose context holds over 250k tokens, as one that
began this unit while its last was in review, compacts first, and the line says
so (the owner, 2026-11-11: its re-reading costs less than the context it drops).

`mail` is the member's: it checks `.fidelity/mail/<role>.md` and types its text
into the coordinator with `hc send`. When the send gets through, it notes so in
`.fidelity/mail/<role>.sent`, and `await` leaves that mail alone: the
coordinator already has it. The file stays either way, and when the send fails
`await` delivers it, 30 seconds after it was written.

`await` waits through `hc wait --children any` until a member needs the
coordinator. It exits 0 on mail that `mail` couldn't type into this
coordinator, printing it; 2 when a member's terminal is gone or in error; 3 at
the timeout, with each member's state; 5 when a member is blocked; 6 when a
member stays idle without mail after the coordinator's last line to it: at once
for a Codex member, and after 15 minutes for a Claude one, which ends its turn
to wait on its own runs. A message typed into the coordinator, mail or not, is
already its next input, so the watch goes on. Run it as a background call, so
that its exit wakes the coordinator.

`land` stages exactly a member's unit patch, commits and pushes it, then sends
the member `committed <unit> as <sha>`. `--tests` takes the unit's tests from a
second member's patch, in place of the first patch's, and that member gets the
line too. `--with` adds another member's unit to the same commit, for units
that pass their gate only together, such as a server unit that adds a kind and
the app unit that reads it; `--tests` and `--reviewed` belong to the unit named
before them. It refuses a patch written after its member's last mail, a patch
whose sha256 does not start with its `--reviewed`, a test patch that changes
anything but tests, and an index that already holds staged changes. With
`--check <command>` it first runs the command, through the guard, in a scratch
worktree of HEAD with every unit and its tests applied, and commits only if it
passes; a failure keeps the worktree and the log. After the push it compacts
each unit's Claude author that is idle, as `rest` does, and says so in its
line, since the next unit needs none of the last one's context, and each
reviewed unit's reviewer that is idle, Codex's too, since its next review is of
another unit (a review and its re-check share one, so nothing compacts between
them); `--keep` skips both. Last, it removes the units' review worktrees, `.fidelity/review-<unit>`
and `.fidelity/review-<unit>-<suffix>`, `<unit>` being a patch's stem.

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
    'opus-max': ['claude', '--model', 'opus', '--effort', 'max', '--permission-mode', 'auto', '--autocompact', '400k'],
    'opus-xhigh': ['claude', '--model', 'opus', '--effort', 'xhigh', '--permission-mode', 'auto', '--autocompact', '400k'],
    'opus-high': ['claude', '--model', 'opus', '--effort', 'high', '--permission-mode', 'auto', '--autocompact', '400k'],
    'astra': CODEX + ['-m', 'gpt-6-astra', '-c', 'model_reasoning_effort=xhigh'],
    'terra': CODEX + ['-m', 'gpt-6.1-terra', '-c', 'model_reasoning_effort=xhigh'],
}
MAIL_FIRST = ('done:', 'question:', 'blocked:')
MAIL_MAX_LINES = 11
# A Claude member ends its turn to wait on its own background run and takes it
# up again when the run ends, most often within minutes: its idle is a stall
# only once it lasts. A Codex member's is one at once.
STALL_MINUTES = 15
# Mail this young may still be on its way in through `mail`.
SENDING_SECONDS = 30
SKILL = Path(__file__).resolve().parent.parent
GUARD = SKILL / 'scripts' / 'guarded-test.sh'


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
        return follow(json.loads(ROSTER.read_text()))
    return {'coordinator': None, 'members': {}}


def follow(roster):
    """Each member at its chat's live terminal. The app relaunches a member's
    agent in a new terminal when a change needs it (SPEC §8.6), so the roster
    keeps each member's chat while its terminal lives, and once that terminal
    is gone, follows the chat to its new one, as the mail follows the
    coordinator's."""
    changed = False
    for found in roster.get('members', {}).values():
        address = found.get('address')
        if not address:
            continue
        record = terminal(address)
        if record is not None:
            chat = (record.get('labels') or {}).get('ruddr.chat')
            if chat and found.get('chat') != chat:
                found['chat'] = chat
                changed = True
            continue
        if not found.get('chat'):
            continue
        listed = hc('ls', '--json', '--label', f'ruddr.chat={found["chat"]}', check=False)
        try:
            live = json.loads(listed.stdout or '{}').get('terminals') or []
        except ValueError:
            live = []
        if live and live[0]['address'] != address:
            found['address'] = live[0]['address']
            changed = True
    if changed:
        save(roster)
    return roster


def write(path, text):
    """Replaces a file at once, so a reader never sees half of it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f'{path.name}.{os.getpid()}.tmp')
    temporary.write_text(text)
    temporary.replace(path)


def save(roster):
    write(ROSTER, json.dumps(roster, indent=2) + '\n')


def remember(role, **fields):
    """Sets a member's fields on the roster as it is now, so a line another
    command sent meanwhile isn't lost. A field set to None goes."""
    roster = load()
    found = roster['members'].get(role)
    if found is None:
        return
    for key, value in fields.items():
        if value is None:
            found.pop(key, None)
        else:
            found[key] = value
    save(roster)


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
    """The terminal's record, or None once it is gone or finished: hc keeps a
    finished terminal, as WSL's restart left them all (2026-11-13), and its
    chat goes on in a new one."""
    result = hc('get', address, '--json', check=False)
    if result.returncode:
        return None
    record = json.loads(result.stdout)
    return None if record.get('state') == 'finished' else record


def chat_of(address):
    """The app's chat whose agent runs in the terminal at [address], from its
    labels, or None: the coordinator's mail follows its chat when the app
    relaunches it in a new terminal (SPEC §8.6)."""
    labels = (terminal(address) or {}).get('labels') or {}
    return labels.get('ruddr.chat') or labels.get('command.chat')


# How long a member's mail waits for its coordinator's chat to have a live
# terminal again, as while the app relaunches it (SPEC §8.6).
COORDINATOR_BACK_SECONDS = 180


def coordinator_now(roster, wait=COORDINATOR_BACK_SECONDS):
    """The coordinator's terminal: the roster's while it lives, else the live
    one of its chat, which the roster then keeps. While the chat has none, as
    in the moments the app relaunches it, it waits up to [wait] seconds."""
    coordinator = roster.get('coordinator')
    if coordinator and terminal(coordinator):
        return coordinator
    chat = roster.get('coordinator_chat')
    if not chat:
        return coordinator
    deadline = time.time() + wait
    while True:
        found = hc('ls', '--json', '--label', f'ruddr.chat={chat}', check=False)
        try:
            live = json.loads(found.stdout or '{}').get('terminals') or []
        except ValueError:
            live = []
        if live:
            roster['coordinator'] = live[0]['address']
            save(roster)
            return roster['coordinator']
        if time.time() >= deadline:
            return coordinator
        time.sleep(5)


def status_of(record):
    status = (record or {}).get('status') or {}
    return status.get('state'), status.get('msg')


# A unit started on a context over this compacts first (`send --unit`).
UNIT_COMPACT_TOKENS = 250_000


def context_of(record):
    """The tokens a Claude member's context holds: its last call's input,
    cached or not, from the transcript the app labels its terminal with. Only
    the usage is read. None for Codex, or when the transcript doesn't say."""
    path = ((record or {}).get('labels') or {}).get('ruddr.transcript')
    if not path:
        return None
    try:
        with open(path, 'rb') as transcript:
            transcript.seek(0, os.SEEK_END)
            transcript.seek(max(0, transcript.tell() - (2 << 20)))
            lines = transcript.read().splitlines()
    except OSError:
        return None
    for line in reversed(lines):
        if b'"usage"' not in line:
            continue
        try:
            usage = (json.loads(line).get('message') or {}).get('usage') or {}
        except ValueError:
            continue
        if usage:
            return sum(usage.get(key) or 0 for key in
                       ('input_tokens', 'cache_read_input_tokens', 'cache_creation_input_tokens'))
    return None


def turn_of(sent, fallback):
    """The turn a `hc send` started, from its JSON."""
    try:
        return json.loads(sent.stdout or '{}').get('turn', fallback)
    except json.JSONDecodeError:
        return fallback


def mail_path(role):
    return MAIL / f'{role}.md'


def mail_time(role):
    path = mail_path(role)
    return path.stat().st_mtime if path.exists() else 0.0


def sent_path(role):
    return MAIL / f'{role}.sent'


def delivered(role, arrived, coordinator):
    """Whether `mail` typed the mail written at `arrived` into this coordinator."""
    try:
        sent = json.loads(sent_path(role).read_text())
    except (OSError, ValueError):
        return False
    return bool(coordinator) and sent.get('to') == coordinator and sent.get('mail', 0.0) >= arrived


def role_file(role):
    """The role file a member reads, named by its role's last word, such as
    `implementer` for `app-implementer`."""
    path = SKILL / 'roles' / f'{role.rsplit("-", 1)[-1]}.md'
    try:
        return str(path.relative_to(ROOT)) if path.exists() else None
    except ValueError:
        return str(path)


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
    roster['coordinator_chat'] = chat_of(coordinator)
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


def send(role, message, fyi=False, unit=False):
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
    if unit and AGENTS[found['agent']][0] == 'claude' and state in ('idle', 'done'):
        held = context_of(record)
        # Claude Code queues the line behind the compaction, as `land`'s does.
        if held and held > UNIT_COMPACT_TOKENS and compact(found['address'], check=False):
            time.sleep(2)
            message += (f' Your context was compacted for this unit: read '
                        f'{role_file(role) or "your role file"} and your brief again before you start it.')
            print(f'compacted {role} first, at {held // 1000}k')
    sent = hc('send', found['address'], message, '--json')
    roster = load()
    found = member(roster, role)
    found['line'] = time.time()
    found['turn'] = turn_of(sent, record.get('turn', 0))
    found['seen'] = max(found.get('seen', 0.0), mail_time(role))
    found['fyi'] = fyi
    found.pop('idle_turn', None)
    found.pop('idle_since', None)
    save(roster)
    note = ', mid-turn: it reads it at its next step' if state == 'working' else ''
    print(f'sent to {role}{note}')


def mail(role):
    path = mail_path(role)
    if not path.exists():
        fail(f'write {path.relative_to(ROOT)} first')
    # Read the time before the text: if the file changes in between, the note
    # below names the older mail, and the watch delivers the newer one.
    written = path.stat().st_mtime
    text = path.read_text().strip()
    lines = text.splitlines()
    if not lines or not lines[0].startswith(MAIL_FIRST):
        fail(f'the first line starts with {", ".join(MAIL_FIRST)}')
    if len(lines) > MAIL_MAX_LINES:
        fail(f'keep the mail to {MAIL_MAX_LINES - 1} lines after the first')
    roster = load()
    coordinator = coordinator_now(roster)
    if not coordinator:
        print('no coordinator on the roster; your mail stays in the file')
        return
    # The mail's own first line leads: hc's wrapper names the sender, and the
    # app shows that line as the mail's title (docs/features/chat.md).
    result = hc('send', coordinator, text, check=False)
    if result.returncode and terminal(coordinator) is None:
        # It went in the moment between: its chat's next terminal takes it.
        coordinator = coordinator_now(roster)
        result = hc('send', coordinator, text, check=False) if coordinator else result
    if result.returncode:
        print(f'the coordinator did not take it ({(result.stderr or result.stdout).strip()}); '
              'your mail stays in the file, where its watch finds it')
        return
    write(sent_path(role), json.dumps({'mail': written, 'to': coordinator}) + '\n')
    print('mailed; end your turn now')


def unseen(found, role):
    """When the member's mail arrived, if it is mail the coordinator hasn't seen."""
    arrived = mail_time(role)
    return arrived if arrived > found.get('seen', 0.0) and arrived >= found.get('line', 0.0) - 1 else None


def stall_seconds(found):
    return STALL_MINUTES * 60 if AGENTS.get(found['agent'], [''])[0] == 'claude' else 0


def news(roster, coordinator):
    """The first member that needs the coordinator, as (exit code, text), or None."""
    now = time.time()
    for role, found in roster['members'].items():
        record = terminal(found['address'])
        if not record or record.get('state') != 'live':
            return 2, f'{role}: {found["address"]} is gone'
        state, message = status_of(record)
        arrived = mail_time(role)
        if unseen(found, role) is not None:
            if delivered(role, arrived, coordinator):
                found['seen'] = arrived
                remember(role, seen=arrived)
            elif now - arrived >= SENDING_SECONDS:
                remember(role, seen=arrived)
                return 0, f'{role} mail:\n{mail_path(role).read_text().strip()}'
        if state == 'blocked':
            return 5, f'{role} is blocked ({message or "no message"}): read `hc read --lines 0 {found["address"]}`'
        if state == 'error':
            return 2, f'{role} reports an error ({message or "no message"}): read its screen'
        turn = record.get('turn', 0)
        if state in ('done', 'idle') and turn > found.get('turn', 0) \
                and arrived < found.get('line', 0.0) and not found.get('fyi'):
            if found.get('idle_turn') != turn:
                found['idle_turn'], found['idle_since'] = turn, now
                remember(role, idle_turn=turn, idle_since=now)
            if now - found['idle_since'] >= stall_seconds(found):
                remember(role, turn=turn, idle_turn=None, idle_since=None)
                waited = f'has been idle for {STALL_MINUTES} minutes' if stall_seconds(found) else 'ended a turn'
                return 6, f'{role} {waited} without mail: read `hc read --lines 40 {found["address"]}`'
    return None


def due_in(roster, now):
    """Seconds until the watch must look again without any news from hc: a
    member's idle that comes due as a stall, or mail that may still be on its way."""
    due = []
    for role, found in roster['members'].items():
        if found.get('idle_since'):
            due.append(found['idle_since'] + stall_seconds(found) - now)
        arrived = unseen(found, role)
        if arrived is not None:
            due.append(arrived + SENDING_SECONDS - now)
    return due


def await_mail(minutes):
    deadline = time.time() + minutes * 60
    here = os.environ.get('HC_TERMINAL_ID')
    roster = load()
    if here and (roster.get('coordinator') != here
                 or roster.get('coordinator_chat') != chat_of(here)):
        # The coordinator moved to another terminal, such as a chat of the
        # app's: the members' mail lines reach it there from now on, and
        # follow its chat when the app relaunches it.
        roster['coordinator'] = here
        roster['coordinator_chat'] = chat_of(here)
        save(roster)
    while True:
        roster = load()
        if not roster['members']:
            fail('the team is empty', 3)
        found = news(roster, here or roster.get('coordinator'))
        if found:
            print(found[1])
            return found[0]
        now = time.time()
        left = deadline - now
        if left <= 0:
            status()
            return 3
        began = time.time()
        # Whatever ends the wait, news decides. A message typed into the
        # coordinator, its members' mail included, is already its next input,
        # so it needs nothing from the watch.
        wait = max(1, min([left, 300] + due_in(roster, now)))
        hc('wait', '--children', 'any', '--json', '--timeout', str(int(wait) + 1), check=False)
        if time.time() - began < 1:
            time.sleep(5)  # hc had nothing to wait on; don't spin


def status():
    roster = load()
    now = time.time()
    for role, found in roster['members'].items():
        record = terminal(found['address'])
        if not record or record.get('state') != 'live':
            print(f'{role}: {found["address"]} gone')
            continue
        state, message = status_of(record)
        arrived = mail_time(role)
        unread = arrived > found.get('seen', 0.0) and not delivered(role, arrived, roster.get('coordinator'))
        idle = f', idle {int((now - found["idle_since"]) // 60)} min without mail' if found.get('idle_since') else ''
        line = time.strftime('%H:%M', time.localtime(found.get('line', 0)))
        print(f'{role}: {found["address"]} {found["agent"]}, {state or "no status"}'
              f'{": " + message if message else ""}; your last line {line}{", unread mail" if unread else ""}{idle}')


def compact(address, check=True):
    """Types /compact into a member key by key: a send from an agent's terminal
    reaches the member as a message, which Claude Code doesn't run as a command.
    Returns whether both keys went in."""
    if hc('keys', address, *'/compact', check=check).returncode:
        return False
    time.sleep(1)
    return not hc('keys', address, 'enter', check=check).returncode


def rest(role):
    roster = load()
    found = member(roster, role)
    state, _ = status_of(terminal(found['address']))
    if state in ('working', 'blocked'):
        fail(f'{role} is {state}; rest it once its turn ends')
    compact(found['address'])
    found['line'] = time.time()
    found['fyi'] = True  # compacting asks for no work
    found.pop('idle_turn', None)
    found.pop('idle_since', None)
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


def git(*args, cwd=None, data=None):
    """Runs git in the worktree, or in `cwd`; `data` is a patch to read from stdin."""
    if data is not None:
        result = subprocess.run(['git', *args], cwd=cwd or ROOT, input=data, capture_output=True)
        return subprocess.CompletedProcess(result.args, result.returncode,
                                           result.stdout.decode(errors='replace'), result.stderr.decode(errors='replace'))
    return subprocess.run(['git', *args], cwd=cwd or ROOT, capture_output=True, text=True)


def touched(patch, name):
    """The paths a patch changes, both sides of a rename included."""
    listed = git('apply', '--numstat', '-z', data=patch)
    if listed.returncode:
        fail(f'{name} is no patch git can read: {listed.stderr.strip()}')
    renamed = [line.removeprefix('rename from ') for line in patch.decode(errors='replace').splitlines()
               if line.startswith('rename from ')]
    return [entry.split('\t')[2] for entry in listed.stdout.split('\0') if entry] + renamed


def is_test(name):
    parts = Path(name).parts
    return 'test' in parts or 'integration_test' in parts or name.endswith('_test.dart')


def check_units(plans, command, name):
    """Runs the check command through the guard in a scratch worktree of HEAD
    with every unit and its tests applied, and returns the HEAD it checked. A
    failure keeps the worktree and the log, and nothing is committed."""
    head = git('rev-parse', 'HEAD').stdout.strip()
    where = FIDELITY / f'land-{name}'
    log = FIDELITY / f'land-{name}.log'
    if where.exists():
        git('worktree', 'remove', '--force', str(where))  # a failed check's, from an earlier land
    git('worktree', 'prune')
    added = git('worktree', 'add', '--quiet', '--detach', str(where), head)
    if added.returncode:
        fail(f'the check has no worktree: {added.stderr.strip()}')
    for plan in plans:
        steps = [(plan['body'], plan['replaced'], plan['patch'])]
        if plan['tests']:
            steps.append((plan['tests_body'], [], plan['tests'][1]))
        for body, replaced, patch in steps:
            applied = git('apply', *(f'--exclude={path}' for path in replaced), cwd=where, data=body)
            if applied.returncode:
                git('worktree', 'remove', '--force', str(where))
                fail(f'{patch} does not apply to HEAD: {applied.stderr.strip()}')
    print(f'checking {name.upper()} on {head[:7]} in {where.relative_to(ROOT)}', flush=True)
    run = subprocess.run([str(GUARD), str(log), 'bash', '-c', command], cwd=where)
    if run.returncode:
        fail(f'the check failed with exit {run.returncode}, so nothing was committed; its log is '
             f'{log.relative_to(ROOT)} and its worktree {where.relative_to(ROOT)}')
    git('worktree', 'remove', '--force', str(where))
    return head


def land(units, message, check=None, keep=False):
    """Commits exactly the members' gated units as one commit, pushes it and
    tells the members.

    Each unit is a member's patch. Several land as one commit when none passes
    its gate alone, such as a server unit that adds a kind and the app unit that
    reads it. Each patch must be the one its member reported: a patch written
    after its member's last mail was changed after the gate. With `reviewed`, a
    unit's sha256 must start with the hash its review passed. With `tests`, the
    commit takes every test file of that unit from a second member's patch,
    which may hold nothing else, and none from the unit's own. Every patch is
    read once, so the check and the commit apply the same bytes. Nothing is
    sent when a step fails.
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
        body = Path(patch).read_bytes()
        digest = hashlib.sha256(body).hexdigest()
        if reviewed is None:
            print(f'{patch}: sha256 {digest[:16]}, not checked against a review')
        elif len(reviewed) < 8 or not digest.startswith(reviewed.lower()):
            fail(f'{patch} has sha256 {digest[:16]}, not the reviewed {reviewed}; land what passed, or check the '
                 'change since the review yourself and land without --reviewed')
        replaced = []
        tests_body = None
        if tests:
            tests_body = Path(tests[1]).read_bytes()
            outside = [name for name in touched(tests_body, tests[1]) if not is_test(name)]
            if outside:
                fail(f'{tests[1]} changes more than tests: {", ".join(outside)}')
            replaced = [name for name in touched(body, patch) if is_test(name)]
        plans.append({'patch': patch, 'body': body, 'tests': tests, 'tests_body': tests_body, 'replaced': replaced})
    if git('diff', '--cached', '--quiet').returncode:
        fail('the index holds staged changes; land stages only the units, so commit or unstage them first')
    if check:
        checked = check_units(plans, check, '-'.join(Path(unit['patch']).stem for unit in units))
        if git('rev-parse', 'HEAD').stdout.strip() != checked:
            fail('HEAD moved while the check ran, so nothing was committed; land again')
        if git('diff', '--cached', '--quiet').returncode:
            fail('the index got staged changes while the check ran; land stages only the units, so commit or '
                 'unstage them first')

    for plan in plans:
        applied = git('apply', '--cached', *(f'--exclude={name}' for name in plan['replaced']), data=plan['body'])
        if applied.returncode:
            git('reset', '--quiet')
            fail(f'{plan["patch"]} does not apply to HEAD, and the index is unstaged again: {applied.stderr.strip()}')
        if plan['tests']:
            applied = git('apply', '--cached', data=plan['tests_body'])
            if applied.returncode:
                git('reset', '--quiet')
                fail(f'{plan["tests"][1]} does not apply to HEAD, and the index is unstaged again: '
                     f'{applied.stderr.strip()}')
            print(f'{plan["tests"][1]}: the unit\'s tests, in place of the {len(plan["replaced"])} test files in '
                  f'{plan["patch"]}')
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

    # The check can outlast a member's terminal, as a relaunch moves it to a
    # new one (SPEC §8.6): read where each member is now.
    roster = load()
    addresses = [member(roster, author)['address'] for author, _, _ in recipients]
    undelivered = 0
    fresh = []
    for (author, _, fyi), address in zip(recipients, addresses):
        found = roster['members'][author]
        line = f'committed {names} as {sha}'
        # A landed unit is a unit boundary: an idle Claude author compacts before
        # its next unit, and Claude Code queues the line behind the compaction.
        # A working one has gone on already, and its window compacts it in time.
        if not fyi and not keep and AGENTS.get(found['agent'], [''])[0] == 'claude' \
                and status_of(terminal(address))[0] in ('idle', 'done'):
            if compact(address, check=False):
                time.sleep(2)  # let the compaction begin before the line arrives
                fresh.append(author)
                line += (f'. Your context was compacted for the next unit: read '
                         f'{role_file(author) or "your role file"} and your brief again before you start it')
            else:
                print(f'{author} could not be compacted, so it keeps its context', file=sys.stderr)
        result = hc('send', address, line, '--json', check=False)
        if result.returncode:
            print(f'{author} did not take the line: {(result.stderr or result.stdout).strip()}', file=sys.stderr)
            undelivered += 1
            continue
        remember(author, line=time.time(), turn=turn_of(result, found.get('turn', 0)),
                 seen=max(found.get('seen', 0.0), mail_time(author)), fyi=fyi, idle_turn=None, idle_since=None)
    if fresh:
        print(f'compacted {" and ".join(fresh)} for the next unit')
    # Each reviewed unit's review is over: its reviewer compacts before the
    # next unit's review, which needs none of this one's context (the owner,
    # 2026-11-11). Codex takes /compact as Claude does.
    for unit in units if not keep else []:
        reviewer = unit['role'].replace('implementer', 'reviewer')
        found = roster['members'].get(reviewer)
        if not unit.get('reviewed') or reviewer == unit['role'] or not found:
            continue
        if status_of(terminal(found['address']))[0] in ('idle', 'done') and compact(found['address'], check=False):
            remember(reviewer, line=time.time(), fyi=True, idle_turn=None, idle_since=None)
            print(f'compacted {reviewer} for its next review')
    remove_reviews(Path(unit['patch']).stem for unit in units)
    if undelivered:
        sys.exit(1)


def remove_reviews(units):
    """Removes the review worktrees of landed units: `.fidelity/review-<unit>`
    and `.fidelity/review-<unit>-<suffix>`, so `s39` takes `review-s39-fix` but
    leaves `review-s39b` to its own unit."""
    names = {f'review-{unit}' for unit in units}
    listed = git('worktree', 'list', '--porcelain').stdout.splitlines()
    for path in (Path(line.removeprefix('worktree ')) for line in listed if line.startswith('worktree ')):
        if path.parent != FIDELITY or not any(path.name == name or path.name.startswith(f'{name}-') for name in names):
            continue
        removed = git('worktree', 'remove', '--force', str(path))
        if removed.returncode:
            print(f'{path.relative_to(ROOT)} stays: {removed.stderr.strip()}', file=sys.stderr)
        else:
            print(f'removed {path.relative_to(ROOT)}')


def land_options(role, patch, options):
    """The units a land names: its first, then one per `--with`. `--reviewed`
    and `--tests` belong to the unit named before them; `--check` and `--keep`
    to the land."""
    units = [{'role': role, 'patch': patch}]
    check, keep = None, False
    while options:
        match options:
            case ['--reviewed', reviewed, *options]:
                units[-1]['reviewed'] = reviewed
            case ['--tests', author, tests, *options]:
                units[-1]['tests'] = (author, tests)
            case ['--with', author, unit, *options]:
                units.append({'role': author, 'patch': unit})
            case ['--check', command, *options]:
                check = command
            case ['--keep', *options]:
                keep = True
            case _:
                print(__doc__, file=sys.stderr)
                sys.exit(64)
    return units, check, keep


def main(args):
    match args:
        case ['start', role, agent, message]:
            start(role, agent, message)
        case ['send', '--fyi', role, message]:
            send(role, message, fyi=True)
        case ['send', '--unit', role, message]:
            send(role, message, unit=True)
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
            units, check, keep = land_options(role, patch, options)
            land(units, message, check, keep)
        case ['stop', role]:
            stop(role)
        case _:
            print(__doc__, file=sys.stderr)
            sys.exit(64)


if __name__ == '__main__':
    main(sys.argv[1:])
