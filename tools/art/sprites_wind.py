"""바람 속성 새 정령 도트 (B단계). 사용: python3 tools/art/sprites_wind.py <루트>"""
import sys, os, math
sys.argv = sys.argv[:2] if len(sys.argv) > 1 else [sys.argv[0], "."]
sys.path.insert(0, os.path.dirname(__file__))
from sprites import canvas, outline, eyes, mouth, blush, face, crown, PAL, EYE, WHITE, GOLD, GOLD_L
p = PAL["wind"]
W, WL, WD, WA = p["base"], p["light"], p["dark"], p["acc"]
YEL = (255, 230, 80, 255)


def bolt(d, x, y, s=1.0, col=YEL):
    d.polygon([(x, y), (x + 4 * s, y), (x + 2 * s, y + 4 * s), (x + 5 * s, y + 4 * s), (x - 1 * s, y + 11 * s), (x + 1 * s, y + 6 * s), (x - 2 * s, y + 6 * s)], fill=col)


def thundereagle():
    img, d = canvas()
    body, wing = (90, 110, 170, 255), (60, 80, 140, 255)
    d.polygon([(0, 6), (9, 12), (8, 22), (1, 17)], fill=wing); d.polygon([(31, 6), (23, 12), (24, 22), (30, 17)], fill=wing)
    bolt(d, 2, 8, 0.8); bolt(d, 26, 8, 0.8)
    d.ellipse([6, 7, 26, 29], fill=body); d.ellipse([10, 17, 22, 29], fill=(235, 240, 250, 255))
    d.ellipse([7, 6, 25, 18], fill=(240, 245, 255, 255))
    d.polygon([(14, 15), (18, 15), (16, 19)], fill=(255, 190, 60, 255))
    crown(d, 16, 1)
    eyes(d, 16, 11, 4, brows=True)
    return outline(img)


