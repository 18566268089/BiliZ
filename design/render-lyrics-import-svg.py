"""Generate Bili听 V6 lyric/subtitle import and editor review as a standalone SVG."""
from html import escape
from pathlib import Path

OUT = Path(__file__).with_name("BiliVideo-UI-review-v6.svg")
W, H = 1370, 3100
XS = [48, 490, 932]
YS = [150, 1073, 1996]
BG, SCREEN, INK, MUTED = "#edf0f4", "#f7f8fa", "#242632", "#858a98"
LINE, PINK, ACCENT, SOFT, WHITE = "#e6e8ee", "#ec649a", "#c6457b", "#fff1f6", "#ffffff"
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
    "down": '<path d="m5 9 7 7 7-7"/>',
    "right": '<path d="M4 12h15m-6-6 6 6-6 6"/>',
    "left": '<path d="M20 12H5m6-6-6 6 6 6"/>',
    "chevron": '<path d="m9 5 7 7-7 7"/>',
    "close": '<path d="m6 6 12 12M18 6 6 18"/>',
    "music": '<path d="M9 18V5l11-2v13M9 18a3 3 0 1 1-3-3h3M20 16a3 3 0 1 1-3-3h3"/>',
    "wave": '<path d="M3 10v4M7 7v10M12 3v18M17 7v10M21 10v4"/>',
    "lyrics": '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 8h8m-8 4h8m-8 4h5"/>',
    "import": '<path d="M12 3v12m-4-4 4 4 4-4M4 15v6h16v-6"/>',
    "search": '<circle cx="10" cy="10" r="6"/><path d="m15 15 5 5"/>',
    "globe": '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c5 5 5 13 0 18m0-18c-5 5-5 13 0 18"/>',
    "folder": '<path d="M3 7V5h7l2 3h9v12H3z"/>',
    "file": '<path d="M5 3h10l4 4v14H5zM15 3v5h4M8 12h8m-8 4h8"/>',
    "edit": '<path d="m4 15 11-11 5 5-11 11H4zM13 6l5 5"/>',
    "clock": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    "reset": '<path d="M4 11a8 8 0 1 1 2 6m-2-6V5m0 6h6"/>',
    "check": '<path d="m5 12 4 4 10-10"/>',
    "play": '<path d="M8 5v14l12-7z" fill="currentColor" stroke="none"/>',
    "pause": '<path d="M8 5v14M16 5v14" stroke-width="3"/>',
    "prev": '<path d="m19 5-12 7 12 7z" fill="currentColor" stroke="none"/><path d="M5 5v14"/>',
    "next": '<path d="m5 5 12 7-12 7z" fill="currentColor" stroke="none"/><path d="M19 5v14"/>',
    "shuffle": '<path d="M3 6h3c5 0 6 12 11 12h4m-3-3 3 3-3 3M3 18h3c2 0 4-3 6-6s3-6 5-6h4m-3-3 3 3-3 3"/>',
    "repeat": '<path d="M4 8h15l-3-3m3 3-3 3M20 16H5l3-3m-3 3 3 3"/>',
    "queue": '<path d="M4 6h13M4 11h13M4 16h8M18 10v9a2.5 2.5 0 1 1-2.5-2.5H18l4-1V9z"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
    "minus": '<path d="M5 12h14"/>',
    "trash": '<path d="M4 7h16M9 7V4h6v3m3 0-1 14H7L6 7m4 3v7m4-7v7"/>',
    "wifi": '<path d="M3 9a14 14 0 0 1 18 0M6 13a9 9 0 0 1 12 0m-9 4a4 4 0 0 1 6 0"/>',
    "info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v6"/><circle cx="12" cy="7" r=".8" fill="currentColor"/>',
}


def icon(name, x, y, size=24, color=INK):
    add(f'<g transform="translate({x} {y}) scale({size/24})" color="{color}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">{ICONS[name]}</g>')


def cover(x, y, w, h, radius=14):
    rect(x, y, w, h, "url(#art)", radius)
    size = min(w, h)*.32
    icon("music", x+(w-size)/2, y+(h-size)/2, size, WHITE)
    if w > 150:
        add(f'<path d="M{x+18} {y+h-45} Q{x+w*.35} {y+h-101} {x+w*.62} {y+h-60} T{x+w-18} {y+h-88}" fill="none" stroke="#ffffff" stroke-width="2" opacity=".22"/>')


