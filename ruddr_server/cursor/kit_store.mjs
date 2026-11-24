#!/usr/bin/env node
// A Cursor chat made a kit's recording (S186; test/contract/kits/
// README.md): of its store, only the blobs its conversation's turns need,
// as the reader reads them, each of the others left out, as a session's
// loaded context is, each kept with each hidden text as a stand-in of its
// length, so what it holds keeps its length and its place; written whole
// into a store of its own, `store.sqlite`, its `meta` rows as the CLI
// wrote them, hidden too; and its `meta.json`, hidden. Nothing of a blob left out stays in
// the file.
//
//   kit_store.mjs <chat folder> <kit's chat folder> <hides as JSON>
//
// The hides are `{text: stand-in}`, each stand-in as long as its text in
// UTF-8 (tool/sanitize_recording.dart's sameLength). It prints how many
// blobs it kept and left out.
import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { readLines } from './conversation.mjs';

const [folder, into, hidesJson] = process.argv.slice(2);
if (!folder || !into || !hidesJson) {
  process.stderr.write('kit_store.mjs <chat folder> <kit\'s chat folder> <hides as JSON>\n');
  process.exit(64);
}
mkdirSync(into, { recursive: true });
const out = join(into, 'store.sqlite');
const hides = Object.entries(JSON.parse(hidesJson)).map(([text, standIn]) => {
  const from = Buffer.from(text, 'utf8');
  const to = Buffer.from(standIn, 'utf8');
  if (from.length !== to.length) {
    throw new Error(`a stand-in of ${to.length} bytes for a text of ${from.length}`);
  }
  return [from, to];
});

const source = new DatabaseSync(join(folder, 'store.db'), { readOnly: true });
const ids = source.prepare('SELECT id FROM blobs ORDER BY id').all().map((row) => row.id);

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
kit.exec('CREATE TABLE blobs (id TEXT PRIMARY KEY, data BLOB)');
kit.exec('CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)');
const putBlob = kit.prepare('INSERT INTO blobs (id, data) VALUES (?, ?)');
const getBlob = source.prepare('SELECT data FROM blobs WHERE id = ?');
let kept = 0;
for (const id of ids) {
  if (withheld.has(id)) continue;
  putBlob.run(id, hidden(getBlob.get(id).data));
  kept++;
}
const putMeta = kit.prepare('INSERT INTO meta (key, value) VALUES (?, ?)');
for (const row of source.prepare('SELECT key, value FROM meta ORDER BY key').all()) {
  // A row the CLI writes as its JSON in hex, hidden as its text.
  const hex = typeof row.value === 'string' && /^([0-9a-f]{2})+$/.test(row.value);
  putMeta.run(
    row.key,
    hex
      ? hidden(Buffer.from(row.value, 'hex')).toString('hex')
      : hidden(Buffer.from(String(row.value), 'utf8')).toString('utf8'),
  );
}
kit.close();
source.close();
writeFileSync(
  join(into, 'meta.json'),
  hidden(readFileSync(join(folder, 'meta.json'))),
);
process.stdout.write(`kept ${kept} blobs, left out ${withheld.size}\n`);
