#!/usr/bin/env python3
"""生成 6 张 1080x1920 应用商店宣传图。"""
import math, random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

W, H = 1080, 1920
BLUE = (47, 128, 255)
BLACK = (0, 0, 0)
WHITE = (255, 255, 255)
PAPER = (255, 255, 255)
SOFT = (247, 247, 247)
INK = (0, 0, 0)
BODY = (26, 26, 26)
MUTED = (117, 117, 117)
LIGHT_MUTED = (179, 179, 179)
HAIR = (204, 204, 204)
DARK_HAIR = (94, 94, 94)

FONT_BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
FONT_REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
f_title = ImageFont.truetype(FONT_BOLD, 74, index=2)
f_title_sm = ImageFont.truetype(FONT_BOLD, 62, index=2)
f_sub = ImageFont.truetype(FONT_REG, 30, index=2)
f_label = ImageFont.truetype(FONT_BOLD, 25, index=2)
f_small = ImageFont.truetype(FONT_REG, 22, index=2)
f_micro = ImageFont.truetype(FONT_BOLD, 16, index=2)
f_word = ImageFont.truetype(FONT_BOLD, 34, index=2)
f_word2 = ImageFont.truetype(FONT_BOLD, 20, index=2)


def wrap(draw, text, font, max_width):
    lines = []
    for paragraph in text.split("\n"):
        line = ""
        for ch in paragraph:
            if draw.textlength(line + ch, font=font) <= max_width:
                line += ch
            else:
                if line:
                    lines.append(line)
                line = ch
        lines.append(line)
    return lines


def text_block(draw, x, y, text, font, color, width, spacing=12):
    for line in wrap(draw, text, font, width):
        draw.text((x, y), line, font=font, fill=color)
        y += font.size + spacing
    return y


def header(img, draw, number, dark=True):
    col = WHITE if dark else INK
    draw.text((72, 78), "CO", font=f_word, fill=col)
    draw.text((148, 78), "2", font=f_word, fill=BLUE)
    draw.text((72, 128), "CANVAS OF OUR OWN", font=f_word2, fill=col if dark else MUTED)
    draw.text((W - 126, 82), f"{number:02d}/06", font=f_micro, fill=MUTED)
    draw.rectangle((W - 84, 78, W - 72, 90), fill=BLUE)


def footer(draw, dark=True):
    col = MUTED
    draw.line((72, H - 100, W - 72, H - 100), fill=DARK_HAIR if dark else HAIR, width=1)
    draw.text((72, H - 80), "art.axolotl.co2", font=f_small, fill=col)
    draw.text((W - 250, H - 80), "fco2.pages.dev", font=f_small, fill=col)


def hero_text(draw, title, subtitle, dark=True):
    col = WHITE if dark else INK
    sub = LIGHT_MUTED if dark else MUTED
    y = 240
    y = text_block(draw, 72, y, title, f_title, col, W - 144, spacing=18)
    text_block(draw, 72, y + 20, subtitle, f_sub, sub, W - 144, spacing=10)


def phone_frame(img, draw, x, y, w, h, dark=True):
    draw.rectangle((x, y, x + w, y + h), fill=BLACK, outline=DARK_HAIR, width=2)
    draw.rectangle((x + 6, y + 6, x + w - 6, y + h - 6), fill=WHITE)
    # 状态栏 / 顶栏 / 底栏
    draw.rectangle((x + 6, y + 6, x + w - 6, y + 46), fill=BLACK)
    draw.rectangle((x + 6, y + h - 66, x + w - 6, y + h - 6), fill=BLACK)
    draw.text((x + 22, y + 18), "CO", font=ImageFont.truetype(FONT_BOLD, 16, index=2), fill=WHITE)
    draw.text((x + 45, y + 18), "2", font=ImageFont.truetype(FONT_BOLD, 16, index=2), fill=BLUE)
    # 工具条
    for i in range(8):
        cx = x + 36 + i * (w - 72) / 7
        draw.rectangle((cx - 7, y + h - 50, cx + 7, y + h - 36), outline=DARK_HAIR, width=1)
    return (x + 16, y + 58, x + w - 16, y + h - 82)


def art_strokes(draw, box, variant=0):
    x0, y0, x1, y1 = box
    colors = [(244, 91, 105), (255, 200, 87), (46, 196, 182), (47, 128, 255), (120, 90, 200)]
    random.seed(12 + variant)
    for k, c in enumerate(colors):
        pts = []
        base_y = y0 + (y1 - y0) * (0.24 + 0.13 * k)
        for i in range(0, 60):
            t = i / 59
            pts.append((x0 + (x1 - x0) * (0.08 + 0.84 * t),
                        base_y + math.sin(t * 6.2 + k * 1.1) * (y1 - y0) * 0.09))
        draw.line(pts, fill=c, width=14 - k, joint="curve")


