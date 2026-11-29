"""공격 아이콘 도트 (32x32): 속성별 기본 공격(주먹/발톱) · 기술(불덩이·물방울·회오리·잎) · 디스펠(금실)
사용: python3 tools/art/skill_icons.py <프로젝트 루트> → assets/skills/<이름>.png"""
import sys, os, math
from PIL import Image, ImageDraw
ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
OUT = os.path.join(ROOT, "assets", "skills")
os.makedirs(OUT, exist_ok=True)
N = 32
OL = (35, 28, 40, 255)
COL = {"fire": (232, 90, 50), "water": (70, 140, 240), "wind": (150, 220, 235), "grass": (95, 195, 80)}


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


def sh(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def basic(el):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    c = COL[el] + (255,)
    d.ellipse([6, 8, 24, 26], fill=c)                        # 주먹
    for k in range(3):
        d.line([(10 + k * 5, 10), (10 + k * 5, 15)], fill=sh(c, 0.7), width=1)
    d.ellipse([9, 11, 14, 16], fill=sh(c, 1.35))
    for a in (-40, -10, 20):                                  # 충격선
        r = math.radians(a)
        d.line([(24 + math.cos(r) * 2, 16 + math.sin(r) * 2), (24 + math.cos(r) * 7, 16 + math.sin(r) * 7)], fill=(255, 230, 120, 255), width=2)
    return outline(img)


def skill(el):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    c = COL[el] + (255,)
    if el == "fire":
        d.polygon([(16, 2), (24, 14), (22, 26), (10, 26), (8, 14)], fill=(255, 200, 70, 255))
        d.ellipse([7, 12, 25, 29], fill=c); d.ellipse([11, 16, 19, 24], fill=(255, 230, 120, 255))
    elif el == "water":
        for (x, y, r) in [(11, 12, 6), (21, 10, 4), (20, 21, 7), (9, 23, 4)]:
            d.ellipse([x - r, y - r, x + r, y + r], fill=c); d.ellipse([x - r + 2, y - r + 1, x - r + 4, y - r + 3], fill=(230, 245, 255, 255))
    elif el == "wind":
        for k, r in enumerate([12, 8, 4]):
            d.arc([16 - r, 16 - r, 16 + r, 16 + r], 30 + k * 40, 300 + k * 40, fill=c, width=3)
    else:
        d.ellipse([5, 9, 23, 25], fill=c); d.line([(5, 27), (22, 10)], fill=sh(c, 0.6), width=2)
        d.ellipse([16, 4, 28, 16], fill=sh(c, 1.2))
    return outline(img)


def dispel():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    g = (255, 215, 90, 255)
    d.arc([5, 5, 27, 27], 0, 300, fill=g, width=3)
    pts = [(6, 26), (11, 20), (16, 22), (21, 15), (27, 6)]
    d.line(pts, fill=(255, 245, 200, 255), width=2)
    d.polygon([(24, 4), (29, 5), (27, 9)], fill=g)
    return outline(img)


for el in COL:
    basic(el).save(os.path.join(OUT, "basic_%s.png" % el))
    skill(el).save(os.path.join(OUT, "skill_%s.png" % el))
dispel().save(os.path.join(OUT, "dispel.png"))
print("ok")
