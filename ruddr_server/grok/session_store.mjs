// A Grok session's store as Grok writes it, read only, as Cursor's SDK
// reads one (S317, from S186's Cursor reader; other-agents.md, What each
// agent offers; grok/p2 B): Grok keeps each session in
// `<sessions>/<its id>/`, its `session.sqlite` Cursor's blob store, its
// `cursorDiskKV` holding the conversation's checkpoints by id, each as
// `agentKv:blob:<id>`, and its `ItemTable` the session's manifest,
// `agentHost:sessionManifest`, which names its latest root, and the model
// its turns take, `agentHost:turnModel`; its `meta.json` the session's
// folders and title. The SDK reads them through its own store interface,
// LocalAgentStore, which is how it's told where they are. Nothing here
// decodes a blob, but the goal its latest root holds, which the SDK keeps
// to itself (S531, from S530's probe; goalIn).
import { DatabaseSync } from 'node:sqlite';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { composeLocalAgentStore } from '@cursor/sdk';

// How long, in milliseconds, a read waits on a store another connection
// holds, as Grok's own connection waits on one (rusqlite's default): a
// connection that shares Grok's store waits as Grok's does (L430).
export const storeWait = 5000;

// The key of blob [id] in the store's cursorDiskKV.
const blobKey = (id) => `agentKv:blob:${id}`;

// The folder of session [id] among [sessions], as Grok made it; null for
// none.
export function sessionFolderOf(sessions, id) {
  const folder = join(sessions, id);
  return existsSync(join(folder, 'session.sqlite')) ? folder : null;
}

// What a session whose store holds no manifest yet throws, as a new
// session's store is there before its manifest (S317's probe): no
// conversation yet.
export class NoManifest extends Error {}

// The session in [folder] as it stands now: its id, its folder of work, its
// title, the model its turns take and the context it gives them, the value
// of its `context` setting, `272k` (S348), and a store the SDK reads it from,
// closed by [close]. The store's file is opened afresh for each read, so
// one Grok wrote anew reads as it is now. The blobs whose ids are
// [withheld] read as none, as the kit's sanitizer asks which the
// conversation's turns need (kit_store.mjs). A store busy as Grok writes
// it, rebuilds its log's index or ends, is waited on (storeWait), so its
// read answers after it, never "database is locked" (L430).
export function openSession(folder, { withheld = new Set() } = {}) {
  const db = new DatabaseSync(join(folder, 'session.sqlite'), {
    readOnly: true,
    timeout: storeWait,
  });
  try {
    const item = (key) =>
      db.prepare('SELECT value FROM ItemTable WHERE key = ?').get(key)?.value;
    const manifestText = item('agentHost:sessionManifest');
    if (manifestText === undefined) {
      throw new NoManifest(`${folder}/session.sqlite has no manifest yet`);
    }
    const manifest = JSON.parse(manifestText);
    let turnModel = null;
    try {
      turnModel = JSON.parse(item('agentHost:turnModel') ?? 'null');
    } catch {
      // One cut short names no model.
    }
    let file = {};
    try {
      file = JSON.parse(readFileSync(join(folder, 'meta.json'), 'utf8'));
    } catch {
      // A session whose meta.json isn't written yet has no title.
    }
    const agent = {
      agentId: manifest.sessionId,
      cwd: file.workspacePaths?.[0] ?? '',
      status: 'idle',
      name: file.title,
      createdAt: manifest.createdAtMs,
      updatedAt: file.updatedAtMs ?? manifest.createdAtMs,
      latestCheckpoint: {
        schemaVersion: 1,
        rootBlobId: manifest.latestRootBlobIdHex,
      },
      sdkMetadata: {},
    };
    const blob = db.prepare('SELECT value FROM cursorDiskKV WHERE key = ?');
    const refused = (what) => async () => {
      throw new Error(`Grok's store is read only here: ${what}`);
    };
    const store = composeLocalAgentStore({
      agents: {
        get: async ({ agentId }) => (agentId === agent.agentId ? agent : null),
        list: async () => ({ items: [agent] }),
        create: refused('agents.create'),
        update: refused('agents.update'),
        delete: refused('agents.delete'),
      },
      checkpoints: {
        get: async ({ blobId }) => {
          if (withheld.has(blobId)) return null;
          const found = blob.get(blobKey(blobId));
          if (!found) return null;
          return typeof found.value === 'string'
            ? new Uint8Array(Buffer.from(found.value, 'utf8'))
            : new Uint8Array(found.value);
        },
        // Every blob's id, as the SDK reads a conversation's turns only
        // through the ids it lists (S317's probe).
        list: async () => ({ items: blobIdsOf(db) }),
        create: refused('checkpoints.create'),
        update: refused('checkpoints.update'),
        delete: refused('checkpoints.delete'),
      },
      runs: {
        get: async () => null,
        list: async () => ({ items: [] }),
        create: refused('runs.create'),
        update: refused('runs.update'),
        delete: refused('runs.delete'),
      },
      runEvents: {
        append: refused('runEvents.append'),
        list: async () => ({ items: [] }),
        delete: refused('runEvents.delete'),
      },
    });
    let goal = null;
    if (!withheld.has(manifest.latestRootBlobIdHex)) {
      const root = blob.get(blobKey(manifest.latestRootBlobIdHex));
      if (root) goal = goalIn(root.value);
    }
    return {
      id: agent.agentId,
      cwd: agent.cwd,
      title: file.title ?? null,
      model: turnModel?.modelId ?? null,
      context: contextOf(turnModel),
      goal,
      store,
      close: () => db.close(),
    };
  } catch (error) {
    db.close();
    throw error;
  }
}

