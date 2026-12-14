"""Bili听 V5 design board: independently remembered layouts and media card."""
from html import escape
from pathlib import Path

OUT = Path(__file__).with_name("BiliVideo-UI-review-v5.svg")
W, H = 1370, 2145
BG, SCREEN, INK, MUTED = "#edf0f4", "#f7f8fa", "#242632", "#858a98"
LINE, PINK, ACCENT, SOFT = "#e6e8ee", "#ec649a", "#c6457b", "#fff1f6"
WHITE = "#ffffff"
XS = [48, 490, 932]
YS = [151, 1081]
p = []


def add(s):
    p.append(s)


def rect(x, y, w, h, fill, r=0, stroke="none", sw=1, opacity=1):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"/>')


def txt(x, y, s, size=13, color=INK, weight=400, anchor="start"):
    add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}" text-anchor="{anchor}" dominant-baseline="middle">{escape(str(s))}</text>')


def circ(x, y, r, fill, stroke="none", sw=1):
    add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


ICONS = {
    "back": '<path d="m14 5-7 7 7 7"/>',
    "chevron": '<path d="m9 5 7 7-7 7"/>',
    "down": '<path d="m6 9 6 6 6-6"/>',
    "up": '<path d="m6 15 6-6 6 6"/>',
    "list": '<path d="M9 6h12M9 12h12M9 18h12"/><circle cx="4.5" cy="6" r="1" fill="currentColor"/><circle cx="4.5" cy="12" r="1" fill="currentColor"/><circle cx="4.5" cy="18" r="1" fill="currentColor"/>',
    "grid": '<rect x="3" y="3" width="7" height="7" rx="1.2"/><rect x="14" y="3" width="7" height="7" rx="1.2"/><rect x="3" y="14" width="7" height="7" rx="1.2"/><rect x="14" y="14" width="7" height="7" rx="1.2"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "folder": '<path d="M3 7V5h7l2 3h9v12H3z"/>',
    "music": '<path d="M9 18V5l11-2v13M9 18a3 3 0 1 1-3-3h3M20 16a3 3 0 1 1-3-3h3"/>',
    "queue": '<path d="M4 6h13M4 11h13M4 16h8M18 10v9a2.5 2.5 0 1 1-2.5-2.5H18l4-1V9z"/>',
    "play": '<path d="M8 5v14l12-7z" fill="currentColor" stroke="none"/>',
    "pause": '<path d="M8 5v14M16 5v14" stroke-width="3"/>',
    "prev": '<path d="m19 5-12 7 12 7z" fill="currentColor" stroke="none"/><path d="M5 5v14"/>',
    "next": '<path d="m5 5 12 7-12 7z" fill="currentColor" stroke="none"/><path d="M19 5v14"/>',
    "bookmark": '<path d="M6 4h12v16l-6-4-6 4z"/>',
    "wave": '<path d="M3 10v4M7 7v10M12 3v18M17 7v10M21 10v4"/>',
    "more": '<circle cx="12" cy="5" r="1.5" fill="currentColor"/><circle cx="12" cy="12" r="1.5" fill="currentColor"/><circle cx="12" cy="19" r="1.5" fill="currentColor"/>',
    "wifi": '<path d="M3 9a14 14 0 0 1 18 0M6 13a9 9 0 0 1 12 0m-9 4a4 4 0 0 1 6 0"/>',
    "bluetooth": '<path d="m6 6 12 12-6 5V1l6 5L6 18"/>',
    "sound": '<path d="M3 9h4l5-4v14l-5-4H3zM16 8a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14"/>',
    "light": '<circle cx="12" cy="12" r="4"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2m0-14-2 2M7 17l-2 2"/>',
    "check": '<path d="m5 12 4 4 10-10"/>',
}


def icon(name, x, y, size=24, color=INK):
    add(f'<g transform="translate({x} {y}) scale({size/24})" color="{color}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{ICONS[name]}</g>')


def cover(x, y, w, h, shade, glyph="music"):
    rect(x, y, w, h, f"url(#{shade})", 12)
    size = min(w, h) * .46
    icon(glyph, x+(w-size)/2, y+(h-size)/2, size, WHITE)


def button(x, y, w, label, glyph=None, primary=False):
    rect(x, y, w, 36, PINK if primary else "#fce8f0", 12)
    c = WHITE if primary else ACCENT
    if glyph:
        icon(glyph, x+10, y+9, 18, c)
        txt(x+34, y+18, label, 12, c, 650)
    else:
        txt(x+w/2, y+18, label, 12, c, 650, "middle")