def button(x, y, w, label, glyph=None, primary=False, height=42):
    rect(x, y, w, height, PINK if primary else "#fce8f0", 12)
    c = WHITE if primary else ACCENT
    if glyph:
        icon(glyph, x+11, y+(height-18)/2, 18, c)
        txt(x+35, y+height/2, label, 12, c, 650)
    else:
        txt(x+w/2, y+height/2, label, 13, c, 650, "middle")


def frame(x, y, title=None, sub=None, back=True, action=None):
    rect(x-1, y-1, 392, 846, WHITE, 30, "#d4d9e2")
    add(f'<clipPath id="phone{x}-{y}"><rect x="{x}" y="{y}" width="390" height="844" rx="29"/></clipPath><g clip-path="url(#phone{x}-{y})">')
    rect(x, y, 390, 844, SCREEN)
    txt(x+23, y+20, "22:10", 12, INK, 700)
    txt(x+298, y+20, "5G", 11, INK, 650)
    icon("wifi", x+319, y+12, 14, INK)
    txt(x+338, y+20, "82%", 11, INK, 650)
    rect(x+364, y+16, 15, 8, "none", 2, INK)
    rect(x+366, y+18, 10, 4, INK, 1)
    if title:
        if back:
            icon("back", x+17, y+55, 25)
        tx = x+58 if back else x+20
        txt(tx, y+65, title, 22, INK, 720)
        if sub:
            txt(tx, y+91, sub, 11, MUTED)
    if action:
        txt(x+367, y+65, action, 14, ACCENT, 650, "end")


def gesture(x, y):
    rect(x+145, y+832, 100, 4, "#353844", 2)
    add("</g>")


def page_tabs(x, y, lyrics=False):
    # Lyrics is spatially left of Player: a rightward finger gesture enters it.
    rect(x+110, y, 170, 35, WHITE, 12, LINE)
    rect(x+112+(0 if lyrics else 83), y+2, 83, 31, "#fce8f0", 10)
    icon("lyrics", x+126, y+8, 18, ACCENT if lyrics else MUTED)
    txt(x+150, y+18, "歌词", 12, ACCENT if lyrics else MUTED, 650)
    icon("music", x+210, y+8, 18, MUTED if lyrics else ACCENT)
    txt(x+234, y+18, "播放", 12, MUTED if lyrics else ACCENT, 650)


def player_header(x, y, lyrics=False):
    icon("down", x+17, y+51, 27)
    txt(x+195, y+58, "歌词" if lyrics else "正在播放", 17, INK, 700, "middle")
    txt(x+195, y+81, "城市晚风 · 示例音频" if lyrics else "我的播放列表", 11, MUTED, 400, "middle")
    rect(x+306, y+45, 68, 40, "#fce8f0", 12)
    icon("import", x+314, y+55, 18, ACCENT)
    txt(x+337, y+65, "导入", 12, ACCENT, 650)
    page_tabs(x, y+106, lyrics)


def dock(x, y):
    # All player pages share the exact same lower control coordinates.
    rect(x, y+643, 390, 201, SCREEN)
    rect(x+28, y+656, 334, 4, "#e4e5eb", 2)
    rect(x+28, y+656, 133, 4, PINK, 2)
    circ(x+161, y+658, 6, PINK)
    txt(x+28, y+676, "1:31", 11, MUTED)
    txt(x+362, y+676, "3:48", 11, MUTED, 400, "end")
    for op, cx in [("shuffle", x+49), ("prev", x+119), ("next", x+271), ("repeat", x+341)]:
        icon(op, cx-13, y+708, 26, "#69717e")
    circ(x+195, y+721, 30, PINK)
    icon("pause", x+181, y+707, 28, WHITE)
    rect(x+20, y+767, 350, 49, WHITE, 14, LINE)
    icon("queue", x+32, y+780, 23, MUTED)
    txt(x+67, y+791, "播放队列 · 12 首", 13, INK, 650)
    icon("chevron", x+337, y+781, 21, MUTED)


