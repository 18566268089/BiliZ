export const folders = [
  { id: 'music', name: '音乐收藏', hint: '让喜欢的声音，陪你一会儿', videos: [
    { id: 'demo-1', title: '下班之后，听一场城市漫游', owner: '声音收藏家', genre: '音乐', color: 'rose', parts: ['夜色', '归途'] },
    { id: 'demo-2', title: '雨天与钢琴 · 给自己留一点空白', owner: '慢一点工作室', genre: '纯音乐', color: 'blue' },
    { id: 'demo-3', title: '那些适合循环播放的现场', owner: '现场放映室', genre: '现场', color: 'amber' },
    { id: 'demo-4', title: '周末午后的一段旋律', owner: '日常收音机', genre: '音乐', color: 'green' },
  ] },
  { id: 'talk', name: '播客与访谈', hint: '换个角度，听听世界', videos: [
    { id: 'demo-5', title: '一个人做游戏，如何开始？', owner: '创作进行时', genre: '访谈', color: 'green' },
    { id: 'demo-6', title: '聊聊那些普通又珍贵的日子', owner: '晚间电台', genre: '播客', color: 'rose' },
  ] },
  { id: 'empty', name: '空收藏夹', hint: '这里的声音，等待你来收藏', videos: [] },
];
export const allVideos = folders.flatMap(f => f.videos);
export function tracksFor(video) {
  return (video.parts ?? ['']).map((part, index) => ({ ...video, key: `${video.id}:${index}`, part, label: part ? `${video.title} · ${part}` : video.title }));
}
export function addTracks(current, video) {
  const keys = new Set(current.map(t => t.key));
  return [...current, ...tracksFor(video).filter(t => !keys.has(t.key))];
}
export function nextIndex(index, length, { shuffle = false, direction = 1, random = Math.random } = {}) {
  if (!length) return -1;
  if (shuffle && length > 1) return (Math.max(index, 0) + 1 + Math.floor(random() * (length - 1))) % length;
  return (index + direction + length) % length;
}
export function restoreQueue(raw) {
  try {
    const saved = JSON.parse(raw);
    if (!Array.isArray(saved)) return [];
    const known = new Map(allVideos.flatMap(tracksFor).map(t => [t.key, t]));
    return [...new Set(saved.filter(key => typeof key === 'string'))].flatMap(key => known.has(key) ? [known.get(key)] : []);
  } catch { return []; }
}

export class PreviewLayouts {
  constructor(raw) {
    let saved;
    try { saved = JSON.parse(raw); } catch { /* default */ }
    this.groups = saved?.groups === 'grid' ? 'grid' : 'list';
    this.items = saved?.items === 'grid' ? 'grid' : 'list';
  }
  set(area, mode) {
    if (['groups', 'items'].includes(area) && ['list', 'grid'].includes(mode)) {
      this[area] = mode;
    }
  }
  serialize() { return JSON.stringify({groups:this.groups, items:this.items}); }
}

// Keep grouping data separate from the preview's live playback queue.
export class PreviewGroups {
  constructor(tracks, raw = null) {
    this.tracks = tracks;
    this.groups = [];
    this.membership = new Map();
    try {
      const data = JSON.parse(raw);
      for (const group of data?.groups ?? []) {
        if (typeof group.id === 'string' && group.id.startsWith('group-') &&
            typeof group.name === 'string' && !this.validateName(group.name) &&
            !this.groups.some(g => g.id === group.id)) this.groups.push(group);
      }
      for (const [key, id] of data?.membership ?? []) {
        if (tracks.some(t => t.key === key) && this.groups.some(g => g.id === id)) this.membership.set(key, id);
      }
    } catch { /* Legacy or invalid grouping data is treated as ungrouped. */ }
  }
  name(id) { return id === 'all' ? '全部音频' : id === 'ungrouped' ? '未分组' : this.groups.find(g => g.id === id)?.name ?? ''; }
  groupOf(key) { return this.membership.get(key) ?? 'ungrouped'; }
  inGroup(id) { return this.tracks.filter(t => id === 'all' || this.groupOf(t.key) === id); }
  validateName(value, excluding) {
    const name = value.trim();
    if (!name) return '请输入分组名称';
    if ([...name].length > 40) return '名称不能超过 40 个字符';
    if (['全部音频', '未分组', '当前播放队列'].includes(name) || this.groups.some(g => g.id !== excluding && g.name.toLowerCase() === name.toLowerCase())) return '该分组名称已存在';
    return '';
  }
  create(value) {
    const error = this.validateName(value);
    if (error) throw new Error(error);
    let n = 1;
    while (this.groups.some(g => g.id === 'group-' + n)) n++;
    const group = {id:'group-' + n, name:value.trim()};
    this.groups.push(group);
    return group;
  }
  rename(id, value) {
    const group = this.groups.find(g => g.id === id);
    const error = this.validateName(value, id);
    if (!group || error) throw new Error(error || '分组不存在');
    group.name = value.trim();
  }
  delete(id) {
    this.groups = this.groups.filter(g => g.id !== id);
    for (const [key, group] of this.membership) if (group === id) this.membership.delete(key);
  }
  move(keys, id) {
    if (id !== 'ungrouped' && !this.groups.some(g => g.id === id)) throw new Error('目标分组不存在');
    let moved = 0;
    for (const key of keys) {
      if (!this.tracks.some(t => t.key === key) || this.groupOf(key) === id) continue;
      if (id === 'ungrouped') this.membership.delete(key); else this.membership.set(key, id);
      moved++;
    }
    return moved;
  }
  remove(keys) {
    this.tracks = this.tracks.filter(t => !keys.has(t.key));
    for (const key of keys) this.membership.delete(key);
  }
  serialize() { return JSON.stringify({groups:this.groups, membership:[...this.membership]}); }
}
