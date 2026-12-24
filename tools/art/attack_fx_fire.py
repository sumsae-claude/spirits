"""불 정령 공격 12종의 비행·폭발 층(_vfx.webp)을 만들고 시전 시트에서 끊긴 불꽃을 지운다.

    python3 tools/art/attack_fx_fire.py                     # 전부
    python3 tools/art/attack_fx_fire.py soulking/soul_blaze

원본 영상은 화면이 좁아 불꽃이 가장자리에서 잘리거나 상대(328px 앞)에 닿지 못했다.
시전자 그림은 art/attack_sources/cast/ 의 원래 시트를 그대로 쓰고, 몸을 떠난 불꽃만 지운 뒤
같은 화풍으로 만들어 둔 "불꽃 비행 → 폭발" 영상(burst_*.mp4)으로 이어 준다.
좌표는 모두 시전자 기준 게임 픽셀이며 오른쪽이 상대 방향이다.
필요: numpy, scipy, Pillow, opencv-python-headless
"""
import fcntl
import functools
import json
import math
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art/attack_sources"
DATA = ROOT / "data/spirit_previews.json"
X0, X1, Y0, Y1 = 0, 494, -121, 87  # 전투창에서 시전자 앞으로 보이는 범위
RATE = 2  # 시전 한 칸에 이펙트 두 칸
FRAMES = 40


