"""걷기 영상이 없는 물 정령 3종의 이동 시트를 원화 한 장으로 만든다.

    python3 tools/art/walk_from_pose.py

상체는 art/walk_sources/<정령>_pose.png 원화를 휘어서 움직인다: 머리카락(물방울이는 꼭지)이
뒤늦게 물결치고, 두 팔이 다리와 엇갈려 흔들리고, 디딜 때 몸이 눌렸다가 다시 솟는다.
다리는 엉덩이-무릎-발목 관절로 움직이는 한 덩어리로 새로 그린다.
왼발·오른발이 반 주기 어긋나므로 1칸과 5칸이 좌우가 바뀐 같은 걸음이고,
8칸 다음에 1칸이 이어진다.
"""
import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CELL, SS = 112, 6
TOP, LEFT, SIZE = 68, 32, (44, 64)  # 다리가 그려지는 칸 안쪽 영역(이 밖은 원화 그대로)
BOB = [0, -1, -2, -1, 0, -1, -2, -1]  # 두 발이 벌어질 때 낮고 모일 때 높다

# hip: 먼 다리/가까운 다리의 엉덩이 (칸 좌표), bone: 허벅지·정강이 길이
# radius: 엉덩이·무릎·발목 굵기, foot: 발 길이·두께, floor: 발바닥 y
SPIRITS = {
    "tidesprite": dict(hip=[(61, 85.5), (61, 85)], bone=(8.6, 8.0), radius=(6.6, 4.7, 3.3), foot=(5.2, 2.7),
                       floor=103, stride=9.5, lift=6.5, front=True, arms=[((55, 65), (37, 74), 15), ((78, 69), (95, 67), -15)],
                       hair=(54, 14, 62, 3.2), base=(62, 82), lean=1.5, squash=0.022, pelvis=(62.6, 79.5, 13.4, 10.6),
                       cut=lambda x: 79 + 0 * x,
                       light=(152, 229, 250), mid=(126, 216, 246), dark=(88, 184, 230), line=(62, 146, 200)),
    "tsunamisprite": dict(hip=[(67, 83), (69, 83)], bone=(9.4, 9.2), radius=(4.4, 3.4, 2.3), foot=(4.4, 2.0),
                          floor=103, stride=9.5, lift=5.5, front=False, arms=[((63, 65), (39, 76), 12), ((81, 66), (103, 76), -12)],
                          hair=(58, 12, 72, 3.2), base=(68, 84), lean=1.3, squash=0.018, pelvis=None,
                          cut=lambda x: np.where((x > 57) & (x < 80), 85.5, 88.5),
                          light=(166, 230, 250), mid=(130, 210, 243), dark=(88, 172, 222), line=(48, 130, 190)),
    "dewdrop": dict(hip=[(59, 87), (55.5, 87)], bone=(7.4, 7.0), radius=(5.0, 4.6, 4.0), foot=(6.0, 3.5),
                    floor=103, stride=12.5, lift=4.5, front=False, arms=[((32, 66), (13, 76), 16), ((86, 66), (100, 73), -16)],
                    hair=None, base=(57, 93), lean=2.6, squash=0.045, pelvis=None,
                    cut=lambda x: 93.4 - (x - 57) ** 2 / 104 - 0.03 * np.clip(x - 70, 0, 12) ** 2,
                    light=(152, 226, 253), mid=(116, 206, 249), dark=(74, 168, 232), line=(46, 128, 200)),
}

grid_y, grid_x = (np.mgrid[0:SIZE[0] * SS, 0:SIZE[1] * SS].astype(np.float32) + 0.5) / SS
grid_y, grid_x = grid_y + TOP, grid_x + LEFT


def shrink(canvas):
    cell = np.zeros((CELL, CELL, 4), np.float32)
    small = canvas.reshape(SIZE[0], SS, SIZE[1], SS, 4).mean((1, 3))
    cell[TOP:TOP + SIZE[0], LEFT:LEFT + SIZE[1]] = small
    return cell