LINES = [
    ("01:16.40", "路灯轻轻亮起来"),
    ("01:22.20", "风绕过安静的街"),
    ("01:29.00", "把今天交给晚风"),
    ("01:35.80", "让每一步都慢下来"),
    ("01:42.50", "在夜色里听见自己"),
]


def full_player(x, y):
    frame(x, y)
    player_header(x, y)
    cover(x+57, y+168, 276, 276, 23)
    txt(x+26, y+484, "城市晚风", 24, INK, 720)
    txt(x+26, y+514, "示例 UP 主", 13, MUTED)
    rect(x+26, y+553, 338, 43, WHITE, 13, LINE)
    icon("right", x+41, y+565, 20, ACCENT)
    txt(x+73, y+575, "向右滑进入歌词 · 点击「歌词」也可进入", 11, ACCENT, 650)
    dock(x, y)
    gesture(x, y)


def lyric_player(x, y, close=True):
    frame(x, y)
    player_header(x, y, True)
    rect(x+16, y+154, 358, 49, WHITE, 14, LINE)
    button(x+23, y+160, 107, "时间调整", "clock", height=37)
    button(x+138, y+160, 91, "编辑歌词", "edit", height=37)
    txt(x+360, y+179, "已导入", 11, MUTED, 650, "end")
    for i, (time, line) in enumerate(LINES):
        cy = y+260+i*70
        if i == 2:
            rect(x+17, cy-33, 356, 66, SOFT, 16)
            rect(x+23, cy-19, 3, 38, PINK, 1.5)
            icon("wave", x+36, cy-9, 18, ACCENT)
        txt(x+195, cy-12, line, 22 if i == 2 else 18, ACCENT if i == 2 else "#858a98", 720 if i == 2 else 500, "middle")
        txt(x+195, cy+16, time, 10, ACCENT if i == 2 else "#a6aab4", 650 if i == 2 else 400, "middle")
    txt(x+195, y+624, "点击歌词跳转 · 手动滚动后可回到当前行", 11, MUTED, 400, "middle")
    dock(x, y)
    if close:
        gesture(x, y)


def option(x, y, label, desc, glyph, color):
    rect(x+16, y, 358, 76, WHITE, 15, LINE)
    rect(x+28, y+13, 50, 50, color, 13)
    icon(glyph, x+40, y+25, 26, WHITE)
    txt(x+92, y+25, label, 16, INK, 700)
    txt(x+92, y+50, desc, 11, MUTED)
    icon("chevron", x+340, y+28, 20, MUTED)


def import_sheet(x, y):
    lyric_player(x, y, close=False)
    rect(x, y, 390, 844, INK, opacity=.34)
    rect(x, y+364, 390, 480, WHITE, 25)
    rect(x+174, y+375, 42, 4, "#d7d9e0", 2)
    txt(x+21, y+407, "导入字幕 / 歌词", 22, INK, 720)
    icon("close", x+342, y+395, 23, MUTED)
    txt(x+21, y+437, "导入到「城市晚风」· 不影响正在播放", 12, MUTED)
    option(x, y+460, "扫描导入", "智能识别当前音频，生成带时间轴的文本", "wave", "#cc83a6")
    option(x, y+546, "联网导入", "输入歌名搜索，选择匹配的歌词", "globe", "#7caa9c")
    option(x, y+632, "本地导入", "选择 LRC / SRT / VTT / TXT 文件", "folder", "#8798bc")
    rect(x+16, y+726, 358, 69, SCREEN, 12)
    icon("info", x+29, y+741, 20, MUTED)
    txt(x+60, y+745, "三种方式均先预览，确认后保存。", 12, MUTED)
    txt(x+60, y+770, "已有歌词不会被直接覆盖。", 11, MUTED)
    gesture(x, y)


def compact_audio(x, y, note="当前音频 · 3:48"):
    rect(x+16, y, 358, 74, WHITE, 14, LINE)
    cover(x+27, y+12, 50, 50, 10)
    txt(x+91, y+26, "城市晚风", 15, INK, 650)
    txt(x+91, y+48, note, 11, MUTED)


