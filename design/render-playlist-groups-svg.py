"""Generate the v4 playlist group design review board (no app changes)."""
from html import escape
from pathlib import Path

OUT = Path(__file__).with_name("BiliVideo-UI-review-v4.svg")
W, H = 1780, 1360
Y = 150
XS = [54, 481, 908, 1335]
BG, SCREEN, INK, MUTED = "#edf0f4", "#f7f8fa", "#242632", "#858a98"
LINE, PINK, ACCENT, SOFT = "#e6e8ee", "#ec649a", "#c6457b", "#fff1f6"
p = []


def add(s):
    p.append(s)


def rect(x, y, w, h, fill, r=0, stroke="none", sw=1):
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


def txt(x, y, s, size=13, color=INK, weight=400, anchor="start"):
    add(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}" text-anchor="{anchor}" dominant-baseline="middle">{escape(str(s))}</text>')


def circle(x, y, r, fill, stroke="none", sw=1):
    add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')


ICONS = {
    "back": '<path d="m14 5-7 7 7 7"/>',
    "chevron": '<path d="m9 5 7 7-7 7"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "check": '<path d="m5 12 4 4 10-10"/>',
    "minus": '<path d="M5 12h14"/>',
    "folder": '<path d="M3 7V5h7l2 3h9v12H3z"/>',
    "music": '<path d="M9 18V5l11-2v13M9 18a3 3 0 1 1-3-3h3M20 16a3 3 0 1 1-3-3h3"/>',
    "play": '<path d="M8 5v14l12-7z" fill="currentColor" stroke="none"/>',
    "pause": '<path d="M8 5v14M16 5v14" stroke-width="3"/>',
    "next": '<path d="m5 5 12 7-12 7z" fill="currentColor" stroke="none"/><path d="M19 5v14"/>',
    "bookmark": '<path d="M6 4h12v16l-6-4-6 4z"/>',
    "queue": '<path d="M4 6h13M4 11h13M4 16h8M18 10v9a2.5 2.5 0 1 1-2.5-2.5H18l4-1V9z"/>',
    "wave": '<path d="M3 10v4M7 7v10M12 3v18M17 7v10M21 10v4"/>',
    "more": '<circle cx="12" cy="5" r="1.5" fill="currentColor"/><circle cx="12" cy="12" r="1.5" fill="currentColor"/><circle cx="12" cy="19" r="1.5" fill="currentColor"/>',
    "move": '<path d="M3 7V5h7l2 3h9v12H3zM9 14h8m-3-3 3 3-3 3"/>',
    "trash": '<path d="M4 7h16M9 7V4h6v3m3 0-1 14H7L6 7m4 3v7m4-7v7"/>',
    "edit": '<path d="m4 15 11-11 5 5-11 11H4zM13 6l5 5"/>',
    "close": '<path d="m6 6 12 12M18 6 6 18"/>',
    "wifi": '<path d="M3 9a14 14 0 0 1 18 0M6 13a9 9 0 0 1 12 0m-9 4a4 4 0 0 1 6 0"/>',
}


def icon(name, x, y, size=24, color=INK):
    add(f'<g transform="translate({x} {y}) scale({size/24})" color="{color}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{ICONS[name]}</g>')


def button(x, y, w, label, glyph=None, primary=False, height=36):
    rect(x, y, w, height, PINK if primary else "#fce8f0", 12)
    c = "#ffffff" if primary else ACCENT
    if glyph:
        icon(glyph, x+11, y+(height-18)/2, 18, c)
        txt(x+35, y+height/2, label, 13, c, 650)
    else:
        txt(x+w/2, y+height/2, label, 13, c, 650, "middle")


def checkbox(x, y, state):
    rect(x, y, 22, 22, PINK if state else "#ffffff", 6, PINK if state else "#c6cbd5", 1.4)
    if state:
        icon("minus" if state == "partial" else "check", x+2, y+2, 18, "#ffffff")


def cover(x, y, w, h, color):
    rect(x, y, w, h, f"url(#{color})", 9)
    icon("music", x+w/2-11, y+h/2-11, 22, "#ffffff")


