// A Cursor conversation read once, as the reader and the kit's sanitizer
// read it (S186): its chat's store opened, its turns read by Cursor's SDK
// (Agent.messages.list), and made Ruddr's transcript lines.
import { Agent } from '@cursor/sdk';
import { openChat } from './chat_store.mjs';
import { linesOf } from './transcript_lines.mjs';

// The lines of the conversation whose chat is in [folder], as its store
// holds it now, the blobs [withheld] read as none.
export async function readLines(folder, { withheld } = {}) {
  const chat = openChat(folder, { withheld });
  try {
    const messages = await Agent.messages.list(chat.id, {
      runtime: 'local',
      cwd: chat.cwd,
      store: chat.store,
    });
    return linesOf(chat, messages.map((message) => message.message));
  } finally {
    chat.close();
  }
}
