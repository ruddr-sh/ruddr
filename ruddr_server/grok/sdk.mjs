// Cursor's SDK, which the reader and the kit's sanitizer read Grok's store
// through, out of the folder Ruddr's server fetched it into from npm
// (S575; lib/src/grok/grok_sdk.dart), as `--sdk <folder>` names it: the
// folder's own `sdk.mjs` gives it, so Node finds the packages beside that.
// It's never beside the reader, whose folder a build of Ruddr hands out.
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const place = process.argv.indexOf('--sdk');
const folder = place < 0 ? undefined : process.argv[place + 1];
if (!folder) {
  process.stderr.write("--sdk <folder>: where Cursor's SDK is\n");
  process.exit(64);
}

export const { Agent, composeLocalAgentStore } = await import(
  pathToFileURL(join(folder, 'sdk.mjs')).href
);