def smooth(low, high, v):
    t = np.clip((v - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def ankle(phase, hip_x, opt):
    """phase 0~0.5는 땅을 딛고 뒤로 밀리는 발, 0.5~1은 들어서 앞으로 내딛는 발."""
    ground = opt["floor"] - opt["foot"][1] - 0.6
    if phase < 0.5:
        t = phase * 2
        tilt = -0.32 * (1 - smooth(0, 0.3, t)) + 0.55 * smooth(0.72, 1, t)
        return hip_x + opt["stride"] * (1 - 2 * t), ground - 1.4 * smooth(0.72, 1, t), tilt
    t = phase * 2 - 1
    x = hip_x + opt["stride"] * (-1 + 2 * smooth(0, 1, t))
    return x, ground - 1.4 * (1 - t) - opt["lift"] * math.sin(math.pi * t) ** 0.9, 0.55 * (1 - t) ** 0.7 - 0.32 * t


def limb(phase, side, bob, opt):
    """다리 하나의 색·불투명도. 원들의 합집합으로 굵기가 이어지는 한 덩어리를 만든다."""
    hx, hy = opt["hip"][side]
    hy += bob
    ax, ay, tilt = ankle(phase, hx, opt)
    a, b = opt["bone"]
    span = math.hypot(ax - hx, ay - hy)
    reach = min(span, (a + b) * 0.995)
    # 무릎은 앞(오른쪽)으로 굽는다
    base = math.atan2(ay - hy, ax - hx)
    bend = math.acos(np.clip((a * a + reach * reach - b * b) / (2 * a * reach), -1, 1))
    kx, ky = hx + a * math.cos(base - bend), hy + a * math.sin(base - bend)
    r0, r1, r2 = opt["radius"]
    # 관절이 꺾여 보이지 않게 2차 곡선으로 잇는다
    cx, cy = 2 * kx - (hx + ax) / 2, 2 * ky - (hy + ay) / 2
    cx, cy = kx + (cx - kx) * 0.55, ky + (cy - ky) * 0.55
    dist = np.full(grid_x.shape, 1e3, np.float32)
    across = np.zeros_like(dist)
    for t in np.linspace(0, 1, 34):
        px = (1 - t) ** 2 * hx + 2 * t * (1 - t) * cx + t * t * ax
        py = (1 - t) ** 2 * hy + 2 * t * (1 - t) * cy + t * t * ay
        r = (1 - t) ** 2 * r0 + 2 * t * (1 - t) * r1 + t * t * r2
        d = np.hypot(grid_x - px, grid_y - py) - r
        near = d < dist
        dist, across = np.where(near, d, dist), np.where(near, (grid_x - px) / r, across)
    # 발: 뒤꿈치는 발목 아래, 앞코가 앞으로 나온 둥근 신발꼴
    length, thick = opt["foot"]
    c, s = math.cos(tilt), math.sin(tilt)
    for t in np.linspace(0, 1, 14):
        off = -0.12 * length + t * length
        px, py = ax + off * c, ay + off * s
        r = thick * (0.92 + 0.16 * math.sin(math.pi * t * 0.8))
        d = np.hypot(grid_x - px, grid_y - py) - r
        near = d < dist
        dist, across = np.where(near, d, dist), np.where(near, (py - grid_y) / r * 0.7, across)
    light, mid, dark, line = (np.array(opt[k], np.float32) for k in ("light", "mid", "dark", "line"))
    if side == 0:  # 먼 다리는 한 톤 어둡게
        light, mid, line = light * 0.3 + mid * 0.7, mid * 0.6 + dark * 0.4, line * 0.97
    lit = smooth(-0.75, 0.35, across)[..., None]
    color = dark * (1 - lit) + mid * lit
    lit = smooth(0.0, 0.6, across)[..., None]
    color = color * (1 - lit) + light * lit
    shine = (smooth(0.35, 0.5, across) * (1 - smooth(0.62, 0.78, across)) * smooth(1.0, 1.7, -dist))[..., None]
    color = color + (255 - color) * shine * (0.4 if side else 0.12)
    edge = smooth(-1.25, -0.45, dist)
    alpha = 1 - smooth(-0.12, 0.12, dist)
    if opt["front"] and side == 1:  # 몸통 앞에 놓이는 다리는 엉덩이 쪽을 몸에 녹인다
        root = smooth(hy - 4.5, hy + 3.5, grid_y)
        edge, alpha = edge * root, alpha * smooth(hy - 6.5, hy - 1.5, grid_y)
    color = color * (1 - edge[..., None]) + line * edge[..., None]
    return color, alpha


def sway(pose, i, opt):
    """원화 상체를 i번째 칸의 자세로 휜다. 모든 움직임이 8칸을 주기로 돌아 이음매가 없다."""
    turn = 2 * math.pi * i / 8
    y, x = np.mgrid[0:CELL, 0:CELL].astype(np.float32) + 0.5
    dx, dy = np.zeros_like(x), np.zeros_like(x)
    arm_zone = np.zeros_like(x)
    for (sx, sy), (hx, hy), degree in opt["arms"]:
        vx, vy = hx - sx, hy - sy
        along = np.clip(((x - sx) * vx + (y - sy) * vy) / (vx * vx + vy * vy), 0, 1.2)
        away = np.hypot(x - sx - along * vx, y - sy - along * vy)
        weight = smooth(0.02, 0.45, along) * (1 - smooth(6, 9, away)) * smooth(60, 64, y)  # 턱은 건드리지 않는다
        angle = math.radians(degree) * math.cos(turn - 0.35) * weight
        dx += (np.cos(angle) - 1) * (x - sx) - np.sin(angle) * (y - sy)
        dy += np.sin(angle) * (x - sx) + (np.cos(angle) - 1) * (y - sy)
        arm_zone = np.maximum(arm_zone, weight)
    if opt["hair"]:  # 머리에서 멀수록 크게, 늦게 따라오는 물결
        root, tip, low, amount = opt["hair"]
        far = smooth(root, tip, x) if root < tip else 1 - smooth(tip, root, x)
        weight = far * (1 - smooth(low - 3, low + 1, y)) * (1 - arm_zone)
        lag = turn - (root - x) / (root - tip) * 2.4
        dy += amount * weight * np.sin(lag)
        dx += amount * 0.35 * weight * np.cos(lag)
    else:  # 물방울이: 꼭지와 떨어진 물방울이 몸보다 늦게 흔들린다
        up = 1 - smooth(10, 46, y)
        dx += 3.4 * up * np.sin(turn - 1.1)
        drop = (1 - smooth(27, 32, x)) * (1 - smooth(22, 30, y))
        dy += 2.0 * drop * np.sin(2 * turn - 1.6)
    bx, by = opt["base"]
    height = (by - y) / by
    dx += opt["lean"] * height * math.sin(turn - 0.6)  # 디딘 발 쪽으로 기우뚱
    squash = -opt["squash"] * math.cos(2 * turn)  # 디딜 때 눌리고 지나갈 때 솟는다
    dy += -(by - y) * squash
    dx += -(x - bx) * squash * 0.8 * (1 - arm_zone)
    # 4배로 키워 휘고 다시 줄여 윤곽에 톱니가 생기지 않게 한다
    pre = pose.copy()
    pre[..., :3] *= pre[..., 3:] / 255
    big = np.clip(cv2.resize(pre, None, fx=4, fy=4, interpolation=cv2.INTER_CUBIC), 0, 255)
    wide = lambda m: cv2.resize(m.astype(np.float32), None, fx=4, fy=4, interpolation=cv2.INTER_LINEAR)
    bent = cv2.remap(big, wide(x - dx) * 4 - 0.5, wide(y - dy) * 4 - 0.5, cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
    bent = cv2.resize(bent, (CELL, CELL), interpolation=cv2.INTER_AREA)
    bent[..., :3] = np.where(bent[..., 3:] > 1, bent[..., :3] * 255 / np.maximum(bent[..., 3:], 1), 0).clip(0, 255)
    bent[..., 3] *= np.clip(opt["cut"](x) - y + 0.5, 0, 1)  # 옛 다리 그림은 휜 뒤에 잘라야 이음매가 안 생긴다
    return bent


def over(canvas, color, alpha):
    a = alpha[..., None]
    canvas[..., :3] = color * a + canvas[..., :3] * (1 - a)  # 색은 불투명도를 곱해 둔 값
    canvas[..., 3:] = a + canvas[..., 3:] * (1 - a)


def build(name):
    opt = SPIRITS[name]
    pose = np.asarray(Image.open(ROOT / f"art/walk_sources/{name}_pose.png").convert("RGBA")).astype(np.float32)
    sheet = np.zeros((CELL, CELL * 8, 4), np.uint8)
    for i, bob in enumerate(BOB):
        canvas = np.zeros((SIZE[0] * SS, SIZE[1] * SS, 4), np.float32)
        near, far = i / 8, (i / 8 + 0.5) % 1
        over(canvas, *limb(far, 0, bob, opt))
        if not opt["front"]:
            over(canvas, *limb(near, 1, bob, opt))
        if opt["pelvis"]:
            px, py, rx, ry = opt["pelvis"]
            q = np.hypot((grid_x - px) / rx, (grid_y - py - bob) / ry)
            d = (q - 1) * min(rx, ry)
            side = smooth(-0.95, 0.1, (grid_x - px) / rx)[..., None]
            color = np.array(opt["mid"], np.float32) * (1 - side) + np.array(opt["light"], np.float32) * side
            edge = (smooth(-1.25, -0.45, d) * smooth(py + bob - 1, py + bob + 1, grid_y))[..., None]
            over(canvas, color * (1 - edge) + np.array(opt["line"], np.float32) * edge,
                 (1 - smooth(-0.12, 0.12, d)) * (grid_y > py + bob - 1.5))
        body, bent = np.zeros_like(pose), sway(pose, i, opt)
        body[max(bob, 0):CELL + min(bob, 0)] = bent[max(-bob, 0):CELL - max(bob, 0)]
        legs = shrink(canvas)
        a = body[..., 3:] / 255
        out = np.dstack([body[..., :3] * a, a]) + legs * (1 - a)
        if opt["front"]:
            front = np.zeros_like(canvas)
            over(front, *limb(near, 1, bob, opt))
            front = shrink(front)
            out = front + out * (1 - front[..., 3:])
        rgb = np.where(out[..., 3:] > 0.004, out[..., :3] / np.maximum(out[..., 3:], 0.004), 0)
        sheet[:, i * CELL:(i + 1) * CELL] = np.clip(np.dstack([rgb, out[..., 3:] * 255]), 0, 255).round()
    Image.fromarray(sheet).save(ROOT / f"assets/spirit_previews/{name}/walk.webp", quality=95, method=6)


if __name__ == "__main__":
    for spirit in SPIRITS:
        build(spirit)
        print(spirit)
