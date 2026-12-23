# Macht aus den gerenderten Vorlagen Oelbilder und zeichnet die Wandteppiche.
# Aufruf: python gemaelde.py <vorlagenordner> <zielordner>
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]


def grain(img, amount, seed):
    """Leinwand- bzw. Gewebekorn."""
    rnd = random.Random(seed)
    w, h = img.size
    noise = Image.new("L", (w // 2, h // 2))
    noise.putdata([128 + int(rnd.uniform(-amount, amount)) for _ in range((w // 2) * (h // 2))])
    noise = noise.resize(img.size, Image.BILINEAR)
    return ImageChops.overlay(img, Image.merge("RGB", (noise,) * 3))


def vignette(img, dark):
    w, h = img.size
    mask = Image.new("L", (64, 64))
    for y in range(64):
        for x in range(64):
            d = math.hypot((x - 31.5) / 32.0, (y - 29.0) / 34.0)
            mask.putpixel((x, y), int(255 * max(0.0, min(1.0, (d - 0.45) / 0.75))))
    return Image.composite(Image.new("RGB", img.size, dark), img, mask.resize(img.size, Image.BICUBIC))


def oil(name, src, size, seed, smear=False):
    img = Image.open(src).convert("RGB").resize(size, Image.LANCZOS)
    img = img.filter(ImageFilter.ModeFilter(5)).filter(ImageFilter.SMOOTH)
    img = ImageEnhance.Contrast(img).enhance(1.1)
    img = ImageChops.multiply(img, Image.new("RGB", size, (255, 238, 205)))
    if smear:
        # Das Gesicht des Advokaten ist uebermalt
        d = ImageDraw.Draw(img)
        rnd = random.Random(7)
        cx, cy = int(size[0] * 0.5), int(size[1] * SMEAR_Y)
        for _ in range(170):
            a, r = rnd.uniform(0, math.tau), math.sqrt(rnd.random())
            x, y = cx + math.cos(a) * r * 19, cy + math.sin(a) * r * 25
            d.ellipse((x - 7, y - 4, x + 7, y + 4), fill=(rnd.randint(70, 104), rnd.randint(44, 62), 34))
    grain(vignette(img, (18, 12, 8)), 34, seed).save("%s/%s.png" % (OUT, name))


def border(d, w, h, bg, gold, width):
    d.rectangle((0, 0, w - 1, h - 1), fill=bg)
    for k in (width, width + 14):
        d.rectangle((k, k, w - 1 - k, h - 1 - k), outline=gold, width=4)
    for x in range(width // 2, w, 34):
        for y in (width // 2 + 3, h - width // 2 - 4):
            d.polygon([(x, y - 9), (x + 9, y), (x, y + 9), (x - 9, y)], fill=gold)
    for y in range(width // 2 + 34, h - width, 34):
        for x in (width // 2 + 3, w - width // 2 - 4):
            d.polygon([(x, y - 9), (x + 9, y), (x, y + 9), (x - 9, y)], fill=gold)


def weave(img, seed):
    d = ImageDraw.Draw(img)
    for y in range(0, img.size[1], 4):
        d.line((0, y, img.size[0], y), fill=(0, 0, 0), width=1)
    return grain(Image.blend(img, img.filter(ImageFilter.GaussianBlur(1.2)), 0.6), 40, seed)


def banner_rat():
    """Rat der Altstadt: weisses Kleeblattkreuz auf Rot."""
    w, h = 512, 768
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    border(d, w, h, (112, 18, 22), (180, 142, 64), 34)
    cx, cy, white = w // 2, h // 2 - 20, (222, 214, 196)
    d.rectangle((cx - 36, cy - 190, cx + 36, cy + 230), fill=white)
    d.rectangle((cx - 150, cy - 36, cx + 150, cy + 36), fill=white)
    for ex, ey, ax, ay in ((0, -190, 0, -1), (0, 230, 0, 1), (-150, 0, -1, 0), (150, 0, 1, 0)):
        for ox, oy in ((ax * 34, ay * 34), (-ay * 36, ax * 36), (ay * 36, -ax * 36)):
            d.ellipse((cx + ex + ox - 34, cy + ey + oy - 34, cx + ex + ox + 34, cy + ey + oy + 34), fill=white)
    weave(img, 11).save(OUT + "/teppich_rat.png")


def banner_hof():
    """Hof: das steigende Ross der Welfen in Silber-Gold auf Blau."""
    w, h = 512, 768
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    border(d, w, h, (28, 36, 84), (188, 150, 66), 34)
    horse = (226, 212, 170)

    def limb(pts, widths):
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            for k in range(33):
                t = k / 32.0
                r = widths[i] + (widths[i + 1] - widths[i]) * t
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                d.ellipse((x - r, y - r, x + r, y + r), fill=horse)

    limb([(205, 455), (262, 380), (306, 318)], [58, 46, 48])          # Rumpf, steigend
    limb([(306, 318), (322, 248), (352, 206)], [44, 25, 20])          # Hals
    limb([(352, 206), (392, 232), (408, 250)], [22, 16, 11])          # Kopf
    d.polygon([(342, 196), (346, 156), (366, 188)], fill=horse)       # Ohr
    limb([(318, 330), (378, 352), (402, 312), (424, 318)], [24, 14, 10, 11])   # Vorderbein hoch
    limb([(300, 356), (352, 398), (362, 452), (384, 462)], [23, 13, 10, 11])
    limb([(212, 468), (262, 520), (222, 590), (242, 612)], [42, 18, 11, 13])   # Hinterbeine
    limb([(184, 462), (170, 536), (150, 604), (172, 622)], [38, 17, 11, 13])
    for off, r in ((0, 20), (26, 13), (48, 9)):                       # Schweif und Maehne
        limb([(164, 430 + off), (104, 398 + off), (80, 456 + off), (102, 528 + off)], [12, r, r * 0.8, 3])
    for k in range(6):
        x, y = 318 - k * 14, 210 + k * 22
        limb([(x + 26, y - 6), (x - 16, y + 8), (x - 26, y + 40)], [9, 8, 2])
    d.ellipse((368, 218, 378, 228), fill=(28, 36, 84))
    d.rectangle((96, 628, 416, 646), fill=(188, 150, 66))
    weave(img, 12).save(OUT + "/teppich_hof.png")


def verdure():
    """Verdure: Waldlandschaft aus Blattwerk mit Bordure."""
    w, h = 768, 1024
    img = Image.new("RGB", (w, h), (112, 120, 104))
    d = ImageDraw.Draw(img)
    rnd = random.Random(1694)
    for y in range(h):
        t = y / h
        d.line((0, y, w, y), fill=(int(128 - 70 * t), int(136 - 62 * t), int(116 - 70 * t)))

    def foliage(cx, cy, rx, ry, tones, n):
        for _ in range(n):
            a, r = rnd.uniform(0, math.tau), math.sqrt(rnd.random())
            x, y = cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r
            tone = tones[min(2, int((y - cy + ry) / (2 * ry) * 3 + rnd.uniform(-0.6, 0.6)) if y > cy - ry else 0)]
            turn, s = rnd.uniform(0, math.tau), rnd.uniform(8, 16)
            c, sn = math.cos(turn), math.sin(turn)
            d.polygon([(x + c * s, y + sn * s), (x - sn * s * 0.45, y + c * s * 0.45),
                       (x - c * s, y - sn * s), (x + sn * s * 0.45, y - c * s * 0.45)], fill=tone)

    dark = [(92, 108, 70), (60, 76, 46), (38, 50, 32)]
    warm = [(150, 128, 70), (112, 86, 44), (72, 54, 32)]
    foliage(384, 380, 340, 90, dark, 500)
    for x, top, size, tones in ((180, 330, 150, dark), (590, 300, 170, warm), (390, 430, 120, dark)):
        d.polygon([(x - 18, 860), (x - 9, top + 40), (x + 9, top + 40), (x + 22, 860)], fill=(70, 48, 32))
        for k in (-1, 1):
            d.line((x, top + 180, x + k * size * 0.6, top + 60), fill=(70, 48, 32), width=9)
        foliage(x, top, size, size * 0.85, tones, 900)
    foliage(384, 880, 380, 110, dark, 1100)
    for x in (110, 330, 540, 670):
        foliage(x, 860 + rnd.uniform(-20, 30), 80, 55, warm, 200)
    for _ in range(140):
        x, y = rnd.uniform(60, w - 60), rnd.uniform(820, 960)
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=rnd.choice([(170, 60, 40), (210, 180, 110), (190, 190, 170)]))
    frame = Image.new("RGB", (w, h))
    fd = ImageDraw.Draw(frame)
    border(fd, w, h, (56, 36, 28), (164, 130, 66), 44)
    frame.paste(img.crop((70, 70, w - 70, h - 70)), (70, 70))
    weave(frame, 13).save(OUT + "/teppich_verdure.png")


def stadtplan():
    """Plan der Stadt: Pergament, Leine, Wall, Gassen und Haeuserblocks (Torschreiberei)."""
    w, h = 768, 576
    img = Image.new("RGB", (w, h), (206, 190, 148))
    d = ImageDraw.Draw(img)
    rnd = random.Random(1843)
    ink, red, water = (74, 56, 38), (150, 92, 68), (128, 146, 140)
    cx, cy = w / 2 + 20, h / 2 + 14
    wall = [(cx + math.cos(a) * (250 if i % 2 else 278), cy + math.sin(a) * (185 if i % 2 else 214))
            for i, a in enumerate(k * math.tau / 20 for k in range(20))]
    d.polygon(wall, outline=ink, width=4)
    spots = []
    for gy in range(int(cy - 165), int(cy + 165), 36):
        for gx in range(int(cx - 230), int(cx + 230), 46):
            x, y = gx + rnd.randint(-6, 6), gy + rnd.randint(-5, 5)
            if ((x + 18 - cx) / 225.0) ** 2 + ((y + 13 - cy) / 165.0) ** 2 < 1.0:
                spots.append((x, y))
    for x, y in spots:
        for k in range(3):
            d.rectangle((x + k * 12, y + rnd.randint(0, 4), x + k * 12 + 10, y + 16 + rnd.randint(0, 9)), fill=red, outline=ink)
    river = [(0, 440), (130, 415), (220, 350), (250, 270), (215, 190), (240, 90), (330, 0)]
    d.line(river, fill=water, width=30, joint="curve")
    for k in (-16, 16):
        d.line([(x + k, y) for x, y in river], fill=ink, width=2, joint="curve")
    for street in ([(250, 270), (cx, cy - 10), (700, 210)], [(cx - 40, 74), (cx, cy - 10), (cx + 70, 540)],
                   [(230, 380), (cx + 30, cy + 60), (660, 420)]):
        d.line(street, fill=(206, 190, 148), width=11, joint="curve")
        d.line(street, fill=ink, width=1)
    for x, y in ((cx - 30, cy - 30), (cx + 80, cy + 40), (cx + 40, cy - 110)):
        d.line((x - 11, y, x + 11, y), fill=ink, width=5)
        d.line((x, y - 15, x, y + 11), fill=ink, width=5)
    for r, a in ((34, 0), (22, 45)):
        pts = [(690 + math.sin(math.radians(a + k * 90)) * r, 486 - math.cos(math.radians(a + k * 90)) * r) for k in range(4)]
        for p in pts:
            d.polygon([p, (690 - 5, 486), (690 + 5, 486)], fill=ink)
    d.rectangle((14, 14, w - 15, h - 15), outline=ink, width=3)
    d.rectangle((24, 24, w - 25, h - 25), outline=ink, width=1)
    font = ImageFont.truetype("georgia.ttf", 30)
    d.text((44, 40), "Plan der Stadt Hannover\n1843", font=font, fill=ink)
    stains = Image.new("L", (48, 36))
    stains.putdata([rnd.randint(214, 255) for _ in range(48 * 36)])
    img = ImageChops.multiply(img, Image.merge("RGB", (stains.resize((w, h), Image.BICUBIC),) * 3))
    grain(vignette(img, (110, 88, 58)), 24, 5).save(OUT + "/stadtplan.png")


SMEAR_Y = 0.19
for i in range(4):
    oil("portraet_%d" % i, "%s/vorlage_%d.png" % (SRC, i), (384, 512), 20 + i)
full = Image.open(SRC + "/vorlage_4.png").convert("RGB")
# Vorlage ist hochkant: mittleren Querstreifen nehmen
full.crop((0, 190, 600, 562)).save(SRC + "/vorlage_quer.png")
oil("leinevertrag", SRC + "/vorlage_quer.png", (768, 476), 30, True)
banner_rat()
banner_hof()
verdure()
stadtplan()
