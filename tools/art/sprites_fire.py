"""불 속성 새 정령 도트 (B단계). sprites.py의 도구를 씀. 사용: python3 tools/art/sprites_fire.py <루트>"""
import sys, os
sys.argv = sys.argv[:2] if len(sys.argv) > 1 else [sys.argv[0], "."]
sys.path.insert(0, os.path.dirname(__file__))
from sprites import canvas, outline, eyes, mouth, blush, face, crown, PAL, EYE, WHITE, GOLD, GOLD_L, BLUSH
p = PAL["fire"]
FL, FL2 = p["acc"], p["acc2"]


def flame(d, cx, top, h=8, w=4):
    d.polygon([(cx, top), (cx + w, top + h * 0.6), (cx + w - 1, top + h), (cx - w + 1, top + h), (cx - w, top + h * 0.6)], fill=FL)
    d.polygon([(cx, top + 3), (cx + w - 2, top + h * 0.7), (cx + w - 3, top + h), (cx - w + 3, top + h), (cx - w + 2, top + h * 0.7)], fill=FL2)


def sunbean():
    img, d = canvas()
    for i in range(12):  # 햇살
        import math
        a = i * math.pi / 6
        d.line([(16 + math.cos(a) * 11, 17 + math.sin(a) * 11), (16 + math.cos(a) * 15, 17 + math.sin(a) * 15)], fill=FL, width=2)
    d.ellipse([5, 6, 27, 28], fill=(255, 160, 50, 255)); d.ellipse([8, 8, 18, 16], fill=(255, 210, 110, 255))
    d.ellipse([6, 21, 26, 28], fill=(225, 110, 40, 255))
    crown(d, 16, 2)
    face(d, 16, 16, 4, brows=True)
    return outline(img)


def heavenfox():
    img, d = canvas()
    fur = (250, 245, 235, 255)
    for k, (x0, y0) in enumerate(((19, 4), (22, 9), (23, 15), (20, 20), (17, 23))):
        d.polygon([(x0, y0 + 5), (x0 + 6, y0), (x0 + 10, y0 + 2), (x0 + 5, y0 + 8)], fill=FL if k % 2 else (255, 120, 80, 255))
    d.polygon([(6, 5), (11, 12), (5, 13)], fill=fur); d.polygon([(22, 5), (23, 13), (17, 12)], fill=fur)
    d.polygon([(6, 5), (8, 8), (6, 9)], fill=(255, 110, 90, 255)); d.polygon([(22, 5), (22, 9), (20, 8)], fill=(255, 110, 90, 255))
    d.ellipse([5, 10, 23, 28], fill=fur); d.ellipse([9, 18, 19, 27], fill=(255, 235, 215, 255))
    d.line([(8, 13), (10, 15)], fill=(230, 60, 60, 255)); d.line([(20, 13), (18, 15)], fill=(230, 60, 60, 255))
    d.point((14, 11), fill=GOLD); d.point((14, 10), fill=GOLD)
    d.point((14, 20), fill=EYE)
    eyes(d, 14, 16, 4, brows=True); blush(d, 14, 19, 6)
    return outline(img)


def newt(stage):
    img, d = canvas()
    body = [(70, 60, 60, 255), (200, 70, 40, 255), (150, 40, 40, 255)][stage]
    belly = [(255, 140, 70, 255), (255, 180, 80, 255), (255, 200, 90, 255)][stage]
    if stage == 0:  # 숯도롱이: 작은 도롱뇽, 등에 불씨 점
        d.polygon([(22, 22), (31, 20), (29, 24), (23, 26)], fill=body)
        d.ellipse([5, 13, 25, 27], fill=body); d.ellipse([8, 20, 22, 27], fill=belly)
        for x in (9, 14, 19):
            d.point((x, 15), fill=FL)
        face(d, 14, 18, 4)
    elif stage == 1:  # 용암뇽: 등 지느러미 + 용암 줄
        d.polygon([(22, 20), (31, 15), (30, 22), (24, 26)], fill=body)
        for x in (8, 13, 18):
            d.polygon([(x, 12), (x + 2, 6), (x + 4, 12)], fill=FL)
        d.ellipse([4, 11, 26, 28], fill=body); d.ellipse([7, 19, 23, 28], fill=belly)
        d.line([(6, 16), (24, 16)], fill=FL)
        face(d, 14, 18, 4, brows=True)
    else:  # 화산룡: 등에 작은 화산, 날개
        d.polygon([(0, 12), (7, 14), (6, 21), (1, 18)], fill=(120, 30, 30, 255)); d.polygon([(31, 12), (25, 14), (26, 21), (30, 18)], fill=(120, 30, 30, 255))
        d.ellipse([4, 9, 28, 29], fill=body); d.ellipse([8, 18, 24, 29], fill=belly)
        d.polygon([(12, 10), (16, 2), (20, 10)], fill=(90, 70, 70, 255)); flame(d, 16, 0, 5, 3)
        d.polygon([(7, 10), (9, 6), (11, 10)], fill=GOLD); d.polygon([(21, 10), (23, 6), (25, 10)], fill=GOLD)
        face(d, 16, 16, 4, brows=True)
    return outline(img)


