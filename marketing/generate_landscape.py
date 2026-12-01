#!/usr/bin/env python3
"""生成 6 张 1920x1080 横向 PC/2in1 商店宣传图。"""
import math, random, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate as g

W, H = 1920, 1080
BLUE, BLACK, WHITE, SOFT = g.BLUE, g.BLACK, g.WHITE, g.SOFT
INK, MUTED, HAIR, DARK_HAIR = g.INK, g.MUTED, g.HAIR, g.DARK_HAIR
LIGHT_MUTED = g.LIGHT_MUTED
F_TITLE = ImageFont.truetype(g.FONT_BOLD, 68, index=2)
F_TITLE2 = ImageFont.truetype(g.FONT_BOLD, 56, index=2)
F_SUB = ImageFont.truetype(g.FONT_REG, 27, index=2)
F_LABEL = ImageFont.truetype(g.FONT_BOLD, 23, index=2)
F_SMALL = ImageFont.truetype(g.FONT_REG, 20, index=2)
F_MICRO = ImageFont.truetype(g.FONT_BOLD, 14, index=2)
F_WORD = ImageFont.truetype(g.FONT_BOLD, 30, index=2)
F_WORD2 = ImageFont.truetype(g.FONT_BOLD, 17, index=2)


def header(d, n, dark=True):
    col = WHITE if dark else INK
    d.text((84, 52), "CO", font=F_WORD, fill=col)
    d.text((150, 52), "2", font=F_WORD, fill=BLUE)
    d.text((84, 94), "CANVAS OF OUR OWN", font=F_WORD2, fill=col if dark else MUTED)
    d.text((W - 166, 56), f"{n:02d}/06", font=F_MICRO, fill=MUTED)
    d.rectangle((W - 118, 52, W - 104, 66), fill=BLUE)


def footer(d, dark=True):
    d.line((84, H - 68, W - 84, H - 68), fill=DARK_HAIR if dark else HAIR, width=1)
    d.text((84, H - 52), "art.axolotl.co2", font=F_SMALL, fill=MUTED)
    d.text((W - 286, H - 52), "fco2.pages.dev", font=F_SMALL, fill=MUTED)


def copy(d, title, subtitle, dark=True):
    col = WHITE if dark else INK
    sub = LIGHT_MUTED if dark else MUTED
    y = 196
    for line in g.wrap(d, title, F_TITLE, 760):
        d.text((110, y), line, font=F_TITLE, fill=col)
        y += 88
    for line in g.wrap(d, subtitle, F_SUB, 760):
        d.text((110, y + 18), line, font=F_SUB, fill=sub)
        y += 38


def picture_frame(d, box, dark=True):
    x0, y0, x1, y1 = box
    d.rectangle((x0, y0, x1, y1), fill=WHITE, outline=DARK_HAIR if dark else HAIR, width=2)
    d.rectangle((x0 + 16, y0 + 16, x1 - 16, y1 - 16), fill=SOFT, outline=HAIR, width=1)


def make_hero():
    img = Image.new("RGB", (W, H), BLACK); d = ImageDraw.Draw(img)
    header(d, 1); copy(d, "每一笔，\n都是你的。", "为画手而生的 Android 画布\n压感笔刷 · 图层 · 套索 · 2.5D 光影")
    px, py, pw, ph = 1190, 150, 540, 790
    g.phone_frame(img, d, px, py, pw, ph)
    d.rectangle((px + 22, py + 62, px + pw - 22, py + ph - 84), fill=WHITE)
    g.art_strokes(d, (px + 44, py + 100, px + pw - 44, py + ph - 190), 1)
    d.rectangle((px + 120, py + ph - 150, px + pw - 120, py + ph - 104), fill=WHITE, outline=HAIR, width=1)
    d.text((px + 144, py + ph - 138), "钢笔  24 px · 100%", font=F_SMALL, fill=INK)
    footer(d); return img


def make_brushes():
    img = Image.new("RGB", (W, H), SOFT); d = ImageDraw.Draw(img)
    header(d, 2, False); copy(d, "200+ 支笔刷，\n从岩石到厚涂。", "自然纹理 144 支 · 高级厚涂 56 支\n还可以把选区存成自己的 .co2p 笔刷", False)
    g.draw_brush_grid(img, d, 920, 150, 910, 760, cols=3, seed=21)
    footer(d, False); return img


def make_lighting():
    img = Image.new("RGB", (W, H), BLACK); d = ImageDraw.Draw(img)
    header(d, 3); copy(d, "光落下来，\n画面立起来。", "高度图 + 三渲二光影\n可调光源、分色阶、浮雕、阴影和边缘光")
    for i, x in enumerate((880, 1380)):
        picture_frame(d, (x, 160, x + 430, 850))
        d.polygon([(x + 50, 700), (x + 215, 380), (x + 380, 700)], fill=(55, 55, 65) if i else (155, 155, 165))
        d.ellipse((x + 280, 260, x + 360, 340), fill=BLUE if i else (205, 205, 215))
        if i:
            for k in range(5):
                d.arc((x + 40 + k * 8, 680 + k * 5, x + 390 - k * 8, 790 - k * 5), 200, 340, fill=(35, 35, 45), width=3)
        d.text((x + 22, 874), "原始平涂" if i == 0 else "2.5D 光影", font=F_LABEL, fill=WHITE)
        d.text((x + 22, 912), "只有颜色" if i == 0 else "高度 + 光向 + 分色阶", font=F_SMALL, fill=LIGHT_MUTED)
        d.rectangle((x + 390, 160, x + 404, 174), fill=BLUE)
    footer(d); return img