def draw_brush_grid(img, draw, x, y, w, h, cols=3, seed=7):
    random.seed(seed)
    cw, ch = w / cols, h / 2
    labels = ["岩石", "树皮", "粗砂", "苔藓", "厚涂", "云雾"]
    for i in range(cols * 2):
        cx = x + (i % cols) * cw
        cy = y + (i // cols) * ch
        rect = (int(cx + 6), int(cy + 6), int(cx + cw - 6), int(cy + ch - 6))
        draw.rectangle(rect, fill=PAPER, outline=HAIR, width=1)
        left, top, right, bottom = rect
        label_h = 52
        art_top = top + 12
        art_bottom = bottom - label_h
        draw.rectangle((left + 1, top + 1, right - 1, bottom - 1), outline=None, fill=None)
        if i == 0:  # 岩石：石片
            for _ in range(44):
                px = random.randint(left + 16, right - 16)
                py = random.randint(art_top, art_bottom - 12)
                r0 = random.randint(5, 20)
                pts = []
                for k in range(5):
                    a = k / 5 * math.pi * 2 + random.random() * 0.3
                    rr = r0 * (0.55 + random.random() * 0.8)
                    pts.append((px + math.cos(a) * rr, py + math.sin(a) * rr))
                g = random.randint(45, 155)
                draw.polygon(pts, fill=(g, g, g))
        elif i == 1:  # 树皮：竖纹
            for k in range(9):
                bx = left + 24 + k * (right - left - 48) / 8
                pts = []
                for j in range(18):
                    yy = art_top + j * (art_bottom - art_top) / 17
                    pts.append((bx + math.sin(j * 0.7 + k) * 5, yy))
                draw.line(pts, fill=(55, 42, 34) if k % 3 else (25, 22, 20), width=5)
            for _ in range(18):
                px = random.randint(left + 12, right - 12)
                py = random.randint(art_top, art_bottom - 8)
                draw.line((px, py, px + random.randint(-4, 4), py + random.randint(8, 22)), fill=(120, 95, 72), width=2)
        elif i == 2:  # 粗砂：点
            for _ in range(240):
                px = random.randint(left + 10, right - 10)
                py = random.randint(art_top, art_bottom - 8)
                r = random.randint(1, 3)
                g = random.randint(90, 185)
                draw.ellipse((px - r, py - r, px + r, py + r), fill=(g, int(g * 0.82), int(g * 0.58)))
        elif i == 3:  # 苔藓：绿色团块
            for _ in range(80):
                px = random.randint(left + 12, right - 12)
                py = random.randint(art_top, art_bottom - 8)
                r = random.randint(3, 12)
                g = random.randint(75, 145)
                draw.ellipse((px - r, py - r, px + r, py + r), fill=(24, g, 55))
        elif i == 4:  # 厚涂：堆叠色块与高光
            for _ in range(38):
                px = random.randint(left + 24, right - 24)
                py = random.randint(art_top + 20, art_bottom - 12)
                r = random.randint(16, 34)
                c = random.choice([(215, 82, 66), (236, 168, 62), (70, 120, 185), (170, 90, 95)])
                draw.ellipse((px - r, py - r, px + r, py + r), fill=c)
                draw.arc((px - r + 5, py - r + 5, px + r - 5, py + r - 5), 190, 320, fill=(255, 240, 210), width=4)
        else:  # 云雾：软团
            for _ in range(55):
                px = random.randint(left + 12, right - 12)
                py = random.randint(art_top, art_bottom - 8)
                r = random.randint(12, 34)
                g = random.randint(215, 248)
                draw.ellipse((px - r, py - r, px + r, py + r), fill=(g, g, g))
        draw.line((left + 14, bottom - label_h, right - 14, bottom - label_h), fill=HAIR, width=1)
        draw.text((left + 16, bottom - label_h + 13), labels[i], font=f_label, fill=INK)


def draw_frame_stack(draw, box):
    x0, y0, x1, y1 = box
    cw = (x1 - x0) * 0.62
    ch = (y1 - y0) * 0.72
    for i in range(4):
        x = x0 + i * 42
        y = y0 + i * 54
        draw.rectangle((x, y, x + cw, y + ch), fill=WHITE, outline=HAIR, width=2)
        if i < 3:
            # 洋葱皮：后面的帧用低对比色
            for k, c in enumerate([(210, 120, 120), (120, 170, 210), (120, 190, 140)]):
                yy = y + 100 + k * 90
                draw.line((x + 50, yy, x + cw - 50, yy + 12), fill=c, width=4)
        else:
            art_strokes(draw, (x + 30, y + 60, x + cw - 30, y + ch - 50), 3)
    draw.rectangle((x0 + 40, y1 - 54, x0 + 300, y1 - 10), fill=BLACK)
    draw.text((x0 + 56, y1 - 44), "逐帧 · 洋葱皮", font=f_label, fill=WHITE)
    draw.rectangle((x0 + 330, y1 - 54, x0 + 440, y1 - 10), fill=BLUE)

def draw_ui_timeline(draw, box):
    x0, y0, x1, y1 = box
    draw.rectangle((x0, y0, x1, y1), fill=WHITE, outline=HAIR, width=1)
    # 预览
    draw.rectangle((x0 + 18, y0 + 18, x1 - 18, y0 + int((y1 - y0) * 0.58)), fill=WHITE, outline=HAIR, width=1)
    art_strokes(draw, (x0 + 36, y0 + 30, x1 - 36, y0 + int((y1 - y0) * 0.56)), 2)
    # 时间线段
    ty = y0 + int((y1 - y0) * 0.66)
    draw.rectangle((x0 + 18, ty, x1 - 18, y1 - 18), fill=BLACK)
    draw.text((x0 + 30, ty + 8), "24 fps", font=ImageFont.truetype(FONT_BOLD, 13, index=2), fill=WHITE)
    for i, wdt in enumerate((54, 34, 70, 44, 60)):
        bx = x0 + 80 + i * 74
        draw.rectangle((bx, ty + 34, bx + 56, ty + 76), fill=WHITE, outline=DARK_HAIR, width=1)
        draw.rectangle((bx + 4, ty + 38, bx + 52, ty + 68), fill=(28, 28, 30))
        draw.rectangle((bx + 6, ty + 40, bx + 50, ty + 66), outline=BLUE if i == 2 else HAIR, width=2)
    draw.line((x0 + 240, ty + 26, x0 + 240, y1 - 22), fill=BLUE, width=3)
    draw.polygon([(x0 + 240, ty + 22), (x0 + 233, ty + 32), (x0 + 247, ty + 32)], fill=BLUE)


def make_hero():
    img = Image.new("RGB", (W, H), BLACK)
    d = ImageDraw.Draw(img)
    header(img, d, 1)
    hero_text(d, "每一笔，\n都是你的。", "为画手而生的 Android 画布\n压感笔刷 · 图层 · 套索 · 2.5D 光影", True)
    phone_frame(img, d, 230, 790, 620, 900)
    d.rectangle((262, 872, 818, 1536), fill=WHITE)
    art_strokes(d, (278, 920, 802, 1460), 1)
    d.rectangle((390, 1510, 690, 1552), fill=WHITE, outline=HAIR, width=1)
    d.text((414, 1520), "钢笔  24 px · 100%", font=ImageFont.truetype(FONT_REG, 14, index=2), fill=INK)
    footer(d, True)
    return img


def make_brushes():
    img = Image.new("RGB", (W, H), SOFT)
    d = ImageDraw.Draw(img)
    header(img, d, 2, False)
    hero_text(d, "200+ 支笔刷，\n从岩石到厚涂。", "自然纹理 144 支 · 高级厚涂 56 支\n还可以把选区存成自己的 .co2p 笔刷", False)
    draw_brush_grid(img, d, 72, 800, W - 144, 760, cols=3, seed=21)
    d.rectangle((72, 1600, 318, 1666), fill=BLUE)
    d.text((90, 1620), "大自然的手感", font=f_label, fill=BLACK)
    d.text((346, 1620), "砂岩 / 树皮 / 苔藓 / 铁锈 / 雪地", font=f_small, fill=MUTED)
    footer(d, False)
    return img


def make_lighting():
    img = Image.new("RGB", (W, H), BLACK)
    d = ImageDraw.Draw(img)
    header(img, d, 3)
    hero_text(d, "光落下来，\n画面立起来。", "高度图 + 三渲二光影\n可调光源、分色阶、浮雕、阴影和边缘光", True)
    # 两张对比画面
    for i, x in enumerate((90, 570)):
        d.rectangle((x, 780, x + 420, 1440), fill=WHITE, outline=DARK_HAIR, width=2)
        d.rectangle((x + 20, 800, x + 400, 1240), fill=SOFT, outline=HAIR, width=1)
        # 山 + 太阳
        d.polygon([(x + 40, 1180), (x + 170, 940), (x + 300, 1180)], fill=(60, 60, 70) if i else (150, 150, 160))
        d.ellipse((x + 260, 870, x + 330, 940), fill=BLUE if i else (200, 200, 210))
        if i:
            for k in range(6):
                d.arc((x + 40 + k * 6, 1160 + k * 4, x + 380 - k * 6, 1260 - k * 4), 200, 340, fill=(40, 40, 50), width=3)
        d.text((x + 24, 1268), "原始平涂" if i == 0 else "2.5D 光影", font=f_label, fill=INK)
        d.text((x + 24, 1310), "只有颜色" if i == 0 else "高度 + 光向 + 分色阶", font=f_small, fill=MUTED)
        d.rectangle((x + 370, 780, x + 382, 792), fill=BLUE)
    d.text((90, 1530), "同一张画布，光影随时可关、可调、可重置。", font=f_sub, fill=LIGHT_MUTED)
    footer(d, True)
    return img


def make_animation():
    img = Image.new("RGB", (W, H), SOFT)
    d = ImageDraw.Draw(img)
    header(img, d, 4, False)
    hero_text(d, "手书动画，\n帧与帧之间。", "逐帧绘制 · 洋葱皮 · 停留帧 · 音轨卡点\n导出 GIF / APNG / MP4", False)
    draw_frame_stack(d, (120, 790, W - 120, 1620))
    footer(d, False)
    return img


def make_cloud():
    img = Image.new("RGB", (W, H), BLACK)
    d = ImageDraw.Draw(img)
    header(img, d, 5)
    hero_text(d, "作品不只\n在一台设备。", "WebDAV · 坚果云 · NAS\n123云盘 / 阿里云盘 / 夸克 / 百度 / OneDrive / Google Drive", True)
    # 中心手机与云端节点
    phone_frame(img, d, 90, 820, 340, 620)
    d.rectangle((122, 900, 398, 1370), fill=WHITE)
    art_strokes(d, (132, 940, 388, 1320), 4)
    nodes = [("坚果云", 690, 850), ("NAS", 840, 1030), ("WebDAV", 690, 1210), ("网盘网关", 840, 1390)]
    for name, x, y in nodes:
        d.rectangle((x, y, x + 160, y + 80), fill=BLACK, outline=DARK_HAIR, width=1)
        d.text((x + 14, y + 30), name, font=f_label, fill=WHITE)
        d.rectangle((x + 146, y + 8, x + 156, y + 18), fill=BLUE)
    for _, x, y in nodes:
        d.line((480, 1120, x, y + 40), fill=BLUE, width=2)
    d.text((90, 1530), "本地优先。连接测试、立即备份、云端恢复。", font=f_sub, fill=LIGHT_MUTED)
    footer(d, True)
    return img


def make_ai():
    img = Image.new("RGB", (W, H), SOFT)
    d = ImageDraw.Draw(img)
    header(img, d, 6, False)
    hero_text(d, "AI 是助手，\n不是画手。", "只读坐标、图层和帧参数，不读像素\n给建议、给走路循环参数，不替你落笔", False)
    # AI 面板
    d.rectangle((72, 790, W - 72, 1650), fill=WHITE, outline=HAIR, width=2)
    d.rectangle((72, 790, W - 72, 862), fill=BLACK)
    d.text((96, 812), "AI 助手", font=f_label, fill=WHITE)
    d.text((W - 258, 818), "2 图层 · 18 笔画 · 8 帧", font=ImageFont.truetype(FONT_REG, 15, index=2), fill=LIGHT_MUTED)
    msgs = [
        ("请给这个角色一个简单的走路循环。", True),
        ("可以。建议 8 帧、12 fps；第 1/3/5/7 帧左右脚交替，\n第 2/4/6/8 帧做上下 4px 的重心起伏。\nAI 只给参数，帧仍由你确认。", False),
    ]
    y = 900
    for text, user in msgs:
        w = 480 if user else 760
        lines = wrap(d, text, f_sub, w - 40)
        bh = len(lines) * 40 + 36
        x = W - 110 - w if user else 110
        d.rectangle((x, y, x + w, y + bh), fill=BLACK if user else SOFT,
                    outline=BLACK if user else HAIR, width=1)
        ty = y + 16
        for line in lines:
            d.text((x + 18, ty), line, font=f_sub, fill=WHITE if user else INK)
            ty += 40
        y += bh + 18
    d.rectangle((110, 1500, W - 110, 1558), fill=SOFT, outline=HAIR, width=1)
    d.text((128, 1518), "问 AI 关于这幅画的事…", font=f_small, fill=MUTED)
    d.rectangle((W - 170, 1500, W - 110, 1558), fill=BLUE)
    d.text((W - 152, 1518), "↑", font=f_label, fill=BLACK)
    d.text((110, 1590), "只读取坐标与图层参数，不读取像素；AI 只给建议，不改画。", font=ImageFont.truetype(FONT_REG, 18, index=2), fill=MUTED)
    footer(d, False)
    return img


if __name__ == "__main__":
    out = Path(__file__).resolve().parent
    images = {
        "01-hero.png": make_hero(),
        "02-brushes.png": make_brushes(),
        "03-lighting.png": make_lighting(),
        "04-animation.png": make_animation(),
        "05-cloud.png": make_cloud(),
        "06-ai.png": make_ai(),
    }
    for name, img in images.items():
        img.save(out / name, "PNG", optimize=True)
        print(out / name)
