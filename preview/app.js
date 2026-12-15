import { folders, allVideos, tracksFor, addTracks, nextIndex, restoreQueue, PreviewGroups, PreviewLayouts } from './model.js';
const $ = id => document.getElementById(id);
const audio = $('audio');
function read(key) { try { return localStorage.getItem(key); } catch { return null; } }
const library = new PreviewGroups(restoreQueue(read('bili-preview-queue')), read('bili-preview-groups'));
const layouts = new PreviewLayouts(read('bili-preview-layouts'));
const state = { loggedIn: read('bili-preview-login') === 'yes', tab: 'favorites', folder: null, scope: null, queue: [...library.tracks], index: -1, repeat: 'none', shuffle: false, selecting: false, selected: new Set() };
const escape = text => String(text).replace(/[&<>"']/g, c => ({ '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;' }[c]));
let toastTimer;
function toast(message) { $('toast').textContent = message; $('toast').hidden = false; clearTimeout(toastTimer); toastTimer = setTimeout(() => { $('toast').hidden = true; }, 2300); }
function save() {
  try {
    localStorage.setItem('bili-preview-queue', JSON.stringify(library.tracks.map(t => t.key)));
    localStorage.setItem('bili-preview-groups', library.serialize());
    localStorage.setItem('bili-preview-login', state.loggedIn ? 'yes' : 'no');
    localStorage.setItem('bili-preview-layouts', layouts.serialize());
  } catch { toast('浏览器未允许保存，刷新后数据可能丢失'); }
}
function empty(symbol, title, button = '') { return `<div class="empty"><div class="empty-symbol">${symbol}</div><div>${title}</div>${button}</div>`; }
const visible = () => state.scope === 'active' ? state.queue : library.inGroup(state.scope ?? 'all');
const scopeName = () => state.scope === 'active' ? '当前播放队列' : library.name(state.scope);
function clearSelection() { state.selecting = false; state.selected.clear(); }
function openScope(id) { state.scope = id; clearSelection(); render(); $('content').scrollTop = 0; }
function layoutSwitch(area) {
  return `<span class="layout-switch" aria-label="排列方式">${['list','grid'].map(mode => `<button data-layout="${mode}" data-area="${area}" class="${layouts[area] === mode ? 'active' : ''}" aria-pressed="${layouts[area] === mode}" title="${mode === 'list' ? '列表排列' : '网格排列'}" aria-label="${mode === 'list' ? '列表排列' : '网格排列'}">${mode === 'list' ? '☷' : '▦'}</button>`).join('')}</span>`;
}
function wrapCards(html, area) {
  return `<div class="${layouts[area] === 'grid' ? 'cards-grid ' + area + '-grid' : 'cards-list'}">${html}</div>`;
}
function groupRow(id, color, extra = '') {
  return `<button class="group-row" data-scope="${escape(id)}"><span class="group-cover ${color}">${id === 'all' ? '≡' : '▱'}</span><span class="group-info"><strong>${escape(library.name(id))}</strong><small>${library.inGroup(id).length} 首音频${layouts.groups === 'list' ? extra : ''}</small></span><span class="chevron">›</span></button>`;
}
function folderRow(folder, i) {
  return `<button class="group-row" data-folder="${folder.id}"><span class="group-cover ${['rose','blue','neutral'][i%3]}">▱</span><span class="group-info"><strong>${escape(folder.name)}</strong><small>${folder.videos.length} 个视频</small></span><span class="chevron">›</span></button>`;
}
function selectionTools(ids) {
  const all = ids.length && ids.every(id => state.selected.has(id));
  return `<div class="queue-tools select-tools"><button class="check ${all || state.selected.size ? 'checked' : ''}" data-select-all aria-label="全选">${all ? '✓' : state.selected.size ? '−' : ''}</button><button class="text-button" data-select-all>全选</button><span>已选 ${state.selected.size}/${ids.length}</span></div>`;
}
function render() {
  $('account').textContent = state.loggedIn ? '体验' : '登录';
  $('account').title = state.loggedIn ? '退出示例账号' : '使用示例账号';
  $('queue-count').textContent = library.tracks.length;
  $('tab-favorites').classList.toggle('active', state.tab === 'favorites');
  $('tab-queue').classList.toggle('active', state.tab === 'queue');
  $('bulk').hidden = true;
  const folder = folders.find(f => f.id === state.folder);
  if (state.tab === 'favorites') {
    if (!state.loggedIn) {
      $('heading').innerHTML = '<h2>我的收藏</h2><p class="subtitle">从收藏的视频，发现想听的声音</p>';
      $('content').innerHTML = empty('♡', '收藏里的好声音，值得再听一次', '<button class="primary" data-login>登录示例账号</button>');
    } else if (!folder) {
      $('heading').innerHTML = `<div class="layout-heading"><div><h2>我的收藏</h2><p class="subtitle">${folders.length} 个收藏夹</p></div>${layoutSwitch('groups')}</div>`;
      $('content').innerHTML = wrapCards(folders.map(folderRow).join(''), 'groups');
    } else {
      $('heading').innerHTML = `<div class="detail-heading"><button class="back" data-back>‹</button><div><h2>${state.selecting ? '选择视频' : escape(folder.name)}</h2><p class="subtitle">${folder.videos.length} 个视频 · 示例收藏</p></div>${state.selecting ? '<button class="text-button" data-cancel-selection>取消</button>' : ''}</div>` +
        (state.selecting ? selectionTools(folder.videos.map(v => v.id)) : `<div class="queue-tools"><button class="pill" data-select ${folder.videos.length ? '' : 'disabled'}>多选</button><button class="primary" data-add-all ${folder.videos.length ? '' : 'disabled'}>全部加入</button>${layoutSwitch('items')}</div>`);
      $('content').innerHTML = folder.videos.length ? wrapCards(folder.videos.map(v => {
        const added = tracksFor(v).every(t => library.tracks.some(q => q.key === t.key));
        const chosen = state.selected.has(v.id);
        const keyAttr = state.selecting ? `data-pick-favorite="${v.id}"` : `data-add="${v.id}"`;
        return `<article class="track library-track ${chosen ? 'current' : ''}">${state.selecting ? `<button class="check ${chosen ? 'checked' : ''}" ${keyAttr} aria-label="选择视频">${chosen ? '✓' : ''}</button>` : ''}<button class="cover ${v.color}" ${keyAttr} aria-label="${escape(v.title)}">♪</button><div class="track-info" ${keyAttr}><div class="track-title">${escape(v.title)}</div><div class="track-owner">${escape(v.owner)} · ${v.parts ? `${v.parts.length} 个分P` : v.genre}</div></div>${state.selecting ? '' : `<button class="add ${added ? 'added' : ''}" data-add="${v.id}" aria-label="添加视频">${added ? '✓' : '+'}</button>`}</article>`;
      }).join(''), 'items') : empty('♫','这个收藏夹还没有视频');
      if (state.selecting) {
        $('bulk').hidden = false;
        $('bulk').innerHTML = `<div><strong>已选择 ${state.selected.size} 个视频</strong><small>已有音频自动跳过</small></div><button class="primary" data-add-selected ${state.selected.size ? '' : 'disabled'}>加入播放列表</button>`;
      }
    }
  } else if (state.scope === null) {
    $('heading').innerHTML = `<div class="layout-heading"><div><h2>播放列表</h2><p class="subtitle">${library.tracks.length} 首音频 · ${library.groups.length} 个自建分组</p></div>${layoutSwitch('groups')}</div>`;
    $('content').innerHTML = wrapCards(groupRow('all', 'blue', ' · 汇总所有分组') + groupRow('ungrouped', 'neutral', ' · 新增音频默认放入'), 'groups') +
      `<div class="group-heading"><strong>我的分组</strong><button class="pill" data-new-group>＋ 新建分组</button></div>` +
      wrapCards(library.groups.map((g,i) => groupRow(g.id, ['rose','green','amber','blue'][i%4])).join(''), 'groups') +
      (library.groups.length ? '' : '<p class="group-hint">还没有自建分组，点击「新建分组」开始整理</p>');
  } else {
    const tracks = visible();
    const current = state.queue[state.index]?.key;
    const all = tracks.length && tracks.every(t => state.selected.has(t.key));
    const isCustom = library.groups.some(g => g.id === state.scope);
    $('heading').innerHTML = `<div class="detail-heading"><button class="back" data-back>‹</button><div><h2>${state.selecting ? '选择音频' : escape(scopeName())}</h2><p class="subtitle">${state.selecting ? escape(scopeName()) + ' · ' : isCustom ? '自建分组 · ' : ''}${tracks.length} 首音频</p></div>${state.selecting ? '<button class="text-button" data-cancel-selection>取消</button>' : isCustom ? '<button class="add" data-manage>⋮</button>' : ''}</div>` +
      (state.selecting ? `<div class="queue-tools select-tools"><button class="check ${all || state.selected.size ? 'checked' : ''}" data-select-all aria-label="全选">${all ? '✓' : state.selected.size ? '−' : ''}</button><button class="text-button" data-select-all>全选</button><span>已选 ${state.selected.size}/${tracks.length}</span></div>` :
      `<div class="queue-tools"><button class="primary" data-play-all ${tracks.length ? '' : 'disabled'}>▶ 播放全部</button><button class="pill" data-select ${tracks.length ? '' : 'disabled'}>多选</button>${layoutSwitch('items')}</div>`);
    $('content').innerHTML = tracks.length ? wrapCards(tracks.map((t,i) => {
      const chosen = state.selected.has(t.key);
      return `<article class="track library-track ${chosen || (!state.selecting && t.key === current) ? 'current' : ''}">${state.selecting ? `<button class="check ${chosen ? 'checked' : ''}" data-pick="${i}" aria-label="选择音频">${chosen ? '✓' : ''}</button>` : ''}<button class="cover ${t.color}" ${state.selecting ? 'data-pick' : 'data-track'}="${i}" aria-label="${escape(t.label)}">${t.key === current ? '♫' : '♪'}</button><div class="track-info" ${state.selecting ? 'data-pick' : 'data-track'}="${i}"><div class="track-title">${escape(t.label)}</div><div class="track-owner">${escape(t.owner)}</div></div>${state.selecting ? '' : `<button class="add" data-options="${i}" aria-label="音频操作">⋮</button>`}</article>`;
    }).join(''), 'items') + '<p class="group-hint">已显示全部音频</p>' : empty('≡', '这个分组还没有音频', state.scope === 'all' || state.scope === 'ungrouped' ? '<button class="primary" data-browse>去看看收藏</button>' : '<button class="primary" data-back>返回分组</button>');
    if (state.selecting) {
      $('bulk').hidden = false;
      $('bulk').innerHTML = `<div><strong>已选择 ${state.selected.size} 首</strong><small>选择批量操作</small></div><button class="pill danger" data-remove-selected ${state.selected.size ? '' : 'disabled'}>移除</button><button class="primary" data-move-selected ${state.selected.size ? '' : 'disabled'}>移动分组</button>`;
    }
  }
  const current = state.queue[state.index];
  $('now-title').textContent = current?.label ?? '让喜欢的声音响起来';
  $('now-owner').textContent = current?.owner ?? '从收藏中添加音频';
  $('now-cover').className = `mini-cover ${current?.color ?? 'rose'}`;
  for (const id of ['previous', 'play', 'next']) $(id).disabled = !state.queue.length;
  $('seek').disabled = !current;
  $('shuffle').classList.toggle('selected', state.shuffle);
  $('shuffle').setAttribute('aria-pressed', String(state.shuffle));
  $('repeat').textContent = `循环：${({none:'关闭', all:'列表', one:'单曲'})[state.repeat]}`;
  $('repeat').classList.toggle('selected', state.repeat !== 'none');
  updatePlay();
}
function formatClock(seconds) { return '0:' + String(Math.floor(seconds || 0)).padStart(2,'0'); }
let shadeExpanded = false;
const sampleCover = `<svg viewBox="0 0 130 130" aria-hidden="true"><linearGradient id="sky" x2=".25" y2="1"><stop stop-color="#8a66a7"/><stop offset=".57" stop-color="#ff9e9e"/><stop offset="1" stop-color="#ffe2ac"/></linearGradient>
<clipPath id="cover"><rect width="130" height="130" rx="22"/></clipPath>
<g id="art" clip-path="url(#cover)">
<rect width="130" height="130" fill="url(#sky)"/><circle cx="41" cy="46" r="21" fill="#fff0cf"/>
<path fill="#e88493" d="M0 73L26 56L49 70L85 50L130 63V92H0Z"/>
<path fill="#935781" d="M0 84L21 70L49 83L90 66L130 86V130H0Z"/>
<path fill="#4a3157" d="M0 104Q40 87 81 104L130 82V130H0Z"/>
<g transform="translate(57 88) rotate(37)"><path d="M-7-36Q-23-36-18-18C-12-5-29-9-27 12C-24 38 24 38 27 12C29-9 12-5 18-18Q23-36 7-36Z" fill="#f5ac67" stroke="#522f49" stroke-width="4"/>
<circle cy="-8" r="10" fill="#4f2940" stroke="#ffe4a8" stroke-width="2"/>
<path d="M-4-19V-86L-7-90V-104H7V-90L4-86V-19M-11 11H11V16H-11Z" fill="#48263e"/>
<path d="M-2-87V12M1-87V12" stroke="#fff3d7" stroke-width=".7"/></g>
<path d="M0 4Q27 7 42 25M17 10L30 3" fill="none" stroke="#63395c" stroke-width="3"/>
<g fill="#ffdeeb"><circle cx="7" cy="15" r="7"/><circle cx="20" cy="8" r="8"/><circle cx="33" cy="18" r="5"/><circle cx="39" cy="8" r="4"/><circle cx="50" cy="30" r="3"/><circle cx="114" cy="69" r="3"/><circle cx="18" cy="62" r="2"/><circle cx="94" cy="108" r="4"/></g></g>
</svg>`;
function renderShade() {
  if ($('notification-shade').hidden) return;
  const t = state.queue[state.index];
  if (!t) {
    $('shade-media').innerHTML = '<div class="shade-empty">暂无正在播放的音频<br>请先从播放列表播放一首</div>';
    return;
  }
  const glyph = path => `<svg width="24" height="24" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="${path}"/></svg>`;
  $('shade-media').innerHTML = `<article class="media-card${shadeExpanded ? '' : ' compact'}">
    <button class="media-top" id="shade-toggle" aria-expanded="${shadeExpanded}" aria-label="${audio.paused ? '已暂停' : '正在播放'}，${shadeExpanded ? '收起' : '展开'}播放器"><svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path d="M3 6l5 5 5-5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></button>
    <button class="media-info" id="shade-open-app"><span class="media-art">${sampleCover}${shadeExpanded ? '<i class="cover-badge"></i>' : ''}</span>
      <span><strong>${escape(t.label)}</strong><small>${escape(t.owner)}</small></span></button>
    <div class="shade-progress"><input id="shade-seek" type="range" min="0" max="12" step=".1" value="${audio.currentTime || 0}" aria-label="通知栏播放进度"><div><span id="shade-time">${formatClock(audio.currentTime)}</span><span>0:12</span></div></div>
    <div class="media-controls"><button id="shade-prev" aria-label="上一首">${glyph('M5 5h3v14H5z M19 5L9 12l10 7z')}</button><button id="shade-play" class="media-play" aria-label="${audio.paused ? '播放' : '暂停'}">${glyph(audio.paused ? 'M6 3l14 9-14 9z' : 'M5 4h5v16H5z M14 4h5v16h-5z')}</button><button id="shade-next"  aria-label="下一首">${glyph('M16 5h3v14h-3z M5 5l10 7-10 7z')}</button></div>
  </article>`;
  $('shade-toggle').onclick = () => { shadeExpanded = !shadeExpanded; renderShade(); };
  $('shade-open-app').onclick = () => { $('notification-shade').hidden = true; state.tab = 'queue'; openScope('active'); };
  $('shade-prev').onclick = () => $('previous').click();
  $('shade-play').onclick = () => $('play').click();
  $('shade-next').onclick = () => $('next').click();
  $('shade-seek').oninput = () => { if (Number.isFinite(audio.duration)) audio.currentTime = Number($('shade-seek').value); };
}
function updatePlay() {
  $('play').textContent = audio.paused ? '▶' : 'Ⅱ';
  $('play').setAttribute('aria-label', audio.paused ? '播放' : '暂停');
  renderShade();
}
$('show-notification').onclick = () => { shadeExpanded = false; $('notification-shade').hidden = false; renderShade(); };
$('close-notification').onclick = () => { $('notification-shade').hidden = true; };
async function play(index) {
  if (index < 0 || index >= state.queue.length) return;
  state.index = index;
  audio.src = `/sample.wav?voice=${allVideos.findIndex(v => v.id === state.queue[index].id)}`;
  render();
  try { await audio.play(); } catch (e) { if (e.name !== 'AbortError') toast('音频未能播放，请再次点击播放'); }
}
function playView(index) { const snapshot = [...visible()]; if (snapshot.length) { state.queue = snapshot; play(index); } }
function stop() { audio.pause(); audio.removeAttribute('src'); audio.load(); state.index = -1; $('elapsed').textContent = '0:00'; $('seek').value = '0'; }
function addMany(videos) {
  const before = library.tracks.length;
  for (const video of videos) library.tracks = addTracks(library.tracks, video);
  clearSelection();
  if (state.index < 0) state.queue = [...library.tracks];
  save(); render();
  toast(library.tracks.length === before ? '已在播放列表中' : `已加入 ${library.tracks.length - before} 首音频 · 未分组`);
}
function add(video) { if (video) addMany([video]); }
function remove(keys) {
  const current = state.queue[state.index]?.key;
  library.remove(keys);
  state.queue = state.queue.filter(t => !keys.has(t.key));
  if (keys.has(current)) stop(); else state.index = state.queue.findIndex(t => t.key === current);
  clearSelection(); save(); render(); toast(`已移除 ${keys.size} 首音频`);
}
const modal = $('group-dialog');
function showModal(html, sheet = false) {
  modal.classList.toggle('sheet', sheet); modal.innerHTML = html;
  if (!modal.open) modal.showModal();
}
function closeModal() { modal.close(); }
function nameDialog(group = null, moveKeys = null, previous = null) {
  showModal(`<h2>${group ? '重命名分组' : '新建分组'}</h2><form id="name-form"><input id="group-name" maxlength="40" placeholder="例如：轻音乐" value="${escape(group?.name ?? '')}" required><p id="name-error" class="error"></p><button class="primary">${group ? '保存' : '创建'}</button><button type="button" class="text-button" id="name-cancel">取消</button></form>`);
  $('group-name').focus();
  $('name-cancel').onclick = () => moveKeys ? moveDialog(moveKeys, previous) : closeModal();
  $('name-form').onsubmit = e => {
    e.preventDefault();
    const value = $('group-name').value;
    const error = library.validateName(value, group?.id);
    if (error) { $('name-error').textContent = error; return; }
    let id = group?.id;
    if (group) library.rename(id, value); else id = library.create(value).id;
    save(); render(); toast(group ? '已重命名' : '已创建分组');
    if (moveKeys) moveDialog(moveKeys, id); else closeModal();
  };
}
function moveDialog(keys, target = null) {
  const options = [{id:'ungrouped',name:'未分组'}, ...library.groups];
  showModal(`<h2>移动到分组</h2><p>已选 ${keys.size} 首音频 · 移动后不会重复添加</p><div class="move-options">${options.map(g => {
    const same = [...keys].every(key => library.groupOf(key) === g.id);
    return `<button class="move-option ${target === g.id ? 'chosen' : ''}" data-target="${g.id}" ${same ? 'disabled' : ''}><span>▱</span><span><strong>${escape(g.name)}</strong><small>${same ? '当前分组' : library.inGroup(g.id).length + ' 首音频'}</small></span><span>${target === g.id ? '◉' : '○'}</span></button>`;
  }).join('')}<button class="text-button" id="move-new">＋ 新建分组</button></div><button class="primary" id="move-confirm" ${target ? '' : 'disabled'}>移动 ${keys.size} 首</button><button class="text-button" id="move-cancel">取消</button>`, true);
  modal.querySelectorAll('[data-target]').forEach(b => b.onclick = () => moveDialog(keys, b.dataset.target));
  $('move-new').onclick = () => nameDialog(null, keys, target);
  $('move-cancel').onclick = closeModal;
  $('move-confirm').onclick = () => { if (!target) return; const count = library.move(keys, target); closeModal(); clearSelection(); save(); render(); toast(`已移动 ${count} 首音频至「${library.name(target)}」`); };
}
function confirmRemove(keys) {
  showModal(`<h2>移除 ${keys.size} 首音频？</h2><p>仅从本机播放列表移除，不会删除 B 站收藏。</p><button class="primary danger-solid" id="remove-confirm">移除</button><button class="text-button" id="remove-cancel">取消</button>`);
  $('remove-confirm').onclick = () => { closeModal(); remove(keys); };
  $('remove-cancel').onclick = closeModal;
}
function manageDialog() {
  const group = library.groups.find(g => g.id === state.scope);
  if (!group) return;
  showModal(`<h2>${escape(group.name)}</h2><button class="primary" id="rename-group">重命名分组</button><button class="text-button danger" id="delete-group">删除分组</button><button class="text-button" id="manage-cancel">取消</button>`);
  $('rename-group').onclick = () => nameDialog(group);
  $('manage-cancel').onclick = closeModal;
  $('delete-group').onclick = () => {
    showModal(`<h2>删除分组？</h2><p>「${escape(group.name)}」中的 ${library.inGroup(group.id).length} 首音频将返回「未分组」。不会删除音频。</p><button class="primary danger-solid" id="delete-confirm">删除分组</button><button class="text-button" id="delete-cancel">取消</button>`);
    $('delete-cancel').onclick = closeModal;
    $('delete-confirm').onclick = () => { library.delete(group.id); closeModal(); save(); openScope(null); toast('已删除分组，音频已返回未分组'); };
  };
}
document.addEventListener('click', e => {
  const button = e.target.closest('button,[data-track],[data-preview],[data-pick],[data-add],[data-pick-favorite]'); if (!button || button.disabled) return;
  if (button.hasAttribute('data-login')) $('login-dialog').showModal();
  else if (button.dataset.layout) { layouts.set(button.dataset.area,button.dataset.layout); save(); render(); }
  else if (button.dataset.folder) { state.folder = button.dataset.folder; clearSelection(); render(); $('content').scrollTop = 0; }
  else if (button.dataset.pickFavorite !== undefined) {
    const key = button.dataset.pickFavorite;
    if (state.selected.has(key)) state.selected.delete(key); else state.selected.add(key);
    render();
  } else if (button.hasAttribute('data-add-all')) addMany(folders.find(f => f.id === state.folder)?.videos ?? []);
  else if (button.hasAttribute('data-add-selected')) addMany(allVideos.filter(v => state.selected.has(v.id)));

  else if (button.dataset.add) add(allVideos.find(v => v.id === button.dataset.add));
  else if (button.dataset.preview) toast('点击右侧 +，加入播放列表后试听');
  else if (button.dataset.scope) openScope(button.dataset.scope);
  else if (button.dataset.track !== undefined) playView(Number(button.dataset.track));
  else if (button.dataset.pick !== undefined) {
    const key = visible()[Number(button.dataset.pick)]?.key; if (!key) return;
    if (state.selected.has(key)) state.selected.delete(key); else state.selected.add(key); render();
  } else if (button.dataset.options !== undefined) {
    const key = visible()[Number(button.dataset.options)]?.key; if (!key) return;
    showModal('<h2>音频操作</h2><button class="primary" id="single-move">移动分组</button><button class="text-button danger" id="single-remove">移除音频</button><button class="text-button" id="single-cancel">取消</button>');
    $('single-move').onclick = () => moveDialog(new Set([key]));
    $('single-remove').onclick = () => confirmRemove(new Set([key]));
    $('single-cancel').onclick = closeModal;
  } else if (button.hasAttribute('data-new-group')) nameDialog();
  else if (button.hasAttribute('data-manage')) manageDialog();
  else if (button.hasAttribute('data-select')) { state.selecting = true; state.selected.clear(); render(); }
  else if (button.hasAttribute('data-select-all')) {
    const ids = state.tab === 'favorites' ? (folders.find(f => f.id === state.folder)?.videos ?? []).map(v => v.id) : visible().map(t => t.key);
    if (ids.every(id => state.selected.has(id))) state.selected.clear(); else state.selected = new Set(ids); render();
  } else if (button.hasAttribute('data-cancel-selection')) { clearSelection(); render(); }
  else if (button.hasAttribute('data-back')) { if (state.selecting) { clearSelection(); render(); } else if (state.tab === 'favorites') { state.folder = null; render(); } else openScope(null); }
  else if (button.hasAttribute('data-move-selected')) moveDialog(new Set(state.selected));
  else if (button.hasAttribute('data-remove-selected')) confirmRemove(new Set(state.selected));
  else if (button.hasAttribute('data-browse')) { clearSelection(); state.tab = 'favorites'; render(); }
  else if (button.hasAttribute('data-play-all')) playView(0);
});
$('account').onclick = () => { if (state.loggedIn) { stop(); state.loggedIn = false; save(); render(); toast('已退出示例账号，播放列表保留'); } else $('login-dialog').showModal(); };
$('demo-login').onclick = () => { state.loggedIn = true; save(); $('login-dialog').close(); render(); toast('已进入示例账号'); };
$('cancel-login').onclick = () => $('login-dialog').close();
$('tab-favorites').onclick = () => { if (state.tab === 'favorites' && !state.selecting) state.folder = null; clearSelection(); state.tab = 'favorites'; render(); };
$('tab-queue').onclick = () => { if (state.tab === 'queue') openScope(null); clearSelection(); state.tab = 'queue'; render(); };
$('now-info').onclick = $('now-cover').onclick = () => { state.tab = 'queue'; openScope('active'); };
$('play').onclick = async () => {
  if (!state.queue.length) return;
  if (state.index < 0 || audio.ended) return play(Math.max(0, state.index));
  if (!audio.paused) audio.pause(); else { try { await audio.play(); } catch { toast('请重新选择音频播放'); } }
};
$('next').onclick = () => play(nextIndex(state.index, state.queue.length, { shuffle: state.shuffle }));
$('previous').onclick = () => play(nextIndex(state.index, state.queue.length, { direction: -1 }));
$('shuffle').onclick = () => { state.shuffle = !state.shuffle; render(); };
$('repeat').onclick = () => { state.repeat = ({none:'all', all:'one', one:'none'})[state.repeat]; render(); };
$('seek').oninput = () => { if (Number.isFinite(audio.duration)) audio.currentTime = Number($('seek').value); };
audio.addEventListener('play', updatePlay); audio.addEventListener('pause', updatePlay);
audio.addEventListener('timeupdate', () => { $('seek').value = String(audio.currentTime || 0); $('elapsed').textContent = formatClock(audio.currentTime); if ($('shade-seek')) $('shade-seek').value = String(audio.currentTime || 0); if ($('shade-time')) $('shade-time').textContent = formatClock(audio.currentTime); });
audio.addEventListener('ended', () => {
  if (state.repeat === 'one') play(state.index);
  else if (state.shuffle || state.index + 1 < state.queue.length || state.repeat === 'all') play(nextIndex(state.index, state.queue.length, { shuffle: state.shuffle }));
  else updatePlay();
});
audio.addEventListener('error', () => { if (audio.getAttribute('src')) toast('测试音频加载失败，请检查预览服务是否仍在运行'); });
function clock() { $('clock').textContent = new Intl.DateTimeFormat('zh-CN', { hour:'2-digit', minute:'2-digit', hour12:false }).format(new Date()); }
clock(); setInterval(clock, 60000); render();
