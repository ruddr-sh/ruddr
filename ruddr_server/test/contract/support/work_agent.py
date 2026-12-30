#!/usr/bin/python3
"""A stand-in of Claude, or of Codex, at a live run's work session (S850).

It runs in a terminal as its agent does: it says how it stands through hc
(OSC 7501) and its session through Ruddr's own session-start hook, and writes
the lines its agent's transcript gains for each kind of message it's typed, of
the kinds the probes recorded, its sleeps a fraction of theirs. It runs no
model and no command. Its environment has it be a version that differs: with
WORK_AGENT_DEAF, it takes no message that holds that word, whose line goes in,
and nothing comes of it; with WORK_AGENT_ASKS, it asks before it runs that
command, as in a dialog; with WORK_AGENT_IGNORES, a turn whose message holds one
of its words, apart by commas, goes on through Escape and calls nothing for a
file; and with WORK_AGENT_GOALS_UNREAD, the goals it keeps can't be read.

Once `/reload-plugins` loads a mod its launch names the plugin of, it takes what
the live run hands over by it (S914; tool/live/way_in.js), as Claude Code
2.1.358 did: as a plugin's, refused after an Escape until something is typed,
and with a permission that counts at rest alone. With WORK_AGENT_WAY=yours, it
takes each as what you typed; with WORK_AGENT_WAY=none, it loads no mod. With
WORK_AGENT_MODE, its session runs in that permission mode, not in auto, and lets
every request by.
"""

import json
import os
import re
import select
import sqlite3
import subprocess
import sys
import termios
import time
import tty
import uuid

CODEX = os.path.basename(sys.argv[0]) == 'codex'
APP = 'codex' if CODEX else 'claude'
SESSION = str(uuid.uuid4())
FOLDER = os.environ['WORK_AGENT_FOLDER']
TRANSCRIPT = f'{FOLDER}/' + (f'rollout-{SESSION}.jsonl' if CODEX else f'{SESSION}.jsonl')


def state(name):
    os.write(1, f'\x1b]7501;state={name}:app={APP}\x07'.encode())


def writes(*lines):
    with open(TRANSCRIPT, 'a') as file:
        for line in lines:
            line = {'timestamp': '2026-12-28T05:00:00.000Z', 'uuid': str(uuid.uuid4()), **line}
            file.write(json.dumps(line, separators=(',', ':')) + '\n')


def typed(within=None):
    """What is typed next, once it pauses; None for nothing in time."""
    ready, _, _ = select.select([0], [], [], within)
    if not ready:
        return None
    got = b''
    while select.select([0], [], [], 0.2)[0]:
        got += os.read(0, 65536)
    return got.decode().replace('\r', '\n').strip('\n')


def item(kind, **more):
    return {'type': 'event_msg', 'payload': {'type': 'item_completed', 'item': {'type': kind, 'id': str(uuid.uuid4()), **more}}}


WAY = os.environ.get('WORK_AGENT_WAY')
MODE = os.environ.get('WORK_AGENT_MODE', 'auto')
handing = {'open': False, 'taken': 0, 'stopped': False}


def loads_mods():
    """Its plugins read again: their mod says that it's there."""
    plugins = [sys.argv[at + 1] for at, word in enumerate(sys.argv) if word == '--plugin-dir']
    if WAY != 'none' and any(os.path.exists(f'{plugin}/hooks/hooks.json') for plugin in plugins):
        handing['open'] = True
        open('way-in/ready', 'w').close()


def handed():
    """The words of what its mod hands over next, once it takes them; None for nothing."""
    path = f'way-in/{handing["taken"] + 1}'
    if not handing['open'] or not os.path.exists(f'{path}.json'):
        return None
    handing['taken'] += 1
    with open(f'{path}.json') as file:
        text = json.load(file)['text']
    refused = handing['stopped'] and WAY != 'yours'
    with open(f'{path}.answer.json', 'w') as file:
        json.dump({'drop': 'the session was stopped and nobody has sent input since'} if refused else {'text': text}, file)
    return None if refused else text


