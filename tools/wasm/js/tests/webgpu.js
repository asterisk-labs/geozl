// Run the browser WebGPU checks in headless Chrome.
// CHROME selects the executable. CHROME_FLAGS adds browser flags.
// GEOZL_WASM_BITS selects the module, 64 or 32.

import {spawn} from 'node:child_process';
import {mkdtemp, readFile, rm} from 'node:fs/promises';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import path from 'node:path';

const LIMIT = 300; // seconds
const TYPES = {'.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm'};
const CHROME = {
  darwin: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  win32: 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
}[process.platform] ?? 'google-chrome';

const folders = {
  golden: process.env.GEOZL_GOLDEN_DIR,
  package: path.join(import.meta.dirname, '..'),
};
if (!folders.golden) throw new Error('GEOZL_GOLDEN_DIR is required');

let end;
const ended = new Promise((resolve) => (end = resolve));
const giveUp = (reason) => {
  console.log(reason);
  end(1);
};

const server = createServer(async (request, response) => {
  const url = new URL(request.url, 'http://localhost');
  if (request.method === 'POST') {
    let text = '';
    for await (const part of request) text += part;
    response.end();
    if (text) console.log(text);
    if (url.pathname === '/end') end(url.searchParams.get('failed') === '0' ? 0 : 1);
    return;
  }
  const [, folder, ...rest] = decodeURIComponent(url.pathname).split('/');
  try {
    const body = await readFile(path.join(folders[folder], ...rest));
    response.writeHead(200, {'content-type': TYPES[path.extname(url.pathname)] ?? 'application/octet-stream'});
    response.end(body);
  } catch {
    response.writeHead(404).end();
  }
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));

const profile = await mkdtemp(path.join(tmpdir(), 'geozl-webgpu-'));
const browser = spawn(
  process.env.CHROME ?? CHROME,
  [
    '--headless=new',
    `--user-data-dir=${profile}`,
    '--no-first-run',
    '--disable-background-networking',
    ...(process.env.CHROME_FLAGS ?? '').split(' ').filter(Boolean),
    `http://localhost:${server.address().port}/package/tests/webgpu.html?bits=${process.env.GEOZL_WASM_BITS ?? '64'}`,
  ],
  {stdio: ['ignore', 'ignore', 'pipe']},
);
let said = '';
browser.stderr?.on('data', (text) => (said = `${said}${text}`.slice(-4000)));
const closed = new Promise((resolve) => browser.once('exit', resolve).once('error', resolve));
const early = () => giveUp('the browser closed before the end');
browser.once('exit', early).once('error', ({message}) => giveUp(message));
const timer = setTimeout(() => giveUp(`no answer in ${LIMIT} seconds`), 1000 * LIMIT);

process.exitCode = await ended;
if (process.exitCode !== 0) console.log(`The browser said\n${said}`);
clearTimeout(timer);
browser.off('exit', early).kill();
await closed;
// On a Mac the updater of Chrome can keep this pipe open for minutes.
browser.stderr?.destroy();
server.close();
server.closeAllConnections();
await rm(profile, {recursive: true, force: true, maxRetries: 5});
