"""Generate the BiliVideo v3 design review board as a standalone SVG."""

from html import escape
from pathlib import Path


W, H = 1780, 1060
OUT = Path(__file__).with_name('BiliVideo-UI-review-v3.svg')
parts = []
BG, SCREEN, INK, MUTED = '#edf0f4', '#f7f8fa', '#242632', '#858a98'
LINE, PINK, ACCENT = '#e6e8ee', '#ec649a', '#c6457b'


def add(markup):
    parts.append(markup)


def rect(x, y, w, h, fill, r=0, stroke='none', sw=1):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


def text(x, y, value, size=13, color=INK, weight=400, anchor='start'):
    add(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{color}" text-anchor="{anchor}" dominant-baseline="middle">{escape(str(value))}</text>')


def circ(x, y, r, fill, stroke='none', sw=1):
    add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


ICONS = {
    'back': '<path d="m14 5-7 7 7 7"/>',
    'refresh': '<path d="M20 7v5h-5M4 17v-5h5M5.5 9A7 7 0 0 1 18 6l2 6M4 12l2 6a7 7 0 0 0 12.5-3"/>',
    'plus': '<path d="M12 5v14M5 12h14"/>',
    'check': '<path d="m5 12 4 4 10-10"/>',
    'minus': '<path d="M5 12h14"/>',
    'music': '<path d="M9 18V5l11-2v13M9 18a3 3 0 1 1-3-3h3M20 16a3 3 0 1 1-3-3h3"/>',
    'pause': '<path d="M8 5v14M16 5v14" stroke-width="3"/>',
    'play': '<path d="M8 5v14l12-7z" fill="currentColor" stroke="none"/>',
    'next': '<path d="m5 5 12 7-12 7z" fill="currentColor" stroke="none"/><path d="M19 5v14"/>',
    'bookmark': '<path d="M6 4h12v16l-6-4-6 4z"/>',
    'queue': '<path d="M4 6h13M4 11h13M4 16h8M18 10v9a2.5 2.5 0 1 1-2.5-2.5H18l4-1V9z"/>',
    'wave': '<path d="M3 10v4M7 7v10M12 3v18M17 7v10M21 10v4"/>',
    'wifi': '<path d="M3 9a14 14 0 0 1 18 0M6 13a9 9 0 0 1 12 0m-9 4a4 4 0 0 1 6 0"/><circle cx="12" cy="20" r=".7" fill="currentColor"/>',
    'trash': '<path d="M4 7h16M9 7V4h6v3m3 0-1 14H7L6 7m4 3v7m4-7v7"/>',
}


def icon(name, x, y, size=24, color=INK):
    add(f'<g transform="translate({x} {y}) scale({size/24:.5f})" color="{color}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{ICONS[name]}</g>')


def checkbox(x, y, state):
    """Empty, selected or partially selected (tri-state)."""
    rect(x, y, 22, 22, PINK if state else '#ffffff', 6, PINK if state else '#c6cbd5', 1.4)
    if state:
        icon('minus' if state == 'partial' else 'check', x+2, y+2, 18, '#ffffff')


def cover(x, y, w, h, color):
    rect(x, y, w, h, f'url(#{color})', 10)
    # The covers are intentionally abstract placeholders, not Bilibili artwork.
    icon('music', x+w/2-11, y+h/2-11, 22, '#ffffff')


def pill(x, y, w, title, icon_name=None, dark=False):
    rect(x, y, w, 33, PINK if dark else '#fce6f0', 16.5)
    if icon_name:
        icon(icon_name, x+8, y+8, 17, '#ffffff' if dark else ACCENT)
        text(x+29, y+17, title, 12, '#ffffff' if dark else ACCENT, 650)
    else:
        text(x+w/2, y+17, title, 12, '#ffffff' if dark else ACCENT, 650, 'middle')


Y = 144
XS = [54, 481, 908, 1335]
SCREENS = [
    ('01', '普通浏览', '新增“多选”入口'),
    ('02', '多选状态', '可逐个勾选视频'),
    ('03', '全选状态', '一键选择全部视频'),
    ('04', '播放列表多选', '批量移除本地音频'),
]

TRACKS = [
    ('indigo', ['全网首个！超高难度还原阿卡', '贝拉版转音狂魔陶喆'], '瓶云君 · 3:48'),
    ('rose', ['【ROCKCANDY人声乐团】', '陶喆 · 流沙 (Reimagined)'], 'JazMaybe · 4:33'),
    ('teal', ['周末人声合唱 · 现场版'], '声音收藏家 · 5:12'),
    ('gold', ['人声与节奏 · Vocal Session'], '日常收音机 · 6:42'),
]


def draw_frame(x, heading, subtitle):
    rect(x-1, Y-1, 392, 846, '#ffffff', 30, '#d4d9e2')
    add(f'<clipPath id="phone-{x}"><rect x="{x}" y="{Y}" width="390" height="844" rx="29"/></clipPath><g clip-path="url(#phone-{x})">')
    rect(x, Y, 390, 844, SCREEN, 29)
    text(x+23, Y+20, '20:20', 12, INK, 700)
    text(x+297, Y+20, '5G', 11, INK, 650)
    icon('wifi', x+319, Y+13, 13)
    text(x+338, Y+20, '82%', 11, INK, 650)
    rect(x+364, Y+16, 15, 8, 'none', 2, INK)
    rect(x+366, Y+18, 10, 4, INK, 1)
    rect(x+379, Y+18, 2, 4, INK, 1)
    icon('back', x+17, Y+55, 25)
    text(x+59, Y+66, heading, 22, INK, 720)
    text(x+59, Y+91, subtitle, 11, MUTED)


def draw_bottom(x, active_tab='favorites'):
    # Dock and nav stay in identical coordinates for every selection state.
    rect(x+12, Y+681, 366, 69, '#fff1f6', 17, '#f0d7e3')
    cover(x+22, Y+693, 44, 44, 'indigo')
    text(x+76, Y+705, '全网首个！超高难度还原阿卡贝拉…', 12, INK, 700)
    text(x+76, Y+725, '瓶云君', 10, '#a17a90')
    circ(x+307, Y+715, 17, PINK)
    icon('pause', x+297, Y+705, 20, '#ffffff')
    icon('next', x+345, Y+705, 20, '#555963')
    rect(x+29, Y+746, 332, 2.5, '#f4dce6', 1.2)
    rect(x+29, Y+746, 82, 2.5, PINK, 1.2)
    rect(x, Y+761, 390, 83, '#ffffff')
    rect(x, Y+761, 390, 1, '#e2e4e9')
    for key, label, glyph, cx in [('favorites','收藏','bookmark',x+97),('queue','播放列表','queue',x+293)]:
        active = key == active_tab
        if active:
            rect(cx-25, Y+769, 50, 30, '#fce8f0', 11)
        icon(glyph, cx-12, Y+772, 24, ACCENT if active else MUTED)
        text(cx, Y+812, label, 11, ACCENT if active else MUTED, 650 if active else 400, 'middle')
    rect(x+145, Y+832, 100, 4, '#353844', 2)
    add('</g>')


def toolbar(x, selection=False, count=0, total=4):
    if not selection:
        text(x+20, Y+131, '全部视频', 13, INK, 650)
        pill(x+203, Y+114, 65, '多选')
        pill(x+276, Y+114, 96, '全部加入', 'plus')
    else:
        checkbox(x+21, Y+120, 'partial' if 0<count<total else 'checked' if count==total else '')
        text(x+53, Y+131, '全选', 14, INK, 650)
        text(x+367, Y+131, f'已选 {count}/{total}', 12, ACCENT, 650, 'end')


def song_row(x, y, index, mode='normal', chosen=False, queue=False):
    color, lines, author = TRACKS[index]
    h=82 if queue else 91
    rect(x+17, y, 356, h-1, '#fff1f6' if chosen else '#ffffff', 11 if chosen else 0)
    if mode=='select':
        checkbox(x+24, y+(h-22)/2, 'checked' if chosen else '')
        cx=x+58; cw=64 if not queue else 50
    else:
        cx=x+28; cw=82
    ch=50 if mode=='select' else 56
    cover(cx, y+(h-ch)/2, cw, ch, color)
    tx=cx+cw+12
    for i, ln in enumerate(lines):
        text(tx, y+23+i*19, ln, 12.6, INK, 650)
    text(tx, y+23+len(lines)*19+4, author, 10.8, MUTED)
    if mode=='normal':
        circ(x+347,y+h/2,17,'#fce8f0' if index==0 else '#f4f5f8')
        icon('check' if index==0 else 'plus', x+337,y+h/2-10,20,ACCENT if index==0 else '#7c8190')
    elif index==0 and not queue:
        text(x+362,y+h-11,'已加入',10,'#a17a90',400,'end')
    elif index==0 and queue:
        icon('wave',x+343,y+33,20,ACCENT)
    rect(x+28, y+h-1, 333, 1, '#f1f1f4')


def bulk(x, count, title, destructive=False):
    # New fixed toolbar consumes only scroll-area height; mini and tab do not move.
    rect(x, Y+607, 390, 69, SCREEN)
    rect(x+16, Y+611, 358, 62, '#ffffff', 16, LINE)
    text(x+29, Y+634, f'已选择 {count} '+('首' if destructive else '个视频'), 12, INK, 650)
    text(x+29, Y+652, '仅移除本地列表' if destructive else '已有音频自动跳过',10,MUTED)
    rect(x+191,Y+620,171,44,'#d65774' if destructive else PINK,13)
    icon('trash' if destructive else 'queue', x+205,Y+632,19,'#ffffff')
    text(x+231,Y+642,title,13,'#ffffff',700)


add(f'<?xml version="1.0" encoding="UTF-8"?><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-labelledby="title desc" font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif">')
add('<title id="title">Bili听 Android 交互设计 03：多选、全选与批量操作</title><desc id="desc">四个手机界面展示正常收藏浏览、部分选择、全选、播放列表批量移除，播放器与底部导航位置始终固定。</desc>')
add('<defs>')
for key, a, b in [('indigo','#8396c3','#40527d'),('rose','#c989a4','#82456b'),('teal','#9ac4b2','#438273'),('gold','#e0b68f','#ab785e')]:
    add(f'<linearGradient id="{key}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')
add('</defs>')
rect(0,0,W,H,BG);rect(0,0,W,6,PINK)
text(54,47,'Bili听 / Android 界面设计 03',22,INK,720)
text(54,84,'多选 · 全选 · 批量操作',29,INK,750)
text(W-54,48,'在设计 02 上迭代 · 示例数据 · 待确认',13,MUTED,650,'end')
for x, (num, label, hint) in zip(XS, SCREENS):
    text(x,119,num,13,ACCENT,700)
    text(x+33,119,label,18,INK,720)
    text(x+390,119,hint,11,MUTED,400,'end')

# 01: existing browse actions remain available.
x=XS[0];draw_frame(x,'阿卡贝拉','B站收藏夹 · 4 个视频')
icon('refresh',x+341,Y+56,24,'#737886');toolbar(x)
rect(x+16,Y+162,358,365,'#ffffff',16,LINE)
for i in range(4):song_row(x,Y+163+i*91,i)
text(x+195,Y+554,'已显示全部视频',11,'#a5a9b5',400,'middle')
draw_bottom(x)

# 02: partial selection. Pressing the tri-state checkbox selects all.
x=XS[1];draw_frame(x,'选择视频','阿卡贝拉 · 4 个视频')
text(x+365,Y+66,'取消',13,ACCENT,650,'end');toolbar(x,True,2,4)
rect(x+16,Y+162,358,365,'#ffffff',16,LINE)
for i in range(4):song_row(x,Y+163+i*91,i,'select',i in (1,3))
text(x+195,Y+553,'全选本收藏夹的所有可用视频',11,MUTED,400,'middle')
bulk(x,2,'加入播放列表');draw_bottom(x)

# 03: all selected. Choosing again clears selection.
x=XS[2];draw_frame(x,'选择视频','阿卡贝拉 · 4 个视频')
text(x+365,Y+66,'取消',13,ACCENT,650,'end');toolbar(x,True,4,4)
rect(x+16,Y+162,358,365,'#ffffff',16,LINE)
for i in range(4):song_row(x,Y+163+i*91,i,'select',True)
text(x+195,Y+553,'再次点击全选，即可取消全选',11,MUTED,400,'middle')
bulk(x,4,'加入播放列表');draw_bottom(x)

# 04: batch remove local items; active track remains unselected in this example.
x=XS[3];draw_frame(x,'选择音频','播放列表 · 3 首音频')
text(x+365,Y+66,'取消',13,ACCENT,650,'end');toolbar(x,True,2,3)
rect(x+16,Y+162,358,247,'#ffffff',16,LINE)
for i in range(3):song_row(x,Y+163+i*82,i,'select',i in (1,2),True)
text(x+195,Y+439,'移除前确认；不会删除 B 站收藏',11,MUTED,400,'middle')
bulk(x,2,'移除 2 首',True);draw_bottom(x,'queue')

footers=['正常浏览仍可单独添加或全部加入','全选框显示部分选中状态','含未加载页，已有音频不会重复添加','批量移除仅作用于本地播放列表']
for x, value in zip(XS,footers):text(x+195,Y+866,value,12,'#747986',650,'middle')
text(54,H-14,'固定区：选择工具栏在标题下方，批量操作栏在迷你播放器上方；播放器和 Tab 坐标始终不变。',12,MUTED)
text(W-54,H-14,'SVG 矢量设计稿 · 无需外部图片或字体下载',12,MUTED,400,'end')
add('</svg>');OUT.write_text('\n'.join(parts),encoding='utf-8');print(OUT)