def frame(x, title, subtitle, root=False, selecting=False):
    rect(x-1, Y-1, 392, 846, "#ffffff", 30, "#d4d9e2")
    add(f'<clipPath id="phone{x}"><rect x="{x}" y="{Y}" width="390" height="844" rx="29"/></clipPath><g clip-path="url(#phone{x})">')
    rect(x, Y, 390, 844, SCREEN)
    txt(x+23, Y+20, "20:20", 12, INK, 700)
    txt(x+300, Y+20, "5G", 11, INK, 650)
    icon("wifi", x+319, Y+13, 13)
    txt(x+338, Y+20, "82%", 11, INK, 650)
    rect(x+364, Y+16, 15, 8, "none", 2, INK)
    rect(x+366, Y+18, 10, 4, INK, 1)
    if not root:
        icon("back", x+17, Y+54, 25)
    tx = x+20 if root else x+59
    txt(tx, Y+65, title, 23, INK, 720)
    txt(tx, Y+91, subtitle, 12, MUTED)
    if selecting:
        txt(x+365, Y+65, "取消", 14, ACCENT, 650, "end")
    elif not root:
        icon("more", x+340, Y+55, 26, "#737886")


def dock(x):
    rect(x+12, Y+681, 366, 69, SOFT, 17, "#f0d7e3")
    cover(x+22, Y+693, 44, 44, "indigo")
    txt(x+76, Y+705, "超高难度阿卡贝拉", 12, INK, 700)
    txt(x+76, Y+725, "瓶云君", 10, "#a17a90")
    circle(x+307, Y+715, 17, PINK)
    icon("pause", x+297, Y+705, 20, "#ffffff")
    icon("next", x+345, Y+705, 20, "#555963")
    rect(x+29, Y+746, 332, 2.5, "#f4dce6", 1.2)
    rect(x+29, Y+746, 82, 2.5, PINK, 1.2)
    rect(x, Y+761, 390, 83, "#ffffff")
    rect(x, Y+761, 390, 1, "#e2e4e9")
    for cx, label, glyph, active in [(x+97, "B站收藏", "bookmark", False), (x+293, "播放列表", "queue", True)]:
        if active:
            rect(cx-25, Y+769, 50, 30, "#fce8f0", 11)
        icon(glyph, cx-12, Y+772, 24, ACCENT if active else MUTED)
        txt(cx, Y+812, label, 11, ACCENT if active else MUTED, 650 if active else 400, "middle")
    rect(x+145, Y+832, 100, 4, "#353844", 2)


def group_row(x, y, title, count, glyph, color, subtitle=None):
    rect(x+16, y, 358, 72, "#ffffff", 14, LINE)
    rect(x+28, y+13, 46, 46, color, 12)
    icon(glyph, x+39, y+24, 24, "#ffffff")
    txt(x+86, y+26, title, 16, INK, 650)
    txt(x+86, y+49, subtitle or f"{count} 首音频", 11, MUTED)
    icon("chevron", x+340, y+25, 20, MUTED)


TRACKS = [
    ("indigo", "超高难度阿卡贝拉", "瓶云君 · 3:48"),
    ("rose", "流沙 (Reimagined)", "JazMaybe · 4:33"),
    ("teal", "周末人声合唱 · 现场版", "人声收藏家 · 5:12"),
    ("gold", "Vocal Session", "日常音乐室 · 6:42"),
]


def song_row(x, y, i, selecting=False, checked=False):
    color, title, artist = TRACKS[i]
    rect(x+17, y, 356, 82, SOFT if checked else "#ffffff", 10 if checked else 0)
    if selecting:
        checkbox(x+25, y+30, checked)
        cx, cw = x+58, 62
    else:
        cx, cw = x+28, 77
    cover(cx, y+14, cw, 54, color)
    txt(cx+cw+12, y+28, title, 13, ACCENT if i==0 else INK, 650)
    txt(cx+cw+12, y+53, artist, 11, MUTED)
    if not selecting:
        icon("wave" if i==0 else "more", x+340, y+30, 21, ACCENT if i==0 else MUTED)
    rect(x+28, y+82, 334, 1, "#f1f1f4")


