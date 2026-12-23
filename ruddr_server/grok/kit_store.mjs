#!/usr/bin/env node
// A Grok session made a kit's recording (S317, as S186's made Cursor's
// chats; test/contract/kits/README.md): of its store, only the blobs its
// conversation's turns need, as the reader reads them, each of the others
// left out, as a session's loaded context is, each kept with each hidden
// text as a stand-in of its length, so what it holds keeps its length and
// its place; written whole into a store of its own, `session.sqlite`, its
// manifest and the model its turns take as Grok wrote them, hidden too;
// and its `meta.json`, hidden. Nothing of a blob left out stays in the
// file.
//
//   kit_store.mjs <session folder> <kit's session folder> <hides as JSON>
//                 --sdk <folder>
//
// `--sdk` is where Cursor's SDK is (sdk.mjs). The hides are
// `{text: stand-in}`, each stand-in as long as its text in UTF-8
// (tool/sanitize_recording.dart's sameLength). It prints how many blobs it
// kept and left out.
import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { readLines } from './conversation.mjs';
import { blobIdsOf, storeWait } from './session_store.mjs';

// The rows of its ItemTable the reader reads: its manifest, and the model
// its turns take.
const items = ['agentHost:sessionManifest', 'agentHost:turnModel'];

const [folder, into, hidesJson] = process.argv.slice(2);
if (!folder || !into || !hidesJson) {
  process.stderr.write('kit_store.mjs <session folder> <kit\'s session folder> <hides as JSON> --sdk <folder>\n');
  process.exit(64);
}
mkdirSync(into, { recursive: true });
const out = join(into, 'session.sqlite');
const hides = Object.entries(JSON.parse(hidesJson)).map(([text, standIn]) => {
  const from = Buffer.from(text, 'utf8');
  const to = Buffer.from(standIn, 'utf8');
  if (from.length !== to.length) {
    throw new Error(`a stand-in of ${to.length} bytes for a text of ${from.length}`);
  }
  return [from, to];
});

const source = new DatabaseSync(join(folder, 'session.sqlite'), {
  readOnly: true,
  timeout: storeWait,
});
const ids = blobIdsOf(source);

// Each blob left out in turn, beside those left out already: kept out
// when the turns still read as they do whole.
const whole = JSON.stringify(await readLines(folder));
const withheld = new Set();
for (const id of ids) {
  withheld.add(id);
  let same = false;
  try {
    same = JSON.stringify(await readLines(folder, { withheld })) === whole;
  } catch {
    same = false;
  }
  if (!same) withheld.delete(id);
}

// [data] with each hidden text as its stand-in.
function hidden(data) {
  let bytes = Buffer.from(data);
  for (const [from, to] of hides) {
    let at = bytes.indexOf(from);
    while (at >= 0) {
      to.copy(bytes, at);
      at = bytes.indexOf(from, at + to.length);
    }
  }
  return bytes;
}

rmSync(out, { force: true });
const kit = new DatabaseSync(out);
kit.exec('CREATE TABLE ItemTable (key TEXT UNIQUE ON CONFLICT REPLACE, value BLOB)');
kit.exec('CREATE TABLE cursorDiskKV (key TEXT UNIQUE ON CONFLICT REPLACE, value BLOB)');
const putBlob = kit.prepare('INSERT INTO cursorDiskKV (key, value) VALUES (?, ?)');
const getBlob = source.prepare('SELECT value FROM cursorDiskKV WHERE key = ?');
let kept = 0;
for (const id of ids) {
  if (withheld.has(id)) continue;
  const key = `agentKv:blob:${id}`;
  const value = getBlob.get(key).value;
  // A blob Grok writes as text stays text, hidden as its text.
  putBlob.run(
    key,
    typeof value === 'string'
      ? hidden(Buffer.from(value, 'utf8')).toString('utf8')
      : hidden(value),
  );
  kept++;
}
const putItem = kit.prepare('INSERT INTO ItemTable (key, value) VALUES (?, ?)');
const getItem = source.prepare('SELECT value FROM ItemTable WHERE key = ?');
for (const key of items) {
  const row = getItem.get(key);
  if (!row) continue;
  putItem.run(
    key,
    typeof row.value === 'string'
      ? hidden(Buffer.from(row.value, 'utf8')).toString('utf8')
      : hidden(row.value),
  );
}
kit.close();
source.close();
writeFileSync(
  join(into, 'meta.json'),
  hidden(readFileSync(join(folder, 'meta.json'))),
);
process.stdout.write(`kept ${kept} blobs, left out ${withheld.size}\n`);
