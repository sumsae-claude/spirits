"""동반자 도트 (32x32): 여울(풀, 약초꾼 소녀: 잎 모자·땋은 머리·약초 바구니), 하늘(바람, 사냥꾼 소년: 머리띠·활)
사용: python3 tools/art/companions.py <프로젝트 루트>"""
import sys, os
from PIL import Image, ImageDraw
ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
N = 32
OL = (40, 30, 45, 255)
SKIN = (255, 220, 190, 255)
EYE = (35, 25, 40, 255)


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


def face(d, cx, cy):
    d.rectangle([cx - 4, cy, cx - 3, cy + 2], fill=EYE); d.point((cx - 4, cy), fill=(255, 255, 255, 255))
    d.rectangle([cx + 3, cy, cx + 4, cy + 2], fill=EYE); d.point((cx + 3, cy), fill=(255, 255, 255, 255))
    d.line([(cx - 1, cy + 4), (cx, cy + 4)], fill=EYE)
    d.rectangle([cx - 7, cy + 3, cx - 6, cy + 3], fill=(255, 150, 160, 255))
    d.rectangle([cx + 6, cy + 3, cx + 7, cy + 3], fill=(255, 150, 160, 255))


def yeoul():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    hair = (120, 70, 40, 255)
    d.rectangle([9, 20, 22, 29], fill=(230, 210, 150, 255))          # 앞치마 옷
    d.rectangle([9, 20, 22, 22], fill=(110, 170, 80, 255))           # 초록 저고리
    d.rectangle([10, 29, 13, 30], fill=(110, 80, 50, 255)); d.rectangle([18, 29, 21, 30], fill=(110, 80, 50, 255))
    d.ellipse([8, 6, 23, 20], fill=hair)                             # 머리
    d.rectangle([10, 11, 21, 19], fill=SKIN)                         # 얼굴
    d.rectangle([10, 10, 21, 12], fill=hair)                         # 앞머리
    face(d, 16, 14)
    d.rectangle([22, 14, 24, 25], fill=hair); d.point((23, 26), fill=(230, 80, 90, 255))  # 땋은 머리 + 끈
    d.polygon([(6, 9), (16, 2), (26, 9), (16, 8)], fill=(90, 170, 70, 255))  # 잎 모자
    d.line([(16, 2), (16, 0)], fill=(70, 130, 50, 255))
    d.rectangle([3, 21, 8, 26], fill=(170, 120, 70, 255)); d.point((4, 20), fill=(120, 200, 90, 255)); d.point((6, 19), fill=(120, 200, 90, 255))  # 바구니
    return outline(img)


def haneul():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    hair = (60, 70, 90, 255)
    d.rectangle([9, 20, 22, 28], fill=(130, 200, 220, 255))          # 하늘색 옷
    d.line([(9, 21), (22, 27)], fill=(120, 80, 50, 255), width=1)    # 화살통 끈
    d.rectangle([10, 28, 13, 30], fill=(80, 60, 50, 255)); d.rectangle([18, 28, 21, 30], fill=(80, 60, 50, 255))
    d.ellipse([8, 5, 23, 20], fill=hair)
    d.polygon([(8, 9), (12, 3), (14, 8)], fill=hair); d.polygon([(18, 4), (23, 8), (19, 8)], fill=hair)  # 삐죽 머리
    d.rectangle([10, 11, 21, 19], fill=SKIN)
    d.rectangle([9, 9, 22, 10], fill=(230, 245, 250, 255))           # 흰 머리띠
    d.line([(22, 10), (26, 13)], fill=(230, 245, 250, 255))
    face(d, 16, 14)
    d.arc([22, 10, 30, 30], 270, 90, fill=(150, 100, 60, 255), width=2)  # 활
    d.line([(26, 10), (26, 30)], fill=(230, 230, 230, 255))
    return outline(img)


out = os.path.join(ROOT, "assets", "sprites", "spirits")
yeoul().save(os.path.join(out, "companion_grass.png"))
haneul().save(os.path.join(out, "companion_wind.png"))
print("ok")
