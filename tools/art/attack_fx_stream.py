"""선으로 그어 만든 물 정령 공격을 그려진 물 그림으로 바꾼다.

    python3 tools/art/attack_fx_stream.py                        # 전부
    python3 tools/art/attack_fx_stream.py jellyking/jelly_storm

광선·고리·회오리는 해일령 대해일의 물대포와 물고리를 그대로 쓰고,
채찍은 그 물대포의 결을 편 띠(STRIP)를 곡선에 입혀 흐르게 한다.
시전 시트는 두 자세가 겹친 칸만 선명한 칸으로 바꾼다. 결과 위치는 SPIRITS_OUT으로 바꿀 수 있다.
"""
import fcntl
import json
import math
import sys

import cv2
import numpy as np

import attack_fx_basic as ab
from attack_fx_basic import ASSETS, DATA, ORB, OUT, blade, bounds, cell, crown, largest, piece, save, surge, trim
from attack_fx_fire import RATE, X0, X1, Y0, Y1, burst_frame, put, smooth

W, H = X1 - X0, Y1 - Y0
YY, XX = np.mgrid[Y0:Y1, X0:X1].astype(np.float32) + 0.5


def solid(a, k=1.5):
    """반투명한 그림을 풀밭 위에서도 또렷하게 보이도록 진하게 한다(곱해진 알파 기준)."""
    al = a[..., 3:] / 255
    return a / np.maximum(al, 0.02) * np.minimum(al * k, np.maximum(al, 0.97))


def drawn_jet():
    """대해일의 물대포 줄기: 왼쪽 끝이 뾰족하고 오른쪽으로 굵어진다."""
    a = cell("tsunamisprite/great_tsunami", 28, True)[0].copy()
    a[:, :185] = a[:, 322:] = 0
    a = largest(a)
    x0, x1 = 322 - 60, 322
    a[:, x0:x1] *= np.linspace(1, 0, x1 - x0)[None, :, None] ** 0.7
    return solid(trim(a), 1.35)


def drawn_ring():
    """대해일의 물고리. 교차점이 없는 오른쪽 반을 거울로 이어 온전한 고리로 만든다."""
    a = solid(cell("tsunamisprite/great_tsunami", 18, True)[0][24:206, 374:494], 1.7)
    return trim(np.concatenate([a[:, ::-1], a], 1))


def unroll():
    """물대포의 결을 굵기가 고른 띠로 편다."""
    a = JET[:, 34:-46]
    rows = np.arange(a.shape[0], dtype=np.float32)
    even = np.zeros((40, a.shape[1], 4), np.float32)
    hits = [np.nonzero(a[:, i, 3] > 110)[0] for i in range(a.shape[1])]
    top = cv2.GaussianBlur(np.float32([[h[0] for h in hits]]), (0, 0), 5)[0]
    end = cv2.GaussianBlur(np.float32([[h[-1] for h in hits]]), (0, 0), 5)[0]
    for i in range(a.shape[1]):
        src = np.linspace(top[i], end[i], 40)
        even[:, i] = np.stack([np.interp(src, rows, a[:, i, c]) for c in range(4)], 1)
    even = cv2.resize(even, (even.shape[1] * 3, 40), interpolation=cv2.INTER_CUBIC).clip(0, 255)
    even = solid(even, 1.3)
    return np.concatenate([even, even[:, ::-1]], 1)


JET, RING = drawn_jet(), drawn_ring()
STRIP = unroll()


def tint(img, kind):
    if not kind:
        return img
    r, g, b, a = [img[..., i] for i in range(4)]
    if kind == "violet":
        rgb = (r * 0.62 + b * 0.3, g * 0.6 + r * 0.1, b)
    elif kind == "deep":
        rgb = (r * 0.62, g * 0.86, b)
    else:  # pink
        rgb = (r * 0.7 + b * 0.32, g * 0.8 + r * 0.02, b * 0.98)
    return np.dstack([*rgb, a]).clip(0, 255)


def over(canvas, layer):
    canvas[:] = layer + canvas * (1 - layer[..., 3:] / 255)


