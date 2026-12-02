// What Cursor's launch and hooks read and stamp (S276; platform.md, What
// every machine needs: hooks need neither GNU's `date` nor `jq`), on the
// Node Cursor's CLI carries, which its reader runs on too (`reader.mjs`;
// `hooks/cursor/node.sh` finds it). Each line they give the file of their
// lines goes there whole, one JSON object a line, at the millisecond, in
// UTC, as `date -u +%Y-%m-%dT%H:%M:%S.%3NZ` wrote it: its follower puts
// it into the chat's transcript where its time falls among its store's
// (`--hook-lines`).
//
//   hook.mjs stop <lines>              a turn's stop, its hook's input
//                                      piped in: what it ran on, then its
//                                      end
//   hook.mjs compacted [<lines>]       a summary as it starts; prints
//                                      when, in milliseconds since the
//                                      epoch
//   hook.mjs launched <lines> <model>  what its launch names it runs on
//   hook.mjs login <lines>             its turn ended on Cursor's login
//   hook.mjs session <path> <source>   prints its terminal's label of the
//                                      session, `{path, source, at}`, `at`
//                                      in milliseconds, the server's form
//   hook.mjs ready <pid>               hc's events for its terminal piped
//                                      in, past their snapshot
//                                      (`ready.sh`)
//
// A line it can't write goes unwritten, quietly, as the hooks' did.
import { appendFileSync } from 'node:fs';
import { createInterface } from 'node:readline';
import { runs } from './runs.mjs';

const [what, ...args] = process.argv.slice(2);
const now = new Date();
const at = now.toISOString();

// Gives [lines] to the end of the file [file], each a JSON line, at once.
function give(file, lines) {
  if (!file) return;
  try {
    appendFileSync(file, lines.map((line) => `${JSON.stringify(line)}\n`).join(''));
  } catch {
    // Unwritten, as a hook's line was.
  }
}

// What was piped in, whole.
async function piped() {
  let text = '';
  for await (const chunk of process.stdin) text += chunk;
  return text;
}

// A stop's lines at [at], its hook's input [text]: what its turn ran on,
// its model and generation, when both are named; then its end, by its
// generation, else by its time, with its model and its tokens, in, out,
// read from the cache and written to it, each that's a number, none when
// none is. An input it can't read still ends the turn.
function stopLines(text, at) {
  let input;
  try {
    input = JSON.parse(text);
  } catch {
    input = undefined;
  }
  if (input === null) input = {};
  if (typeof input !== 'object' || Array.isArray(input)) {
    return [{ type: 'turnEnded', id: `stop:${at}`, at }];
  }
  const { model, generation_id: generation } = input;
  const lines = [];
  if (typeof model === 'string' && typeof generation === 'string') {
    lines.push({ type: 'runsOn', id: `runsOn:${generation}`, at, model });
  }
  const tokens = Object.fromEntries(
    Object.entries({
      input: input.input_tokens,
      output: input.output_tokens,
      cacheRead: input.cache_read_tokens,
      cacheWrite: input.cache_write_tokens,
    }).filter(([, count]) => typeof count === 'number'),
  );
  const named = typeof generation === 'string' && /^[0-9A-Za-z-]+$/.test(generation);
  lines.push({
    type: 'turnEnded',
    id: `stop:${named ? generation : at}`,
    at,
    model: typeof model === 'string' ? model : null,
    tokens: Object.keys(tokens).length > 0 ? tokens : null,
  });
  return lines;
}

// Follows hc's events piped in, past their snapshot, which `ready.sh`
// read: the first title writes hc's status `idle` to its terminal,
// RUDDR_TTY, and ends; a heartbeat once [pid], the agent, has gone ends.
async function ready(pid) {
  for await (const line of createInterface({ input: process.stdin, crlfDelay: Infinity })) {
    let event;
    try {
      event = JSON.parse(line);
    } catch {
      continue;
    }
    const method = event?.method;
    if (method === 'event' && event?.params?.type === 'title') {
      try {
        appendFileSync(process.env.RUDDR_TTY || '/dev/null', '\x1b]7501;state=idle:app=cursor\x07');
      } catch {
        // Its terminal gone, there's no one to tell.
      }
      process.exit(0);
    }
    if (method === 'heartbeat' && !runs(Number(pid))) process.exit(0);
  }
}

switch (what) {
  case 'stop':
    give(args[0], stopLines(await piped(), at));
    break;
  case 'compacted':
    give(args[0], [{ type: 'compacted', id: `compacted:${at}`, at }]);
    process.stdout.write(`${now.getTime()}\n`);
    break;
  case 'launched':
    give(args[0], [{ type: 'runsOn', id: `launch:${at}`, at, model: args[1] }]);
    break;
  case 'login':
    give(args[0], [{ type: 'turnEnded', id: `login:${at}`, at, failure: 'login' }]);
    break;
  case 'session':
    process.stdout.write(`${JSON.stringify({ path: args[0], source: args[1], at: now.getTime() })}\n`);
    break;
  case 'ready':
    await ready(args[0]);
    break;
  default:
    process.stderr.write('usage: hook.mjs stop|compacted|launched|login|session|ready …\n');
    process.exit(64);
}
