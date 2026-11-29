"""물 속성 새 정령 도트 (B단계). 사용: python3 tools/art/sprites_water.py <루트>"""
import sys, os, math
sys.argv = sys.argv[:2] if len(sys.argv) > 1 else [sys.argv[0], "."]
sys.path.insert(0, os.path.dirname(__file__))
from sprites import canvas, outline, eyes, mouth, blush, face, crown, PAL, EYE, WHITE, GOLD, GOLD_L
p = PAL["water"]
B, BL, BD = p["base"], p["light"], p["dark"]


def tsunamisprite():
    img, d = canvas()
    d.polygon([(2, 20), (6, 8), (12, 3), (20, 2), (27, 6), (30, 14), (26, 12), (22, 9), (24, 16), (28, 22), (26, 29), (6, 29)], fill=BD)
    d.polygon([(6, 28), (8, 14), (14, 8), (21, 7), (25, 11), (20, 11), (22, 18), (24, 28)], fill=B)
    d.ellipse([9, 13, 23, 27], fill=BL)
    for x in (4, 10, 16, 22, 28):
        d.point((x, 29), fill=WHITE)
    crown(d, 15, 0)
    face(d, 16, 18, 4, brows=True)
    return outline(img)


def jelly(stage):
    img, d = canvas()
    bell = [(150, 200, 255, 255), (190, 130, 230, 255), (120, 170, 255, 255)][stage]
    tent = [(110, 170, 240, 255), (160, 90, 200, 255), (90, 140, 230, 255)][stage]
    top = [9, 6, 5][stage]
    for x in range(9, 24, 3 if stage else 4):
        d.line([(x, 20), (x + (1 if x % 2 else -1), 29)], fill=tent, width=1)
    d.pieslice([5, top, 27, top + 22], 180, 360, fill=bell); d.rectangle([5, top + 10, 27, top + 13], fill=bell)
    d.ellipse([9, top + 2, 15, top + 6], fill=(240, 248, 255, 255))
    if stage == 1:
        for x in (8, 16, 24):
            d.polygon([(x - 1, 22), (x, 29), (x + 1, 22)], fill=(255, 120, 200, 255))
    if stage == 2:
        crown(d, 16, top - 4)
    face(d, 16, top + 8, 4, brows=stage == 2)
    return outline(img)


def frog(stage):
    img, d = canvas()
    g = (90, 200, 120, 255) if stage < 2 else (60, 160, 120, 255)
    if stage == 0:  # 올챙이
        d.polygon([(18, 18), (30, 12), (29, 22), (20, 24)], fill=(70, 90, 140, 255))
        d.ellipse([4, 10, 22, 27], fill=(80, 100, 160, 255)); d.ellipse([7, 18, 19, 26], fill=(150, 170, 220, 255))
        face(d, 13, 16, 4)
    else:
        d.ellipse([5, 6, 13, 14], fill=g); d.ellipse([19, 6, 27, 14], fill=g)
        d.ellipse([7, 8, 11, 12], fill=WHITE); d.ellipse([21, 8, 25, 12], fill=WHITE)
        d.rectangle([8, 9, 9, 11], fill=EYE); d.rectangle([22, 9, 23, 11], fill=EYE)
        d.ellipse([5, 10, 27, 29], fill=g); d.ellipse([9, 18, 23, 28], fill=(220, 245, 200, 255))
        d.line([(12, 16), (20, 16)], fill=EYE); blush(d, 16, 15, 8)
        if stage == 1:  # 검
            d.line([(27, 4), (27, 22)], fill=(220, 230, 240, 255), width=2); d.rectangle([25, 20, 29, 21], fill=GOLD)
        else:  # 창 + 투구
            d.line([(28, 0), (28, 30)], fill=(150, 100, 60, 255), width=2); d.polygon([(26, 4), (28, 0), (30, 4), (28, 7)], fill=(220, 230, 240, 255))
            d.polygon([(8, 9), (16, 3), (24, 9)], fill=(200, 60, 60, 255)); d.point((16, 2), fill=GOLD)
    return outline(img)


