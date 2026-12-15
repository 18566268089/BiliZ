import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFile } from 'node:fs/promises';

// A DOM/event contract smoke test without a WebDriver, emulator, network,
// or real Android notifications. The actual HTML is also built separately.
test('preview layout switch, multi-select, notification controls share one player', async () => {
  const model = await readFile(new URL('../preview/model.js', import.meta.url), 'utf8');
  const app = await readFile(new URL('../preview/app.js', import.meta.url), 'utf8');
  const elements = new Map();
  const storage = new Map();
  const handlers = {};
  function element(id) {
    if (!elements.has(id)) {
      const listeners = {};
      const attrs = new Map();
      elements.set(id, {
        id, innerHTML:'', textContent:'', hidden:id === 'notification-shade',
        paused:true, currentTime:0, duration:12, ended:false, value:'0',
        classList:{toggle(){}},
        setAttribute(k,v){attrs.set(k,v);}, getAttribute(k){return attrs.get(k);},
        removeAttribute(k){attrs.delete(k);},
        addEventListener(k,v){listeners[k]=v;},
        emit(k){listeners[k]?.();},
        play(){this.paused=false;this.emit('play');return Promise.resolve();},
        pause(){this.paused=true;this.emit('pause');},
        load(){this.currentTime=0;},
        click(){return this.onclick?.();},
        hasAttribute(k){return attrs.has(k);},
        showModal(){this.open=true;}, close(){this.open=false;},
        querySelectorAll(){return [];},
      });
    }
    return elements.get(id);
  }
  const document = {getElementById:element, addEventListener:(k,v)=>handlers[k]=v};
  const context = vm.createContext({
    document, localStorage:{
      getItem:k=>storage.get(k)??null, setItem:(k,v)=>storage.set(k,v),
    },
    console, setInterval(){}, setTimeout(){}, clearTimeout(){},
  });
  vm.runInContext(model.replace(/^\uFEFF?export /gm,'')+'\n'+app.replace(/^\uFEFF?import[^\r\n]*\r?\n/,''), context);
  const click = (dataset={}, attributes=[]) => handlers.click({
    target:{closest:()=>({dataset,hasAttribute:k=>attributes.includes(k)})}
  });
  element('demo-login').click();
  assert.match(element('content').innerHTML,/音乐收藏/);
  click({area:'groups',layout:'grid'});
  assert.match(element('content').innerHTML,/groups-grid/);
  click({folder:'music'});
  assert.match(element('content').innerHTML,/cards-list/);
  click({area:'items',layout:'grid'});
  assert.match(element('content').innerHTML,/items-grid/);
  click({},['data-select']);
  click({},['data-select-all']);
  assert.match(element('bulk').innerHTML,/已选择 4 个视频/);
  click({},['data-add-selected']);
  element('tab-queue').click();
  assert.match(element('content').innerHTML,/groups-grid/);
  click({scope:'all'});
  assert.match(element('content').innerHTML,/items-grid/);
  click({track:'0'});
  assert.equal(element('audio').paused,false);
  element('show-notification').click();
  assert.match(element('shade-media').innerHTML,/正在播放/);
  assert.doesNotMatch(element('shade-media').innerHTML,/cover-badge/);
  assert.match(element('shade-media').innerHTML,/media-art/);
  assert.match(element('shade-media').innerHTML,/aria-expanded="false"/);
  assert.doesNotMatch(element('shade-media').innerHTML,/<b>BiliZ/);
  assert.equal(element('shade-media').innerHTML.match(/class="media-art"/g).length, 1);
  element('shade-toggle').click();
  assert.match(element('shade-media').innerHTML,/cover-badge/);
  assert.match(element('shade-media').innerHTML,/aria-expanded="true"/);
  element('shade-play').click();
  assert.equal(element('audio').paused,true);
  assert.match(element('shade-media').innerHTML,/已暂停/);
  element('shade-play').click();
  assert.equal(element('audio').paused,false);
  element('shade-next').click();
  assert.match(element('shade-media').innerHTML,/归途/);
  assert.match(element('now-title').textContent,/归途/);
  element('shade-seek').value='7';
  element('shade-seek').oninput();
  element('audio').emit('timeupdate');
  assert.equal(element('seek').value,'7');
  assert.match(element('shade-media').innerHTML,/aria-expanded="true"/);
  element('close-notification').click();
  element('show-notification').click();
  assert.match(element('shade-media').innerHTML,/aria-expanded="false"/);
  assert.deepEqual(JSON.parse(storage.get('bili-preview-layouts')), {groups:'grid',items:'grid'});
});
