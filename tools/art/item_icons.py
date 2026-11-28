"""아이템 아이콘 도트 생성기 (32x32). 사용: python3 tools/art/item_icons.py <프로젝트 루트>
data/items.json의 icon(모양)·color(색)로 assets/items/<id>.png 를 만든다."""
import sys, os, json
from PIL import Image, ImageDraw
ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
OUT = os.path.join(ROOT, "assets", "items")
os.makedirs(OUT, exist_ok=True)
N = 32
OL = (35, 28, 40, 255)


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def outline(img):
    px = img.load(); out = img.copy(); po = out.load()
    for y in range(N):
        for x in range(N):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < N and 0 <= ny < N and px[nx, ny][3] > 0 and px[nx, ny] != OL:
                        po[x, y] = OL
                        break
    return out


METAL = (200, 206, 216, 255)
WOOD = (150, 105, 60, 255)


def draw(icon, col):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    hi = shade(col, 1.35); lo = shade(col, 0.7)
    if icon == "sword":
        d.polygon([(22, 4), (26, 6), (12, 20), (10, 18)], fill=col); d.line([(23, 5), (11, 18)], fill=hi)
        d.rectangle([6, 18, 14, 20], fill=(150, 120, 60, 255)); d.line([(9, 21), (5, 25)], fill=WOOD, width=3)
    elif icon in ("staff", "spear", "hammer"):
        d.line([(8, 27), (22, 9)], fill=WOOD, width=3)
        if icon == "staff":
            d.ellipse([19, 3, 28, 12], fill=col); d.point((22, 6), fill=hi)
        elif icon == "spear":
            d.polygon([(22, 9), (28, 3), (25, 11)], fill=col); d.polygon([(22, 9), (28, 3), (20, 6)], fill=hi)
        else:
            d.rectangle([17, 4, 28, 12], fill=col); d.rectangle([17, 4, 28, 6], fill=hi)
    elif icon == "claw":
        for k in range(3):
            d.polygon([(8 + k * 6, 26), (12 + k * 6, 26), (16 + k * 5, 6), ], fill=col)
        d.line([(9, 25), (15, 8)], fill=hi)
    elif icon == "bow":
        d.arc([6, 4, 24, 28], 270, 90, fill=col, width=3); d.line([(15, 4), (15, 28)], fill=(230, 230, 230, 255))
    elif icon == "whip":
        d.line([(6, 26), (10, 20)], fill=WOOD, width=3)
        pts = [(10, 20), (16, 16), (14, 10), (20, 7), (26, 9)]
        d.line(pts, fill=col, width=2)
    elif icon == "ring":
        d.ellipse([7, 10, 25, 28], outline=col, width=4); d.arc([8, 11, 24, 27], 200, 260, fill=hi, width=2)
        d.polygon([(13, 10), (16, 4), (19, 10), (16, 13)], fill=hi if col != METAL else (120, 200, 255, 255))
    elif icon == "amulet":
        d.arc([6, 2, 26, 22], 0, 180, fill=(210, 180, 90, 255), width=2)
        d.polygon([(16, 14), (23, 21), (16, 29), (9, 21)], fill=col); d.polygon([(16, 14), (23, 21), (16, 21)], fill=hi)
    elif icon == "boots":
        d.polygon([(10, 6), (18, 6), (18, 20), (26, 22), (26, 27), (10, 27)], fill=col); d.rectangle([10, 6, 18, 9], fill=hi)
    elif icon == "cloak":
        d.polygon([(12, 4), (20, 4), (27, 28), (5, 28)], fill=col); d.polygon([(12, 4), (16, 4), (10, 28), (5, 28)], fill=hi)
    elif icon in ("pearl", "orb"):
        r = 9 if icon == "orb" else 7
        d.ellipse([16 - r, 16 - r, 16 + r, 16 + r], fill=col); d.ellipse([16 - r + 3, 16 - r + 2, 16 - r + 7, 16 - r + 6], fill=hi)
        if icon == "orb":
            d.ellipse([9, 23, 23, 28], fill=(120, 90, 50, 255))
    elif icon == "band":
        d.rectangle([5, 12, 27, 20], fill=col); d.rectangle([5, 12, 27, 14], fill=hi); d.rectangle([14, 11, 18, 21], fill=lo)
    elif icon == "lens":
        d.ellipse([6, 6, 22, 22], outline=(180, 160, 90, 255), width=3); d.ellipse([9, 9, 19, 19], fill=col)
        d.line([(20, 20), (27, 27)], fill=WOOD, width=3)
    elif icon == "seed":
        d.ellipse([10, 12, 22, 26], fill=(150, 100, 50, 255)); d.line([(16, 12), (16, 6)], fill=col, width=2)
        d.polygon([(16, 7), (24, 4), (20, 10)], fill=col)
    elif icon == "shell":
        d.pieslice([5, 8, 27, 30], 180, 360, fill=col)
        for k in range(5):
            d.line([(16, 19), (7 + k * 4.5, 9)], fill=lo)
    elif icon == "feather":
        d.polygon([(8, 27), (22, 4), (26, 8)], fill=col); d.line([(8, 27), (24, 6)], fill=hi)
    elif icon == "bell":
        d.polygon([(10, 22), (12, 10), (16, 6), (20, 10), (22, 22)], fill=col); d.rectangle([8, 22, 24, 24], fill=lo)
        d.ellipse([14, 24, 18, 28], fill=lo)
    elif icon == "leaf":
        d.ellipse([7, 8, 25, 22], fill=col); d.line([(7, 26), (24, 9)], fill=lo, width=1)
    elif icon == "fruit":
        d.ellipse([7, 9, 25, 27], fill=col); d.ellipse([10, 12, 14, 16], fill=hi); d.line([(16, 9), (18, 4)], fill=WOOD, width=2)
        d.polygon([(18, 6), (24, 4), (21, 8)], fill=(90, 170, 70, 255))
    elif icon == "cake":
        d.rectangle([7, 14, 25, 26], fill=(240, 220, 170, 255)); d.rectangle([7, 12, 25, 16], fill=col)
        d.ellipse([14, 7, 18, 11], fill=(230, 60, 70, 255))
    elif icon == "potion":
        d.rectangle([13, 4, 19, 10], fill=(200, 220, 240, 255)); d.ellipse([7, 10, 25, 28], fill=(200, 220, 240, 255))
        d.ellipse([9, 15, 23, 27], fill=col); d.point((12, 17), fill=hi); d.rectangle([12, 3, 20, 5], fill=WOOD)
    elif icon == "bottle":
        d.rectangle([13, 4, 19, 11], fill=(200, 220, 240, 255)); d.rectangle([9, 11, 23, 28], fill=(200, 220, 240, 255))
        d.rectangle([10, 15, 22, 27], fill=col); d.rectangle([12, 3, 20, 5], fill=WOOD)
    elif icon == "pouch":
        d.ellipse([7, 11, 25, 28], fill=(170, 130, 80, 255)); d.polygon([(11, 12), (21, 12), (18, 6), (14, 6)], fill=(150, 110, 70, 255))
        d.ellipse([11, 17, 21, 25], fill=col)
    elif icon == "crystal":
        d.polygon([(16, 3), (24, 12), (20, 28), (12, 28), (8, 12)], fill=col); d.polygon([(16, 3), (24, 12), (16, 12)], fill=hi)
    elif icon == "shard":
        d.polygon([(10, 26), (14, 6), (22, 12), (20, 26)], fill=col); d.polygon([(14, 6), (22, 12), (16, 14)], fill=hi)
    elif icon == "stone":
        d.polygon([(6, 20), (10, 9), (20, 6), (27, 14), (24, 26), (11, 27)], fill=col); d.polygon([(10, 9), (20, 6), (16, 13)], fill=hi)
    elif icon == "ore":
        d.polygon([(5, 22), (9, 12), (18, 8), (27, 15), (24, 26), (10, 27)], fill=(110, 105, 100, 255))
        for p in [(12, 15), (19, 13), (16, 21), (22, 19)]:
            d.rectangle([p[0], p[1], p[0] + 2, p[1] + 2], fill=col)
    elif icon == "twig":
        d.line([(6, 26), (26, 6)], fill=col, width=3); d.line([(14, 18), (12, 10)], fill=col, width=2)
        d.line([(19, 13), (25, 14)], fill=col, width=2)
    elif icon == "flower":
        for a, b in [(16, 8), (23, 14), (20, 22), (12, 22), (9, 14)]:
            d.ellipse([a - 4, b - 4, a + 4, b + 4], fill=col)
        d.ellipse([13, 12, 19, 18], fill=(255, 230, 120, 255)); d.line([(16, 22), (16, 29)], fill=(90, 160, 70, 255), width=2)
    elif icon == "charm":
        d.rectangle([9, 4, 23, 28], fill=(240, 228, 200, 255)); d.rectangle([11, 8, 21, 24], outline=col, width=2)
        d.line([(16, 10), (16, 22)], fill=col, width=2); d.line([(12, 16), (20, 16)], fill=col, width=2)
    elif icon == "incense":
        d.rectangle([9, 20, 23, 27], fill=(150, 110, 70, 255)); d.line([(16, 20), (16, 8)], fill=col, width=2)
        d.arc([12, 2, 22, 12], 180, 360, fill=(220, 220, 230, 200), width=1)
    elif icon == "thread":
        d.ellipse([8, 8, 24, 24], outline=col, width=3); d.line([(24, 16), (29, 26)], fill=col, width=2)
    elif icon == "badge":
        d.polygon([(16, 4), (26, 10), (24, 24), (16, 28), (8, 24), (6, 10)], fill=col); d.ellipse([12, 12, 20, 20], fill=lo)
    elif icon == "rope":
        d.ellipse([7, 7, 25, 25], outline=col, width=4); d.ellipse([11, 11, 21, 21], outline=lo, width=2)
        d.line([(22, 22), (28, 28)], fill=col, width=3)
    elif icon == "leather":
        d.polygon([(6, 10), (14, 6), (26, 9), (25, 24), (16, 27), (7, 23)], fill=col)
        d.line([(9, 12), (23, 12)], fill=lo); d.line([(10, 20), (22, 21)], fill=lo)
    elif icon == "cloth":
        d.polygon([(6, 8), (26, 6), (24, 26), (8, 25)], fill=col); d.line([(6, 8), (8, 25)], fill=hi, width=2)
        d.line([(12, 9), (13, 24)], fill=lo); d.line([(19, 8), (19, 25)], fill=lo)
    else:
        d.ellipse([8, 8, 24, 24], fill=col)
    return outline(img)


items = json.load(open(os.path.join(ROOT, "data", "items.json"), encoding="utf-8"))
for iid, e in items.items():
    img = draw(str(e.get("icon", "")), hexc(str(e.get("color", "#cccccc"))))
    img.save(os.path.join(OUT, iid + ".png"))
# 목록 그림
sheet = Image.new("RGBA", (10 * 68, ((len(items) + 9) // 10) * 68), (30, 32, 44, 255))
for i, iid in enumerate(items):
    im = Image.open(os.path.join(OUT, iid + ".png")).resize((64, 64), Image.NEAREST)
    sheet.paste(im, ((i % 10) * 68 + 2, (i // 10) * 68 + 2), im)
sheet.save(os.path.join(ROOT, "art", "items_sheet.png"))
print(len(items), "icons")
