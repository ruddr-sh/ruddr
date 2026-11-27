#!/usr/bin/env node
// Cursor's account, read as your Cursor status line reads it (S187;
// other-agents.md, Usage, read alike, p2 A): the dashboard endpoint its
// usage comes from, asked with the login Cursor's CLI keeps, and its
// answer on one line of output, `{"usage": <the answer>}`, else
// `{"error": "<why>"}`, which the server reads (CursorAccount). It writes
// nothing else, and the login never leaves this process but to Cursor.
//
//   usage.mjs
//
// The login is `cursor/auth.json` in XDG_CONFIG_HOME, else `~/.config`.
// CURSOR_USAGE_URL names another endpoint, for tests.
import { readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const endpoint =
  process.env.CURSOR_USAGE_URL ??
  'https://api2.cursor.sh/aiserver.v1.DashboardService/GetCurrentPeriodUsage';

function say(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}

const config = process.env.XDG_CONFIG_HOME || join(homedir(), '.config');
let token;
try {
  token = JSON.parse(readFileSync(join(config, 'cursor', 'auth.json'), 'utf8')).accessToken;
} catch {
  token = undefined;
}
if (typeof token !== 'string' || token === '') {
  say({ error: 'Cursor has no login: run `cursor-agent login`' });
  process.exit(0);
}

try {
  const answer = await fetch(endpoint, {
    method: 'POST',
    headers: {
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
      'connect-protocol-version': '1',
    },
    body: '{}',
    signal: AbortSignal.timeout(20000),
  });
  if (!answer.ok) {
    say({ error: `Cursor's usage answered ${answer.status}` });
  } else {
    say({ usage: await answer.json() });
  }
} catch (error) {
  say({ error: `Cursor's usage didn't answer: ${error?.name ?? 'error'}` });
}