def smooth(low, high, v):
    t = np.clip((v - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


@functools.lru_cache(None)
def video(name):
    cap, frames = cv2.VideoCapture(str(SRC / f"{name}.mp4")), []
    while True:
        ok, frame = cap.read()
        if not ok:
            return frames
        frames.append(frame[..., ::-1])


@functools.lru_cache(512)
def burst_frame(name, index, tint=None):
    """검은 배경 영상 한 장 → 색에 불투명도를 곱한 RGBA. 가장자리는 둥글게 풀어 사각 절단을 막는다."""
    img = video(name)[index].astype(np.float32)
    img = np.clip((img - 10) * 1.06, 0, 255)
    if tint == "blue":  # 청록 귀화 → 혼불왕의 파란 불
        r, g, b = img[..., 0], img[..., 1], img[..., 2]
        img = np.dstack([r * 0.8, g * 0.42 + b * 0.36, np.maximum(b, g) * 1.12]).clip(0, 255)
    h, w = img.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5) * 2
    alpha = img.max(-1) / 255
    keep = 1 - smooth(0.86, 1.0, r)
    return np.dstack([img, np.clip(alpha * 1.25, 0, 1) * 255]) * keep[..., None]


@functools.lru_cache(256)
def sprite(name, index, box, hide=None):
    """파란 배경 영상의 한 조각을 오려 낸다. 빛무리는 회색이 아니라 자기 색의 옅은 빛으로 남는다."""
    x0, y0, x1, y1 = box
    full = video(name)[index].astype(np.float32)
    edge = np.concatenate([full[:40].reshape(-1, 3), full[-40:].reshape(-1, 3)])
    bg = np.median(edge, 0)
    img = full[y0:y1, x0:x1]
    diff = img - bg
    need = np.where(diff > 0, diff / (255 - bg), -diff / bg).max(-1)
    alpha = np.clip((need - 0.06) * 1.25, 0, 1)
    core = nd.gaussian_filter((np.linalg.norm(diff, axis=-1) > 85).astype(np.float32), 1.2)
    alpha = np.maximum(alpha, smooth(0.35, 0.9, nd.grey_closing(core, 7)))
    rgb = np.clip((img - (1 - alpha[..., None]) * bg) / np.maximum(alpha[..., None], 0.03), 0, 255)
    if hide:  # 조각 안에 함께 들어온 칼끝 같은 것
        a0, b0, a1, b1 = hide
        alpha[max(0, b0 - y0):max(0, b1 - y0), max(0, a0 - x0):max(0, a1 - x0)] = 0
    return np.dstack([rgb * alpha[..., None], alpha * 255])


def feather(img, left=0, right=0, top=0, bottom=0):
    h, w = img.shape[:2]
    x, y = np.arange(w), np.arange(h)[:, None]
    m = np.ones((h, w), np.float32)
    for size, value in ((left, x), (right, w - 1 - x), (top, y), (bottom, h - 1 - y)):
        if size:
            m = m * smooth(0, size, value)
    return img * m[..., None]


def put(canvas, img, at, width, angle=0.0, opacity=1.0, pivot=(0.5, 0.5), height=None):
    """img를 게임 폭 width로 놓는다. at에 pivot(그림 안 비율)이 온다."""
    if opacity <= 0.01 or width < 2:
        return
    h, w = img.shape[:2]
    s = width / w
    sy = height / h if height else s
    # 많이 줄일 때 톱니가 생기지 않게 먼저 면적 평균으로 줄인다
    f = min(1.0, max(s, sy) * 2)
    if f < 1:
        img = cv2.resize(img, (max(2, round(w * f)), max(2, round(h * f))), interpolation=cv2.INTER_AREA)
        s, sy = width / img.shape[1], sy * h / img.shape[0]
        h, w = img.shape[:2]
    c, n = math.cos(angle), math.sin(angle)
    m = np.float32([[s * c, -sy * n, 0], [s * n, sy * c, 0]])
    p = m[:, :2] @ np.float32([pivot[0] * w, pivot[1] * h])
    m[:, 2] = np.float32([at[0] - X0, at[1] - Y0]) - p
    layer = np.clip(cv2.warpAffine(img, m, (X1 - X0, Y1 - Y0), flags=cv2.INTER_LINEAR), 0, 255) * opacity
    canvas[:] = layer + canvas * (1 - layer[..., 3:] / 255)


# ── 조립 부품 (t는 시전 칸 단위 시각) ─────────────────────────────────────────
def fly(canvas, t, clip, start, end, t0, t1, width, arc=0.0, tint=None, ease=1.15):
    """불꽃이 start에서 end로 날아간다. 꼬리가 진행 방향 뒤로 눕는다."""
    if not t0 <= t < t1:
        return
    q = ((t - t0) / (t1 - t0)) ** ease
    point = lambda v: (start[0] + (end[0] - start[0]) * v, start[1] + (end[1] - start[1]) * v - arc * 4 * v * (1 - v))
    x, y = point(q)
    ax, ay = point(min(1, q + 0.03))
    bx, by = point(max(0, q - 0.03))
    grow = 0.55 + 0.45 * smooth(0, 0.35, q)
    put(canvas, burst_frame(clip, int((t * 2) % 14), tint), (x, y), width * grow, math.atan2(ay - by, ax - bx),
        smooth(-0.08, 0.05, q), pivot=(0.62, 0.5))


def boom(canvas, t, clip, at, t0, width, first, last, span, tint=None):
    """폭발 영상 first~last 프레임을 t0부터 span칸 동안 재생한다."""
    q = (t - t0) / span
    if 0 <= q < 1:
        put(canvas, burst_frame(clip, round(first + (last - first) * q ** 0.92), tint), at, width,
            opacity=1 - smooth(0.82, 1.0, q))


def spirit_light(canvas, t, name, index, box, start, end, t0, t1, width, wave, hide=None):
    """얼굴 있는 도깨비불이 넘실거리며 날아간다."""
    if not t0 <= t < t1:
        return
    q = (t - t0) / (t1 - t0)
    x = start[0] + (end[0] - start[0]) * q ** 1.2
    y = start[1] + (end[1] - start[1]) * q + wave * math.sin(q * math.pi * 2)
    put(canvas, feather(sprite(name, index, box, hide), 10, 10, 10, 10), (x, y), width, 0.18 * math.cos(q * math.pi * 2) * np.sign(wave),
        1.0, pivot=(0.7, 0.5))


def spark(c, t):
    fly(c, t, "burst_ember", (72, -2), (322, 0), 22, 27, 175)
    boom(c, t, "burst_ember", (328, 0), 27, 235, 46, 92, 12.5)


def foxfire(c, t):
    for start, end, t0, t1 in (((82, -44), (316, -20), 26, 30.5), ((63, -36), (340, 6), 26.6, 32), ((33, -56), (326, -4), 27.2, 33.5)):
        if 25.5 <= t < t0:
            put(c, burst_frame("burst_ember", int(t * 2 % 14)), start, 80, 0.25, pivot=(0.62, 0.5))
        fly(c, t, "burst_ember", start, end, t0, t1, 120, arc=16)
        boom(c, t, "burst_ember", end, t1, 185, 46, 90, 6.5)


def flame_burst(c, t):
    fly(c, t, "burst_crimson", (50, 4), (322, -12), 15, 21, 205)
    boom(c, t, "burst_crimson", (328, -16), 21, 200, 31, 96, 17)


PILLAR = (900, 40, 1036, 640)


def crimson_inferno(c, t):
    # 앞발에서 시작한 불기둥이 땅을 타고 상대까지 달려가며 점점 커진다
    for x, t0, size in ((104, 18.0, 1.15), (136, 18.7, 1.35), (172, 19.4, 1.55), (212, 20.1, 1.8), (254, 20.8, 2.0),
                        (296, 21.5, 2.2), (364, 22.1, 2.0), (330, 22.0, 2.7)):
        q = (t - t0) / 14
        if 0 <= q < 1:
            index = round(45 + 49 * q)
            img = feather(sprite("crimsonfox_inferno", index, PILLAR), 22, 22, 0, 0)
            put(c, img, (x, 47 + size * 2.2), 20 * size, opacity=1 - smooth(0.85, 1, q), pivot=(0.5, 0.985),
                height=20 * size * (600 / 136) * 0.92)


def heaven_inferno(c, t):
    # 땅을 스치는 불길이 달려가 상대 발밑에서 창 밖까지 솟는 불기둥이 된다
    if 13 <= t < 19:
        q = (t - 13) / 6
        img = feather(sprite("heavenfox_inferno", round(33 + 4 * q), (664, 200, 1040, 680)), 50, 30, 20, 10)
        for k, back in enumerate((0.0, 0.16, 0.34)):
            v = q - back
            if v > 0:
                put(c, img, (52 + 262 * v ** 1.1, 54), 130 - 20 * k, opacity=smooth(0, 0.12, v) * (1 - smooth(0.86, 1.0, q)) * (1 - 0.25 * k), pivot=(0.5, 0.93))
    if t >= 17.6:
        q = (t - 17.6) / 22.4
        index = round(39 + 55 * q)
        img = feather(sprite("heavenfox_inferno", min(index, 95), (690, 0, 1112, 690)), 120, 26, 0, 10)
        put(c, img, (330, 58), 146, opacity=smooth(0, 0.05, q), pivot=(0.56, 0.955), height=236 * (0.55 + 0.45 * smooth(0, 0.07, q)))


_noise = nd.gaussian_filter(np.random.default_rng(7).random((64, 1024)), (2.2, 14), mode="wrap")
_noise = (_noise - _noise.min()) / (_noise.max() - _noise.min())


def beam(canvas, t, start, end_x, t0, t1, thick):
    """하늘 고리에서 뻗는 금빛 광선. 결이 앞으로 흐른다."""
    if not t0 <= t < t1:
        return
    q = (t - t0) / (t1 - t0)
    head = start[0] + (end_x - start[0]) * smooth(0, 0.28, q)
    power = 1 - smooth(0.72, 1, q)
    y, x = np.mgrid[Y0:Y1, X0:X1].astype(np.float32) + 0.5
    flow = _noise[np.clip(((y - start[1]) * 0.8 + 32).astype(int), 0, 63), ((x * 1.6 - t * 95) % 1024).astype(int)]
    wide = thick * (0.45 + 0.55 * smooth(start[0], start[0] + 70, x)) * (0.72 + 0.56 * flow) * (0.35 + 0.65 * power)
    d = np.abs(y - start[1]) / np.maximum(wide, 0.5)
    ends = smooth(start[0] - 6, start[0] + 10, x) * (1 - smooth(head - 34, head + 4, x + d * 14))
    glow, body, core = np.exp(-(d / 1.9) ** 2) * 0.5, 1 - smooth(0.75, 1.05, d), 1 - smooth(0.28, 0.62, d)
    a = np.clip(np.maximum(glow, body), 0, 1) * ends * smooth(0, 0.35, power)
    rgb = np.array([255, 138, 40.0]) * (1 - body[..., None]) + np.array([255, 190, 72.0]) * body[..., None]
    rgb = rgb * (1 - core[..., None]) + np.array([255, 247, 214.0]) * core[..., None]
    layer = np.dstack([rgb * a[..., None], a * 255])
    canvas[:] = layer + canvas * (1 - layer[..., 3:] / 255)


def heaven_descent(c, t):
    beam(c, t, (46, -2), 332, 15.5, 25.5, 15)
    boom(c, t, "burst_lotus", (328, -12), 18.5, 330, 22, 78, 21)


def torch_light(c, t):
    spirit_light(c, t, "torchimp_wisp_light", 62, (780, 260, 1040, 440), (76, -5), (322, 0), 26, 31, 56, 12)
    boom(c, t, "burst_ember", (328, 0), 31, 225, 46, 90, 8.8)


def torch_swing(c, t):
    fly(c, t, "burst_ember", (74, -14), (322, 0), 18, 23, 200)
    boom(c, t, "burst_ember", (328, 0), 23, 260, 46, 92, 14)


def ghost_light(c, t):
    box = (735, 270, 1070, 480)
    spirit_light(c, t, "wispimp_wisp_light", 72, box, (72, -4), (318, -10), 27, 31.5, 74, 14, (735, 434, 858, 520))
    spirit_light(c, t, "wispimp_wisp_light", 72, box, (36, 4), (336, 8), 27, 33.5, 58, -14, (735, 434, 858, 520))
    boom(c, t, "burst_ghost", (318, -10), 31.5, 170, 40, 92, 8.4)
    boom(c, t, "burst_ghost", (338, 8), 33.5, 150, 42, 90, 6.4)


def ghost_fire(c, t):
    fly(c, t, "burst_ghost", (74, -18), (322, -4), 18.5, 24, 205, arc=22)
    boom(c, t, "burst_ghost", (328, -12), 24, 200, 36, 94, 15)


def soul_ghost(c, t):
    for t0, width, y in ((16.0, 270, 8), (17.2, 220, 0), (18.4, 180, 12)):
        fly(c, t, "burst_ghost", (44, y), (322, -4), t0, t0 + 5.4, width, tint="blue", ease=1.05)
    boom(c, t, "burst_ghost", (328, -16), 21.4, 206, 36, 95, 17.5, tint="blue")


def soul_blaze(c, t):
    fly(c, t, "burst_blaze", (64, -2), (322, -10), 21, 25.5, 200)
    boom(c, t, "burst_blaze", (328, -17), 25.5, 222, 35, 94, 14.4)


# 이펙트 시작 칸, 명중 칸, 시전 시트에서 지울 것들 (방식, 첫 칸, 끝 칸, 인자...)
#   blob x        몸과 떨어진 불꽃 중 중심이 x보다 오른쪽인 덩이
#   cut x soft    x 오른쪽 전부 / low x y  앞발 앞쪽 땅의 불길 / floor y  땅에 남은 그림자
#   teal x y      x 오른쪽이면서 y보다 위에 있는 청록 도깨비불
#   hold f        불꽃이 몸에 겹친 칸을 같은 자세의 깨끗한 f칸으로 바꾼다
#   halo x        x 오른쪽 불꽃 둘레의 보라·회색 후광을 옅은 불빛으로
MOVES = {
    "ashfox/spark": (spark, 22, 27, [("blob", 22, 39, 40)]),
    "ashfox/foxfire_dance": (foxfire, 25, 30.5, [("blob", 26, 39, -70)]),
    "crimsonfox/flame_burst": (flame_burst, 15, 21, [("blob", 15, 39, 30), ("cut", 15, 39, 46, 5)]),
    "crimsonfox/inferno": (crimson_inferno, 18, 22, []),
    "heavenfox/inferno": (heaven_inferno, 13, 18, [("low", 12, 30, 20, 31), ("cut", 12, 39, 42, 5)]),
    "heavenfox/heaven_descent": (heaven_descent, 15, 19, [("cut", 15, 39, 50, 8), ("floor", 0, 39, 44), ("halo", 0, 39, 19)]),
    "torchimp/wisp_light": (torch_light, 26, 31, [("blob", 26, 39, 45)]),
    "torchimp/torch_swing": (torch_swing, 18, 23, []),
    "wispimp/wisp_light": (ghost_light, 27, 31.5, [("teal", 27, 30, 12, 14), ("cut", 27, 39, 62, 3)]),
    "wispimp/ghost_fire": (ghost_fire, 18, 24, [("hold", 18, 21, 22), ("teal", 18, 29, 44, -9)]),
    "soulking/ghost_fire": (soul_ghost, 16, 21, [("hold", 16, 25, 26), ("cut", 16, 39, 62, 3)]),
    "soulking/soul_blaze": (soul_blaze, 21, 25.5, [("hold", 22, 28, 21), ("cut", 22, 29, 42, 4), ("blob", 30, 39, 40), ("halo", 0, 21, 42)]),
}


def clean_cast(key, info, rules):
    """시전 시트에서 몸을 떠난 불꽃을 지우고, 불꽃 둘레의 회색 후광을 불빛 색으로 되돌린다."""
    sheet = np.asarray(Image.open(SRC / "cast" / (key.replace("/", "_") + ".webp")).convert("RGBA")).astype(np.float32).copy()
    w, h = info["frame_width"], info["frame_height"]
    gx = np.arange(w) + 0.5 + info["offset_x"]
    gy = (np.arange(h) + 0.5 + info["offset_y"])[:, None]
    at = lambda f: sheet[f // 5 * h:f // 5 * h + h, f % 5 * w:f % 5 * w + w]
    for f in range(FRAMES):
        cell = at(f)
        rgb, a = cell[..., :3], cell[..., 3]
        for kind, first, last, *arg in rules:
            if not first <= f <= last:
                continue
            r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
            if kind == "hold":
                cell[:] = at(arg[0])
            elif kind == "cut":
                a *= 1 - smooth(arg[0], arg[0] + arg[1], gx)
            elif kind == "low":
                a *= 1 - smooth(arg[0], arg[0] + 5, gx) * smooth(arg[1], arg[1] + 5, gy)
            elif kind == "floor":
                a *= 1 - smooth(arg[0], arg[0] + 2, gy)
            elif kind == "teal":
                a[(gx > arg[0]) & (gy < arg[1]) & (g > r + 2)] = 0
            elif kind == "halo":
                dim = (1 - smooth(25, 95, r - b)) * (1 - smooth(222, 245, rgb.max(-1))) * (gx > arg[0])
                rgb[:] = rgb * (1 - dim[..., None]) + np.array([255, 178, 84.0]) * dim[..., None]
                a *= 1 - 0.86 * dim
            elif kind == "blob":
                labels, count = nd.label(a > 24)
                if count > 1:
                    idx = np.arange(1, count + 1)
                    size = nd.sum(a > 24, labels, idx)
                    cx = np.array([p[1] for p in nd.center_of_mass(labels > 0, labels, idx)]) + info["offset_x"]
                    gone = np.isin(labels, idx[(cx > arg[0]) & (size < size.max())])
                    near = nd.distance_transform_edt(~gone) < 7
                    body = nd.distance_transform_edt(labels != idx[size.argmax()]) < 2
                    a[near & ~body] = 0
        grey = (a > 2) & (a < 170) & (rgb.max(-1) - rgb.min(-1) < 70) & (rgb.max(-1) < 215)
        warm = grey & (nd.uniform_filter(grey.astype(np.float32), 5) > 0.35)
        if not key.startswith("wispimp") and key != "soulking/ghost_fire":
            rgb[warm] = (255, 168, 70)
            a[warm] *= 0.45
    return np.clip(sheet, 0, 255).round().astype(np.uint8)


def build(key, info):
    paint, start, impact, rules = MOVES[key]
    count = round((FRAMES - start) * RATE)
    frames = []
    for i in range(count):
        canvas = np.zeros((Y1 - Y0, X1 - X0, 4), np.float32)
        paint(canvas, start + i / RATE)
        canvas *= 1 - smooth(FRAMES - 2.5, FRAMES - 0.5, start + i / RATE)  # 끝에서 남는 불티가 뚝 끊기지 않게
        a = canvas[..., 3:]
        rgb = np.where(a > 1, canvas[..., :3] * 255 / np.maximum(a, 1), 0)
        frames.append(np.clip(np.dstack([rgb, np.where(a < 5, 0, a)]), 0, 255).round().astype(np.uint8))
    solid = np.max([f[..., 3] for f in frames], 0) > 0
    xs, ys = np.nonzero(solid.any(0))[0], np.nonzero(solid.any(1))[0]
    x0, x1, y0, y1 = xs[0], xs[-1] + 1, ys[0], ys[-1] + 1
    w, h = int(x1 - x0), int(y1 - y0)
    sheet = np.zeros((math.ceil(count / 5) * h, 5 * w, 4), np.uint8)
    for i, f in enumerate(frames):
        sheet[i // 5 * h:i // 5 * h + h, i % 5 * w:i % 5 * w + w] = f[y0:y1, x0:x1]
    folder = ROOT / "assets/spirit_previews" / key
    Image.fromarray(clean_cast(key, info, rules)).save(folder.with_suffix(".webp"), quality=92, method=4)
    Image.fromarray(sheet).save(folder.parent / (folder.name + "_vfx.webp"), quality=88, method=4)
    return {"release": round(start / FRAMES, 3), "impact": round(impact / FRAMES, 4), "sync_hit": True,
            "effect": {"frame_width": w, "frame_height": h, "frames": count, "offset_x": int(x0 + X0), "offset_y": int(y0 + Y0),
                       "start_frame": start, "impact_frame": round((impact - start) * RATE), "rate": RATE}}


if __name__ == "__main__":
    for key in sys.argv[1:] or MOVES:
        spirit, move = key.split("/")
        data = json.loads(DATA.read_text())
        info = build(key, data[spirit]["casts"][move])
        with open(DATA, "r+") as file:  # 여러 개를 동시에 돌려도 서로 덮지 않게 잠그고 다시 읽는다
            fcntl.flock(file, fcntl.LOCK_EX)
            data = json.load(file)
            data[spirit]["casts"][move].update(info)
            file.seek(0)
            file.truncate()
            file.write(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")
        print(key, info["effect"])
