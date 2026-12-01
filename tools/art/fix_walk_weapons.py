"""걷기 원본 띠에서 무기가 빠진 프레임에 옆 프레임의 무기를 옮겨 붙인다 → art/concepts/walk/<속성>_fixed.png
 - 옮길 무기: 옆 프레임의 무기 영역(zone)에서 무기 색 픽셀만 (삼지창 = 밝은 청회색·금테 / 낫 = 은빛 날·갈색 자루·금테·잎) + 그 둘레 검은 외곽선
 - 손잡이 위치(grip)를 빈손 위치로 맞춰 평행 이동, 원래 그림이 비어 있는(흰) 곳에만 칠함 → 주먹이 무기 위에 남아 손에 쥔 것처럼 보임
사용: python3 tools/art/fix_walk_weapons.py"""
import numpy as np
from PIL import Image

# 속성: (원본, [ (받는 프레임 원점 x, 빈손 위치), (주는 프레임 원점 x, 손잡이 위치), 무기 모양 ])
#  무기 모양 = 주는 프레임 기준 사각형 ("rect", x0, y0, x1, y1) 과 자루 띠 ("line", x0, y0, x1, y1, 반폭) — 이 안의 그림을 통째로 옮김
FIXES = {
    "water": ("art/concepts/walk/water_src.jpg", [((507, (90, 79)), (606, (123, 62)),
        [("rect", 116, 2, 153, 44), ("line", 127, 40, 122, 64, 4), ("line", 122, 64, 108, 92, 3)])]),
    "grass": ("art/concepts/walk/grass_src.jpg", [((127, (91, 80)), (0, (94, 77)),
        [("rect", 92, 26, 127, 66), ("line", 104, 60, 92, 82, 6)])]),
}


def shape_mask(h: int, w: int, shapes: list) -> np.ndarray:
    m = np.zeros((h, w), bool)
    yy, xx = np.mgrid[0:h, 0:w]
    for sh in shapes:
        if sh[0] == "rect":
            _, x0, y0, x1, y1 = sh
            m[y0:y1, x0:x1] = True
        else:
            _, x0, y0, x1, y1, hw = sh
            p0, p1 = np.array([x0, y0], float), np.array([x1, y1], float)
            d = p1 - p0
            t = np.clip(((xx - x0) * d[0] + (yy - y0) * d[1]) / max(1e-6, d @ d), 0, 1)
            dist = np.hypot(xx - (x0 + t * d[0]), yy - (y0 + t * d[1]))
            m |= dist <= hw
    return m


for el, (src, fixes) in FIXES.items():
    im = np.asarray(Image.open(src).convert("RGB")).copy()
    H, W, _ = im.shape
    for (tx0, tgrip), (dx0, dgrip), shapes in fixes:
        m = shape_mask(H, W - dx0, shapes)
        sx = (tx0 + tgrip[0]) - (dx0 + dgrip[0])
        sy = tgrip[1] - dgrip[1]
        ys, xs = np.nonzero(m)
        src_px = im.copy()
        for y, x in zip(ys, xs):
            gx0 = dx0 + x
            if gx0 >= W:
                continue
            px = src_px[y, gx0]
            if px.min() > 215:
                continue                     # 주는 쪽 배경은 옮기지 않음
            gy, gx = y + sy, gx0 + sx
            if 0 <= gy < H and 0 <= gx < W and src_px[gy, gx].min() > 215:   # 받는 쪽 비어 있는 곳에만 → 손이 위에 남음
                im[gy, gx] = px
    out = src.replace("_src.jpg", "_fixed.png")
    Image.fromarray(im.astype(np.uint8)).save(out)
    print("saved", out)
