#!/usr/bin/env python3
"""三张补充宣传图：免费无广、光影、兼容性与性能（竖版 + 横版）。"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate as g
import generate_landscape as gl

OUT = Path(__file__).resolve().parent / "extra"
OUT_L = OUT / "landscape"

BLUE, BLACK, WHITE, SOFT = g.BLUE, g.BLACK, g.WHITE, g.SOFT
INK, MUTED, HAIR, DARK_HAIR = g.INK, g.MUTED, g.HAIR, g.DARK_HAIR
LIGHT_MUTED = g.LIGHT_MUTED

W, H = g.W, g.H
F_TITLE = g.f_title
F_SUB = g.f_sub
F_LABEL = g.f_label
F_SMALL = g.f_small
F_MICRO = g.f_micro
F_WORD = g.f_word
F_WORD2 = g.f_word2
BANDS = [(47, 128, 255), (255, 159, 54), (60, 190, 110), (34, 34, 36)]


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def header(d, n, total=3, dark=True):
    col = WHITE if dark else INK
    d.text((72, 78), "CO", font=F_WORD, fill=col)
    d.text((148, 78), "2", font=F_WORD, fill=BLUE)
    d.text((72, 128), "CANVAS OF OUR OWN", font=F_WORD2, fill=col if dark else MUTED)
    d.text((W - 126, 82), f"{n:02d}/{total:02d}", font=F_MICRO, fill=MUTED)
    d.rectangle((W - 84, 78, W - 72, 90), fill=BLUE)


def footer(d, dark=True):
    d.line((72, H - 100, W - 72, H - 100), fill=DARK_HAIR if dark else HAIR, width=1)
    d.text((72, H - 80), "art.axolotl.co2", font=F_SMALL, fill=MUTED)
    d.text((W - 250, H - 80), "fco2.pages.dev", font=F_SMALL, fill=MUTED)


def title_block(d, title, subtitle, dark=True, y=236):
    col = WHITE if dark else INK
    sub = LIGHT_MUTED if dark else MUTED
    for line in g.wrap(d, title, F_TITLE, W - 144):
        d.text((72, y), line, font=F_TITLE, fill=col)
        y += 92
    for line in g.wrap(d, subtitle, F_SUB, W - 144):
        d.text((72, y + 18), line, font=F_SUB, fill=sub)
        y += 42
    return y


def band_art(img, box, colors, seed=3, rscale=0.10):
    """四道柔和色带，模拟 CO2 里的水粉笔触。"""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for k, col in enumerate(colors):
        base = h * (0.24 + 0.21 * k)
        r = w * rscale
        pts = []
        n = 46
        for i in range(n):
            t = i / (n - 1)
            pts.append((w * (0.11 + 0.78 * t),
                        base + __import__("math").sin(t * 5.4 + k * 1.7) * h * 0.035))
        for px, py in pts:
            d.ellipse((px - r, py - r * 0.92, px + r, py + r * 0.92),
                      fill=col + (255,))
    layer = layer.filter(ImageFilter.GaussianBlur(radius=max(2, int(w * 0.012))))
    img.paste(layer, (x0, y0), layer)


def poly_gradient(img, pts, left, right, x0, x1):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    grad = Image.new("RGB", img.size, left)
    gd = ImageDraw.Draw(grad)
    span = max(1, x1 - x0)
    for xx in range(x0, x1):
        gd.line((xx, 0, xx, img.size[1]), fill=lerp(left, right, (xx - x0) / span))
    img.paste(grad, (0, 0), mask)


def scene(img, d, box, lit=True):
    """黄昏山湖：平涂或带光。"""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    horizon = y0 + int(h * 0.60)
    for yy in range(y0, horizon):
        d.line((x0, yy, x1, yy),
               fill=lerp((228, 238, 252) if lit else (232, 238, 246),
                         (255, 236, 210) if lit else (232, 238, 246),
                         (yy - y0) / max(1, horizon - y0)))

    sun_x = x0 + int(w * 0.70)
    sun_y = y0 + int(h * 0.30)
    sun_r = int(w * 0.085)
    if lit:
        glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        for k in range(6, 0, -1):
            rr = int(sun_r * (1 + k * 0.35))
            gd.ellipse((sun_x - x0 - rr, sun_y - y0 - rr,
                        sun_x - x0 + rr, sun_y - y0 + rr),
                       fill=(255, 208, 130, 18))
        glow = glow.filter(ImageFilter.GaussianBlur(radius=18))
        img.paste(glow, (x0, y0), glow)
        d.ellipse((sun_x - sun_r, sun_y - sun_r, sun_x + sun_r, sun_y + sun_r),
                  fill=(255, 192, 84))
    else:
        d.ellipse((sun_x - sun_r, sun_y - sun_r, sun_x + sun_r, sun_y + sun_r),
                  fill=(206, 214, 226))

    back = [(x0, horizon), (x0 + w * 0.22, horizon - h * 0.24),
            (x0 + w * 0.42, horizon), (x0 + w * 0.66, horizon - h * 0.17),
            (x0 + w * 0.88, horizon), (x1, horizon - h * 0.10), (x1, horizon)]
    if lit:
        poly_gradient(img, back, (108, 96, 118), (210, 152, 132), x0, x1)
    else:
        d.polygon(back, fill=(146, 152, 166))

    front = [(x0, horizon), (x0 + w * 0.10, horizon - h * 0.12),
             (x0 + w * 0.34, horizon - h * 0.30), (x0 + w * 0.55, horizon - h * 0.06),
             (x0 + w * 0.78, horizon - h * 0.22), (x1, horizon - h * 0.02), (x1, horizon)]
    if lit:
        poly_gradient(img, front, (24, 42, 52), (88, 126, 114), x0, x1)
        # 受光的山脊
        d.line([(x0 + w * 0.10, horizon - h * 0.12),
                (x0 + w * 0.34, horizon - h * 0.30),
                (x0 + w * 0.55, horizon - h * 0.06)],
               fill=(255, 206, 122), width=max(3, int(w * 0.007)))
        d.line([(x0 + w * 0.78, horizon - h * 0.22), (x1, horizon - h * 0.02)],
               fill=(226, 158, 108), width=max(2, int(w * 0.004)))
        # 山脚投影
        shade = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(shade)
        sd.polygon([(x0 - x0, horizon - y0), (x1 - x0, horizon - y0),
                    (x1 - x0, horizon - y0 + int(h * 0.02)),
                    (x0 - x0, horizon - y0 + int(h * 0.09))],
                   fill=(30, 60, 90, 40))
        shade = shade.filter(ImageFilter.GaussianBlur(radius=8))
        img.paste(shade, (x0, y0), shade)
    else:
        d.polygon(front, fill=(88, 102, 112))

    for yy in range(horizon, y1):
        t = (yy - horizon) / max(1, y1 - horizon)
        d.line((x0, yy, x1, yy),
               fill=lerp((196, 218, 236) if lit else (210, 222, 234),
                         (228, 238, 246) if lit else (232, 240, 248), t))

    if lit:
        # 日光在水面的碎光
        for k in range(4):
            yy = horizon + int(h * (0.05 + k * 0.055))
            half = int(w * (0.055 - k * 0.008))
            d.line((sun_x - half, yy, sun_x + half, yy),
                   fill=(255, 226, 166), width=max(2, int(h * 0.004)))

    for k in range(4):
        yy = horizon + int(h * (0.06 + k * 0.06))
        lw = int(w * (0.13 - k * 0.018))
        cx = x0 + int(w * (0.44 - k * 0.02))
        d.line((cx - lw, yy, cx + lw, yy),
               fill=(246, 250, 255) if lit else (222, 230, 240),
               width=max(2, int(h * 0.003)))


def phone(img, d, x, y, w, h, art_colors, bar_text="钢笔  24 px"):
    g.phone_frame(img, d, x, y, w, h)
    d.rectangle((x + 6, y + 46, x + w - 6, y + h - 66), fill=WHITE)
    band_art(img, (x + 22, y + 70, x + w - 22, y + h - 86), art_colors, seed=5)
    d.rectangle((x + w * 0.16, y + h - 130, x + w * 0.84, y + h - 96),
                fill=WHITE, outline=HAIR, width=1)
    d.text((x + w * 0.20, y + h - 122), bar_text, font=F_MICRO, fill=INK)


def check_rows(d, y, items, dark=True):
    col = WHITE if dark else INK
    for i, label in enumerate(items):
        x = 72 + i * 316
        d.rectangle((x, y, x + 26, y + 26), fill=BLUE)
        d.line((x + 7, y + 13, x + 11, y + 18), fill=BLACK, width=3)
        d.line((x + 11, y + 18, x + 19, y + 8), fill=BLACK, width=3)
        d.text((x + 40, y - 2), label, font=F_LABEL, fill=col)


def stamp(d, x, y, w=210, h=140):
    d.rectangle((x, y, x + w, y + h), fill=BLUE)
    d.text((x + 18, y + 8), "¥0", font=ImageFont.truetype(g.FONT_BOLD, 82, index=2), fill=BLACK)
    d.text((x + 20, y + h - 42), "完整功能", font=F_SMALL, fill=BLACK)


def make_free():
    img = Image.new("RGB", (W, H), BLACK)
    d = ImageDraw.Draw(img)
    header(d, 1)
    title_block(d, "免费，\n也没有广告。",
                "画笔、图层、光影、动画、云备份全部直接可用。\n没有开屏、横幅或插屏广告，不打断作画。")
    phone(img, d, 300, 700, 500, 810, BANDS)
    stamp(d, 72, 720)
    check_rows(d, 1600, ["无开屏广告", "无横幅 / 插屏", "无订阅墙"])
    d.text((72, 1668), "200+ 支笔刷、套索、蒙版、滤镜与云备份，全部包含。", font=F_SMALL, fill=LIGHT_MUTED)
    footer(d)
    return img


def make_light():
    img = Image.new("RGB", (W, H), BLACK)
    d = ImageDraw.Draw(img)
    header(d, 2)
    title_block(d, "一盏灯，\n照亮每一笔厚度。",
                "高度图 + 三渲二：光源可拖，分色阶、浮雕、阴影、\n边缘光、环境光、色温都收在同一张画布里。")
    d.rectangle((72, 690, W - 72, 1510), fill=WHITE, outline=DARK_HAIR, width=2)
    scene(img, d, (96, 714, W - 96, 1486), lit=True)
    gx, gy = 806, 890
    d.ellipse((gx - 38, gy - 38, gx + 38, gy + 38), outline=BLUE, width=3)
    d.ellipse((gx - 8, gy - 8, gx + 8, gy + 8), fill=BLUE)
    d.line((gx - 56, gy, gx - 22, gy), fill=BLUE, width=2)
    d.line((gx + 22, gy, gx + 56, gy), fill=BLUE, width=2)
    d.line((gx, gy - 56, gx, gy - 22), fill=BLUE, width=2)
    d.line((gx, gy + 22, gx, gy + 56), fill=BLUE, width=2)
    d.rectangle((gx - 78, gy + 66, gx + 82, gy + 104), fill=BLACK, outline=DARK_HAIR, width=1)
    d.text((gx - 64, gy + 74), "拖动光源", font=F_MICRO, fill=WHITE)

    # 高度图缩略：放在画面外，避免挡住作品
    hx, hy, hw, hh = 72, 1552, 300, 110
    d.rectangle((hx, hy, hx + hw, hy + hh), fill=WHITE, outline=DARK_HAIR, width=1)
    d.text((hx + 12, hy + 8), "HEIGHT MAP", font=F_MICRO, fill=MUTED)
    d.polygon([(hx + 14, hy + hh - 16), (hx + 80, hy + 42), (hx + 146, hy + hh - 22),
               (hx + 208, hy + 54), (hx + hw - 14, hy + hh - 16)],
              fill=(150, 150, 150))
    d.text((404, 1560), "光源可拖 · 参数随时可关可重置 · 随文档保存", font=F_SUB, fill=LIGHT_MUTED)
    d.text((404, 1610), "高度图驱动光影，导出时可选平涂或带光影。", font=F_SMALL, fill=MUTED)
    footer(d)
    return img


def device_phone(img, d, x, y, w, h, colors):
    d.rectangle((x, y, x + w, y + h), fill=BLACK)
    d.rectangle((x + 5, y + 5, x + w - 5, y + h - 5), fill=WHITE)
    d.rectangle((x + 5, y + 5, x + w - 5, y + 24), fill=BLACK)
    d.rectangle((x + 5, y + h - 28, x + w - 5, y + h - 5), fill=BLACK)
    band_art(img, (x + 14, y + 34, x + w - 14, y + h - 38), colors, seed=9, rscale=0.13)


def device_tablet(img, d, x, y, w, h, colors):
    d.rectangle((x, y, x + w, y + h), fill=BLACK)
    d.rectangle((x + 6, y + 6, x + w - 6, y + h - 6), fill=WHITE)
    band_art(img, (x + 18, y + 18, x + w - 18, y + h - 18), colors, seed=9, rscale=0.13)


def device_laptop(img, d, x, y, w, h, colors):
    d.rectangle((x, y, x + w, y + h), fill=BLACK)
    d.rectangle((x + 7, y + 7, x + w - 7, y + h - 7), fill=WHITE)
    band_art(img, (x + 18, y + 18, x + w - 18, y + h - 18), colors, seed=9, rscale=0.13)
    d.rectangle((x - int(w * 0.07), y + h, x + w + int(w * 0.07), y + h + 14), fill=BLACK)
    d.rectangle((x + int(w * 0.34), y + h + 14, x + w - int(w * 0.34), y + h + 18), fill=BLACK)


def stat_card(d, x, y, w, h, title, lines, chips=None, dark=False):
    d.rectangle((x, y, x + w, y + h), fill=WHITE if not dark else BLACK,
                outline=HAIR if not dark else DARK_HAIR, width=1)
    d.text((x + 24, y + 22), title, font=F_LABEL, fill=INK if not dark else WHITE)
    ty = y + 68
    for line in lines:
        d.text((x + 24, ty), line, font=F_SMALL, fill=MUTED if not dark else LIGHT_MUTED)
        ty += 32
    if chips:
        cx = x + 24
        for chip in chips:
            cw = d.textlength(chip, font=F_SMALL) + 30
            d.rectangle((cx, y + h - 58, cx + cw, y + h - 20), fill=SOFT, outline=HAIR, width=1)
            d.text((cx + 15, y + h - 52), chip, font=F_SMALL, fill=INK)
            cx += cw + 10


def make_compat():
    img = Image.new("RGB", (W, H), SOFT)
    d = ImageDraw.Draw(img)
    header(d, 3, dark=False)
    title_block(d, "手机、平板、2in1，\n同一张画布。",
                "Android、HarmonyOS 和 PC 浏览器打开同一份 .co2。\n光影自动降级到 CPU，慢一点，但不闪退。",
                dark=False)
    device_phone(img, d, 90, 720, 240, 460, BANDS)
    device_tablet(img, d, 364, 750, 340, 430, BANDS)
    device_laptop(img, d, 750, 816, 316, 214, BANDS)
    d.text((90, 1204), "PHONE", font=F_MICRO, fill=MUTED)
    d.text((364, 1204), "TABLET", font=F_MICRO, fill=MUTED)
    d.text((750, 1060), "PC / 2in1", font=F_MICRO, fill=MUTED)
    stat_card(d, 72, 1260, 452, 220, "渲染降级链",
              ["Impeller shader → CPU → 关闭光影", "参数照常保存，只是算得慢一点。"],
              chips=["GPU", "CPU", "关闭"])
    stat_card(d, 556, 1260, 452, 220, "性能档位",
              ["按设备选择优化力度。", "低端机选强，桌面端选无。"],
              chips=["无", "轻度", "中度", "强"])
    d.text((72, 1530), "安装包轻量；矢量画布只记录笔迹操作。", font=F_SMALL, fill=MUTED)
    footer(d, dark=False)
    return img


# ---------------- 横版 ----------------


def lheader(d, n, total=3, dark=True):
    col = WHITE if dark else INK
    d.text((84, 52), "CO", font=gl.F_WORD, fill=col)
    d.text((150, 52), "2", font=gl.F_WORD, fill=BLUE)
    d.text((84, 94), "CANVAS OF OUR OWN", font=gl.F_WORD2, fill=col if dark else MUTED)
    d.text((gl.W - 166, 56), f"{n:02d}/{total:02d}", font=gl.F_MICRO, fill=MUTED)
    d.rectangle((gl.W - 118, 52, gl.W - 104, 66), fill=BLUE)


def lfooter(d, dark=True):
    d.line((84, gl.H - 68, gl.W - 84, gl.H - 68), fill=DARK_HAIR if dark else HAIR, width=1)
    d.text((84, gl.H - 52), "art.axolotl.co2", font=gl.F_SMALL, fill=MUTED)
    d.text((gl.W - 286, gl.H - 52), "fco2.pages.dev", font=gl.F_SMALL, fill=MUTED)


def ltitle(d, title, subtitle, dark=True):
    col = WHITE if dark else INK
    sub = LIGHT_MUTED if dark else MUTED
    y = 196
    for line in g.wrap(d, title, gl.F_TITLE, 720):
        d.text((110, y), line, font=gl.F_TITLE, fill=col)
        y += 86
    for line in g.wrap(d, subtitle, gl.F_SUB, 720):
        d.text((110, y + 16), line, font=gl.F_SUB, fill=sub)
        y += 36


def lcheck(d, x, y, label, dark=True):
    d.rectangle((x, y, x + 24, y + 24), fill=BLUE)
    d.line((x + 6, y + 12, x + 10, y + 17), fill=BLACK, width=3)
    d.line((x + 10, y + 17, x + 18, y + 7), fill=BLACK, width=3)
    d.text((x + 36, y - 2), label, font=gl.F_LABEL, fill=WHITE if dark else INK)


def lstamp(d, x, y, w=190, h=124):
    d.rectangle((x, y, x + w, y + h), fill=BLUE)
    d.text((x + 16, y + 4), "¥0", font=ImageFont.truetype(g.FONT_BOLD, 72, index=2), fill=BLACK)
    d.text((x + 18, y + h - 38), "完整功能", font=gl.F_SMALL, fill=BLACK)


def lmake_free():
    img = Image.new("RGB", (gl.W, gl.H), BLACK)
    d = ImageDraw.Draw(img)
    lheader(d, 1)
    ltitle(d, "免费，\n也没有广告。",
           "画笔、图层、光影、动画、云备份全部直接可用。\n没有开屏、横幅或插屏广告，不打断作画。")
    x, y, w, h = 1180, 140, 520, 780
    phone(img, d, x, y, w, h, BANDS)
    lstamp(d, x - 100, y - 40)
    for i, label in enumerate(["无开屏广告", "无横幅 / 插屏", "无订阅墙"]):
        lcheck(d, 110, 640 + i * 70, label)
    d.text((110, 860), "200+ 支笔刷、套索、蒙版、滤镜与云备份，全部包含。",
           font=gl.F_SMALL, fill=LIGHT_MUTED)
    lfooter(d)
    return img


def lmake_light():
    img = Image.new("RGB", (gl.W, gl.H), BLACK)
    d = ImageDraw.Draw(img)
    lheader(d, 2)
    ltitle(d, "一盏灯，\n照亮每一笔厚度。",
           "高度图 + 三渲二：光源可拖，分色阶、浮雕、\n阴影、边缘光、环境光、色温都收在同一张画布里。")
    d.rectangle((900, 140, 1840, 940), fill=WHITE, outline=DARK_HAIR, width=2)
    scene(img, d, (920, 160, 1820, 920), lit=True)
    gx, gy = 1620, 340
    d.ellipse((gx - 34, gy - 34, gx + 34, gy + 34), outline=BLUE, width=3)
    d.ellipse((gx - 7, gy - 7, gx + 7, gy + 7), fill=BLUE)
    d.line((gx - 50, gy, gx - 20, gy), fill=BLUE, width=2)
    d.line((gx + 20, gy, gx + 50, gy), fill=BLUE, width=2)
    d.line((gx, gy - 50, gx, gy - 20), fill=BLUE, width=2)
    d.line((gx, gy + 20, gx, gy + 50), fill=BLUE, width=2)
    d.rectangle((gx - 244, gy + 34, gx - 94, gy + 68), fill=BLACK, outline=DARK_HAIR, width=1)
    d.text((gx - 232, gy + 40), "拖动光源", font=gl.F_MICRO, fill=WHITE)

    hx, hy, hw, hh = 960, 780, 260, 118
    d.rectangle((hx, hy, hx + hw, hy + hh), fill=WHITE, outline=HAIR, width=1)
    d.text((hx + 12, hy + 8), "HEIGHT MAP", font=gl.F_MICRO, fill=MUTED)
    d.polygon([(hx + 14, hy + hh - 16), (hx + 72, hy + 46), (hx + 130, hy + hh - 22),
               (hx + 184, hy + 58), (hx + hw - 14, hy + hh - 16)],
              fill=(152, 152, 152))
    d.text((110, 900), "光源可拖 · 参数随时可关可重置 · 随文档保存",
           font=gl.F_SUB, fill=LIGHT_MUTED)
    lfooter(d)
    return img


def lmake_compat():
    img = Image.new("RGB", (gl.W, gl.H), SOFT)
    d = ImageDraw.Draw(img)
    lheader(d, 3, dark=False)
    ltitle(d, "手机、平板、2in1，\n同一张画布。",
           "Android、HarmonyOS 和 PC 浏览器打开同一份 .co2。\n光影自动降级到 CPU，慢一点，但不闪退。",
           dark=False)
    device_phone(img, d, 980, 400, 210, 410, BANDS)
    device_tablet(img, d, 1210, 430, 310, 380, BANDS)
    device_laptop(img, d, 1545, 580, 300, 200, BANDS)
    d.text((980, 830), "PHONE", font=gl.F_MICRO, fill=MUTED)
    d.text((1210, 830), "TABLET", font=gl.F_MICRO, fill=MUTED)
    d.text((1545, 812), "PC / 2in1", font=gl.F_MICRO, fill=MUTED)
    stat_card(d, 110, 560, 780, 196, "渲染降级链",
              ["Impeller shader → CPU → 关闭光影", "参数照常保存，只是算得慢一点；最坏是变慢，不是闪退。"],
              chips=["GPU", "CPU", "关闭"])
    stat_card(d, 110, 780, 780, 196, "性能档位",
              ["按设备选择优化力度。", "低端机选强，桌面端选无。"],
              chips=["无", "轻度", "中度", "强"])
    lfooter(d, dark=False)
    return img


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    OUT_L.mkdir(exist_ok=True)
    for name, fn in {"01-free.png": make_free, "02-light.png": make_light,
                     "03-compat.png": make_compat}.items():
        fn().save(OUT / name, "PNG", optimize=True)
        print(OUT / name)
    for name, fn in {"01-free.png": lmake_free, "02-light.png": lmake_light,
                     "03-compat.png": lmake_compat}.items():
        fn().save(OUT_L / name, "PNG", optimize=True)
        print(OUT_L / name)