def stream(canvas, path, width, flow, opacity=1.0, color=None, taper=(10, 16)):
    """path(N×2 점) 위로 물결 띠를 입힌다. width는 굵기, flow는 결이 앞으로 흐른 거리."""
    path = np.float32(path)
    step = np.hypot(*np.diff(path, axis=0).T)
    s = np.concatenate([[0], np.cumsum(step)])
    if s[-1] < 6 or opacity <= 0.01:
        return
    m = max(8, int(s[-1] / 2.5))
    at = np.linspace(0, s[-1], m)
    p = np.float32(np.stack([np.interp(at, s, path[:, i]) for i in (0, 1)], 1))
    d = np.gradient(p, axis=0)
    d /= np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-4)[:, None]
    half = width / 2 * smooth(0, taper[0], at + 2) * np.sqrt(smooth(-3, taper[1], s[-1] - at))
    best = np.full((H, W), 1e9, np.float32)
    U, V = np.zeros((H, W), np.float32), np.full((H, W), 9, np.float32)
    for (x, y), (tx, ty), h, u in zip(p, d, half, at):
        r = int(width / 2 + 5)
        i0, i1, j0, j1 = int(max(0, y - Y0 - r)), int(min(H, y - Y0 + r + 1)), int(max(0, x - X0 - r)), int(min(W, x - X0 + r + 1))
        if i0 >= i1 or j0 >= j1:
            continue
        ex, ey = XX[i0:i1, j0:j1] - x, YY[i0:i1, j0:j1] - y
        dist = ex * ex + ey * ey
        near = (dist < best[i0:i1, j0:j1]) & (np.abs(ex * tx + ey * ty) < 4)  # 양 끝 너머로 늘어나지 않게
        best[i0:i1, j0:j1][near] = dist[near]
        U[i0:i1, j0:j1][near] = (u + ex * tx + ey * ty)[near]
        V[i0:i1, j0:j1][near] = ((ey * tx - ex * ty) / max(h, 0.6))[near]
    k = 26 / width  # 굵은 물줄기는 무늬도 크게
    layer = cv2.remap(STRIP, ((U * k - flow) % STRIP.shape[1]).astype(np.float32), (V * 19.5 + 19.5).astype(np.float32),
                      cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
    layer = layer * (np.abs(V) < 1.06)[..., None] * opacity
    over(canvas, tint(layer, color))


def burst(c, t, at, t0, width, span, kind, first=38, last=92):
    """도깨비불 폭발 그림에 색을 입혀 독 연기·빛 터짐으로 쓴다."""
    q = (t - t0) / span
    if not 0 <= q < 1:
        return
    img = burst_frame("burst_ghost", round(first + (last - first) * q ** 0.92))
    r, g, b, a = [img[..., i] for i in range(4)]
    if kind == "violet":
        rgb = (g * 0.72 + r * 0.3, g * 0.42 + r * 0.4, np.maximum(b, g) * 1.05)
    elif kind == "pink":
        rgb = (g * 0.95 + r * 0.2, g * 0.62 + r * 0.45, np.maximum(b, g) * 1.02)
    else:  # 옅은 하늘빛
        rgb = (g * 0.7 + r * 0.4, g * 0.9 + r * 0.1, np.maximum(b, g) * 1.12)
    put(c, np.dstack([*rgb, a]).clip(0, 255), at, width, opacity=1 - smooth(0.8, 1, q))


def wisp(c, t, start, end, t0, t1, width):
    """꼬리를 끄는 보랏빛 독 불꽃."""
    if t0 <= t < t1:
        q = ((t - t0) / (t1 - t0)) ** 1.1
        img = burst_frame("burst_ghost", int(t * 2 % 14))
        r, g, b, a = [img[..., i] for i in range(4)]
        img = np.dstack([g * 0.74 + r * 0.3, g * 0.38 + r * 0.42, np.maximum(b, g) * 1.05, a]).clip(0, 255)
        put(c, img, (start[0] + (end[0] - start[0]) * q, start[1] + (end[1] - start[1]) * q), width * (0.6 + 0.4 * smooth(0, 0.3, q)),
            math.atan2(end[1] - start[1], end[0] - start[0]), smooth(-0.08, 0.05, q), pivot=(0.62, 0.5))


def bubble(c, t, start, end, t0, t1, size, lift=0.0, color=None):
    if t0 <= t < t1:
        q = (t - t0) / (t1 - t0)
        x, y = start[0] + (end[0] - start[0]) * q ** 1.1, start[1] + (end[1] - start[1]) * q - lift * 4 * q * (1 - q)
        s = size * (0.35 + 0.65 * smooth(0, 0.25, q)) * (1 + 0.05 * math.sin(t * 1.7))
        put(c, tint(ORB, color), (x, y), s, opacity=smooth(-0.05, 0.06, q))


HIT = 24


def jelly_glow(c, t):
    for i, (y, lift, size) in enumerate(((-4, 34, 34), (12, 6, 26), (2, -16, 30))):
        bubble(c, t, (44, 8), (322, y), 12 + i * 0.9, HIT + i * 0.8, size, lift, "pink" if i != 1 else None)
    burst(c, t, (328, -4), HIT, 170, 12, "pink")


def venom_one(c, t):
    wisp(c, t, (88, 0), (322, -4), 14.5, HIT, 165)
    burst(c, t, (328, -8), HIT, 175, 13, "violet")


def venom_three(c, t):
    for y, t0, w in ((-30, 14.6, 160), (24, 15.4, 160), (-4, 14, 215)):
        wisp(c, t, (120, y), (322, -6 + y * 0.35), t0, HIT + (t0 - 14) * 0.5, w)
    burst(c, t, (328, -14), HIT, 206, 14, "violet")


def jelly_storm(c, t):
    # 층층이 도는 굵은 물살 회오리가 달려가 상대를 감싼다. 뒤쪽 물살을 먼저, 앞쪽을 나중에 그린다
    if 13 <= t < 38:
        x = 122 + 206 * smooth(13, 23, t)
        rise = 0.45 + 0.55 * smooth(20, 26, t)
        fade = smooth(12.6, 14, t) * (1 - smooth(33, 38, t))
        n = 5
        for front in (False, True):
            for i in range(n):
                v = i / (n - 1)
                r = (24 + 56 * v) * rise * (1 + 0.05 * math.sin(t * 1.1 + i))
                cx, cy = x + (3 + 7 * v) * math.sin(t * 0.95 - i * 0.9), 50 - 118 * v * rise
                a = np.linspace(math.pi + 0.25, -0.25, 90) if front else np.linspace(math.pi, 2 * math.pi, 90)
                tilt = 0.12 * math.sin(t * 0.8 + i * 1.3)
                path = np.stack([cx + r * np.cos(a), cy + r * 0.3 * np.sin(a) + r * np.cos(a) * tilt], 1)
                stream(c, path, (15 + 13 * v) * (0.5 + 0.5 * rise) * (1 if front else 0.7), t * 20 + i * 70, fade * (1 if front else 0.8),
                       "violet" if i % 2 == 0 else ("deep" if not front else None), (26, 34))
    burst(c, t, (328, -12), HIT, 208, 13, "violet")


def tail_flick(c, t):
    if 14 <= t < HIT:
        q = (t - 14) / 10
        blade(c, (196 + 128 * q, -10 + 6 * q), 52 + 12 * q, -0.1, smooth(-0.1, 0.1, q))
    crown(c, t, (328, 16), HIT, 125, 13)


def frog_slash(c, t):
    if 14 <= t < HIT:
        q = (t - 14) / 10
        blade(c, (178 + 146 * q, -6), 88 + 16 * q, 0, smooth(-0.1, 0.1, q))
    crown(c, t, (328, 16), HIT, 155, 13)


def minnow_bubble(c, t):
    for i, (y, size) in enumerate(((-6, 30), (10, 20))):
        bubble(c, t, (84, -2), (322, y), 15.5 + i * 1.6, HIT + i * 0.9, size, 12 - 18 * i)
    crown(c, t, (328, 14), HIT, 108, 12)


def scale_flash(c, t):
    # 몸을 뒤집으며 흩뿌린 물방울 비늘
    for i in range(7):
        y0, y1 = (-26, 18, -4, 30, -34, 6, -14)[i], (-20, 14, -2, 22, -30, 4, -12)[i]
        bubble(c, t, (74, y0 * 0.5), (320 + (i % 3) * 8, y1), 14 + i * 0.55, HIT + (i % 4) * 0.5, (20, 13, 17, 12, 14, 19, 11)[i], 8 - 5 * (i % 3))
    burst(c, t, (328, -4), HIT, 145, 11, "sky")


def serpent_bubble(c, t):
    for i, (y, size) in enumerate(((-4, 48), (18, 28), (-24, 32))):
        bubble(c, t, (122, 0), (320, y), 14 + i * 1.1, HIT + i * 0.7, size, 14 - 14 * i)
    crown(c, t, (328, 16), HIT, 150, 13)


def wave_path(x0, x1, y0, y1, amp, k, phase):
    x = np.linspace(x0, x1, 160)
    v = (x - x0) / max(1, x1 - x0)
    span = (x - x0) / 200
    return np.stack([x, y0 + (y1 - y0) * v + amp * smooth(0, 0.25, span) * np.sin(span * k - phase)], 1)


def head_foam(c, t, path, size):
    """물줄기 앞머리에서 부서지는 물날."""
    d = path[-1] - path[-14]
    blade(c, (path[-1][0] - 6, path[-1][1]), size * smooth(13.5, 17, t), math.atan2(d[1], d[0]) * 0.6)


def serpent_whip(c, t):
    if 14 <= t < 30:
        head = 128 + 206 * smooth(14, 23.5, t)
        back = 128 + 150 * smooth(24, 30, t)
        stream(c, wave_path(back, max(head, back + 8), 0, -4, 22, 6.5, t * 0.75), 25 * (1 - 0.5 * smooth(24, 30, t)), t * 18,
               1 - smooth(26, 30, t), taper=(60, 14))
        if t < HIT:
            head_foam(c, t, wave_path(back, max(head, back + 8), 0, -4, 22, 6.5, t * 0.75), 46)
    crown(c, t, (330, 16), HIT, 165, 14)


def dragon_whip(c, t):
    if 14 <= t < 31:
        head = 118 + 216 * smooth(14, 23.5, t)
        back = 118 + 140 * smooth(25, 31, t)
        for side, w in ((-1, 25), (1, 30)):  # 두 물줄기가 서로 꼬인다
            stream(c, wave_path(back, max(head, back + 8), -14, -8, 24 * side, 6.0, t * 0.7), w * (1 - 0.5 * smooth(25, 31, t)), t * 18 + side * 90,
                   1 - smooth(27, 31, t), None if side > 0 else "deep", (50, 16))
        if t < HIT:
            for side in (-1, 1):
                head_foam(c, t, wave_path(back, max(head, back + 8), -14, -8, 24 * side, 6.0, t * 0.7), 46)
    surge(c, t, (328, 12), HIT, 165, 15)


def aqua_beam(c, t):
    if 14 <= t < 31:
        grow = smooth(13.2, 21, t)
        length = 60 + 196 * grow
        fade = 1 - smooth(27, 31, t)
        pulse = 1 + 0.07 * math.sin(t * 2.6)
        put(c, JET, (112, -16), length, 0.02, fade, pivot=(0, 0.5), height=(40 + 58 * grow) * pulse * (0.45 + 0.55 * fade))
    surge(c, t, (330, 14), 23.4, 215, 16)


LANCE = trim(largest(piece("tidesprite/water_lance", 21, (0, 0, 494, 208)), 3))


def deep_lance(c, t):
    if 12 <= t < HIT:
        q = ((t - 12) / 12) ** 1.5
        for lag, op in ((0.12, 0.3), (0.06, 0.5), (0, 1)):  # 지나간 자리에 물결이 남는다
            v = q - lag
            if v >= 0:
                put(c, tint(LANCE, "deep"), (112 + 226 * v, -10), 150 * (0.6 + 0.4 * smooth(0, 0.25, v)), opacity=op * smooth(-0.05, 0.05, v), pivot=(0.98, 0.5),
                    height=34 * (0.6 + 0.4 * smooth(0, 0.25, v)))
    surge(c, t, (328, 12), HIT, 150, 14)


def ocean_song(c, t):
    # 노래가 굵은 물고리가 되어 퍼져 나간다
    for i, t0 in enumerate((11, 15)):
        q = (t - t0) / (HIT - 11)
        if 0 <= q < 1:
            a = np.linspace(0, 4 * math.pi, 200) + 2.2
            x, rx, ry = 118 + 210 * q, 13 + 17 * q, 24 + 50 * q
            fade = smooth(0, 0.12, q) * (1 - smooth(0.88, 1, q))
            path = np.stack([x + rx * np.cos(a), -8 + ry * np.sin(a)], 1)
            for lo, hi in ((50, 101), (100, 151)):  # 먼 쪽 반, 가까운 쪽 반
                stream(c, path[lo:hi], 13 + 12 * q, t * 16 + lo, fade, "deep" if (lo == 50) else None, (8, 8))
            for k in range(3):  # 고리에서 떨어지는 물방울
                w = t * 0.5 + k * 2.1 + i
                put(c, ORB, (x - 16 - 9 * k, -8 + ry * 0.9 * math.sin(w)), 9 + 3 * (k % 2), opacity=fade)
    surge(c, t, (328, 12), HIT, 185, 15)


def egg_basic(c, t):
    crown(c, t, (326, 14), 19, 100, 11)


def gator_basic(c, t):
    if 20 <= t < 25:
        q = (t - 20) / 5
        blade(c, (316 + 26 * q, -12), 76, -0.15, 1 - smooth(0.45, 1, q))
    crown(c, t, (328, 16), 20.4, 128, 12)


SOFT = {1: 0, 2: 0, 3: 5, 4: 5, 36: 35, 37: 0, 38: 0, 39: 0}  # 두 자세가 겹친 앞뒤 칸
MOVES = {
    # 이펙트 함수, 시작 칸, 명중 칸, 바꿔 끼울 시전 칸
    "jellykid/jelly_glow": (jelly_glow, 12, 24, SOFT),
    "venomjelly/venom_sting": (venom_one, 14, 24, SOFT),
    "jellyking/venom_sting": (venom_three, 14, 24, SOFT),
    "jellyking/jelly_storm": (jelly_storm, 12, 24, SOFT),
    "tadpole/tail_flick": (tail_flick, 14, 24, SOFT),
    "frogknight/frog_slash": (frog_slash, 14, 24, SOFT),
    "minnow/bubble_shot": (minnow_bubble, 15, 24, {**SOFT, **{f: 25 for f in range(14, 25)}}),
    "minnow/scale_flash": (scale_flash, 14, 24, {}),
    "streamserpent/bubble_shot": (serpent_bubble, 14, 24, SOFT),
    "streamserpent/stream_whip": (serpent_whip, 14, 24, SOFT),
    "lightdragon/stream_whip": (dragon_whip, 14, 24, {**SOFT, 12: 11, 13: 11, **{f: ("lightdragon/aqua_beam", f) for f in range(14, 25)}}),
    "lightdragon/aqua_beam": (aqua_beam, 14, 24, SOFT),
    "abysswhale/water_lance": (deep_lance, 12, 24, {}),
    "oceanwhale/ocean_song": (ocean_song, 11, 24, {}),
    "gatoregg/basic": (egg_basic, 18, 19, {}),
    "babygator/basic": (gator_basic, 19, 20, {}),
}


def build(key):
    paint, start, impact, swap = MOVES[key]
    name, cast = key.split("/")
    info = dict(DATA[name]["casts"][cast])
    here = OUT / "assets/spirit_previews" / name
    if swap:
        cells = []
        for f in range(info["frames"]):
            src = swap.get(f, f)
            a = cell(*src)[0] if isinstance(src, tuple) else cell(key, src)[0]
            cells.append(a)
        save(cells, here / f"{cast}.webp")
    cells = []
    for i in range((info["frames"] - start) * RATE):
        c = np.zeros((H, W, 4), np.float32)
        paint(c, start + (i + 0.5) / RATE)
        cells.append(c)
    while cells[-1][..., 3].max() < 4:
        cells.pop()
    x0, y0, x1, y1 = bounds(cells)
    save([c[y0:y1, x0:x1] for c in cells], here / f"{cast}_vfx.webp")
    info["effect"] = {"frame_width": int(x1 - x0), "frame_height": int(y1 - y0), "frames": len(cells), "offset_x": int(X0 + x0),
                      "offset_y": int(Y0 + y0), "start_frame": start, "impact_frame": (impact - start) * RATE, "rate": RATE}
    with open(OUT / "data/spirit_previews.json", "r+") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        data = json.load(f)
        data[name]["casts"][cast] = info
        f.seek(0)
        f.write(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")
        f.truncate()
    print(key, info["effect"]["frame_width"], info["effect"]["frame_height"], len(cells))


if __name__ == "__main__":
    for key in sys.argv[1:] or MOVES:
        build(key)
