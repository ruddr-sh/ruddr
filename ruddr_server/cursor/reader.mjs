#!/usr/bin/env node
// Cursor's history, read through Cursor's own SDK (S186; other-agents.md,
// What each agent offers): a conversation's turns, by its id, as Ruddr's
// transcript lines (transcript_lines.mjs), one JSON object a line on its
// output, read from the store Cursor's CLI writes, never written.
//
//   reader.mjs <conversation id> [--follow] [--chats <folder>]
//              [--into <file>] [--hook-lines <file>] [--while <pid>]
//
// `--chats` is where the CLI keeps its chats, `~/.cursor/chats` unless
// given. Read once, it gives every line and ends. With `--follow` it gives
// them, then reads the store again each time what its folder holds
// changes, giving each line that's new or changed since, by its id, until
// it's stopped: a conversation that grows gives its new turn as it comes,
// and one a resume opens again gives what changed alone. A store caught
// mid-write is read again at the next change. The store is read as
// SQLite's readers read one the CLI keeps in a write-ahead log, its
// wal-index too, and its data never written. Read once, it ends 2 when
// there's no such conversation, 1 for one it can't read.
//
// `--into` gives the lines to the end of a file in place of its output,
// the chat's transcript as the server reads it (S187; Cursor's launch,
// `hooks/cursor/launch.sh`): each line the file holds already counts as
// given, so a follower started again, as a resume's, adds what's new or
// changed alone, and the file only grows. A follower is that file's one
// writer while its agent runs: the one before it, its agent's last, ended
// with its agent's terminal, which takes what its launch started with it
// (probed 2026-11-27), and the launch writes before it starts one.
//
// `--hook-lines` is the file Cursor's hooks write their own lines to
// (`hooks/cursor/on-event.sh`): what each turn ran on, its end at its
// stop, and each summary. Each of its lines goes to the transcript once a
// read of the store that started after it was written has gone through,
// where its time falls among the store's lines, so a turn's end comes
// after its reply and before your next message, however many turns one
// read catches up. A turn's end is only its stop's, since the store tells
// one only once a later turn follows. A change of that file reads again
// too.
// `--while` follows only while that process runs, the agent's: once it's
// gone, it reads the store a last time, as the agent wrote it on its way
// out, and ends.
import { appendFileSync, readFileSync, watch } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { chatFolderOf } from './chat_store.mjs';
import { readLines } from './conversation.mjs';

const poll = 2000;

const args = process.argv.slice(2);
const follow = args.includes('--follow');
const valueOf = (name) => {
  const place = args.indexOf(name);
  return place >= 0 ? args[place + 1] : undefined;
};
const withValue = ['--chats', '--into', '--hook-lines', '--while'];
const chats = valueOf('--chats') ?? join(homedir(), '.cursor', 'chats');
const into = valueOf('--into');
const hookLines = valueOf('--hook-lines');
const whilePid = valueOf('--while');
const id = args.find(
  (arg, place) => !arg.startsWith('--') && !withValue.includes(args[place - 1]),
);
if (!id || !chats) {
  process.stderr.write(
    'reader.mjs <conversation id> [--follow] [--chats <folder>] [--into <file>] [--hook-lines <file>] [--while <pid>]\n',
  );
  process.exit(64);
}

// Each line given, by its id, as it was given.
const given = new Map();

// The lines a file of them holds, each with an id: a line not JSON, as one
// cut short, counts for none, so its line comes again whole.
function linesIn(file) {
  let held = '';
  try {
    held = readFileSync(file, 'utf8');
  } catch {
    // None yet.
  }
  const lines = [];
  for (const text of held.split('\n')) {
    try {
      const line = JSON.parse(text);
      if (line && typeof line.id === 'string') lines.push(line);
    } catch {
      // Not a whole line.
    }
  }
  return lines;
}

// What the file [into] holds already counts as given.
if (into) {
  for (const line of linesIn(into)) given.set(line.id, JSON.stringify(line));
}

// The time line [line] names, in milliseconds, or none.
function timeOf(line) {
  const at = typeof line.at === 'string' ? Date.parse(line.at) : NaN;
  return Number.isNaN(at) ? null : at;
}