def make_animation():
    img = Image.new("RGB", (W, H), SOFT); d = ImageDraw.Draw(img)
    header(d, 4, False)
    copy(d, "手书动画，\n帧与帧之间。", "逐帧绘制 · 洋葱皮 · 停留帧 · 音轨卡点\n导出 GIF / APNG / MP4", False)
    x0, y0 = 900, 190
    cw, ch = 560, 520
    for i in range(4):
        x, y = x0 + i * 46, y0 + i * 45
        d.rectangle((x, y, x + cw, y + ch), fill=WHITE, outline=HAIR, width=2)
        if i < 3:
            for k, c in enumerate([(220, 120, 120), (110, 170, 210), (115, 185, 140)]):
                yy = y + 130 + k * 95
                d.line((x + 60, yy, x + cw - 60, yy + 12), fill=c, width=4)
        else:
            g.art_strokes(d, (x + 30, y + 60, x + cw - 30, y + ch - 60), 3)
    d.rectangle((x0 + 20, 900, x0 + 340, 956), fill=BLACK)
    d.text((x0 + 40, 914), "逐帧 · 洋葱皮", font=F_LABEL, fill=WHITE)
    d.rectangle((x0 + 360, 900, x0 + 500, 956), fill=BLUE)
    footer(d, False); return img


def make_cloud():
    img = Image.new("RGB", (W, H), BLACK); d = ImageDraw.Draw(img)
    header(d, 5); copy(d, "作品不只\n在一台设备。", "WebDAV · 坚果云 · NAS\n123云盘 / 阿里云盘 / 夸克 / 百度 / OneDrive / Google Drive")
    px, py, pw, ph = 890, 180, 360, 700
    g.phone_frame(img, d, px, py, pw, ph)
    d.rectangle((px + 20, py + 58, px + pw - 20, py + ph - 80), fill=WHITE)
    g.art_strokes(d, (px + 30, py + 100, px + pw - 30, py + ph - 180), 4)
    nodes = [("坚果云", 1370, 200), ("NAS", 1580, 390), ("WebDAV", 1370, 580), ("网盘网关", 1580, 770)]
    for name, x, y in nodes:
        d.rectangle((x, y, x + 250, y + 92), fill=BLACK, outline=DARK_HAIR, width=1)
        d.text((x + 18, y + 32), name, font=F_LABEL, fill=WHITE)
        d.rectangle((x + 228, y + 10, x + 240, y + 22), fill=BLUE)
    for _, x, y in nodes:
        d.line((px + pw, py + ph // 2, x, y + 46), fill=BLUE, width=2)
    d.text((890, 940), "本地优先。连接测试、立即备份、云端恢复。", font=F_SUB, fill=LIGHT_MUTED)
    footer(d); return img


def make_ai():
    img = Image.new("RGB", (W, H), SOFT); d = ImageDraw.Draw(img)
    header(d, 6, False); copy(d, "AI 是助手，\n不是画手。", "只读坐标、图层和帧参数，不读像素\n给建议、给走路循环参数，不替你落笔", False)
    x0, y0, x1, y1 = 900, 150, 1840, 950
    d.rectangle((x0, y0, x1, y1), fill=WHITE, outline=HAIR, width=2)
    d.rectangle((x0, y0, x1, y0 + 74), fill=BLACK)
    d.text((x0 + 24, y0 + 22), "AI 助手", font=F_LABEL, fill=WHITE)
    d.text((x1 - 300, y0 + 28), "2 图层 · 18 笔画 · 8 帧", font=F_SMALL, fill=LIGHT_MUTED)
    y = y0 + 104
    for text, user in [
        ("请给这个角色一个简单的走路循环。", True),
        ("可以。建议 8 帧、12 fps；第 1/3/5/7 帧左右脚交替，\n第 2/4/6/8 帧做上下 4px 的重心起伏。\nAI 只给参数，帧仍由你确认。", False),
    ]:
        w = 470 if user else 760
        lines = g.wrap(d, text, F_SUB, w - 40)
        bh = len(lines) * 38 + 32
        x = x1 - 30 - w if user else x0 + 24
        d.rectangle((x, y, x + w, y + bh), fill=BLACK if user else SOFT, outline=BLACK if user else HAIR, width=1)
        ty = y + 14
        for line in lines:
            d.text((x + 18, ty), line, font=F_SUB, fill=WHITE if user else INK)
            ty += 38
        y += bh + 16
    d.rectangle((x0 + 24, y1 - 96, x1 - 180, y1 - 42), fill=SOFT, outline=HAIR, width=1)
    d.text((x0 + 42, y1 - 82), "问 AI 关于这幅画的事…", font=F_SMALL, fill=MUTED)
    d.rectangle((x1 - 160, y1 - 96, x1 - 96, y1 - 42), fill=BLUE)
    d.text((x1 - 134, y1 - 84), "↑", font=F_LABEL, fill=BLACK)
    d.text((x0 + 24, y1 - 34), "只读取坐标与图层参数，不读取像素；AI 只给建议，不改画。", font=F_SMALL, fill=MUTED)
    footer(d, False); return img


if __name__ == "__main__":
    out = Path(__file__).resolve().parent / "landscape"
    out.mkdir(exist_ok=True)
    for name, fn in {
        "01-hero.png": make_hero, "02-brushes.png": make_brushes, "03-lighting.png": make_lighting,
        "04-animation.png": make_animation, "05-cloud.png": make_cloud, "06-ai.png": make_ai,
    }.items():
        fn().save(out / name, "PNG", optimize=True)
        print(out / name)
