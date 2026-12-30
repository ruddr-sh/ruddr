// A Grok conversation read as the reader and the kit's sanitizer read it
// (S317, from S186's Cursor reader): its session's store opened, its turns
// read by Cursor's SDK (Agent.messages.list), and made Ruddr's transcript
// lines.
import { Agent } from './sdk.mjs';
import { openSession } from './session_store.mjs';
import { linesOf, Told } from './transcript_lines.mjs';

// The turns of [session] in [store], as the SDK reads them.
async function turnsOf(session, store) {
  const messages = await Agent.messages.list(session.id, {
    runtime: 'local',
    cwd: session.cwd,
    store,
  });
  return messages.map((message) => message.message);
}

// The turns of [session] from the [from]th on, read alone (S880): null unless
// they are shown to be there whole, as the SDK says nothing of a part it isn't
// given. Each is of the one form known (session_store.mjs's partsOf), its
// message there, and as many steps as its blob names. Null too where the SDK
// fails on them, as it may on a store that lacks a part it needs: whatever
// fails here, the whole read says whether it's the session's own.
async function turnsFrom(session, from) {
  let slice;
  let turns;
  try {
    slice = session.from(from);
    if (!slice) return null;
    turns = await turnsOf(session, slice.store);
  } catch {
    return null;
  }
  const whole =
    turns.length === slice.steps.length &&
    turns.every((turn, place) => {
      const read = jsonOf(turn)?.agentConversationTurn;
      return read?.userMessage && (read.steps ?? []).length === slice.steps[place];
    });
  return whole ? turns : null;
}

const jsonOf = (turn) => (typeof turn?.toJson === 'function' ? turn.toJson() : turn);

// The lines of the conversation whose session is in [folder], as its
// store holds it now, the blobs [withheld] read as none.
export async function readLines(folder, { withheld } = {}) {
  const session = openSession(folder, { withheld });
  try {
    return linesOf(session, await turnsOf(session, session.store));
  } finally {
    session.close();
  }
}

// A conversation read again and again as its session grows (S880): whole the
// first time, as Grok's store holds it, then from where the last read stopped,
// so a read costs what the session gained, never what it holds. Its store lists
// the ids of its turns, each its content's hash: those of the turns read before
// that still stand, all but the last, which may have grown, are read no more.
// It's read whole, in that same read, whenever going on isn't shown to give
// all: once a turn changed, as a compaction or a rewind changes them, or the
// store was written anew; and where the turns read alone aren't whole
// ([turnsFrom]), or the last one alone wasn't what the whole read gave.
export class Conversation {
  #ids = [];
  #told = new Told();

  // The lines of the session in [folder] from the last turn read before on,
  // with the session's own; [whole] when they are all of its lines.
  async read(folder) {
    try {
      const session = openSession(folder);
      try {
        return (await this.#readOn(session)) ?? (await this.#readWhole(session));
      } finally {
        session.close();
      }
    } catch (error) {
      this.#forget();
      throw error;
    }
  }

  // Its lines from where the last read stopped; null when they aren't shown to
  // be all there is from there.
  async #readOn(session) {
    const from = this.#ids.length;
    const ids = session.turns;
    const stands =
      from > 0 && from < ids.length && this.#ids.every((id, place) => id === ids[place]);
    const turns = stands ? await turnsFrom(session, from) : null;
    if (!turns) return null;
    this.#ids = ids.slice(0, -1);
    return { lines: linesOf(session, turns, { from, told: this.#told }), whole: false };
  }

  async #readWhole(session) {
    this.#forget();
    const turns = await turnsOf(session, session.store);
    const lines = linesOf(session, turns, { told: this.#told });
    const ids = session.turns;
    const last = ids.length - 1;
    const alone = turns.length === ids.length && last > 0 && (await turnsFrom(session, last));
    if (alone && same(alone[0], turns[last])) {
      this.#ids = ids.slice(0, last);
    } else {
      this.#forget();
    }
    return { lines, whole: true };
  }

  // Has the next read be whole.
  #forget() {
    this.#ids = [];
    this.#told = new Told();
  }
}

const same = (one, other) => JSON.stringify(jsonOf(one)) === JSON.stringify(jsonOf(other));
