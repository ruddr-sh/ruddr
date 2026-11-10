#!/usr/bin/env node
// Captures one element of a design page, in a state and a theme, through headless Chromium's
// DevTools protocol, for comparing the app's captures with the page's drawings.
//
// Usage: node page-shot.mjs <page.html> <out.png> [--hash d-chat] [--el '#dk'] [--size 1600x1000]
//          [--dark] [--hide '.pin,.note'] [--scale 1] [--eval '<js run before the shot>']
//
// The folder above the page's is served over http on a free port, since snap Chromium can't read the
// host's /tmp, with the `[hidden]` rule the artifact host would add. The profile lives under ~ and is removed in every case. --scale sets the CSS
// variable --k on the element's parent, which the pages use to fit a drawing to the column.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';

const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : fallback;
};
const flag = (name) => args.includes(name);
const [page, out] = args.filter((a, i) => !a.startsWith('--') && !(i > 0 && args[i - 1].startsWith('--') && !['--dark'].includes(args[i - 1])));
if (!page || !out) {
  console.error('usage: page-shot.mjs <page.html> <out.png> [--hash h] [--el sel] [--size WxH] [--dark] [--hide sels] [--scale k] [--eval js]');
  process.exit(64);
}
const [width, height] = opt('--size', '1600x1000').split('x').map(Number);
const element = opt('--el', 'body');
const hide = opt('--hide', '');
const scale = opt('--scale', '');
const extra = opt('--eval', '');
const hash = opt('--hash', '');

// The folder above the page's, so a page's styles from a sibling folder, such as ../shell/app.css, load.
const root = path.dirname(path.dirname(path.resolve(page)));
const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.png': 'image/png', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.json': 'application/json' };
const server = http.createServer((req, res) => {
  const file = path.join(root, decodeURIComponent(new URL(req.url, 'http://x').pathname));
  if (!file.startsWith(root) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, { 'content-type': types[path.extname(file)] ?? 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const url = `http://127.0.0.1:${server.address().port}/${path.basename(path.dirname(path.resolve(page)))}/${path.basename(page)}${hash ? '#' + hash : ''}`;

const profile = fs.mkdtempSync(path.join(os.homedir(), 'page-shot-'));
const chrome = spawn(process.env.CHROME_PATH ?? 'chromium', [
  '--headless=new', '--remote-debugging-port=0', '--no-first-run', '--no-default-browser-check',
  '--disable-gpu', '--disable-dev-shm-usage', '--disable-extensions', '--hide-scrollbars',
  `--user-data-dir=${profile}`, 'about:blank',
], { detached: true, stdio: ['ignore', 'pipe', 'pipe'] });

const devtools = await new Promise((resolve, reject) => {
  let seen = '';
  const timer = setTimeout(() => reject(new Error('Chromium printed no DevTools address')), 20000);
  chrome.stderr.on('data', (chunk) => {
    seen += chunk;
    const match = /DevTools listening on (ws:\/\/\S+)/.exec(seen);
    if (match) {
      clearTimeout(timer);
      resolve(match[1]);
    }
  });
});

let code = 0;
const ws = new WebSocket(devtools);
try {
  await new Promise((resolve, reject) => {
    ws.addEventListener('open', resolve);
    ws.addEventListener('error', () => reject(new Error('the DevTools socket failed')));
  });
  let next = 0;
  const pending = new Map();
  const loads = [];
  ws.addEventListener('message', (event) => {
    const message = JSON.parse(event.data);
    if (message.id && pending.has(message.id)) {
      pending.get(message.id)(message);
      pending.delete(message.id);
    } else if (message.method === 'Page.loadEventFired') {
      loads.splice(0).forEach((resolve) => resolve());
    }
  });
  const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
    const id = ++next;
    const timer = setTimeout(() => reject(new Error(`${method} timed out`)), 30000);
    pending.set(id, (message) => {
      clearTimeout(timer);
      if (message.error) reject(new Error(`${method}: ${message.error.message}`));
      else resolve(message.result);
    });
    ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
  });

  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const call = (method, params) => send(method, params, sessionId);
  await call('Page.enable');
  await call('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
  await call('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: flag('--dark') ? 'dark' : 'light' }] });
  const loaded = new Promise((resolve) => loads.push(resolve));
  await call('Page.navigate', { url });
  await loaded;
  const evaluate = async (expression) => {
    const result = await call('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
    if (result.exceptionDetails) throw new Error(`page script failed: ${result.exceptionDetails.text}`);
    return result.result.value;
  };
  // A page's source is its content only: the artifact host adds the skeleton, and with it the rule
  // that hides what the page's states switch off.
  await evaluate(`(() => { const s = document.createElement('style'); s.textContent = '[hidden]{display:none!important}'; document.head.append(s); })()`);
  await evaluate('document.fonts.ready.then(() => true)');
  if (hide) await evaluate(`(() => { const s = document.createElement('style'); s.textContent = ${JSON.stringify(hide)} + '{visibility:hidden!important}'; document.head.append(s); })()`);
  if (scale) await evaluate(`document.querySelector(${JSON.stringify(element)}).parentElement.style.setProperty('--k', ${JSON.stringify(scale)})`);
  if (extra) await evaluate(extra);
  await evaluate('new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(r, 300))))');
  const box = await evaluate(`(() => { const e = document.querySelector(${JSON.stringify(element)}); if (!e) return null; e.scrollIntoView({ block: 'start' }); const r = e.getBoundingClientRect(); return { x: r.x + scrollX, y: r.y + scrollY, width: r.width, height: r.height }; })()`);
  if (!box) throw new Error(`no element ${element} on the page`);
  const shot = await call('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true, clip: { ...box, scale: 1 } });
  fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true });
  fs.writeFileSync(out, Buffer.from(shot.data, 'base64'));
  console.log(`${out}: ${Math.round(box.width)}×${Math.round(box.height)} of ${element}${hash ? ' at #' + hash : ''}${flag('--dark') ? ', dark' : ''}`);
} catch (error) {
  console.error(`page-shot: ${error.message}`);
  code = 1;
} finally {
  ws.close();
  try { process.kill(-chrome.pid, 'SIGKILL'); } catch { /* already gone */ }
  server.close();
  fs.rmSync(profile, { recursive: true, force: true });
}
process.exit(code);