def scan(x, y):
    frame(x, y, "扫描导入", "智能识别当前音频中的人声 / 文本", action="取消")
    compact_audio(x, y+118, "示例 UP 主 · 3:48")
    rect(x+16, y+212, 358, 285, WHITE, 17, LINE)
    circ(x+195, y+283, 44, SOFT)
    icon("wave", x+172, y+260, 46, ACCENT)
    txt(x+195, y+349, "正在识别音频…", 18, INK, 720, "middle")
    txt(x+195, y+377, "已处理 01:24 / 03:48", 12, MUTED, 400, "middle")
    rect(x+38, y+406, 314, 7, "#f1e4eb", 3.5)
    rect(x+38, y+406, 116, 7, PINK, 3.5)
    txt(x+352, y+430, "37%", 12, ACCENT, 650, "end")
    txt(x+195, y+462, "正在生成可编辑的时间戳与字幕文本", 11, MUTED, 400, "middle")
    rect(x+16, y+515, 358, 122, WHITE, 14, LINE)
    txt(x+29, y+540, "扫描设置", 14, INK, 700)
    txt(x+29, y+567, "识别范围", 12, MUTED)
    txt(x+360, y+567, "当前整首音频", 12, INK, 650, "end")
    txt(x+29, y+596, "识别语言", 12, MUTED)
    txt(x+360, y+596, "自动识别", 12, INK, 650, "end")
    txt(x+195, y+655, "示意进度 · 识别耗时及准确率取决于音频", 11, MUTED, 400, "middle")
    button(x+16, y+728, 358, "停止扫描", height=48)
    txt(x+195, y+798, "完成后自动进入歌词预览，不直接保存", 11, MUTED, 400, "middle")
    gesture(x, y)


def field(x, y, label, value, width=358, focus=False, glyph=None):
    txt(x, y, label, 12, MUTED, 650)
    rect(x, y+15, width, 49, WHITE, 12, PINK if focus else LINE, 1.2)
    offset = 13
    if glyph:
        icon(glyph, x+13, y+29, 20, MUTED)
        offset = 43
    txt(x+offset, y+40, value, 14, INK, 500)


def online(x, y):
    frame(x, y, "联网导入", "输入歌曲名称并选择匹配歌词")
    field(x+16, y+119, "歌曲名称", "城市晚风", focus=True, glyph="search")
    field(x+16, y+199, "歌手（选填）", "示例歌手")
    button(x+16, y+278, 358, "搜索歌词", "search", True, 43)
    txt(x+20, y+350, "搜索结果 · 3 条", 15, INK, 700)
    txt(x+370, y+350, "仅示例数据", 11, MUTED, 400, "end")
    for i, (title, detail, extra) in enumerate([
        ("城市晚风", "示例歌手 · 3:48", "带时间轴 · LRC"),
        ("城市晚风（现场版）", "示例歌手 · 4:16", "带时间轴 · LRC"),
        ("城市晚风", "其他演唱版本 · 3:52", "纯文本 · TXT"),
    ]):
        cy = y+373+i*88
        rect(x+16, cy, 358, 79, SOFT if i == 0 else WHITE, 14, "#edc4d6" if i == 0 else LINE)
        icon("lyrics", x+28, cy+16, 28, ACCENT if i == 0 else MUTED)
        txt(x+69, cy+20, title, 14, INK, 650)
        txt(x+69, cy+43, detail, 11, MUTED)
        txt(x+69, cy+63, extra, 10, ACCENT if i == 0 else MUTED)
        circ(x+345, cy+39, 10, WHITE, PINK if i == 0 else "#c8cdd6", 1.5)
        if i == 0:
            circ(x+345, cy+39, 5, PINK)
    txt(x+20, y+652, "选择与当前音频版本、时长最接近的结果", 11, MUTED)
    button(x+16, y+739, 358, "预览选中歌词", primary=True, height=48)
    txt(x+195, y+808, "可用结果取决于实际接入的歌词来源", 11, MUTED, 400, "middle")
    gesture(x, y)


