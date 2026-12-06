// A Grok conversation read once, as the reader and the kit's sanitizer
// read it (S317, from S186's Cursor reader): its session's store opened,
// its turns read by Cursor's SDK (Agent.messages.list), and made Ruddr's
// transcript lines.
import { Agent } from '@cursor/sdk';
import { openSession } from './session_store.mjs';
import { linesOf } from './transcript_lines.mjs';

// The lines of the conversation whose session is in [folder], as its
// store holds it now, the blobs [withheld] read as none.
export async function readLines(folder, { withheld } = {}) {
  const session = openSession(folder, { withheld });
  try {
    const messages = await Agent.messages.list(session.id, {
      runtime: 'local',
      cwd: session.cwd,
      store: session.store,
    });
    return linesOf(session, messages.map((message) => message.message));
  } finally {
    session.close();
  }
}
