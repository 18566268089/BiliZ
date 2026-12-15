import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { sampleWav } from './preview.mjs';

const root = new URL('../preview/', import.meta.url);
const [html, css, app, model] = await Promise.all(['index.html','style.css','app.js','model.js'].map(file => readFile(new URL(file, root), 'utf8')));
const audio = `data:audio/wav;base64,${sampleWav().toString('base64')}`;
const bundled = `const DEMO_AUDIO = ${JSON.stringify(audio)};\n${model.replace(/^\uFEFF?export /gm, '')}\n${app.replace(/^\uFEFF?import[^\r\n]*\r?\n/, '').replace(/audio\.src = `\/sample\.wav\?voice=\$\{[^\n]+\}`;/, 'audio.src = DEMO_AUDIO;')}`;
if (bundled.includes('audio.src = `/sample.wav')) throw new Error('Could not inline demo audio.');
if (/^\s*import\s+\{[^\r\n]*\}\s+from\s/m.test(bundled)) throw new Error('Could not inline preview module.');
const mascot = await readFile(new URL('../platform-config/icons/mipmap-xxxhdpi/ic_launcher.png', root));
const output = html.replace('<link rel="stylesheet" href="/style.css">', `<style>${css.replace('/biliz-mascot.png', 'data:image/png;base64,' + mascot.toString('base64'))}</style>`)
  .replace('<script type="module" src="/app.js"></script>', `<script type="module">${bundled.replace(/<\/script/gi, '<\\/script')}</script>`);
const target = new URL('mobile-preview.html', root);
await writeFile(target, output, 'utf8');
console.log(`Standalone mobile preview: ${fileURLToPath(target)}\nOpen this HTML directly. No server or Android runtime required.`);