def local(x, y):
    frame(x, y, "本地导入", "选择已有的字幕 / 歌词文件")
    compact_audio(x, y+118, "保存目标 · 当前音频")
    rect(x+16, y+211, 358, 86, WHITE, 14, LINE)
    txt(x+29, y+233, "支持的文件格式", 14, INK, 700)
    for i, f in enumerate(["LRC", "SRT", "VTT", "TXT"]):
        rect(x+29+i*83, y+254, 74, 28, "#fce8f0", 8)
        txt(x+66+i*83, y+268, f, 12, ACCENT, 650, "middle")
    txt(x+18, y+322, "系统文件选择器示意", 12, MUTED, 650)
    rect(x+16, y+343, 358, 325, WHITE, 17, LINE)
    icon("folder", x+29, y+359, 24, MUTED)
    txt(x+64, y+371, "下载 / 歌词", 15, INK, 650)
    icon("search", x+335, y+359, 23, MUTED)
    rect(x+29, y+392, 332, 1, LINE)
    for i, (name, desc, chosen) in enumerate([
        ("城市晚风.lrc", "带时间轴 · 2.4 KB", True),
        ("城市晚风.srt", "字幕 · 4.1 KB", False),
        ("晚风记录.txt", "纯文本 · 1.2 KB", False),
    ]):
        cy = y+404+i*75
        rect(x+25, cy, 340, 66, SOFT if chosen else WHITE, 10)
        icon("file", x+36, cy+19, 25, ACCENT if chosen else MUTED)
        txt(x+72, cy+21, name, 13, INK, 650)
        txt(x+72, cy+43, desc, 11, MUTED)
        if chosen:
            circ(x+342, cy+32, 12, PINK)
            icon("check", x+334, cy+24, 16, WHITE)
    txt(x+20, y+694, "TXT 无时间戳时以普通文本显示，可手动打点", 11, MUTED)
    button(x+16, y+739, 358, "打开并预览", primary=True, height=48)
    txt(x+195, y+808, "仅通过系统选择文件，不扫整台手机", 11, MUTED, 400, "middle")
    gesture(x, y)


def preview(x, y):
    frame(x, y, "歌词预览", "扫描 / 联网 / 本地共用确认步骤", action="取消")
    compact_audio(x, y+118, "导入目标 · 当前音频")
    rect(x+16, y+208, 358, 64, SOFT, 13)
    icon("check", x+28, y+224, 23, ACCENT)
    txt(x+62, y+228, "已解析 24 行 · 含时间戳", 14, INK, 650)
    txt(x+62, y+250, "示例：本地 LRC · 先检查文字和时间轴", 11, MUTED)
    txt(x+20, y+300, "部分歌词预览", 15, INK, 700)
    txt(x+367, y+300, "点击可编辑", 11, ACCENT, 650, "end")
    rect(x+16, y+322, 358, 334, WHITE, 16, LINE)
    for i, (time, line) in enumerate(LINES):
        cy = y+348+i*61
        txt(x+29, cy, time, 11, MUTED, 650)
        txt(x+116, cy, line, 14, INK, 600)
        icon("edit", x+337, cy-10, 19, MUTED)
        if i < len(LINES)-1:
            rect(x+28, cy+28, 332, 1, LINE)
    txt(x+195, y+638, "… 其余歌词可向下滑动查看", 11, MUTED, 400, "middle")
    rect(x+16, y+672, 358, 50, "#fff8ee", 12)
    icon("info", x+28, y+686, 20, "#b3874b")
    txt(x+58, y+688, "若已有歌词，确认时询问是否替换。", 12, "#97723e")
    txt(x+58, y+705, "取消不改变原歌词。", 10, "#97723e")
    button(x+16, y+739, 110, "继续编辑", height=48)
    button(x+136, y+739, 238, "确认导入", primary=True, height=48)
    txt(x+195, y+808, "保存到本地，返回歌词页继续播放", 11, MUTED, 400, "middle")
    gesture(x, y)


