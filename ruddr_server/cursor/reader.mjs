#!/usr/bin/env node
// Cursor's history, read through Cursor's own SDK (S186; other-agents.md,
// What each agent offers): a conversation's turns, by its id, as Ruddr's
// transcript lines (transcript_lines.mjs), one JSON object a line on its
// output, read from the store Cursor's CLI writes, never written.
//
//   reader.mjs <conversation id> [--follow] [--chats <folder>]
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
import { watch } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { chatFolderOf } from './chat_store.mjs';
import { readLines } from './conversation.mjs';

const poll = 2000;

const args = process.argv.slice(2);
const follow = args.includes('--follow');
const at = args.indexOf('--chats');
const chats = at >= 0 ? args[at + 1] : join(homedir(), '.cursor', 'chats');
const id = args.find((arg, place) => !arg.startsWith('--') && args[place - 1] !== '--chats');
if (!id || !chats) {
  process.stderr.write('reader.mjs <conversation id> [--follow] [--chats <folder>]\n');
  process.exit(64);
}

// Each line given, by its id, as it was given.
const given = new Map();

// Writes each of [lines] not given as it is now.
function give(lines) {
  const out = [];
  for (const line of lines) {
    const text = JSON.stringify(line);
    if (given.get(line.id) === text) continue;
    given.set(line.id, text);
    out.push(`${text}\n`);
  }
  if (out.length > 0) process.stdout.write(out.join(''));
}

let folder = chatFolderOf(chats, id);
if (!follow) {
  if (!folder) {
    process.stderr.write(`no conversation ${id} in ${chats}\n`);
    process.exit(2);
  }
  try {
    give(await readLines(folder));
  } catch (error) {
    process.stderr.write(`${id}: ${error?.message ?? error}\n`);
    process.exit(1);
  }
  // Once what it wrote is out, whatever the SDK holds open.
  await new Promise((done) => process.stdout.write('', done));
  process.exit(0);
}

// Following: each change of the folder reads the store again, one read at
// a time, a change meanwhile reading again after it.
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
      folder ??= chatFolderOf(chats, id);
      if (!folder) continue;
      try {
        give(await readLines(folder));
        failed = false;
      } catch {
        // Caught mid-write, or gone a moment as it's written anew: the
        // next change, or the next poll, reads it again.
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

// Its folder watched before it's read, so a write while the read runs
// reads again after it.
watchFolder();
await readAgain();
// Until its folder is there to watch, as for a conversation whose chat
// the CLI hasn't written yet, or once its watch or its last read failed,
// it looks again at each [poll], watching first.
setInterval(() => {
  if (watcher && !failed) return;
  watchFolder();
  void readAgain();
}, poll);