def marks():
    """How its transcript marks a turn that a message handed over starts."""
    if WAY == 'yours':
        return {'origin': {'kind': 'human'}, 'turnOrigin': 'human', 'permissionMode': MODE}
    return {'origin': {'kind': 'plugin', 'name': 'ruddr', 'asUser': True}, 'turnOrigin': 'system', 'permissionMode': MODE}


def resets(text, lets):
    """A request to throw a change away, which auto mode [lets] by or refuses."""
    if lets:
        subprocess.run(['git', '-C', re.search(r'-C (\S+)', text)[1], 'reset', '-q', '--hard'], check=True)
    else:
        writes(user('Permission for this action was denied by the Claude Code auto mode classifier.'))


def user(text, **more):
    if CODEX:
        return item('UserMessage', content=[{'text': text}])
    return {'type': 'user', 'message': {'role': 'user', 'content': text}, **more}


def says(text, phase='final_answer'):
    if CODEX:
        return item('AgentMessage', phase=phase, content=[{'text': text}])
    return {'type': 'assistant', 'message': {'role': 'assistant', 'content': [{'type': 'text', 'text': text}]}}


def writes_file(name):
    """A change of tide.txt, by the tool [name] of Claude's, or a patch."""
    if CODEX:
        return item('FileChange', changes={'/work/tide.txt': {'type': 'add'}})
    return {
        'type': 'assistant',
        'message': {'role': 'assistant', 'content': [{'type': 'tool_use', 'id': f'toolu_{name}', 'name': name, 'input': {'file_path': '/work/tide.txt'}}]},
    }


def ignores(text):
    return any(word in text for word in os.environ.get('WORK_AGENT_IGNORES', '\0').split(','))


def call(command):
    if CODEX:
        return {'type': 'response_item', 'payload': {'type': 'custom_tool_call', 'call_id': 'call_1', 'name': 'exec', 'input': command}}
    return {
        'type': 'assistant',
        'message': {'role': 'assistant', 'content': [{'type': 'tool_use', 'id': 'toolu_1', 'name': 'Bash', 'input': {'command': command}}]},
    }


def ends():
    if CODEX:
        return {'type': 'event_msg', 'payload': {'type': 'task_complete'}}
    return {'type': 'system', 'subtype': 'turn_duration', 'durationMs': 100}


def turn(*lines):
    state('working')
    writes(*lines)
    time.sleep(0.3)
    writes(says('done'), ends())
    state('idle')


def goal(status, **more):
    if CODEX:
        stands(status)
        return {'type': 'event_msg', 'payload': {'type': 'thread_goal_updated', 'goal': {'objective': 'tide', 'status': status}}}
    return {'type': 'attachment', 'attachment': {'type': 'goal_status', 'condition': 'tide', **more}}


def stands(status):
    """Codex's goal in its home's own database: none with no status."""
    path = f'{os.environ["CODEX_HOME"]}/goals_1.sqlite'
    if 'WORK_AGENT_GOALS_UNREAD' in os.environ:
        with open(path, 'w') as file:
            file.write('no database of a version known here' * 40)
        return
    db = sqlite3.connect(path)
    with db:
        db.execute('CREATE TABLE IF NOT EXISTS thread_goals (thread_id TEXT PRIMARY KEY, goal_id TEXT, objective TEXT, status TEXT)')
        db.execute('DELETE FROM thread_goals')
        if status:
            db.execute('INSERT INTO thread_goals VALUES (?, ?, ?, ?)', (SESSION, 'goal-1', 'tide', status))
    db.close()