def toggle(x, y, grid):
    # Two persistent, directly selectable modes, not a dropdown.
    rect(x, y, 78, 36, WHITE, 10, LINE)
    rect(x+(39 if grid else 2), y+2, 37, 32, "#fce8f0", 8)
    icon("list", x+11, y+7, 22, MUTED if grid else ACCENT)
    icon("grid", x+47, y+7, 22, ACCENT if grid else MUTED)


def frame(x, y, title, sub, *, root=True, grid=False):
    rect(x-1, y-1, 392, 846, WHITE, 30, "#d4d9e2")
    add(f'<clipPath id="phone{x}-{y}"><rect x="{x}" y="{y}" width="390" height="844" rx="29"/></clipPath><g clip-path="url(#phone{x}-{y})">')
    rect(x, y, 390, 844, SCREEN)
    txt(x+23, y+20, "21:30", 12, INK, 700)
    txt(x+298, y+20, "5G", 11, INK, 650)
    icon("wifi", x+319, y+12, 14)
    txt(x+338, y+20, "82%", 11, INK, 650)
    rect(x+364, y+16, 15, 8, "none", 2, INK)
    rect(x+366, y+18, 10, 4, INK, 1)
    if not root:
        icon("back", x+17, y+54, 25)
    tx = x+20 if root else x+58
    txt(tx, y+65, title, 23, INK, 720)
    txt(tx, y+91, sub, 11, MUTED)
    if root:
        toggle(x+295, y+53, grid)
    else:
        icon("more", x+340, y+55, 26, "#737886")


def dock(x, y):
    rect(x+12, y+681, 366, 69, SOFT, 17, "#f0d7e3")
    cover(x+22, y+693, 44, 44, "indigo")
    txt(x+76, y+705, "超高难度阿卡贝拉", 12, INK, 700)
    txt(x+76, y+725, "瓶云君", 10, "#a17a90")
    circ(x+307, y+715, 17, PINK)
    icon("pause", x+297, y+705, 20, WHITE)
    icon("next", x+345, y+705, 20, "#555963")
    rect(x+29, y+746, 332, 2.5, "#f4dce6", 1.2)
    rect(x+29, y+746, 128, 2.5, PINK, 1.2)
    rect(x, y+761, 390, 83, WHITE)
    rect(x, y+761, 390, 1, LINE)
    for cx, label, glyph, active in [(x+97, "B站收藏", "bookmark", False), (x+293, "播放列表", "queue", True)]:
        if active:
            rect(cx-25, y+769, 50, 30, "#fce8f0", 11)
        icon(glyph, cx-12, y+772, 24, ACCENT if active else MUTED)
        txt(cx, y+812, label, 11, ACCENT if active else MUTED, 650 if active else 400, "middle")
    rect(x+145, y+832, 100, 4, "#353844", 2)
    add("</g>")


GROUPS = [
    ("全部音频", 12, "indigo", "queue"),
    ("未分组", 3, "neutral", "folder"),
    ("阿卡贝拉", 4, "rose", "folder"),
    ("纯音乐", 3, "teal", "folder"),
    ("访谈与播客", 2, "gold", "folder"),
]


def group_row(x, y, group, desc=None):
    title, count, color, glyph = group
    rect(x, y, 358, 72, WHITE, 14, LINE)
    cover(x+12, y+13, 46, 46, color, glyph)
    txt(x+70, y+26, title, 16, INK, 650)
    txt(x+70, y+49, desc or f"{count} 首音频", 11, MUTED)
    icon("chevron", x+323, y+25, 20, MUTED)


def group_tile(x, y, group, system=False):
    title, count, color, glyph = group
    rect(x, y, 173, 146, WHITE, 15, LINE)
    cover(x+10, y+10, 153, 88, color, glyph)
    txt(x+12, y+115, title, 14, INK, 650)
    txt(x+12, y+134, f"{count} 首音频", 11, MUTED)
    if system:
        rect(x+113, y+16, 44, 20, "#ffffff", 8, opacity=.93)
        txt(x+135, y+26, "固定", 10, "#737886", 650, "middle")