def gator(stage):
    img, d = canvas()
    g = (70, 150, 110, 255)
    if stage == 0:  # 알 껍질 쓴 새끼
        d.ellipse([7, 4, 25, 20], fill=g); face(d, 16, 9, 4)
        d.polygon([(5, 16), (8, 13), (11, 16), (14, 13), (17, 16), (20, 13), (23, 16), (26, 13), (27, 29), (5, 29)], fill=(250, 245, 230, 255))
        d.ellipse([10, 21, 14, 24], fill=(150, 200, 240, 255))
    elif stage == 1:
        d.polygon([(20, 22), (31, 25), (21, 28)], fill=g)
        d.ellipse([4, 12, 24, 29], fill=g); d.ellipse([7, 20, 21, 29], fill=(220, 230, 180, 255))
        d.ellipse([12, 9, 30, 19], fill=g)
        for x in (19, 23, 27):
            d.point((x, 19), fill=WHITE)
        eyes(d, 17, 11, 3)
    else:  # 늪악어왕
        d.ellipse([2, 10, 30, 30], fill=(50, 120, 90, 255)); d.ellipse([7, 18, 25, 30], fill=(210, 220, 160, 255))
        d.rectangle([6, 15, 26, 21], fill=(40, 100, 80, 255))
        for x in range(8, 26, 3):
            d.polygon([(x, 21), (x + 1, 24), (x + 2, 21)], fill=WHITE)
        crown(d, 16, 4)
        eyes(d, 16, 12, 5, brows=True)
    return outline(img)


def serpent(stage):
    img, d = canvas()
    if stage == 0:  # 송사리
        d.polygon([(20, 16), (30, 10), (29, 22)], fill=BD)
        d.ellipse([4, 9, 24, 24], fill=(170, 210, 250, 255)); d.ellipse([6, 16, 20, 23], fill=WHITE)
        d.polygon([(12, 9), (16, 5), (18, 10)], fill=BD)
        eyes(d, 11, 14, 3); blush(d, 11, 17, 4)
    elif stage == 1:  # 물살뱀
        for i, y in enumerate((24, 18, 12)):
            d.ellipse([4 + i * 3, y - 4, 26 - i * 2, y + 4], fill=B if i % 2 == 0 else BD)
        d.ellipse([10, 3, 24, 13], fill=B); d.polygon([(18, 4), (24, 0), (22, 6)], fill=BL)
        eyes(d, 17, 7, 3, brows=True)
    else:  # 물빛용
        d.polygon([(0, 10), (7, 12), (6, 19), (1, 16)], fill=BL); d.polygon([(31, 10), (25, 12), (26, 19), (30, 16)], fill=BL)
        d.ellipse([5, 13, 27, 30], fill=B); d.ellipse([9, 20, 23, 30], fill=BL)
        d.ellipse([8, 3, 24, 17], fill=B)
        d.polygon([(9, 5), (6, 0), (12, 3)], fill=GOLD); d.polygon([(23, 5), (26, 0), (20, 3)], fill=GOLD)
        d.line([(9, 12), (3, 14)], fill=BL); d.line([(23, 12), (29, 14)], fill=BL)
        face(d, 16, 9, 4, brows=True)
    return outline(img)


def oceanwhale():
    img, d = canvas()
    body = (40, 90, 190, 255)
    d.polygon([(24, 14), (31, 6), (31, 20)], fill=body)
    d.ellipse([1, 8, 28, 28], fill=body); d.ellipse([4, 18, 24, 28], fill=(200, 230, 255, 255))
    for x in (6, 10, 14, 18):
        d.line([(x, 20), (x + 1, 27)], fill=(150, 190, 240, 255))
    d.line([(12, 7), (12, 2)], fill=BL); d.line([(10, 3), (14, 3)], fill=BL); d.point((9, 1), fill=BL); d.point((15, 1), fill=BL)
    crown(d, 8, 4)
    face(d, 11, 14, 4)
    return outline(img)