def imp(stage):
    img, d = canvas()
    if stage == 0:  # 횃불깨비: 뿔 하나, 횃불
        d.line([(24, 12), (24, 27)], fill=(140, 90, 50, 255), width=2); flame(d, 24, 4, 8, 3)
        d.ellipse([5, 12, 21, 28], fill=(240, 120, 90, 255)); d.polygon([(12, 13), (13, 6), (15, 13)], fill=(255, 230, 190, 255))
        face(d, 13, 18, 3)
    elif stage == 1:  # 귀화깨비: 몸이 푸른 불꽃
        blue, blue2 = (90, 140, 255, 255), (180, 210, 255, 255)
        d.polygon([(8, 26), (6, 12), (11, 4), (16, 9), (21, 3), (26, 12), (24, 26)], fill=blue)
        d.polygon([(11, 25), (10, 14), (16, 11), (22, 14), (21, 25)], fill=blue2)
        face(d, 16, 17, 4)
        d.polygon([(10, 26), (13, 30), (16, 26), (19, 30), (22, 26)], fill=blue)
    else:  # 혼불왕: 왕관 + 망토 + 혼불 셋
        blue = (80, 120, 240, 255)
        for (x, y) in ((3, 8), (27, 8), (15, 1)):
            d.ellipse([x - 2, y - 2, x + 3, y + 3], fill=(150, 200, 255, 255))
        d.polygon([(6, 28), (9, 14), (23, 14), (26, 28)], fill=(70, 40, 120, 255))
        d.ellipse([8, 8, 24, 24], fill=blue); d.ellipse([11, 11, 21, 21], fill=(190, 220, 255, 255))
        crown(d, 16, 4)
        face(d, 16, 15, 3, brows=True)
    return outline(img)


def moth(stage):
    img, d = canvas()
    wing = [(255, 230, 120, 255), (255, 140, 60, 255), (230, 70, 50, 255)][stage]
    wing2 = [(255, 250, 200, 255), (255, 210, 90, 255), (255, 190, 70, 255)][stage]
    span = [7, 10, 13][stage]
    d.ellipse([16 - span - 4, 8, 16 - 2, 20], fill=wing); d.ellipse([16 + 2, 8, 16 + span + 4, 20], fill=wing)
    if stage > 0:
        d.ellipse([16 - span - 1, 16, 15, 26], fill=wing2); d.ellipse([17, 16, 16 + span + 1, 26], fill=wing2)
    d.ellipse([16 - span, 11, 16 - span + 4, 15], fill=wing2); d.ellipse([16 + span - 4, 11, 16 + span, 15], fill=wing2)
    d.ellipse([11, 10, 21, 26], fill=(110, 70, 60, 255) if stage else (255, 240, 170, 255))
    d.ellipse([13, 22, 19, 28], fill=(255, 240, 120, 255))  # 빛나는 꼬리
    d.line([(14, 10), (11, 4)], fill=EYE); d.line([(18, 10), (21, 4)], fill=EYE)
    d.point((11, 4), fill=FL); d.point((21, 4), fill=FL)
    eyes(d, 16, 14, 3, brows=stage == 2); blush(d, 16, 17, 4)
    if stage == 2:
        crown(d, 16, 4)
    return outline(img)


def mage(stage):
    img, d = canvas()
    skin = (255, 222, 196, 255)
    if stage == 0:  # 성냥꼬마: 머리가 성냥 불꽃
        d.rectangle([11, 17, 21, 28], fill=(200, 160, 110, 255))
        d.ellipse([9, 8, 23, 21], fill=(230, 80, 60, 255)); flame(d, 16, 0, 9, 4)
        face(d, 16, 13, 3)
    else:
        robe = (180, 50, 60, 255) if stage == 1 else (90, 30, 110, 255)
        hat = (60, 40, 90, 255) if stage == 1 else (40, 20, 60, 255)
        d.polygon([(7, 29), (10, 15), (22, 15), (25, 29)], fill=robe)
        d.line([(25, 10), (27, 29)], fill=(140, 90, 50, 255), width=2)
        flame(d, 25, 2, 8, 3)
        d.ellipse([10, 9, 22, 21], fill=skin)
        d.polygon([(7, 11), (16, 0), (25, 11)], fill=hat); d.rectangle([6, 10, 26, 12], fill=hat)
        d.point((16, 4), fill=GOLD)
        if stage == 2:
            d.rectangle([6, 10, 26, 11], fill=GOLD); d.polygon([(8, 29), (4, 24), (10, 20)], fill=(255, 120, 40, 255))
        eyes(d, 16, 14, 3, brows=stage == 2); mouth(d, 16, 19)
    return outline(img)