def timing(x, y):
    lyric_player(x, y, close=False)
    rect(x, y, 390, 844, INK, opacity=.34)
    rect(x, y+332, 390, 512, WHITE, 25)
    rect(x+174, y+343, 42, 4, "#d7d9e0", 2)
    txt(x+21, y+375, "调整歌词时间轴", 22, INK, 720)
    icon("close", x+342, y+363, 23, MUTED)
    txt(x+21, y+406, "整体调整 · 所有带时间戳的歌词同步移动", 12, MUTED)
    rect(x+16, y+430, 358, 93, SOFT, 17)
    txt(x+195, y+449, "当前偏移", 12, MUTED, 650, "middle")
    txt(x+195, y+485, "+0.50 s", 35, ACCENT, 750, "middle")
    txt(x+195, y+509, "歌词比原时间晚 0.50 秒显示", 11, MUTED, 400, "middle")
    button(x+16, y+537, 173, "提前 0.5s", "minus", height=47)
    button(x+201, y+537, 173, "延后 0.5s", "plus", height=47)
    button(x+16, y+594, 173, "提前 0.1s", "minus", height=40)
    button(x+201, y+594, 173, "延后 0.1s", "plus", height=40)
    rect(x+16, y+647, 358, 57, SCREEN, 13)
    icon("wave", x+26, y+669, 20, ACCENT)
    txt(x+58, y+667, "实时预览 · 把今天交给晚风", 13, INK, 650)
    txt(x+58, y+687, "播放位置 1:31 · 调整后 01:29.50", 11, MUTED)
    button(x+16, y+718, 94, "重置", "reset", height=46)
    button(x+118, y+718, 94, "取消", height=46)
    button(x+220, y+718, 154, "保存调整", primary=True, height=46)
    txt(x+195, y+791, "仅改变歌词显示时间，不改变音频播放进度", 11, MUTED, 400, "middle")
    gesture(x, y)


def editor(x, y):
    frame(x, y, "编辑歌词", "修改歌词文字或单行时间戳", action="保存")
    rect(x+16, y+116, 358, 57, WHITE, 13, LINE)
    icon("music", x+28, y+132, 22, ACCENT)
    txt(x+62, y+135, "城市晚风", 14, INK, 650)
    txt(x+62, y+155, "24 行 · 已修改 1 行", 11, MUTED)
    txt(x+360, y+145, "取消编辑", 12, ACCENT, 650, "end")
    for i, (time, line) in enumerate(LINES[:2]):
        cy = y+188+i*62
        rect(x+16, cy, 358, 54, WHITE, 11, LINE)
        txt(x+29, cy+27, time, 11, MUTED, 650)
        txt(x+116, cy+27, line, 13, INK)
        icon("edit", x+337, cy+17, 20, MUTED)
    cy = y+314
    rect(x+16, cy, 358, 291, SOFT, 17, "#eccfdd")
    txt(x+29, cy+24, "正在编辑 · 第 15 行", 14, ACCENT, 700)
    icon("trash", x+337, cy+13, 21, "#b84e66")
    field(x+29, cy+46, "开始时间（分:秒.百分秒）", "01:29.40", 214, True)
    button(x+253, cy+61, 108, "取当前时间", height=49)
    button(x+29, cy+122, 159, "提前 0.1s", "minus", height=36)
    button(x+201, cy+122, 159, "延后 0.1s", "plus", height=36)
    txt(x+29, cy+180, "歌词 / 字幕文字", 12, MUTED, 650)
    rect(x+29, cy+196, 332, 54, WHITE, 10, PINK)
    txt(x+41, cy+223, "把今天交给晚风", 15, INK, 650)
    rect(x+162, cy+212, 1.5, 21, PINK)
    txt(x+29, cy+267, "结束时间按下一行 / 字幕原有结束时间处理", 10, MUTED)
    rect(x+16, y+619, 358, 52, WHITE, 11, LINE)
    txt(x+29, y+645, LINES[3][0], 11, MUTED, 650)
    txt(x+116, y+645, LINES[3][1], 13, INK)
    icon("edit", x+337, y+635, 20, MUTED)
    button(x+16, y+684, 358, "在选中行后新增一行", "plus", height=39)
    rect(x+16, y+738, 358, 73, SOFT, 14, "#f0d7e3")
    cover(x+27, y+751, 44, 44, 9)
    txt(x+83, y+759, "边听边校准", 12, INK, 650)
    txt(x+83, y+781, "1:31 / 3:48", 11, MUTED)
    circ(x+340, y+774, 19, PINK)
    icon("pause", x+330, y+764, 20, WHITE)
    gesture(x, y)