def detail(x, selecting=False, sheet=False):
    frame(x, "选择音频" if selecting else "阿卡贝拉", "阿卡贝拉 · 4 首音频" if selecting else "自建分组 · 4 首音频", selecting=selecting)
    if selecting:
        checkbox(x+21, Y+120, "partial")
        txt(x+53, Y+131, "全选", 14, INK, 650)
        txt(x+367, Y+131, "已选 2/4", 13, ACCENT, 650, "end")
    else:
        button(x+16, Y+113, 130, "播放全部", "play", True)
        button(x+292, Y+113, 82, "多选")
    rect(x+16, Y+162, 358, 333, "#ffffff", 15, LINE)
    for i in range(4):
        song_row(x, Y+164+i*82, i, selecting, selecting and i in (1, 3))
    txt(x+195, Y+536, "已显示全部音频", 11, MUTED, 400, "middle")
    if selecting:
        rect(x+16, Y+611, 358, 62, "#ffffff", 16, LINE)
        txt(x+28, Y+633, "已选择 2 首", 13, INK, 650)
        txt(x+28, Y+651, "选择批量操作", 10, MUTED)
        rect(x+133, Y+620, 80, 44, "#f5f5f8", 12)
        icon("trash", x+142, Y+633, 18, "#b84e66")
        txt(x+168, Y+642, "移除", 12, "#b84e66", 650)
        button(x+222, Y+620, 140, "移动分组", "move", True, 44)
    dock(x)
    if sheet:
        rect(x, Y, 390, 844, "#242632", 0)
        # The sheet is modal; retain the backdrop through explicit opacity.
        p[-1] = p[-1].replace('fill="#242632"', 'fill="#242632" opacity="0.34"')
        rect(x, Y+347, 390, 497, "#ffffff", 25)
        rect(x+174, Y+357, 42, 4, "#d7d9e0", 2)
        txt(x+22, Y+390, "移动到分组", 20, INK, 720)
        icon("close", x+342, Y+378, 23, MUTED)
        txt(x+22, Y+418, "已选 2 首音频 · 移动后不会重复添加", 11, MUTED)
        options = [
            ("未分组", "3 首音频", False, False),
            ("阿卡贝拉", "当前分组", False, True),
            ("纯音乐", "3 首音频", True, False),
            ("访谈与播客", "2 首音频", False, False),
        ]
        for j, (name, sub, chosen, disabled) in enumerate(options):
            y = Y+437+j*59
            rect(x+16, y, 358, 54, SOFT if chosen else "#ffffff", 12)
            icon("folder", x+28, y+15, 23, ACCENT if chosen else "#9aa0ae" if disabled else "#737886")
            txt(x+65, y+17, name, 14, MUTED if disabled else INK, 650)
            txt(x+65, y+37, sub, 11, MUTED)
            circle(x+344, y+27, 10, "#ffffff", PINK if chosen else "#d0d4dd", 1.4)
            if chosen:
                circle(x+344, y+27, 5, PINK)
        icon("plus", x+27, Y+685, 20, ACCENT)
        txt(x+58, Y+695, "新建分组", 14, ACCENT, 650)
        button(x+16, Y+741, 358, "移动 2 首", primary=True, height=47)
        txt(x+195, Y+807, "完成后返回当前列表", 11, MUTED, 400, "middle")
        rect(x+145, Y+832, 100, 4, "#353844", 2)
    add("</g>")


add(f'<?xml version="1.0" encoding="UTF-8"?><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-labelledby="title desc" font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif">')
add('<title id="title">Bili听 Android 设计稿 04：播放列表分组</title><desc id="desc">四个手机页面展示分组列表、分组详情、多选及移动分组，附新建、重命名、删除分组交互。</desc><defs>')
for key, a, b in [("indigo", "#8396c3", "#40527d"), ("rose", "#c989a4", "#82456b"), ("teal", "#9ac4b2", "#438273"), ("gold", "#e0b68f", "#ab785e")]:
    add(f'<linearGradient id="{key}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')
add("</defs>")
rect(0, 0, W, H, BG)
rect(0, 0, W, 6, PINK)
txt(54, 47, "Bili听 / Android 设计稿 04", 22, INK, 720)
txt(54, 84, "播放列表分组", 31, INK, 750)
txt(W-54, 48, "延续 03 版视觉 · 示例数据 · 待确认", 13, MUTED, 650, "end")
txt(W-54, 85, "单层分组 / 本地管理 / 全部音频汇总", 14, MUTED, 400, "end")
for x, (n, title, hint) in zip(XS, [
    ("01", "播放列表首页", "分组入口"),
    ("02", "分组详情", "固定标题与播放操作"),
    ("03", "多选 / 全选", "批量移动与移除"),
    ("04", "选择目标分组", "底部弹窗"),
]):
    txt(x, 123, n, 13, ACCENT, 700)
    txt(x+33, 123, title, 18, INK, 720)
    txt(x+390, 123, hint, 11, MUTED, 400, "end")

