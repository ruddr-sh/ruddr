// A Cursor chat's store as the CLI writes it, read only, as Cursor's SDK
// reads one (S186; other-agents.md, What each agent offers): the CLI keeps
// each chat in `<chats>/<its folder's hash>/<its id>/`, its `store.db`'s
// `blobs` holding the conversation's checkpoints by id and its `meta` row
// the chat's latest root, and its `meta.json` the chat's folder and title.
// The SDK reads them through its own store interface, LocalAgentStore,
// which is how it's told where they are: nothing here decodes a blob.
import { DatabaseSync } from 'node:sqlite';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { composeLocalAgentStore } from '@cursor/sdk';

// The folder of the chat [id] among [chats]' folders, as the CLI made it;
// null for none.
export function chatFolderOf(chats, id) {
  let folders;
  try {
    folders = readdirSync(chats, { withFileTypes: true });
  } catch {
    return null;
  }
  for (const entry of folders) {
    if (!entry.isDirectory()) continue;
    const folder = join(chats, entry.name, id);
    if (existsSync(join(folder, 'store.db'))) return folder;
  }
  return null;
}

// The chat in [folder] as it stands now: its id, its folder of work, its
// title, the model it last used, and a store the SDK reads it from,
// closed by [close]. The store's file is opened afresh for each read, so
// one the CLI wrote anew, as a resume may, reads as it is now. The blobs
// whose ids are [withheld] read as none, as the kit's sanitizer asks
// which the conversation's turns need (kit_store.mjs).
export function openChat(folder, { withheld = new Set() } = {}) {
  const db = new DatabaseSync(join(folder, 'store.db'), { readOnly: true });
  try {
    const row = db.prepare('SELECT value FROM meta WHERE key = ?').get('0');
    if (!row) throw new Error(`${folder}/store.db has no meta row`);
    const meta = JSON.parse(Buffer.from(row.value, 'hex').toString('utf8'));
    let file = {};
    try {
      file = JSON.parse(readFileSync(join(folder, 'meta.json'), 'utf8'));
    } catch {
      // A chat whose meta.json isn't written yet has no title.
    }
    const agent = {
      agentId: meta.agentId,
      cwd: file.cwd ?? '',
      status: 'idle',
      name: meta.name,
      createdAt: meta.createdAt,
      updatedAt: file.updatedAtMs ?? meta.createdAt,
      latestCheckpoint: { schemaVersion: 1, rootBlobId: meta.latestRootBlobId },
      sdkMetadata: { blobEncryptionKey: meta.blobEncryptionKey },
    };
    const blob = db.prepare('SELECT data FROM blobs WHERE id = ?');
    const refused = (what) => async () => {
      throw new Error(`Cursor's store is read only here: ${what}`);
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
          const found = blob.get(blobId);
          return found ? new Uint8Array(found.data) : null;
        },
        list: async () => ({
          items: db
            .prepare('SELECT id FROM blobs ORDER BY id')
            .all()
            .map((found) => found.id),
        }),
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
    return {
      id: agent.agentId,
      cwd: agent.cwd,
      title: file.title ?? null,
      model: meta.lastUsedModel ?? null,
      store,
      close: () => db.close(),
    };
  } catch (error) {
    db.close();
    throw error;
  }
}
