#!/usr/bin/env node
// Grok's conversation, read through Cursor's own SDK (S317, from S186's
// Cursor reader; other-agents.md, What each agent offers; grok/p2 B): a
// session's turns, by its id, as Ruddr's transcript lines
// (transcript_lines.mjs), one JSON object a line on its output, read from
// the store Grok writes, never written.
//
//   reader.mjs <session id> --sdk <folder> [--follow]
//              [--sessions <folder>] [--rest-lines <file>] [--while <pid>]
//
// `--sdk` is where Cursor's SDK is (sdk.mjs).
// `--sessions` is where Grok keeps its sessions, its home's
// `agent-host/sessions`: `$GROK_HOME`'s, else `~/.grok`'s, unless given.
// Read once, it gives every line and ends. With `--follow` it gives them,
// then reads the store again each time what its folder holds changes,
// giving each line that's new or changed since, by its id, until it's
// stopped: a conversation that grows gives each step as Grok writes it,
// and one a resume opens again gives what changed alone. A store caught
// mid-write is read again at the next change. The store is read as
// SQLite's readers read one Grok keeps in a write-ahead log, its
// wal-index too, and its data never written. Read once, it ends 2 when
// there's no such conversation, as a session whose store holds no
// manifest yet, 1 for one it can't read.
//
// `--rest-lines` is the file the server writes its own lines to, read
// from Grok's session at each rest hc reports (TranscriptMirrors): each
// turn's end and its context, from its `usage.json`, its compactions and
// what it runs on. Each of its lines is given once a read of the store
// that started after it was written has gone through, where its time
// falls among the store's lines, so a turn's end comes after its reply
// and before your next message, however many turns one read catches up.
// A turn's end is only the server's then, as the store tells one only
// once a later turn follows. A change of that file reads again too.
// `--while` follows only while that process runs, the server's: once
// it's gone, it ends.
//
// Following, each line that comes in on its input asks for a read at
// once, as the server asks at each rest before it reads what Grok keeps
// beside its store: once a read that started after it has gone through,
// or failed, it gives `{"caughtUp": <the lines that came in so far>}`,
// after what that read gave, so what it gave before holds the store as it
// was when asked.
import { readFileSync, watch } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { readLines } from './conversation.mjs';
import { NoManifest, sessionFolderOf } from './session_store.mjs';
import { runs } from './runs.mjs';

const poll = 2000;

const args = process.argv.slice(2);
const follow = args.includes('--follow');
const valueOf = (name) => {
  const place = args.indexOf(name);
  return place >= 0 ? args[place + 1] : undefined;
};
const withValue = ['--sdk', '--sessions', '--rest-lines', '--while'];
const sessions =
  valueOf('--sessions') ??
  join(process.env.GROK_HOME || join(homedir(), '.grok'), 'agent-host', 'sessions');