// Writes each of the store's [lines], and each of the hooks' [hooked], not
// given as it is now. Into the chat's transcript, a turn's end is its
// stop's, which its hooks write ([hookLines]), never the store's: the
// store tells one only once a later turn follows it, so the last turn
// would stay open until your next message. Each of the hooks' lines goes
// where its time falls among the store's, before the first that came
// after it, so a store read that caught up two turns gives each its own
// stop; one that names no time goes with the next that does, as a stop's
// `runsOn` goes with its end.
function give(lines, hooked = []) {
  const store = into ? lines.filter((line) => line.type !== 'turnEnded') : lines;
  const times = [];
  let next = null;
  for (let place = hooked.length - 1; place >= 0; place -= 1) {
    next = timeOf(hooked[place]) ?? next;
    times[place] = next;
  }
  const ordered = [];
  let taken = 0;
  for (const line of store) {
    const at = timeOf(line);
    while (
      at !== null &&
      taken < hooked.length &&
      times[taken] !== null &&
      times[taken] < at
    ) {
      ordered.push(hooked[taken]);
      taken += 1;
    }
    ordered.push(line);
  }
  ordered.push(...hooked.slice(taken));
  const out = [];
  for (const line of ordered) {
    const text = JSON.stringify(line);
    if (given.get(line.id) === text) continue;
    given.set(line.id, text);
    out.push(`${text}\n`);
  }
  if (out.length === 0) return;
  if (into) {
    appendFileSync(into, out.join(''));
  } else {
    process.stdout.write(out.join(''));
  }
}

let folder = chatFolderOf(chats, id);
if (!follow) {
  if (!folder) {
    process.stderr.write(`no conversation ${id} in ${chats}\n`);
    process.exit(2);
  }
  // The hooks' lines as they were before the store is read, given with it.
  const hooked = hookLines ? linesIn(hookLines) : [];
  try {
    give(await readLines(folder), hooked);
  } catch (error) {
    process.stderr.write(`${id}: ${error?.message ?? error}\n`);
    process.exit(1);
  }
  // Once what it wrote is out, whatever the SDK holds open.
  await new Promise((done) => process.stdout.write('', done));
  process.exit(0);
}

// Following: each change of the folder, or of the hooks' lines, reads the
// store again, one read at a time, a change meanwhile reading again after
// it.
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => process.exit(0));
}
let reading = false;
let again = false;
// Whether the last read failed, which no change may come to read again.
let failed = false;
async function readAgain() {
  if (reading) {
    again = true;
    return;
  }
  reading = true;
  try {
    do {
      again = false;
      // The hooks' lines as they are before the store is read: one written
      // meanwhile waits for the read its change asks for.
      const hooked = hookLines ? linesIn(hookLines) : [];
      folder ??= chatFolderOf(chats, id);
      if (!folder) {
        // With no chat in the store yet, as before a new chat's first
        // message, they come after nothing of it.
        give([], hooked);
        continue;
      }
      try {
        give(await readLines(folder), hooked);
        failed = false;
      } catch {
        // Caught mid-write, or gone a moment as it's written anew: the
        // next change, or the next poll, reads it again, the hooks' lines
        // with it.
        failed = true;
      }
    } while (again);
  } finally {
    reading = false;
  }
}

let watcher = null;
function watchFolder() {
  if (watcher || !folder) return;
  try {
    watcher = watch(folder, (_, name) => {
      // The wal-index each read keeps, its own reads' too, says nothing new.
      if (name !== 'store.db-shm') void readAgain();
    });
    watcher.on('error', () => {
      watcher?.close();
      watcher = null;
    });
  } catch {
    watcher = null;
  }
}

let hookWatcher = null;
function watchHookLines() {
  if (hookWatcher || !hookLines) return;
  try {
    hookWatcher = watch(hookLines, () => void readAgain());
    hookWatcher.on('error', () => {
      hookWatcher?.close();
      hookWatcher = null;
    });
  } catch {
    hookWatcher = null;
  }
}

// Whether process [pid] still runs.
function runs(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    // One that runs as another user still runs.
    return error?.code === 'EPERM';
  }
}

// Once the agent [whilePid] names has gone: the store read a last time,
// after any read under way, and the end.
let ending = false;
async function endOnceGone() {
  if (ending || runs(Number(whilePid))) return;
  ending = true;
  while (reading) await new Promise((done) => setTimeout(done, 50));
  await readAgain();
  process.exit(0);
}

// Its folder and the hooks' lines watched before it's read, so a write
// while the read runs reads again after it.
watchFolder();
watchHookLines();
await readAgain();
// Until its folder is there to watch, as for a conversation whose chat
// the CLI hasn't written yet, or once a watch or its last read failed, it
// looks again at each [poll], watching first; and with `--while`, it
// looks whether its agent still runs.
setInterval(() => {
  if (whilePid) void endOnceGone();
  if (ending || (watcher && (hookWatcher || !hookLines) && !failed)) return;
  watchFolder();
  watchHookLines();
  void readAgain();
}, poll);