add(f'<?xml version="1.0" encoding="UTF-8"?><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-labelledby="title desc" font-family="Microsoft YaHei, PingFang SC, Noto Sans CJK SC, sans-serif">')
add('<title id="title">Bili听 Android 设计稿 06：字幕与歌词导入、同步和编辑</title><desc id="desc">九个手机界面展示完整播放器右滑进入歌词页，扫描、联网、本地导入，共用预览，整体时间调整以及逐行编辑。</desc><defs><linearGradient id="art" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#92a7cf"/><stop offset=".55" stop-color="#7a7eac"/><stop offset="1" stop-color="#39486e"/></linearGradient></defs>')
rect(0, 0, W, H, BG)
rect(0, 0, W, 6, PINK)
txt(48, 43, "Bili听 / Android 设计稿 06", 22, INK, 720)
txt(48, 78, "三种歌词导入  ·  右滑歌词页  ·  时间轴与文本编辑", 26, INK, 750)
txt(W-48, 43, "延续 V5 · 原创示例文本 · 待确认", 13, MUTED, 650, "end")

rows = [
    [
        ("01", "完整播放器", "右滑进入歌词", full_player, "完整播放器保留原有控制区，右上角导入"),
        ("02", "同步歌词页", "左滑返回播放", lyric_player, "高亮当前行 · 自动滚动 · 点歌词定位"),
        ("03", "导入方式", "底部弹窗", import_sheet, "播放器和歌词页共用同一个导入入口"),
    ],
    [
        ("04", "扫描导入", "识别当前音频", scan, "识别文本和时间戳，支持停止，结果先预览"),
        ("05", "联网导入", "歌名 / 歌手搜索", online, "选择匹配版本，先预览再导入"),
        ("06", "本地导入", "系统文件选择", local, "带时间轴文件自动解析，纯文本可编辑"),
    ],
    [
        ("07", "歌词预览", "三种方式统一确认", preview, "确认才保存；已存在歌词时询问替换"),
        ("08", "整体时间调整", "提前 / 延后", timing, "全局偏移实时预听，重置或取消不覆盖原值"),
        ("09", "逐行编辑", "文字 / 时间戳", editor, "修改单行、按当前播放时间打点、增删行"),
    ],
]
for y, row in zip(YS, rows):
    for x, (num, title, hint, renderer, foot) in zip(XS, row):
        txt(x, y-24, num, 13, ACCENT, 700)
        txt(x+32, y-24, title, 18, INK, 720)
        txt(x+390, y-24, hint, 11, MUTED, 400, "end")
        renderer(x, y)
        txt(x+195, y+863, foot, 12, MUTED, 650, "middle")

for x in XS:
    rect(x, 2888, 390, 174, WHITE, 17, LINE)
txt(XS[0]+17, 2910, "页面与播放控制", 15, INK, 720)
for i, s in enumerate([
    "右滑进入歌词，左滑回播放器，也可点页签。",
    "歌词页无内容时显示「导入字幕 / 歌词」入口。",
    "播放时同步高亮，手动滚动可回到当前行。",
    "两页共用播放控制、进度和当前播放队列。",
    "上一首 / 下一首自动切换对应音频的歌词。",
]):
    txt(XS[0]+17, 2937+i*25, s, 12, MUTED)
txt(XS[1]+17, 2910, "导入与存储规则", 15, INK, 720)
for i, s in enumerate([
    "三种来源统一预览，确认后才保存或替换。",
    "歌词按音频标识（BVID + CID）单独保存在本地。",
    "扫描的是当前音频，不采集麦克风。",
    "识别服务与联网歌词来源尚未选定。",
    "远程识别时需明确告知音频上传并征得同意。",
]):
    txt(XS[1]+17, 2937+i*25, s, 12, MUTED)
txt(XS[2]+17, 2910, "时间轴与编辑规则", 15, INK, 720)
for i, s in enumerate([
    "负偏移 = 提前显示；正偏移 = 延后显示。",
    "整首偏移不移动音频进度，可重置为 0。",
    "单行时间戳可编辑，按时间顺序同步显示。",
    "无时间戳的 TXT 可手动打点后启用同步。",
    "编辑时保留原稿，取消不保存，确认才生效。",
]):
    txt(XS[2]+17, 2937+i*25, s, 12, MUTED)
txt(48, H-14, "SVG 矢量设计稿 · 示例歌词为原创演示文本 · 暂不涉及音频上传或联网接口的实际实现", 11, MUTED)
txt(W-48, H-14, "仅供交互确认 · 尚未实现", 11, MUTED, 400, "end")
add("</svg>")
OUT.write_text("\n".join(p), encoding="utf-8")
print(OUT)