def pearlclam():
    img, d = canvas()
    shell = (255, 190, 210, 255)
    d.pieslice([3, 4, 29, 26], 180, 360, fill=shell)
    for x in (8, 13, 19, 24):
        d.line([(16, 15), (x, 5)], fill=(240, 150, 180, 255))
    d.pieslice([3, 14, 29, 30], 0, 180, fill=(255, 210, 225, 255))
    d.ellipse([11, 12, 21, 22], fill=(250, 250, 255, 255)); d.ellipse([12, 13, 15, 16], fill=WHITE)
    face(d, 16, 16, 3)
    return outline(img)


def icefairy():
    img, d = canvas()
    for a in range(6):
        ang = a * math.pi / 3
        d.line([(16, 8), (16 + math.cos(ang) * 8, 8 + math.sin(ang) * 6)], fill=(200, 240, 255, 255), width=2)
    d.ellipse([10, 9, 22, 21], fill=(240, 250, 255, 255))
    d.polygon([(10, 29), (12, 19), (20, 19), (22, 29)], fill=(180, 220, 255, 255))
    d.ellipse([2, 16, 9, 24], fill=(220, 245, 255, 255)); d.ellipse([23, 16, 30, 24], fill=(220, 245, 255, 255))
    face(d, 16, 13, 3)
    return outline(img)


def frostwolf():
    img, d = canvas()
    fur = (210, 230, 250, 255)
    d.polygon([(20, 20), (31, 12), (29, 22)], fill=fur)
    d.polygon([(6, 3), (11, 11), (5, 12)], fill=fur); d.polygon([(22, 3), (23, 12), (17, 11)], fill=fur)
    d.ellipse([4, 9, 24, 29], fill=fur)
    for x in (6, 10, 14, 18, 22):
        d.polygon([(x, 9), (x + 2, 4), (x + 4, 9)], fill=(150, 200, 250, 255))
    d.ellipse([9, 18, 19, 27], fill=WHITE); d.point((14, 20), fill=EYE)
    eyes(d, 14, 15, 4, brows=True); blush(d, 14, 18, 6)
    return outline(img)


def moonmermaid():
    img, d = canvas()
    d.polygon([(10, 18), (22, 18), (24, 26), (30, 30), (22, 28), (16, 30), (12, 27)], fill=(90, 150, 230, 255))
    d.polygon([(10, 18), (8, 8), (14, 4), (22, 4), (24, 12), (22, 18)], fill=(200, 210, 255, 255))
    d.ellipse([10, 6, 22, 18], fill=(255, 228, 210, 255))
    d.ellipse([20, 0, 28, 8], fill=(255, 245, 180, 255)); d.ellipse([23, 0, 29, 6], fill=(0, 0, 0, 0))
    face(d, 16, 10, 3)
    return outline(img)


SPRITES = {
    "tsunamisprite": tsunamisprite, "oceanwhale": oceanwhale,
    "jellykid": lambda: jelly(0), "venomjelly": lambda: jelly(1), "jellyking": lambda: jelly(2),
    "tadpole": lambda: frog(0), "frogknight": lambda: frog(1), "froggeneral": lambda: frog(2),
    "gatoregg": lambda: gator(0), "babygator": lambda: gator(1), "swampgator": lambda: gator(2),
    "minnow": lambda: serpent(0), "streamserpent": lambda: serpent(1), "lightdragon": lambda: serpent(2),
    "pearlclam": pearlclam, "icefairy": icefairy, "frostwolf": frostwolf, "moonmermaid": moonmermaid,
}

if __name__ == "__main__":
    root = sys.argv[1]
    for sid, fn in SPRITES.items():
        fn().save(f"{root}/assets/sprites/spirits/{sid}.png")
    print(len(SPRITES), "water sprites")