// The context [turnModel], a store's `agentHost:turnModel`, gives its
// turns: its `context` setting's value, as `gpt-6-luna[context=272k]` names
// it; null for a model that takes no such setting, as Composer 2.5.
export function contextOf(turnModel) {
  const parameters = Array.isArray(turnModel?.parameters) ? turnModel.parameters : [];
  const context = parameters.find((parameter) => parameter?.id === 'context')?.value;
  return typeof context === 'string' && context !== '' ? context : null;
}

// The ids of the blobs the store [db] holds, in order.
export function blobIdsOf(db) {
  return db
    .prepare("SELECT key FROM cursorDiskKV WHERE key LIKE 'agentKv:blob:%' ORDER BY key")
    .all()
    .map((found) => found.key.slice(blobKey('').length));
}

// The goal a conversation's root, the blob [value], holds (S531, from
// S530's probe of Grok 2.0.25): its ConversationStateStructure's
// `goal_state`, field 32, a GoalState, which Cursor's SDK reads but
// doesn't export, read here from its wire format: its id (2), objective
// (3), status (4), the rounds in a row with no call (5), its time
// active in milliseconds (6), its goal turns (8) and the tokens it added
// (11). Null for a root that holds none, or one it can't read.
export function goalIn(value) {
  const bytes =
    typeof value === 'string' ? Buffer.from(value, 'utf8') : Buffer.from(value);
  try {
    const goal = fieldsOf(bytes).filter((field) => field.number === 32).at(-1);
    if (!goal || !Buffer.isBuffer(goal.value)) return null;
    const read = {};
    for (const field of fieldsOf(goal.value)) read[field.number] = field.value;
    const text = (number) =>
      Buffer.isBuffer(read[number]) ? read[number].toString('utf8') : null;
    const count = (number) => (typeof read[number] === 'number' ? read[number] : null);
    return {
      goalId: text(2),
      objective: text(3) ?? '',
      status: goalStatuses[count(4) ?? 0] ?? 'unknown',
      idleRounds: count(5) ?? 0,
      activeMs: count(6),
      continuations: count(8) ?? 0,
      tokens: count(11),
    };
  } catch {
    return null;
  }
}

// GoalState's statuses, by their numbers.
const goalStatuses = ['unknown', 'active', 'paused', 'complete', 'cleared'];

// The fields of a protocol buffer message, [bytes], in order: each its
// number and its value, a varint's as a number, a length's bytes as a
// Buffer, a fixed one's bytes.
function fieldsOf(bytes) {
  const fields = [];
  let at = 0;
  const varint = () => {
    let value = 0;
    let scale = 1;
    for (;;) {
      if (at >= bytes.length) throw new Error('a varint cut short');
      const byte = bytes[at];
      at += 1;
      value += (byte & 0x7f) * scale;
      scale *= 128;
      if ((byte & 0x80) === 0) return value;
    }
  };
  while (at < bytes.length) {
    const tag = varint();
    const number = Math.floor(tag / 8);
    switch (tag % 8) {
      case 0:
        fields.push({ number, value: varint() });
        break;
      case 1:
        fields.push({ number, value: bytes.subarray(at, at + 8) });
        at += 8;
        break;
      case 2: {
        const length = varint();
        if (at + length > bytes.length) throw new Error('a field cut short');
        fields.push({ number, value: bytes.subarray(at, at + length) });
        at += length;
        break;
      }
      case 5:
        fields.push({ number, value: bytes.subarray(at, at + 4) });
        at += 4;
        break;
      default:
        throw new Error(`no such wire type: ${tag % 8}`);
    }
  }
  return fields;
}
