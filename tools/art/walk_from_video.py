"""걷기 원본 영상에서 이음매 없는 8프레임 이동 시트를 뽑는다.

    python3 tools/art/walk_from_video.py            # 전부
    python3 tools/art/walk_from_video.py soulking   # 하나만

원본은 art/walk_sources/<정령>.mp4 (24fps, 단색에 가까운 배경).
start 프레임과 start+period 프레임이 같은 자세인 구간을 골라 8등분하므로
마지막 칸 다음에 첫 칸이 와도 다른 칸 사이와 같은 폭으로 움직인다.
필요: numpy, scipy, Pillow, opencv-python-headless
"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
CELL = 112

# scale: 원본→칸 배율, floor: 칸 안에서 발(부유 정령은 가장 낮은 지점)의 y
# low/high: 배경색과의 거리로 투명·불투명을 가르는 값
# pick: 원본이 뚝뚝 끊기는 영상일 때 번지지 않은 프레임만 직접 고른 목록
# gap: 몸에 둘러싸인 틈을 배경으로 볼 거리(0이면 틈이 없는 몸이라 모두 채운다)
SPIRITS = {
    "abysswhale": dict(start=25, period=37, scale=0.19, floor=107, low=10, high=34, gap=0),
    "oceanwhale": dict(start=37, period=41, scale=0.1925, floor=108, low=10, high=34, gap=16),
    "lightdragon": dict(start=33, period=40, scale=0.16, floor=106, low=17, high=38, gap=22),
    "frogknight": dict(pick=[36, 38, 40, 43, 47, 50, 52, 55], start=36, period=20, scale=0.3225, floor=103, low=17, high=38, gap=22),
    "venomjelly": dict(start=43, period=48, scale=0.2675, floor=105, low=10, high=34, gap=16),
    "soulking": dict(start=34, period=32, scale=0.155, floor=104, low=10, high=34, gap=16),
    "heavenfox": dict(start=24, period=22, scale=0.16, floor=104, low=10, high=34, gap=16),
    "ashfox": dict(start=31, period=28, scale=0.2175, floor=105, low=10, high=34, gap=16),
    "wispimp": dict(start=39, period=21, scale=0.16, floor=105, low=10, high=34, gap=16),
    "torchimp": dict(start=44, period=18, scale=0.162, floor=105, low=10, high=34, gap=16),
    "crimsonfox": dict(start=38, period=28, scale=0.1441, floor=105, low=10, high=34, gap=16),
    "jellyking": dict(start=1, period=81, scale=0.2994, floor=105, low=10, high=34, gap=16),
}


def read(path):
    video, frames = cv2.VideoCapture(str(path)), []
    while True:
        ok, frame = video.read()
        if not ok:
            return frames
        frames.append(frame[..., ::-1].astype(np.float32))


def background(img):
    """가장자리에서 2차 곡면으로 배경색을 추정하고, 배경으로 판정된 곳까지 넓혀 다시 맞춘다."""
    h, w = img.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = x / w - 0.5, y / h - 0.5
    basis = np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)
    pick = np.zeros((h, w), bool)
    e = h // 12
    pick[:e], pick[-e:], pick[:, :e], pick[:, -e:] = True, True, True, True
    for _ in range(3):
        coef = np.linalg.lstsq(basis[pick][::7], img[pick][::7], rcond=None)[0]
        bg = basis @ coef
        pick = np.linalg.norm(img - bg, axis=-1) < 9
    return bg


def key(img, opt):
    bg = background(img)
    dist = nd.gaussian_filter(np.linalg.norm(img - bg, axis=-1), 0.6)
    alpha = np.clip((dist - opt["low"]) / (opt["high"] - opt["low"]), 0, 1)
    alpha[:6], alpha[-6:], alpha[:, :6], alpha[:, -6:] = 0, 0, 0, 0  # 영상 테두리 줄
    solid = nd.binary_closing(alpha > 0.5, iterations=opt.get("close", 2))
    # 바깥과 이어지지 않은 옅은 곳 = 몸 안쪽. 배경색 그대로인 틈만 남기고 채운다.
    labels, count = nd.label(~solid)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    keep = np.zeros(count + 1, bool)
    keep[border] = True
    if opt["gap"] and count:
        idx = np.arange(1, count + 1)
        size, mid = nd.sum(solid == 0, labels, idx), nd.median(dist, labels, idx)
        keep[1:] |= (size > 12) & (mid < opt["gap"])
    outside = keep[labels] & ~solid
    inner = nd.distance_transform_edt(~outside)
    alpha = np.where(outside | (inner < 2.5), alpha, 1.0)
    # 떨어져 나온 잡티 제거
    labels, count = nd.label(alpha > 0.1)
    if count > 1:
        size = nd.sum(alpha > 0.1, labels, np.arange(1, count + 1))
        small = np.concatenate([[False], size < opt.get("speck", 60)])
        alpha[small[labels]] = 0
    a = alpha[..., None]
    rgb = np.where(a > 0.02, (img - (1 - a) * bg) / np.maximum(a, 0.02), 0)
    return np.dstack([np.clip(rgb, 0, 255), alpha * 255])


def center(rgba):
    """머리·몸통(위쪽 65%)의 무게중심 x와 맨 아래 y."""
    mask = rgba[..., 3] > 128
    ys = np.nonzero(mask.any(1))[0]
    top, bottom = ys[0], ys[-1]
    return np.nonzero(mask[top:top + int((bottom - top) * 0.65)])[1].mean(), bottom


def build(name):
    opt = SPIRITS[name]
    frames = read(ROOT / "art/walk_sources" / f"{name}.mp4")
    start, period = opt["start"], opt["period"]
    pick = opt.get("pick") or [start + round(period * i / 8) for i in range(8)]
    keyed = [key(frames[i], opt) for i in pick]
    first = center(keyed[0])[0]
    last = center(key(frames[min(start + period, len(frames) - 1)], opt))[0]
    drift = [(last - first) * (i - start) / period for i in pick]  # 화면 안에서 앞으로 흐른 만큼만 되돌린다
    left = min(np.nonzero(k[..., 3].max(0) > 60)[0][0] - d for k, d in zip(keyed, drift))
    right = max(np.nonzero(k[..., 3].max(0) > 60)[0][-1] - d for k, d in zip(keyed, drift))
    floor = max(center(k)[1] for k in keyed)
    scale = min(opt["scale"], (CELL - 2) / (right - left))
    sheet = np.zeros((CELL, CELL * 8, 4), np.uint8)
    for i, (k, d) in enumerate(zip(keyed, drift)):
        pre = k.copy()
        pre[..., :3] *= pre[..., 3:] / 255
        # 4배로 놓은 뒤 줄여 칸 사이 미세한 떨림을 막는다
        m = np.float32([[scale * 4, 0, CELL * 2 - (left + right) / 2 * scale * 4 - d * scale * 4],
                        [0, scale * 4, (opt["floor"] + 1) * 4 - floor * scale * 4]])
        big = cv2.warpAffine(pre, m, (CELL * 4, CELL * 4), flags=cv2.INTER_AREA if scale * 4 < 1 else cv2.INTER_CUBIC)
        small = np.clip(cv2.resize(big, (CELL, CELL), interpolation=cv2.INTER_AREA), 0, 255)
        a = small[..., 3:]
        rgb = np.where(a > 1, small[..., :3] * 255 / np.maximum(a, 1), 0)
        a = np.where(a < 6, 0, a)
        sheet[:, i * CELL:(i + 1) * CELL] = np.clip(np.dstack([rgb, a]), 0, 255).round()
    out = ROOT / f"assets/spirit_previews/{name}/walk.webp"
    Image.fromarray(sheet).save(out, quality=94, method=6)
    print(name, "scale", round(scale, 4))


if __name__ == "__main__":
    for spirit in sys.argv[1:] or SPIRITS:
        build(spirit)
