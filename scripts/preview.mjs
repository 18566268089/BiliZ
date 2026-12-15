import http from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { spawn } from 'node:child_process';

const assets = new Map([
  ['/', ['index.html', 'text/html; charset=utf-8']],
  ['/biliz-mascot.png', ['../platform-config/icons/mipmap-xxxhdpi/ic_launcher.png', 'image/png']],
  ['/style.css', ['style.css', 'text/css; charset=utf-8']],
  ['/app.js', ['app.js', 'text/javascript; charset=utf-8']],
  ['/model.js', ['model.js', 'text/javascript; charset=utf-8']],
]);
export function sampleWav(voice = 0) {
  const rate = 22050, seconds = 12, samples = rate * seconds;
  const data = Buffer.alloc(44 + samples * 2);
  data.write('RIFF'); data.writeUInt32LE(data.length - 8, 4); data.write('WAVEfmt ', 8);
  data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22);
  data.writeUInt32LE(rate, 24); data.writeUInt32LE(rate * 2, 28); data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34);
  data.write('data', 36); data.writeUInt32LE(samples * 2, 40);
  const root = [220, 246.94, 261.63, 293.66, 329.63, 349.23][Math.abs(voice) % 6];
  for (let i = 0; i < samples; i++) {
    const t = i / rate, phrase = (t % 3) / 3;
    const envelope = Math.sin(Math.PI * phrase) ** 2 * Math.min(1, t * 5, (seconds - t) * 5);
    const signal = Math.sin(2 * Math.PI * root * t) + .35 * Math.sin(2 * Math.PI * root * 1.5 * t);
    data.writeInt16LE(Math.round(signal * envelope * 1700), 44 + i * 2);
  }
  return data;
}
export function createPreviewHandler() {
  const samples = new Map();
  return async (req, res) => {
    res.setHeader('X-BiliVideo-Preview', '1');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Cache-Control', 'no-store');
    if (!['GET', 'HEAD'].includes(req.method)) { res.writeHead(405, {Allow:'GET, HEAD'}); res.end(); return; }
    try {
      const url = new URL(req.url, 'http://127.0.0.1');
      if (url.pathname === '/health') { res.writeHead(200, {'Content-Type':'text/plain'}); res.end(req.method === 'HEAD' ? undefined : 'BiliVideo preview'); return; }
      let buffer, type;
      if (url.pathname === '/sample.wav') {
        const candidate = Number(url.searchParams.get('voice') ?? 0);
        const voice = Number.isSafeInteger(candidate) ? Math.abs(candidate) % 6 : 0;
        if (!samples.has(voice)) samples.set(voice, sampleWav(voice));
        buffer = samples.get(voice); type = 'audio/wav'; res.setHeader('Accept-Ranges', 'bytes');
      } else {
        const asset = assets.get(url.pathname);
        if (!asset) { res.writeHead(404); res.end(); return; }
        buffer = await readFile(new URL(`../preview/${asset[0]}`, import.meta.url)); type = asset[1];
      }
      if (req.headers.range && url.pathname === '/sample.wav') {
        const range = /^bytes=(\d+)-(\d*)$/.exec(req.headers.range);
        const start = range ? Number(range[1]) : -1;
        const end = range && range[2] ? Math.min(Number(range[2]), buffer.length - 1) : buffer.length - 1;
        if (start < 0 || start >= buffer.length || end < start) { res.writeHead(416, {'Content-Range':`bytes */${buffer.length}`}); res.end(); return; }
        res.writeHead(206, {'Content-Type':type, 'Content-Length':end - start + 1, 'Content-Range':`bytes ${start}-${end}/${buffer.length}`});
        res.end(req.method === 'HEAD' ? undefined : buffer.subarray(start, end + 1)); return;
      }
      res.writeHead(200, {'Content-Type':type, 'Content-Length':buffer.length}); res.end(req.method === 'HEAD' ? undefined : buffer);
    } catch { res.writeHead(500); res.end('Preview server error'); }
  };
}
export function createPreviewServer() { return http.createServer(createPreviewHandler()); }
if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  const index = process.argv.indexOf('--port');
  const port = index >= 0 ? Number(process.argv[index + 1]) : 4178;
  if (!Number.isInteger(port) || port < 1024 || port > 65535) { console.error('Port must be between 1024 and 65535.'); process.exit(1); }
  const server = createPreviewServer();
  server.on('error', error => { console.error(error.code === 'EADDRINUSE' ? `Port ${port} is occupied. Try start-preview.cmd -Port ${port + 1}` : error.message); process.exitCode = 1; });
  server.listen(port, '127.0.0.1', () => {
    const url = `http://127.0.0.1:${port}`;
    console.log(`BiliVideo mobile preview: ${url}\nDemo data and locally generated test audio. No Android emulator required.\nKeep this window open. Press Ctrl+C to stop.`);
    if (process.argv.includes('--open')) {
      const [command, args] = process.platform === 'win32'
        ? ['rundll32.exe', ['url.dll,FileProtocolHandler', url]]
        : process.platform === 'darwin' ? ['open', [url]] : ['xdg-open', [url]];
      const child = spawn(command, args, {stdio:'ignore', detached:true, windowsHide:true});
      child.on('error', () => console.log(`Open this URL in your browser: ${url}`)); child.unref();
    }
  });
  for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => { server.closeAllConnections(); server.close(() => process.exit(0)); });
}