def lanternfairy():
    img, d = canvas()
    d.ellipse([6, 3, 26, 14], fill=(255, 120, 150, 255)); d.rectangle([6, 9, 26, 12], fill=(255, 120, 150, 255))
    d.ellipse([9, 4, 15, 8], fill=(255, 190, 210, 255)); d.point((16, 2), fill=(90, 160, 70, 255))
    for x in (8, 13, 18, 23):
        d.ellipse([x, 11, x + 3, 14], fill=(255, 230, 140, 255))
    d.ellipse([10, 10, 22, 22], fill=(255, 228, 205, 255))
    d.polygon([(10, 28), (12, 20), (20, 20), (22, 28)], fill=(255, 150, 170, 255))
    d.ellipse([3, 15, 8, 20], fill=(255, 245, 190, 255)); d.ellipse([24, 15, 29, 20], fill=(255, 245, 190, 255))
    face(d, 16, 14, 3)
    return outline(img)


def emberbear():
    img, d = canvas()
    fur = (170, 70, 40, 255)
    d.ellipse([4, 4, 11, 11], fill=fur); d.ellipse([21, 4, 28, 11], fill=fur)
    d.ellipse([6, 6, 9, 9], fill=FL); d.ellipse([23, 6, 26, 9], fill=FL)
    d.ellipse([4, 7, 28, 30], fill=fur); d.ellipse([10, 16, 22, 26], fill=(240, 180, 120, 255))
    flame(d, 16, 1, 7, 4)
    d.ellipse([14, 18, 18, 21], fill=EYE)
    eyes(d, 16, 13, 5, brows=True); blush(d, 16, 16, 7)
    return outline(img)


def firesnake():
    img, d = canvas()
    body = (200, 40, 50, 255)
    d.ellipse([3, 18, 29, 30], fill=body); d.ellipse([7, 20, 25, 28], fill=(230, 80, 60, 255))
    d.ellipse([9, 12, 25, 24], fill=body)
    d.ellipse([10, 4, 24, 16], fill=body); d.ellipse([12, 9, 22, 15], fill=(255, 200, 120, 255))
    for x in (6, 11, 16, 21, 26):
        d.point((x, 22), fill=GOLD)
    d.polygon([(10, 5), (8, 0), (13, 4)], fill=FL); d.polygon([(24, 5), (26, 0), (21, 4)], fill=FL)
    d.line([(17, 15), (17, 18)], fill=(255, 90, 120, 255)); d.point((16, 18), fill=(255, 90, 120, 255)); d.point((18, 18), fill=(255, 90, 120, 255))
    eyes(d, 17, 8, 3, brows=True)
    return outline(img)


def goldlion():
    img, d = canvas()
    mane, fur = (255, 180, 40, 255), (245, 210, 120, 255)
    d.ellipse([2, 3, 30, 29], fill=mane)
    for i in range(10):
        import math
        a = i * math.pi / 5
        d.polygon([(16 + math.cos(a) * 12, 16 + math.sin(a) * 12), (16 + math.cos(a + 0.3) * 16, 16 + math.sin(a + 0.3) * 16), (16 + math.cos(a + 0.6) * 12, 16 + math.sin(a + 0.6) * 12)], fill=FL)
    d.ellipse([8, 8, 24, 26], fill=fur); d.ellipse([12, 17, 20, 25], fill=(255, 240, 210, 255))
    d.ellipse([15, 18, 17, 19], fill=EYE)
    eyes(d, 16, 14, 4, brows=True); blush(d, 16, 17, 6)
    d.point((16, 6), fill=GOLD_L)
    return outline(img)


SPRITES = {
    "sunbean": sunbean, "heavenfox": heavenfox,
    "cindernewt": lambda: newt(0), "lavanewt": lambda: newt(1), "volcadrake": lambda: newt(2),
    "torchimp": lambda: imp(0), "wispimp": lambda: imp(1), "soulking": lambda: imp(2),
    "glowfairy": lambda: moth(0), "flamemoth": lambda: moth(1), "skyfiremoth": lambda: moth(2),
    "matchkid": lambda: mage(0), "flamemage": lambda: mage(1), "infernomage": lambda: mage(2),
    "lanternfairy": lanternfairy, "emberbear": emberbear, "firesnake": firesnake, "goldlion": goldlion,
}

if __name__ == "__main__":
    root = sys.argv[1]
    for sid, fn in SPRITES.items():
        fn().save(f"{root}/assets/sprites/spirits/{sid}.png")
    print(len(SPRITES), "fire sprites")