def typhoonmouse():
    img, d = canvas()
    body = (120, 180, 220, 255)
    for r in (14, 10, 6):
        d.arc([18 - r // 2, 18 - r // 2, 18 + r, 18 + r], 0, 300, fill=WA, width=2)
    d.polygon([(6, 3), (11, 12), (4, 12)], fill=body); d.polygon([(24, 3), (26, 12), (19, 12)], fill=body)
    d.polygon([(6, 6), (9, 11), (5, 11)], fill=(255, 180, 200, 255))
    d.ellipse([5, 10, 23, 28], fill=body); d.ellipse([8, 19, 18, 27], fill=WHITE)
    d.point((13, 20), fill=(255, 130, 150, 255))
    face(d, 14, 16, 4, brows=True)
    return outline(img)


def cloud(stage):
    img, d = canvas()
    if stage == 0:  # 구름알
        d.ellipse([7, 5, 25, 28], fill=WL)
        for (x, y) in ((9, 8), (16, 5), (23, 9)):
            d.ellipse([x - 4, y - 3, x + 4, y + 3], fill=WHITE)
        d.line([(9, 16), (13, 13), (17, 17), (21, 13), (24, 16)], fill=WD)
        face(d, 16, 19, 3)
    elif stage == 1:  # 번개구름 꼬마
        for (x, y, r) in ((10, 12, 7), (18, 9, 8), (24, 14, 6), (15, 16, 7)):
            d.ellipse([x - r, y - r + 2, x + r, y + r - 2], fill=(170, 175, 200, 255))
        bolt(d, 8, 19, 0.9); bolt(d, 21, 20, 0.9)
        face(d, 16, 12, 4, brows=True)
    else:  # 폭풍마인 (구름 항아리)
        d.polygon([(10, 30), (8, 24), (12, 20), (20, 20), (24, 24), (22, 30)], fill=(200, 160, 80, 255))
        d.rectangle([11, 18, 21, 20], fill=GOLD)
        d.polygon([(12, 18), (8, 12), (10, 4), (16, 1), (23, 4), (25, 12), (20, 18)], fill=(130, 140, 200, 255))
        d.ellipse([10, 4, 22, 15], fill=(160, 175, 230, 255))
        bolt(d, 2, 4, 0.8); bolt(d, 27, 6, 0.8)
        d.point((16, 2), fill=GOLD)
        face(d, 16, 8, 3, brows=True)
    return outline(img)


def fluff(stage):
    img, d = canvas()
    r = [7, 9, 10][stage]
    for i in range(10):
        a = i * math.pi / 5
        cx, cy = 16 + math.cos(a) * r, 17 + math.sin(a) * (r - 1)
        d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=WHITE)
    d.ellipse([16 - r, 17 - r + 1, 16 + r, 17 + r - 1], fill=WHITE)
    if stage >= 1:
        d.ellipse([18, 6, 24, 10], fill=WL)
    if stage == 2:
        d.polygon([(2, 12), (8, 16), (3, 20)], fill=(220, 240, 255, 255)); d.polygon([(30, 12), (24, 16), (29, 20)], fill=(220, 240, 255, 255))
        d.ellipse([12, 2, 20, 6], outline=GOLD)
    face(d, 16, 16, 3)
    return outline(img)


def bat(stage):
    img, d = canvas()
    body = [(140, 120, 180, 255), (90, 70, 140, 255), (50, 40, 80, 255)][stage]
    wing = [(170, 150, 210, 255), (120, 90, 170, 255), (80, 60, 120, 255)][stage]
    span = [8, 11, 14][stage]
    d.polygon([(16 - span - 2, 10), (12, 14), (12, 22), (16 - span, 20), (16 - span - 4, 22)], fill=wing)
    d.polygon([(16 + span + 2, 10), (20, 14), (20, 22), (16 + span, 20), (16 + span + 4, 22)], fill=wing)
    d.polygon([(10, 7), (12, 12), (9, 12)], fill=body); d.polygon([(22, 7), (23, 12), (20, 12)], fill=body)
    d.ellipse([9, 9, 23, 25], fill=body)
    if stage == 0:  # 큰 외눈
        d.ellipse([12, 12, 20, 20], fill=WHITE); d.ellipse([14, 14, 18, 18], fill=EYE)
    else:
        eyes(d, 16, 14, 3, brows=True)
        d.point((14, 20), fill=WHITE); d.point((18, 20), fill=WHITE)
    if stage == 2:
        d.ellipse([13, 2, 19, 6], fill=(200, 60, 80, 255))
    return outline(img)


def dragonfly(stage):
    img, d = canvas()
    body = [(80, 180, 200, 255), (60, 140, 200, 255), (70, 90, 180, 255)][stage]
    wingc = (220, 245, 255, 255)
    span = [9, 12, 14][stage]
    for dy in (0, 5):
        d.ellipse([16 - span - 2, 8 + dy, 14, 12 + dy], fill=wingc); d.ellipse([18, 8 + dy, 16 + span + 2, 12 + dy], fill=wingc)
    if stage == 2:
        bolt(d, 3, 4, 0.6); bolt(d, 26, 4, 0.6)
    d.rectangle([15, 14, 17, 30], fill=body)
    d.ellipse([10, 2, 22, 13], fill=body)
    d.ellipse([10, 3, 15, 9], fill=(120, 230, 150, 255)); d.ellipse([17, 3, 22, 9], fill=(120, 230, 150, 255))
    d.point((12, 5), fill=WHITE); d.point((19, 5), fill=WHITE)
    mouth(d, 16, 11)
    if stage >= 1:
        crown(d, 16, -1) if stage == 2 else None
    return outline(img)


def windflower():
    img, d = canvas()
    d.line([(16, 16), (15, 30)], fill=(90, 170, 80, 255), width=2)
    d.ellipse([7, 24, 14, 28], fill=(110, 190, 90, 255))
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        cx, cy = 16 + math.cos(a) * 8, 10 + math.sin(a) * 7
        d.ellipse([cx - 5, cy - 4, cx + 5, cy + 4], fill=(200, 230, 255, 255))
    d.ellipse([11, 5, 21, 15], fill=(255, 245, 200, 255))
    d.arc([22, 18, 30, 26], 180, 400, fill=WA)
    face(d, 16, 9, 3)
    return outline(img)


def whitecrane():
    img, d = canvas()
    d.polygon([(4, 14), (14, 16), (12, 24), (2, 20)], fill=(240, 245, 250, 255))
    d.polygon([(2, 20), (12, 24), (6, 26)], fill=(40, 40, 50, 255))
    d.ellipse([8, 14, 26, 28], fill=WHITE)
    d.line([(22, 16), (22, 6)], fill=WHITE, width=3)
    d.ellipse([19, 2, 27, 9], fill=WHITE); d.ellipse([21, 1, 24, 3], fill=(230, 50, 60, 255))
    d.polygon([(26, 5), (31, 6), (26, 7)], fill=(255, 190, 70, 255))
    eyes(d, 23, 4, 2)
    d.line([(14, 28), (14, 31)], fill=(40, 40, 50, 255)); d.line([(19, 28), (19, 31)], fill=(40, 40, 50, 255))
    return outline(img)


def galeblade():
    img, d = canvas()
    ghost = (225, 240, 255, 255)
    d.polygon([(9, 28), (8, 14), (24, 14), (23, 28), (20, 25), (16, 29), (12, 25)], fill=ghost)
    d.ellipse([8, 4, 24, 20], fill=ghost)
    d.polygon([(8, 9), (5, 5), (11, 6)], fill=ghost)
    d.line([(26, 2), (20, 24)], fill=(170, 220, 255, 255), width=3); d.line([(26, 2), (21, 20)], fill=WHITE)
    d.rectangle([18, 20, 24, 22], fill=GOLD)
    d.arc([2, 10, 12, 24], 120, 260, fill=WA)
    face(d, 15, 11, 3, brows=True)
    return outline(img)


def pegasus():
    img, d = canvas()
    body = (250, 250, 255, 255)
    for (x, y, r) in ((5, 14, 5), (27, 14, 5), (4, 20, 4), (28, 20, 4)):
        d.ellipse([x - r, y - r, x + r, y + r], fill=(215, 235, 255, 255))
    d.ellipse([6, 14, 24, 27], fill=body)
    for x in (9, 13, 18, 22):
        d.rectangle([x, 25, x + 1, 30], fill=body)
    d.ellipse([16, 4, 28, 15], fill=body)
    d.polygon([(17, 6), (14, 2), (18, 4)], fill=body)
    d.polygon([(19, 3), (21, 0), (22, 4)], fill=GOLD)
    d.line([(15, 6), (13, 14)], fill=(180, 210, 255, 255), width=2)
    eyes(d, 23, 9, 2); blush(d, 23, 12, 3)
    return outline(img)


SPRITES = {
    "thundereagle": thundereagle, "typhoonmouse": typhoonmouse,
    "cloudegg": lambda: cloud(0), "thundercloud": lambda: cloud(1), "stormdjinn": lambda: cloud(2),
    "fluffball": lambda: fluff(0), "cloudfluff": lambda: fluff(1), "skyfluff": lambda: fluff(2),
    "batling": lambda: bat(0), "nightbat": lambda: bat(1), "shadowbat": lambda: bat(2),
    "dragonfly": lambda: dragonfly(0), "kingdragonfly": lambda: dragonfly(1), "stormdragonfly": lambda: dragonfly(2),
    "windflower": windflower, "whitecrane": whitecrane, "galeblade": galeblade, "cloudpegasus": pegasus,
}

if __name__ == "__main__":
    root = sys.argv[1]
    for sid, fn in SPRITES.items():
        fn().save(f"{root}/assets/sprites/spirits/{sid}.png")
    print(len(SPRITES), "wind sprites")