x = XS[0]
frame(x, "播放列表", "12 首音频 · 3 个自建分组", root=True)
group_row(x, Y+117, "全部音频", 12, "queue", "#8798bc", "12 首音频 · 汇总所有分组")
group_row(x, Y+199, "未分组", 3, "folder", "#a1a7b4", "3 首音频 · 新增音频默认放入")
txt(x+20, Y+300, "我的分组", 16, INK, 700)
button(x+261, Y+283, 113, "新建分组", "plus")
group_row(x, Y+329, "阿卡贝拉", 4, "folder", "#cc83a6")
group_row(x, Y+411, "纯音乐", 3, "folder", "#7caa9c")
group_row(x, Y+493, "访谈与播客", 2, "folder", "#c3a473")
txt(x+195, Y+604, "点击分组查看其中的音频", 11, MUTED, 400, "middle")
dock(x)
add("</g>")
detail(XS[1])
detail(XS[2], selecting=True)
detail(XS[3], selecting=True, sheet=True)

for x, s in zip(XS, ["首页直接浏览分组，不再使用下拉框", "只滑动音频列表；点更多管理分组", "全选当前分组，选择后显示批量操作", "选中目标后确认移动，也可新建分组"]):
    txt(x+195, Y+866, s, 12, "#747986", 650, "middle")

# Supplemental interaction states and rules.
TOP = 1049
txt(54, TOP-13, "05  分组管理 · 补充交互", 19, INK, 720)
for x in XS:
    rect(x, TOP+10, 390, 252, "#ffffff", 20, LINE)

x = XS[0]
txt(x+20, TOP+34, "新建分组", 17, INK, 720)
txt(x+20, TOP+61, "输入名称，创建后显示在我的分组中。", 12, MUTED)
rect(x+20, TOP+85, 350, 51, "#ffffff", 12, PINK, 1.5)
txt(x+34, TOP+111, "轻音乐", 15, INK)
txt(x+20, TOP+157, "不可为空或与现有分组重名", 11, MUTED)
button(x+20, TOP+190, 110, "取消", height=43)
button(x+142, TOP+190, 228, "创建", primary=True, height=43)

x = XS[1]
txt(x+20, TOP+34, "分组详情 · 更多菜单", 17, INK, 720)
rect(x+20, TOP+63, 350, 110, SCREEN, 12)
icon("edit", x+34, TOP+77, 22, "#697181")
txt(x+70, TOP+88, "重命名分组", 14, INK)
rect(x+32, TOP+117, 326, 1, LINE)
icon("trash", x+34, TOP+130, 22, "#b84e66")
txt(x+70, TOP+141, "删除分组", 14, "#b84e66", 650)
txt(x+20, TOP+200, "重命名沿用新建分组的名称输入弹窗", 12, MUTED)
txt(x+20, TOP+229, "系统内置分组不可重命名或删除", 12, MUTED)

x = XS[2]
txt(x+20, TOP+34, "删除分组？", 17, INK, 720)
txt(x+20, TOP+70, "确定删除「阿卡贝拉」分组？", 14, INK)
txt(x+20, TOP+101, "其中 4 首音频将返回「未分组」。", 13, MUTED)
txt(x+20, TOP+124, "不会删除音频，也不会修改 B 站收藏。", 12, MUTED)
button(x+20, TOP+190, 110, "取消", height=43)
rect(x+142, TOP+190, 228, 43, "#d65774", 12)
txt(x+256, TOP+212, "删除分组", 13, "#ffffff", 700, "middle")

x = XS[3]
txt(x+20, TOP+34, "分组与播放规则", 17, INK, 720)
for i, (label, sub) in enumerate([
    ("一个音频只属于一个分组", "全部音频自动汇总，不重复添加"),
    ("B 站收藏的新增音频", "默认放入未分组，可再批量移动"),
    ("浏览和整理不打断播放", "点播放全部时切换到该分组的队列"),
]):
    circle(x+25, TOP+74+i*60, 3.5, PINK)
    txt(x+39, TOP+74+i*60, label, 13, INK, 650)
    txt(x+39, TOP+94+i*60, sub, 11, MUTED)

txt(54, H-20, "设计说明：分组仅管理本地播放列表；全部音频、未分组为系统固定入口。播放器和底部 Tab 保持现有布局。", 12, MUTED)
txt(W-54, H-20, "SVG 矢量设计稿 · 无外部素材", 12, MUTED, 400, "end")
add("</svg>")
OUT.write_text("\n".join(p), encoding="utf-8")
print(OUT)