def home(x, y, grid):
    frame(x, y, "播放列表", "12 首音频 · 3 个自建分组", grid=grid)
    if grid:
        group_tile(x+16, y+117, GROUPS[0], True)
        group_tile(x+201, y+117, GROUPS[1], True)
        txt(x+20, y+290, "我的分组", 16, INK, 700)
        button(x+261, y+273, 113, "新建分组", "plus")
        for i, g in enumerate(GROUPS[2:]):
            group_tile(x+16+185*(i % 2), y+320+158*(i//2), g)
    else:
        group_row(x+16, y+117, GROUPS[0], "12 首音频 · 汇总所有分组")
        group_row(x+16, y+199, GROUPS[1], "3 首音频 · 新增音频默认放入")
        txt(x+20, y+300, "我的分组", 16, INK, 700)
        button(x+261, y+282, 113, "新建分组", "plus")
        for i, g in enumerate(GROUPS[2:]):
            group_row(x+16, y+329+82*i, g)
        txt(x+195, y+603, "点击分组查看其中的音频", 11, MUTED, 400, "middle")
    dock(x, y)


TRACKS = [
    ("indigo", ["超高难度阿卡贝拉", "陶喆 · 人声翻唱"], "瓶云君 · 3:48"),
    ("rose", ["流沙", "(Reimagined)"], "JazMaybe · 4:33"),
    ("teal", ["周末人声合唱", "现场版"], "人声收藏家 · 5:12"),
    ("gold", ["Vocal Session", "人声音乐精选"], "日常音乐室 · 6:42"),
]


def track_row(x, y, index):
    shade, title, artist = TRACKS[index]
    rect(x, y, 358, 86, SOFT if index == 0 else WHITE, 12, LINE)
    cover(x+12, y+14, 77, 58, shade)
    txt(x+101, y+26, title[0], 13, ACCENT if index == 0 else INK, 650)
    txt(x+101, y+45, title[1], 12, ACCENT if index == 0 else INK, 600)
    txt(x+101, y+65, artist, 10.5, MUTED)
    if index == 0:
        icon("wave", x+306, y+33, 20, ACCENT)
    icon("more", x+334, y+32, 20, MUTED)


def track_tile(x, y, index):
    shade, title, artist = TRACKS[index]
    rect(x, y, 173, 201, SOFT if index == 0 else WHITE, 15, "#eccfdd" if index == 0 else LINE)
    cover(x+9, y+9, 155, 104, shade)
    circ(x+142, y+91, 14, PINK if index == 0 else "#ffffff")
    icon("pause" if index == 0 else "play", x+133, y+82, 18, WHITE if index == 0 else INK)
    txt(x+11, y+132, title[0], 12.5, ACCENT if index == 0 else INK, 650)
    txt(x+11, y+151, title[1], 12, INK, 600)
    txt(x+11, y+179, artist, 10.3, MUTED)
    icon("more", x+143, y+169, 20, MUTED)


def detail(x, y, grid):
    frame(x, y, "阿卡贝拉", "自建分组 · 4 首音频", root=False)
    button(x+16, y+113, 115, "播放全部", "play", True)
    button(x+211, y+113, 65, "多选")
    toggle(x+296, y+113, grid)
    if grid:
        for i in range(4):
            track_tile(x+16+185*(i % 2), y+166+214*(i//2), i)
        txt(x+195, y+612, "已显示全部音频", 11, MUTED, 400, "middle")
    else:
        for i in range(4):
            track_row(x+16, y+166+96*i, i)
        txt(x+195, y+574, "已显示全部音频", 11, MUTED, 400, "middle")
    dock(x, y)


DARK = "#20232b"
CARD = "#393d4a"
SYSTEM_TXT = "#f5f5f8"
SYSTEM_MUTED = "#c3c6d1"


def shade_frame(x, y):
    rect(x-1, y-1, 392, 846, DARK, 30, "#cbd0db")
    add(f'<clipPath id="shade{x}-{y}"><rect x="{x}" y="{y}" width="390" height="844" rx="29"/></clipPath><g clip-path="url(#shade{x}-{y})">')
    rect(x, y, 390, 844, DARK)
    txt(x+23, y+25, "21:30", 12, SYSTEM_TXT, 650)
    txt(x+300, y+25, "5G", 11, SYSTEM_TXT, 650)
    icon("wifi", x+321, y+17, 15, SYSTEM_TXT)
    txt(x+344, y+25, "82%", 11, SYSTEM_TXT, 650)
    rect(x+365, y+21, 15, 8, "none", 2, SYSTEM_TXT)
    rect(x+367, y+23, 11, 4, SYSTEM_TXT, 1)
    txt(x+22, y+70, "通知中心", 24, SYSTEM_TXT, 720)
    txt(x+22, y+98, "系统快捷设置示意", 12, SYSTEM_MUTED)
    for i, (glyph, label, on) in enumerate([
        ("wifi", "网络", True),
        ("bluetooth", "蓝牙", False),
        ("sound", "声音", False),
        ("light", "亮度", False),
    ]):
        cx = x+61+i*89
        circ(cx, y+151, 28, "#a9b9da" if on else "#363a46")
        icon(glyph, cx-12, y+139, 24, DARK if on else SYSTEM_TXT)
        txt(cx, y+193, label, 11, SYSTEM_MUTED, 400, "middle")
    rect(x+18, y+216, 354, 6, "#3c404d", 3)
    rect(x+18, y+216, 197, 6, "#a9b9da", 3)
    txt(x+22, y+250, "媒体播放", 13, SYSTEM_MUTED, 650)


def shade(x, y, playing):
    shade_frame(x, y)
    cy = y+270
    h = 287 if playing else 212
    rect(x+16, cy, 358, h, CARD, 24)
    circ(x+41, cy+25, 10, "#dca5bc")
    icon("music", x+34, cy+18, 14, DARK)
    txt(x+58, cy+25, "Bili听", 13, SYSTEM_TXT, 650)
    txt(x+345, cy+25, "正在播放" if playing else "已暂停", 11, "#e5d0dc", 650, "end")
    cover(x+29, cy+49, 69, 69, "indigo")
    txt(x+112, cy+65, "超高难度阿卡贝拉", 15, SYSTEM_TXT, 700)
    txt(x+112, cy+91, "瓶云君", 12, SYSTEM_MUTED)
    txt(x+112, cy+111, "阿卡贝拉", 10, SYSTEM_MUTED)
    if playing:
        rect(x+30, cy+143, 329, 5, "#606474", 2.5)
        rect(x+30, cy+143, 130, 5, "#e7bdd0", 2.5)
        circ(x+160, cy+145.5, 5, "#e7bdd0")
        txt(x+30, cy+161, "1:29", 11, SYSTEM_MUTED)
        txt(x+359, cy+161, "3:48", 11, SYSTEM_MUTED, 400, "end")
        controls_y = cy+209
    else:
        controls_y = cy+161
    icon("prev", x+91, controls_y-14, 28, SYSTEM_TXT)
    circ(x+195, controls_y, 25, "#e7bdd0")
    icon("pause" if playing else "play", x+182, controls_y-13, 26, DARK)
    icon("next", x+271, controls_y-14, 28, SYSTEM_TXT)
    if playing:
        txt(x+30, cy+266, "媒体输出由系统管理", 11, SYSTEM_MUTED)
        icon("up", x+339, cy+255, 20, SYSTEM_MUTED)
    # Outside-card annotations show intended actions, not extra system UI.
    bottom = cy+h+26
    rect(x+17, bottom, 356, 111 if playing else 140, "#2b2f39", 17, "#414653")
    txt(x+32, bottom+22, "交互说明（非通知内容）", 12, "#e7bdd0", 650)
    if playing:
        lines = [
            "点封面或标题：回到 Bili听",
            "上一首 / 暂停 / 下一首：控制当前分组队列",
            "系统支持时，拖动进度条定位播放",
        ]
    else:
        lines = [
            "暂停状态保留当前曲目，点 ▶ 恢复播放",
            "应用内播放器与系统媒体会话同步",
            "媒体卡片样式与收起行为由系统决定",
            "停止播放后按系统规则移除卡片",
        ]
    for i, line in enumerate(lines):
        txt(x+32, bottom+47+i*24, line, 11, SYSTEM_MUTED)
    rect(x+145, y+832, 100, 4, SYSTEM_MUTED, 2)
    add("</g>")


add(f'<?xml version="1.0" encoding="UTF-8"?><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-labelledby="title desc" font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif">')
add('<title id="title">Bili听 Android 设计稿 05：列表、网格和通知栏播放器</title><desc id="desc">播放分组及音频内容的列表和两列网格布局，另展示 Android 系统媒体通知卡片的播放和暂停状态。</desc><defs>')
for key, a, b in [
    ("indigo", "#8396c3", "#40527d"),
    ("rose", "#c989a4", "#82456b"),
    ("teal", "#9ac4b2", "#438273"),
    ("gold", "#e0b68f", "#ab785e"),
    ("neutral", "#b5b9c3", "#848a99"),
]:
    add(f'<linearGradient id="{key}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')
add("</defs>")
rect(0, 0, W, H, BG)
rect(0, 0, W, 6, PINK)
txt(48, 45, "Bili听 / Android 设计稿 05", 22, INK, 720)
txt(48, 83, "网格 / 列表布局  ·  通知栏迷你播放器", 27, INK, 750)
txt(W-48, 45, "延续 V4 · 示例数据 · 待确认", 13, MUTED, 650, "end")

for x, (n, title, hint) in zip(XS, [
    ("01", "分组列表", "默认布局"),
    ("02", "分组网格", "两列卡片 · 右上切换"),
    ("05", "通知栏 · 播放中", "系统媒体卡片 · 展开示意"),
]):
    txt(x, YS[0]-25, n, 13, ACCENT, 700)
    txt(x+31, YS[0]-25, title, 18, INK, 720)
    txt(x+390, YS[0]-25, hint, 11, MUTED, 400, "end")
home(XS[0], YS[0], False)
home(XS[1], YS[0], True)
shade(XS[2], YS[0], True)
for x, label in zip(XS, [
    "与旧版一致 · 适合浏览更多分组信息",
    "固定入口置顶 · 自建分组按两列排列",
    "卡片由 Android 系统展示，非应用内页面",
]):
    txt(x+195, YS[0]+863, label, 12, MUTED, 650, "middle")

for x, (n, title, hint) in zip(XS, [
    ("03", "音频列表", "显示标题与作者"),
    ("04", "音频网格", "两列封面 · 操作保留"),
    ("06", "通知栏 · 暂停", "系统媒体卡片 · 收起示意"),
]):
    txt(x, YS[1]-25, n, 13, ACCENT, 700)
    txt(x+31, YS[1]-25, title, 18, INK, 720)
    txt(x+390, YS[1]-25, hint, 11, MUTED, 400, "end")
detail(XS[0], YS[1], False)
detail(XS[1], YS[1], True)
shade(XS[2], YS[1], False)
for x, label in zip(XS, [
    "点音频播放 · 长按或多选进入选择模式",
    "点封面播放 · 更多菜单管理单曲",
    "实际控件与卡片外观随 Android / 厂商变化",
]):
    txt(x+195, YS[1]+863, label, 12, MUTED, 650, "middle")

# Implementation rules are placed below the phone previews.
for x in XS:
    rect(x, 1973, 390, 140, WHITE, 17, LINE)
txt(XS[0]+16, 1994, "排列方式 · 独立记忆", 15, INK, 720)
txt(XS[0]+16, 2021, "收藏夹 / 播放分组：共用入口布局偏好", 12, MUTED)
txt(XS[0]+16, 2045, "收藏视频 / 音频：共用内容布局偏好", 12, MUTED)
txt(XS[0]+16, 2069, "首次默认列表；切换后重启仍保留", 12, MUTED)
txt(XS[0]+16, 2093, "可随时互切，不改变内容顺序", 12, MUTED)

txt(XS[1]+16, 1994, "网格多选 · 延续 V4", 15, INK, 720)
rect(XS[1]+17, 2010, 63, 56, SOFT, 9, "#eccfdd")
cover(XS[1]+22, 2015, 53, 35, "rose")
rect(XS[1]+24, 2017, 17, 17, PINK, 5)
icon("check", XS[1]+25, 2018, 15, WHITE)
rect(XS[1]+17, 2071, 63, 22, "#fce8f0", 7)
txt(XS[1]+48, 2082, "已选", 10, ACCENT, 650, "middle")
txt(XS[1]+94, 2022, "封面左上显示复选框", 12, MUTED)
txt(XS[1]+94, 2046, "全选、批量移动 / 移除保持可用", 12, MUTED)
txt(XS[1]+94, 2070, "选择模式保持当前排列，退出后可切换", 11, MUTED)
txt(XS[1]+94, 2094, "迷你播放器与底部 Tab 固定", 12, MUTED)

txt(XS[2]+16, 1994, "通知栏 · 与真实播放器联动", 15, INK, 720)
txt(XS[2]+16, 2021, "显示当前音频封面、标题与 UP 主", 12, MUTED)
txt(XS[2]+16, 2045, "上一首 / 播放暂停 / 下一首 / 进度", 12, MUTED)
txt(XS[2]+16, 2069, "后台播放时保持系统媒体会话", 12, MUTED)
txt(XS[2]+16, 2093, "卡片展示及控件以真机系统能力为准", 12, MUTED)
txt(48, H-14, "SVG 矢量设计稿 · 无外部图片素材 · 不改变现有播放列表、收藏夹和分组逻辑", 11, MUTED)
txt(W-48, H-14, "仅供交互确认 · 尚未实现", 11, MUTED, 400, "end")
add("</svg>")
OUT.write_text("\n".join(p), encoding="utf-8")
print(OUT)