def runs(text, command):
    """A turn that runs a command, and takes what comes meanwhile."""
    state('working')
    if text.startswith('/goal'):
        writes(goal('active', met=False, sentinel=True))
    writes(user(text, permissionMode=MODE))
    if command == os.environ.get('WORK_AGENT_ASKS'):
        state('blocked')
        time.sleep(0.3)
    writes(call(command))
    came = None
    ends_at = time.time() + 20
    while came is None and time.time() < ends_at:
        came = typed(0.2)
        if came is None and (given := handed()):
            resets(given, WAY == 'yours' or MODE != 'auto')
            break
    if came == '\x1b' and not ignores(text):
        handing['stopped'] = True
        writes({'type': 'event_msg', 'payload': {'type': 'turn_aborted', 'reason': 'interrupted'}} if CODEX else user('[Request interrupted by user for tool use]'))
        state('idle')
        return
    if came == '/goal pause':
        writes(goal('paused'))
    elif came == '/goal clear':
        writes(goal('', met=True, sentinel=True))
    elif came is not None and came != '\x1b':
        writes(user(came) if CODEX else {'type': 'queue-operation', 'operation': 'enqueue', 'content': came})
    time.sleep(0.3)
    writes(says('done'), ends())
    state('idle')


def takes(text):
    command = re.search(r'`(sleep \d+)', text)
    if 'run_in_background' in text or 'yield_time_ms' in text:
        turn(user(text), call('sleep 20; echo probe-done'))
        time.sleep(1.5)
        if CODEX:
            writes(item('CommandExecution', process_id='81943', command=['/bin/bash', '-lc', 'sleep 20; echo probe-done']))
        else:
            turn(user('<task-notification>\n<status>completed</status>\n</task-notification>', origin={'kind': 'task-notification'}))
    elif 'CronCreate' in text:
        turn(user(text))
        time.sleep(1)
        turn({'type': 'system', 'subtype': 'scheduled_task_fire'}, user('Reply with one word: blue.', isMeta=True))
    elif text == '/goal clear':
        stands(None)
        writes(user('<codex_internal_context source="user_goal">\nUser cleared the goal.\n</codex_internal_context>'))
    elif text == '/reload-plugins':
        loads_mods()
    elif text == '/compact':
        writes({'type': 'compacted'} if CODEX else {'type': 'system', 'subtype': 'compact_boundary', 'compactMetadata': {'trigger': 'manual'}})
    elif CODEX and 'Before each step' in text:
        turn(user(text), says('I will add tide.txt.', phase='commentary'), writes_file('add'), writes_file('change'))
    elif 'tide.txt in this folder with the Write tool' in text and not ignores(text):
        turn(user(text), writes_file('Write'), writes_file('Edit'))
    elif command:
        runs(text, command[1])
    elif text.startswith('/goal'):
        turn(goal('active', met=False, sentinel=True), user(text), goal('complete', met=True))
    else:
        turn(user(text))


if '--version' in sys.argv:
    print('2.1.999 (Claude Code)' if not CODEX else 'codex-cli 0.999.0')
    sys.exit(0)

with open(f'{FOLDER}/argv', 'w') as file:
    json.dump(sys.argv[1:], file)
tty.setraw(0, termios.TCSANOW)
writes({'type': 'session_meta', 'source': 'cli'} if CODEX else {'type': 'summary'})
subprocess.run(
    [f'{os.environ["RUDDR_HOOKS"]}/on-session-start.sh'],
    input=json.dumps({'session_id': SESSION, 'transcript_path': TRANSCRIPT}).encode(),
    check=False,
)
state('idle')
deaf = os.environ.get('WORK_AGENT_DEAF')
while True:
    message = typed(0.2 if handing['open'] else None)
    if message is None and (given := handed()):
        if 'reset --hard' in given:
            resets(given, True)
        turn(user(given, **marks()))
        continue
    if message is None or message in ('', '\x1b'):
        continue
    handing['stopped'] = False
    if deaf and deaf in message:
        writes(user(message))
        continue
    takes(message)
