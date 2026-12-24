"""새로 그린 물 그림·영상으로 물 정령 5기술의 이펙트 시트를 만든다.

    python3 tools/art/attack_fx_painted.py tadpole/tail_flick ...

원본(art/attack_sources/<정령>_<기술>.*)에서 배경과 시전자를 지우고 물만 남겨 전투창 거리에 맞춘다.
시전 자세는 게임의 기존 시트를 그대로 쓴다. 결과 위치는 SPIRITS_OUT으로 바꿀 수 있다.
"""
import math
import sys
from functools import lru_cache
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

import attack_fx_water as water
from attack_fx_basic import crown
from attack_fx_fire import put, smooth
from attack_fx_stream import HIT, SOFT, build

SRC = Path(__file__).resolve().parents[2] / "art/attack_sources"
VW, VH = 1280, 720
VX = np.arange(VW, dtype=np.float32)[None, :]


@lru_cache(1)
def video(name):
    return water.decode(SRC / f"{name}.mp4")


@lru_cache(8)
def body(name):
    """마지막 칸에 홀로 남은 시전자. 이 자리를 이펙트에서 지운다."""
    a = (water.key(video(name)[-1])[..., 3] > 0.15).astype(np.uint8)
    return cv2.GaussianBlur(cv2.dilate(a, np.ones((9, 9), np.uint8)).astype(np.float32), (0, 0), 1.5)


@lru_cache(40)
def frame(name, i):
    """물만 남긴 칸(알파를 곱한 0~255)."""
    k = water.key(video(name)[i])
    return np.dstack([k[..., :3] * k[..., 3:], k[..., 3]]) * 255


def at_frame(name, f):
    """영상 칸 사이는 가까운 칸을 쓴다(섞으면 물결이 겹쳐 보인다)."""
    return frame(name, int(np.clip(round(f), 0, len(video(name)) - 1)))


def track(t, *points):
    return float(np.interp(t, [p[0] for p in points], [p[1] for p in points]))


def window(img, left=None, right=None, soft=40):
    """원본 화면 끝이나 시전자 쪽 경계를 부드럽게 지운다."""
    m = np.ones_like(VX)
    if left is not None:
        m = m * smooth(left, left + soft, VX)
    if right is not None:
        m = m * (1 - smooth(right - soft, right, VX))
    return img * m[..., None]


def place(c, img, src, dst, scale, opacity=1.0, angle=0.0):
    """원본 화면의 점 src를 게임 좌표 dst에 놓는다."""
    put(c, img, dst, VW * scale, angle, opacity, pivot=(src[0] / VW, src[1] / VH))


@lru_cache(1)
def tail_splash():
    k = water.key(np.asarray(Image.open(SRC / "tadpole_tail_flick.webp").convert("RGB")))
    k[:, :628, 3] = 0
    a = np.dstack([k[..., :3] * k[..., 3:], k[..., 3]]) * 255
    ys, xs = np.nonzero(a[..., 3] > 20)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def tail_flick(c, t):
    if 14 <= t < HIT:
        q = (t - 14) / 10
        s = 40 + 34 * smooth(0, 0.35, q)
        put(c, tail_splash(), (196 + 134 * q, -8 - 34 * q * (1 - q)), s, -0.3 + 0.45 * q + 0.05 * math.sin(t * 2), smooth(-0.08, 0.08, q), pivot=(0.72, 0.5))
    crown(c, t, (328, 16), HIT, 104, 12)


def frog_slash(c, t):
    n = "frogknight_frog_slash"
    if 13 <= t < HIT:
        q = (t - 13) / 11
        img = at_frame(n, 20 * q) * (1 - body(n))[..., None]
        # 칼끝을 따라 위에서 아래로 물날이 생긴다
        turn = np.arctan2(np.arange(VH, dtype=np.float32)[:, None] - 330, VX - 640)
        img = img * smooth(0, 0.7, track(t, (13, -2.6), (16.5, 2.6)) - turn)[..., None]
        place(c, img, (900, 330), (206 + 118 * smooth(0.15, 1, q), -12), 0.262)
    if t >= HIT:
        img = window(at_frame(n, track(t, (24, 41), (28, 50), (39, 92))), 1024 - 258, 1278, 50)
        img = img * (1 - body(n))[..., None]
        place(c, img, (1024, 320), (328, -18), 0.29)


def serpent_whip(c, t):
    n = "streamserpent_stream_whip"
    if 13.5 <= t < 30:
        img = window(at_frame(n, 6 + 6 * math.sin(t * 0.8)), 335, soft=60)
        # 채찍을 따라 물결이 지나가고, 맞는 순간 끝이 내리친다
        far = np.clip((VX - 335) / 900, 0, 1)
        lash = track(t, (14, -70), (20, -60), (24, 55), (30, 60))
        dy = far * (42 * np.sin(far * 7 - t * 1.15)) + far ** 2 * lash
        yy = np.arange(VH, dtype=np.float32)[:, None] - dy
        img = cv2.remap(img, np.broadcast_to(VX, (VH, VW)).astype(np.float32), yy.astype(np.float32), cv2.INTER_LINEAR)
        grow = track(t, (13.5, 330), (22.5, 1400))
        gone = track(t, (24.5, 150), (30, 1300))
        img = img * ((1 - smooth(grow - 130, grow, VX)) * smooth(gone, gone + 180, VX))[..., None]
        place(c, img, (345, 430), (120, 4), 0.235)
    if t >= HIT:
        place(c, window(at_frame(n, track(t, (24, 53), (39, 92))), 1045 - 235, 1278, 55), (1045, 575), (328, 62), 0.34)


def dragon_whip(c, t):
    n = "lightdragon_stream_whip"
    if t >= 13:
        img = window(at_frame(n, track(t, (13, 0), (24, 46), (39, 92))), 405, 1278, 45)
        grow = track(t, (13, 420), (18, 1420))
        img = img * (1 - smooth(grow - 220, grow, VX))[..., None]
        # 시전자 앞에서 솟아 상대에게 달려든다
        place(c, img, (975, 640), (262 + 68 * smooth(15, 23.5, t), 66), track(t, (13, 0.2), (19, 0.298)))


def aqua_beam(c, t):
    n = "lightdragon_aqua_beam"
    if t >= 13.5:
        img = window(at_frame(n, track(t, (13.5, 0), (27, 44), (33, 60), (39, 76))), track(t, (26, 520), (29, 600)), 1279, 26) * (1 - body(n))[..., None]
        grow = track(t, (13.5, 500), (22, 1000), (24.5, 1500))
        img = img * (1 - smooth(grow - 170, grow, VX))[..., None]
        place(c, img, (512, 375), (113, -17), 0.385)


MOUTH = {**SOFT, 12: 11, 13: 11, **{f: ("lightdragon/aqua_beam", f) for f in range(14, 25)}}
MOVES = {
    "tadpole/tail_flick": (tail_flick, 14, 24, SOFT),
    "frogknight/frog_slash": (frog_slash, 13, 24, SOFT),
    "streamserpent/stream_whip": (serpent_whip, 13, 24, SOFT),
    "lightdragon/stream_whip": (dragon_whip, 13, 24, MOUTH, {"seconds": 2.6}),
    "lightdragon/aqua_beam": (aqua_beam, 13, 24, SOFT, {"seconds": 2.5}),
}

if __name__ == "__main__":
    for key in sys.argv[1:]:
        build(key, MOVES)
