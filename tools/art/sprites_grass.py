"""풀 속성 새 정령 도트 (B단계). 사용: python3 tools/art/sprites_grass.py <루트>"""
import sys, os, math
sys.argv = sys.argv[:2] if len(sys.argv) > 1 else [sys.argv[0], "."]
sys.path.insert(0, os.path.dirname(__file__))
from sprites import canvas, outline, eyes, mouth, blush, face, crown, PAL, EYE, WHITE, GOLD, GOLD_L
p = PAL["grass"]
G, GL, GD = p["base"], p["light"], p["dark"]
BROWN, BROWN_L = (140, 100, 60, 255), (185, 140, 90, 255)
ROCK, ROCK_L, ROCK_D = (150, 145, 135, 255), (190, 185, 175, 255), (110, 105, 100, 255)


def leaf(d, x, y, s=4, col=None):
    d.ellipse([x - s, y - s // 2, x + s, y + s // 2], fill=col or G)


def earthgiant():
    img, d = canvas()
    d.ellipse([2, 9, 30, 31], fill=BROWN); d.ellipse([7, 17, 25, 30], fill=BROWN_L)
    for (x, y) in ((8, 6), (16, 3), (24, 6), (12, 9), (20, 9)):
        d.ellipse([x - 5, y - 4, x + 5, y + 4], fill=G if (x + y) % 2 else GD)
    d.ellipse([0, 17, 6, 25], fill=BROWN); d.ellipse([26, 17, 32, 25], fill=BROWN)
    face(d, 16, 16, 5, brows=True)
    return outline(img)


def flower(stage):
    img, d = canvas()
    if stage == 0:  # 꽃봉오리
        d.line([(16, 18), (16, 29)], fill=GD, width=2); leaf(d, 11, 25, 4); leaf(d, 21, 24, 4)
        d.ellipse([9, 5, 23, 21], fill=(250, 150, 190, 255)); d.polygon([(9, 13), (12, 3), (16, 8), (20, 3), (23, 13)], fill=(250, 150, 190, 255))
        d.ellipse([10, 13, 22, 21], fill=GL)
        face(d, 16, 15, 3)
    else:
        petal = (250, 160, 200, 255) if stage == 1 else (255, 200, 120, 255)
        n = 6 if stage == 1 else 8
        for i in range(n):
            a = i * 2 * math.pi / n
            cx, cy = 16 + math.cos(a) * 9, 10 + math.sin(a) * 6
            d.ellipse([cx - 5, cy - 4, cx + 5, cy + 4], fill=petal)
        d.ellipse([10, 5, 22, 17], fill=(255, 228, 210, 255))
        d.polygon([(9, 30), (11, 18), (21, 18), (23, 30)], fill=G if stage == 1 else (230, 90, 140, 255))
        leaf(d, 7, 24, 4, GD); leaf(d, 25, 24, 4, GD)
        if stage == 2:
            crown(d, 16, 1)
        face(d, 16, 10, 3, brows=stage == 2)
    return outline(img)


def rock(stage):
    img, d = canvas()
    if stage == 0:
        d.ellipse([6, 10, 26, 28], fill=ROCK); d.ellipse([9, 12, 16, 17], fill=ROCK_L)
        leaf(d, 16, 9, 3)
        face(d, 16, 18, 4)
    elif stage == 1:  # 바위 등껍질 거북
        d.ellipse([2, 18, 9, 25], fill=GL); d.ellipse([23, 18, 30, 25], fill=GL)
        d.pieslice([3, 6, 29, 30], 180, 360, fill=ROCK); d.rectangle([3, 17, 29, 22], fill=ROCK)
        for x in (8, 14, 20):
            d.polygon([(x, 12), (x + 3, 8), (x + 6, 12), (x + 3, 15)], fill=ROCK_D)
        d.ellipse([10, 16, 22, 26], fill=GL)
        face(d, 16, 20, 3)
    else:  # 바위성채
        d.rectangle([3, 8, 29, 30], fill=ROCK)
        for x in (3, 10, 17, 24):
            d.rectangle([x, 4, x + 4, 8], fill=ROCK)
        d.rectangle([12, 22, 20, 30], fill=ROCK_D)
        leaf(d, 6, 12, 3); leaf(d, 26, 14, 3)
        d.line([(16, 0), (16, 4)], fill=BROWN); d.polygon([(16, 0), (21, 1), (16, 3)], fill=(220, 60, 60, 255))
        face(d, 16, 13, 5, brows=True)
    return outline(img)


def mud(stage):
    img, d = canvas()
    mudc = [(160, 120, 80, 255), (130, 95, 65, 255), (105, 75, 55, 255)][stage]
    if stage == 0:
        d.polygon([(16, 6), (24, 18), (16, 28), (8, 18)], fill=mudc); d.ellipse([8, 12, 24, 28], fill=mudc)
        d.ellipse([10, 14, 15, 18], fill=BROWN_L)
        face(d, 16, 18, 3)
    else:
        w = 2 if stage == 1 else 0
        d.ellipse([4 - w, 9 - w * 2, 28 + w, 30], fill=mudc)
        d.polygon([(4, 24), (2, 30), (8, 28)], fill=mudc); d.polygon([(28, 24), (30, 30), (24, 28)], fill=mudc)
        for (x, y) in ((8, 13), (22, 11), (12, 25)):
            d.ellipse([x, y, x + 3, y + 2], fill=BROWN_L)
        leaf(d, 16, 6 - w * 2, 4)
        if stage == 2:
            d.ellipse([0, 15, 7, 24], fill=mudc); d.ellipse([25, 15, 32, 24], fill=mudc)
        face(d, 16, 17, 5 if stage == 2 else 4, brows=stage == 2)
    return outline(img)


def leafknight(stage):
    img, d = canvas()
    skin = GL
    if stage == 0:
        d.ellipse([8, 10, 24, 28], fill=skin); leaf(d, 12, 8, 5); leaf(d, 20, 7, 5, GD)
        face(d, 16, 17, 3)
    elif stage == 1:  # 잎 방패 전사
        d.polygon([(9, 29), (10, 17), (22, 17), (23, 29)], fill=GD)
        d.ellipse([9, 6, 23, 20], fill=skin); leaf(d, 16, 5, 6)
        d.ellipse([1, 14, 11, 28], fill=G); d.line([(6, 15), (6, 27)], fill=GD)
        d.line([(26, 8), (26, 26)], fill=(220, 230, 240, 255), width=2)
        face(d, 16, 12, 3, brows=True)
    else:  # 가시 기사
        armor = (70, 130, 70, 255)
        d.polygon([(7, 30), (8, 15), (24, 15), (25, 30)], fill=armor)
        for x in (8, 13, 18, 23):
            d.polygon([(x, 16), (x + 1, 12), (x + 2, 16)], fill=GL)
        d.ellipse([8, 3, 24, 18], fill=armor); d.rectangle([11, 9, 21, 13], fill=(30, 40, 30, 255))
        d.point((13, 11), fill=(255, 240, 120, 255)); d.point((19, 11), fill=(255, 240, 120, 255))
        d.polygon([(16, 0), (13, 4), (19, 4)], fill=(220, 70, 90, 255))
        d.line([(28, 2), (28, 28)], fill=(220, 230, 240, 255), width=2); d.polygon([(26, 3), (28, 0), (30, 3)], fill=(220, 230, 240, 255))
    return outline(img)


def worldtortoise():
    img, d = canvas()
    d.ellipse([1, 20, 8, 27], fill=GL); d.ellipse([24, 20, 31, 27], fill=GL)
    d.pieslice([2, 12, 30, 32], 180, 360, fill=BROWN); d.rectangle([2, 21, 30, 25], fill=BROWN)
    d.line([(16, 14), (16, 6)], fill=BROWN, width=3)
    for (x, y, r) in ((16, 4, 6), (9, 7, 4), (23, 7, 4)):
        d.ellipse([x - r, y - r + 1, x + r, y + r - 1], fill=G)
    d.ellipse([10, 19, 22, 28], fill=GL)
    face(d, 16, 22, 3)
    return outline(img)


def toadstool():
    img, d = canvas()
    cap = (240, 170, 60, 255)
    d.pieslice([2, 3, 30, 25], 180, 360, fill=cap); d.rectangle([2, 13, 30, 15], fill=cap)
    for (x, y) in ((8, 8), (16, 5), (23, 9)):
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(255, 245, 220, 255))
    d.rectangle([10, 15, 22, 29], fill=(250, 240, 220, 255))
    d.ellipse([12, 18, 15, 21], fill=EYE); d.ellipse([17, 18, 20, 21], fill=EYE)
    d.arc([12, 21, 20, 27], 0, 180, fill=EYE)
    blush(d, 16, 23, 6)
    return outline(img)


def ginseng():
    img, d = canvas()
    root = (240, 220, 180, 255)
    for (x, y) in ((12, 3), (16, 1), (20, 3)):
        leaf(d, x, y + 3, 4, G)
    d.ellipse([9, 7, 23, 24], fill=root)
    d.line([(11, 22), (7, 30)], fill=root, width=3); d.line([(21, 22), (25, 30)], fill=root, width=3)
    d.line([(10, 14), (4, 18)], fill=root, width=2); d.line([(22, 14), (28, 18)], fill=root, width=2)
    d.line([(14, 19), (14, 26)], fill=WHITE); d.line([(18, 19), (18, 26)], fill=WHITE)  # 수염
    face(d, 16, 13, 3)
    return outline(img)


def mantis():
    img, d = canvas()
    g = (110, 200, 90, 255)
    d.polygon([(2, 2), (8, 10), (6, 12)], fill=(220, 230, 200, 255)); d.polygon([(30, 2), (24, 10), (26, 12)], fill=(220, 230, 200, 255))
    d.line([(8, 11), (11, 16)], fill=g, width=2); d.line([(24, 11), (21, 16)], fill=g, width=2)
    d.ellipse([10, 14, 22, 30], fill=g); d.ellipse([12, 18, 20, 29], fill=GL)
    d.polygon([(9, 4), (16, 13), (23, 4)], fill=g)
    d.ellipse([8, 4, 13, 9], fill=(250, 220, 90, 255)); d.ellipse([19, 4, 24, 9], fill=(250, 220, 90, 255))
    d.point((10, 6), fill=EYE); d.point((21, 6), fill=EYE)
    d.line([(14, 11), (18, 11)], fill=EYE)
    return outline(img)


def stonegate():
    img, d = canvas()
    d.pieslice([4, 2, 28, 20], 180, 360, fill=ROCK); d.rectangle([4, 11, 28, 30], fill=ROCK)
    d.rectangle([8, 14, 24, 30], fill=ROCK_D)
    d.line([(16, 14), (16, 30)], fill=ROCK)
    for (x, y) in ((6, 8), (26, 9), (5, 22), (27, 24)):
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=G)
    d.ellipse([10, 5, 22, 13], fill=ROCK_L)
    eyes(d, 16, 7, 3, brows=True)
    d.line([(14, 11), (18, 11)], fill=EYE)
    return outline(img)


SPRITES = {
    "earthgiant": earthgiant, "worldtortoise": worldtortoise,
    "budling": lambda: flower(0), "flowerfairy": lambda: flower(1), "gardenqueen": lambda: flower(2),
    "rockling": lambda: rock(0), "rockshell": lambda: rock(1), "rockfort": lambda: rock(2),
    "mudball": lambda: mud(0), "mudlump": lambda: mud(1), "mudgiant": lambda: mud(2),
    "leafkid": lambda: leafknight(0), "leafwarrior": lambda: leafknight(1), "thornknight": lambda: leafknight(2),
    "toadstool": toadstool, "ginsengsage": ginseng, "mantisblade": mantis, "stonegate": stonegate,
}

if __name__ == "__main__":
    root = sys.argv[1]
    for sid, fn in SPRITES.items():
        fn().save(f"{root}/assets/sprites/spirits/{sid}.png")
    print(len(SPRITES), "grass sprites")