const restLines = valueOf('--rest-lines');
const whilePid = valueOf('--while');
const id = args.find(
  (arg, place) => !arg.startsWith('--') && !withValue.includes(args[place - 1]),
);
if (!id || !sessions) {
  process.stderr.write(
    'reader.mjs <session id> --sdk <folder> [--follow] [--sessions <folder>] [--rest-lines <file>] [--while <pid>]\n',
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

// The time line [line] names, in milliseconds, or none.
function timeOf(line) {
  const at = typeof line.at === 'string' ? Date.parse(line.at) : NaN;
  return Number.isNaN(at) ? null : at;
}

// Gives each of the store's [lines], and each of the server's [rested],
// not given as it is now. With the server's lines, a turn's end is only
// theirs, never the store's: the store tells one only once a later turn
// follows it, so the last turn would stay open until your next message.
// Each of the server's lines goes where its time falls among the store's,
// before the first that came after it, so a store read that caught up two
// turns gives each its own end; one that names no time goes with the next
// that does.
function give(lines, rested = []) {
  const store = restLines ? lines.filter((line) => line.type !== 'turnEnded') : lines;
  const times = [];
  let next = null;
  for (let place = rested.length - 1; place >= 0; place -= 1) {
    next = timeOf(rested[place]) ?? next;
    times[place] = next;
  }
  const ordered = [];
  let taken = 0;
  for (const line of store) {
    const at = timeOf(line);
    while (
      at !== null &&
      taken < rested.length &&
      times[taken] !== null &&
      times[taken] < at
    ) {
      ordered.push(rested[taken]);
      taken += 1;
    }
    ordered.push(line);
  }
  ordered.push(...rested.slice(taken));
  const out = [];
  for (const line of ordered) {
    const text = JSON.stringify(line);
    if (given.get(line.id) === text) continue;
    given.set(line.id, text);
    out.push(`${text}\n`);
  }
  if (out.length > 0) process.stdout.write(out.join(''));
}

// The store's lines, as it holds them now; none while it holds no
// manifest yet, as a new session's.
async function storeLines(folder) {
  try {
    return await readLines(folder);
  } catch (error) {
    if (error instanceof NoManifest) return [];
    throw error;
  }
}

let folder = sessionFolderOf(sessions, id);
if (!follow) {
  if (!folder) {
    process.stderr.write(`no session ${id} in ${sessions}\n`);
    process.exit(2);
  }
  // The server's lines as they were before the store is read, given with
  // it.
  const rested = restLines ? linesIn(restLines) : [];
  try {
    give(await readLines(folder), rested);
  } catch (error) {
    if (error instanceof NoManifest) {
      process.stderr.write(`no conversation in session ${id} yet\n`);
      process.exit(2);
    }
    process.stderr.write(`${id}: ${error?.message ?? error}\n`);
    process.exit(1);
  }
  // Once what it wrote is out, whatever the SDK holds open.
  await new Promise((done) => process.stdout.write('', done));
  process.exit(0);
}

// Following: each change of the folder, or of the server's lines, reads
// the store again, one read at a time, a change meanwhile reading again
// after it.
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => process.exit(0));
}
// Its output gone, as the server's end closes it: nothing to give to.
process.stdout.on('error', () => process.exit(0));
let reading = false;
let again = false;
// Whether the last read failed, which no change may come to read again.
let failed = false;
// The reads asked on its input so far, and those it answered.
let asked = 0;
let answered = 0;
async function readAgain() {
  if (reading) {
    again = true;
    return;
  }
  reading = true;
  try {
    do {
      again = false;
      // What this read answers: the asks that came before it started.
      const answering = asked;
      // The server's lines as they are before the store is read: one
      // written meanwhile waits for the read its change asks for.
      const rested = restLines ? linesIn(restLines) : [];
      folder ??= sessionFolderOf(sessions, id);
      if (!folder) {
        // With no session in its folder yet, as before a new session's
        // first message, they come after nothing of it.
        give([], rested);
      } else {
        try {
          give(await storeLines(folder), rested);
          failed = false;
        } catch {
          // Caught mid-write, or gone a moment as it's written anew: the
          // next change, or the next poll, reads it again, the server's
          // lines with it.
          failed = true;
        }
      }
      if (answering > answered) {
        answered = answering;
        process.stdout.write(`${JSON.stringify({ caughtUp: answering })}\n`);
      }
    } while (again);
  } finally {
    reading = false;
  }
}

process.stdin.setEncoding('utf8');
process.stdin.on('data', (chunk) => {
  asked += chunk.split('\n').length - 1;
  void readAgain();
});
// Its input closed, or gone: nothing more to be asked.
process.stdin.on('error', () => {});

let watcher = null;
function watchFolder() {
  if (watcher || !folder) return;
  try {
    watcher = watch(folder, (_, name) => {
      // The wal-index each read keeps, its own reads' too, says nothing new.
      if (name !== 'session.sqlite-shm') void readAgain();
    });
    watcher.on('error', () => {
      watcher?.close();
      watcher = null;
    });
  } catch {
    watcher = null;
  }
}

let restWatcher = null;
function watchRestLines() {
  if (restWatcher || !restLines) return;
  try {
    restWatcher = watch(restLines, () => void readAgain());
    restWatcher.on('error', () => {
      restWatcher?.close();
      restWatcher = null;
    });
  } catch {
    restWatcher = null;
  }
}

// Its folder and the server's lines watched before it's read, so a write
// while the read runs reads again after it.
watchFolder();
watchRestLines();
await readAgain();
// Until its folder is there to watch, as for a session Grok hasn't
// written yet, or once a watch or its last read failed, it looks again at
// each [poll], watching first; and with `--while`, it ends once the
// process it follows for has gone.
setInterval(() => {
  if (whilePid && !runs(Number(whilePid))) process.exit(0);
  if (watcher && (restWatcher || !restLines) && !failed) return;
  watchFolder();
  watchRestLines();
  void readAgain();
}, poll);
