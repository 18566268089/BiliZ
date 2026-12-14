import test from 'node:test';
import assert from 'node:assert/strict';
import { createPreviewHandler, sampleWav } from '../scripts/preview.mjs';
import { allVideos, addTracks, nextIndex, restoreQueue, PreviewGroups, PreviewLayouts } from '../preview/model.js';

test('multi-part import deduplicates and restores only known track identities', () => {
  const first = addTracks([], allVideos[0]);
  assert.equal(first.length, 2);
  assert.deepEqual(addTracks(first, allVideos[0]), first);
  assert.deepEqual(restoreQueue(JSON.stringify([first[0].key, 'unknown', first[0].key])), [first[0]]);
  assert.deepEqual(restoreQueue('bad json'), []);
});
test('queue navigation wraps and shuffle does not repeat the current item', () => {
  assert.equal(nextIndex(1, 2), 0);
  assert.equal(nextIndex(0, 2, {direction:-1}), 1);
  assert.equal(nextIndex(0, 0), -1);
  for (let i = 0; i < 3; i++) assert.notEqual(nextIndex(i, 3, {shuffle:true, random:() => .5}), i);
});
test('preview grouping preserves unique tracks and independent playback snapshots', () => {
  const tracks = addTracks(addTracks([], allVideos[0]), allVideos[1]);
  const library = new PreviewGroups(tracks);
  const a = library.create('音乐');
  const b = library.create('播客');
  assert.equal(library.inGroup('ungrouped').length, 3);
  assert.throws(() => library.create('音乐'));
  assert.throws(() => library.create('未分组'));
  const keys = new Set(tracks.slice(0,2).map(t => t.key));
  assert.equal(library.move(keys, a.id), 2);
  const active = library.inGroup(a.id);
  library.move(new Set([tracks[0].key]), b.id);
  library.rename(b.id, '访谈');
  library.delete(a.id);
  assert.equal(active.length, 2);
  assert.equal(library.inGroup('all').length, 3);
  assert.equal(library.inGroup('ungrouped').length, 2);
  const restored = new PreviewGroups(tracks, library.serialize());
  assert.equal(restored.name(b.id), '访谈');
  assert.equal(restored.inGroup(b.id).length, 1);
  restored.remove(new Set([tracks[0].key]));
  assert.equal(restored.inGroup(b.id).length, 0);
  assert.equal(restored.inGroup('all').length, 2);
});
test('preview independently remembers group and item layouts', () => {
  const layouts = new PreviewLayouts(null);
  assert.equal(layouts.groups, 'list');
  assert.equal(layouts.items, 'list');
  layouts.set('groups', 'grid');
  assert.equal(layouts.items, 'list');
  layouts.set('items', 'grid');
  const restored = new PreviewLayouts(layouts.serialize());
  assert.equal(restored.groups, 'grid');
  assert.equal(restored.items, 'grid');
  restored.set('items', 'list');
  assert.equal(restored.groups, 'grid');
  assert.equal(new PreviewLayouts('invalid').items, 'list');
});
test('test audio has a valid PCM header and 12-second duration', () => {
  const wav = sampleWav();
  assert.equal(wav.toString('ascii', 0, 4), 'RIFF');
  assert.equal(wav.toString('ascii', 8, 12), 'WAVE');
  assert.equal(wav.readUInt32LE(40) / wav.readUInt32LE(28), 12);
});
test('request handler serves UI and range audio but never exposes workspace files', async () => {
  const handler = createPreviewHandler();
  async function request(url, {method = 'GET', headers = {}} = {}) {
    const result = {status:200, headers:{}, body:Buffer.alloc(0)};
    const response = {
      setHeader(name, value) { result.headers[name.toLowerCase()] = value; },
      writeHead(status, values = {}) { result.status = status; for (const [k,v] of Object.entries(values)) this.setHeader(k,v); },
      end(body) { result.body = body == null ? Buffer.alloc(0) : Buffer.from(body); },
    };
    await handler({url, method, headers}, response); return result;
  }
  const page = await request('/');
  assert.equal(page.status, 200); assert.match(page.body.toString(), /login-dialog/);
  const audio = await request('/sample.wav', {headers:{range:'bytes=0-43'}});
  assert.equal(audio.status, 206); assert.equal(audio.body.length, 44);
  assert.equal((await request('/sample.wav', {headers:{range:'bytes=999999999-'}})).status, 416);
  const head = await request('/sample.wav', {method:'HEAD'});
  assert.equal(head.status, 200); assert.equal(head.body.length, 0);
  assert.equal((await request('/lib/bili_api.dart')).status, 404);
  assert.equal((await request('/..%2fREADME.md')).status, 404);
  assert.equal((await request('/', {method:'POST'})).status, 405);
});
