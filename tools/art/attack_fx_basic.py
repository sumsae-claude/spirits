"""기본 공격을 기술과 같은 화풍으로 만든다: 선으로 그은 투사체 대신 이미 그려 둔 불꽃·물 그림을 작게 쓴다.

    python3 tools/art/attack_fx_basic.py            # 전부
    python3 tools/art/attack_fx_basic.py ashfox

시전자 동작은 그 정령의 기술 시트에서 고르고, 필요하면 상대 앞까지 옮긴다.
크기는 1단계 < 2단계 < 3단계 < 같은 정령의 기술 순서를 지킨다. 좌표는 시전자 기준 게임 픽셀.
"""
import json
import os
import sys
import fcntl
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import attack_fx_fire as fx
from attack_fx_fire import put, fly, boom, smooth, burst_frame, X0, X1, Y0, Y1, RATE, FRAMES

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(os.environ.get("SPIRITS_OUT", ROOT))
ASSETS = ROOT / "assets/spirit_previews"
DATA = json.loads((ROOT / "data/spirit_previews.json").read_text())


def cell(key, f, vfx=False):
    """시트 한 칸을 색에 불투명도를 곱한 RGBA로 읽는다."""
    k, c = key.split("/")
    info = DATA[k]["casts"][c]
    info = info["effect"] if vfx else info
    src = ROOT / f"art/attack_sources/cast/{k}_basic.webp"
    path = src if c == "basic" and not vfx and src.exists() else ASSETS / k / f"{c}{'_vfx' if vfx else ''}.webp"
    w, h = info["frame_width"], info["frame_height"]
    im = Image.open(path).convert("RGBA").crop((f % 5 * w, f // 5 * h, f % 5 * w + w, f // 5 * h + h))
    a = np.asarray(im).astype(np.float32).copy()
    a[..., :3] *= a[..., 3:] / 255
    return a, info


def piece(key, f, box):
    a, _ = cell(key, f, True)
    x0, y0, x1, y1 = box
    return a[y0:y1, x0:x1]


def trim(a):
    ys, xs = np.nonzero(a[..., 3].max(1) > 20)[0], np.nonzero(a[..., 3].max(0) > 20)[0]
    return a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]


CRESCENT = trim(cell("babygator/current_slash", 22, True)[0])  # 거품이 이는 두툼한 물날
def largest(a, grow=2, thin=0):
    """가장 큰 덩이만 남긴다. thin이면 그보다 가는 선은 끊어 낸다."""
    solid = a[..., 3] > 60
    lab, n = nd.label(nd.binary_erosion(solid, iterations=thin) if thin else solid)
    main = lab == 1 + int(np.argmax(nd.sum(lab > 0, lab, np.arange(1, n + 1))))
    return a * nd.binary_dilation(main, iterations=grow + thin)[..., None]


ORB = trim(largest(cell("dewdrop/drop_fall", 27, True)[0]))


def blade(c, at, height, angle=0.0, opacity=1.0):
    h, w = CRESCENT.shape[:2]
    put(c, CRESCENT, at, height * w / h, angle, opacity, pivot=(0.85, 0.5))


def crown(c, t, at, t0, width, span=12):
    q = (t - t0) / span
    if 0 <= q < 1:
        put(c, piece("mistwhale/splash", 12 + int(q * 8.99), (225, 30, 364, 125)), at, width * (0.7 + 0.3 * smooth(0, 0.15, q)),
            opacity=1 - smooth(0.85, 1, q), pivot=(0.48, 0.62))


def surge(c, t, at, t0, width, span=14):
    """대해일의 물마루가 솟았다 꺼진다."""
    q = (t - t0) / span
    if 0 <= q < 1:
        img = fx.feather(piece("tsunamisprite/great_tsunami", 38 + int(q * 13.99), (222, 0, 494, 208)), 8, 0, 0, 0)
        put(c, img, at, width * 272 / 194, opacity=1 - smooth(0.85, 1, q), pivot=(0.6, 0.62))


def violet(c, t, at, t0, width, span):
    q = (t - t0) / span
    if 0 <= q < 1:
        img = burst_frame("burst_ghost", round(38 + 54 * q)).copy()
        r, g, b, a = [img[..., i] for i in range(4)]
        img = np.dstack([(g * 0.72 + r * 0.3), g * 0.42 + r * 0.4, np.maximum(b, g) * 1.05, a]).clip(0, 255)
        put(c, img, at, width, opacity=1 - smooth(0.8, 1, q))


HIT = 20


def v_ashfox(c, t):
    boom(c, t, "burst_ember", (332, -2), HIT, 175, 46, 90, 9)


def v_crimsonfox(c, t):
    boom(c, t, "burst_crimson", (320, -6), HIT, 150, 31, 92, 12)


def v_heavenfox(c, t):
    boom(c, t, "burst_ember", (330, -10), HIT, 285, 46, 92, 13)


def v_torchimp(c, t):
    fly(c, t, "burst_ember", (50, -36), (320, 0), 13, HIT, 105, arc=26)
    boom(c, t, "burst_ember", (326, 0), HIT, 175, 46, 90, 9)


def v_wispimp(c, t):
    boom(c, t, "burst_ghost", (322, -4), HIT, 150, 40, 92, 11)


def v_soulking(c, t):
    fly(c, t, "burst_blaze", (52, -6), (322, -8), 13, HIT, 140)
    boom(c, t, "burst_blaze", (326, -10), HIT, 165, 38, 94, 13)


def v_tidesprite(c, t):
    if 12 <= t < 20:
        q = (t - 12) / 8
        for lag, size in ((0.2, 15), (0.1, 23), (0, 40)):  # 큰 물방울 뒤로 작은 방울이 따라간다
            v = q - lag
            if v >= 0:
                put(c, ORB, (56 + 264 * v, -4 - 40 * v * (1 - v) + lag * 30), size * (0.75 + 0.25 * smooth(0, 0.3, v)), opacity=smooth(-0.1, 0.1, v))
    crown(c, t, (326, 18), 19.6, 118)


def v_tsunamisprite(c, t):
    if 14 <= t < 20:
        q = (t - 14) / 6
        blade(c, (56 + 268 * q, -8), 74 + 14 * q, opacity=smooth(-0.1, 0.12, q))
    surge(c, t, (326, 12), 19.6, 125)


def v_streamserpent(c, t):
    crown(c, t, (330, 14), 18.6, 132)


def v_lightdragon(c, t):
    surge(c, t, (326, 12), 19, 140)


def v_jellyking(c, t):
    violet(c, t, (326, -6), 18.6, 165, 13)


def v_swampgator(c, t):
    if 19 <= t < 25:
        q = (t - 19) / 6
        blade(c, (306 + 34 * q, -16), 96, -0.15, 1 - smooth(0.45, 1, q))
    surge(c, t, (330, 14), 20, 135)


def path(*steps):
    """(시트 칸, 앞으로 간 거리, 높이) 마디를 이어 40칸 동작을 만든다. steps: (t, frame, dx, dy)"""
    out = []
    for f in range(FRAMES):
        i = max(k for k, s in enumerate(steps) if s[0] <= f)
        a = steps[i]
        b = steps[min(i + 1, len(steps) - 1)]
        q = (f - a[0]) / max(1, b[0] - a[0])
        out.append((a[1], a[2] + (b[2] - a[2]) * q, a[3] + (b[3] - a[3]) * q))
    return out


def dash(source, windup, leap, strike, back, idle, reach, lift=14):
    """웅크렸다가 뛰어들어 부딪히고 튕겨 돌아온다."""
    s, n = [], len(windup)
    for i, f in enumerate(windup):
        s.append((round(i * 15 / n), f, -6 * i / n if i else 0, 0))
    s += [(15, leap[0], -6, 0), (17, leap[-1], reach * 0.45, -lift), (20, strike, reach, 0), (23, strike, reach - 6, 0),
          (24, back[0], reach - 14, -4), (28, back[-1], reach * 0.45, -lift), (32, idle[0], 0, 0)]
    s += [(32 + round((i + 1) * 8 / (len(idle) + 1)), f, 0, 0) for i, f in enumerate(idle[1:])]
    return source, path(*s)


def stand(source, frames):
    return source, path(*[(t, f, 0, 0) for t, f in frames])


# 이펙트 함수, 이펙트 시작 칸, 명중 칸, 길이(초), 시전자 동작(None이면 기존 시트 그대로)
MOVES = {
    "ashfox": (v_ashfox, 19, 20, 1.5, dash("ashfox/spark", [0, 5, 11, 17, 18, 19], [24, 25], 25, [26, 27], [31, 34, 37], 208)),
    "crimsonfox": (v_crimsonfox, 19, 20, 1.55, dash("crimsonfox/flame_burst", [0, 3, 5, 6, 8], [18, 19], 19, [25, 28], [31, 34, 37], 246, 18)),
    "heavenfox": (v_heavenfox, 19, 20, 1.6, dash("heavenfox/inferno", [0, 4, 8, 10, 11], [13, 14], 15, [28, 30], [32, 35, 38], 228, 20)),
    "torchimp": (v_torchimp, 13, 20, 1.5, stand("torchimp/wisp_light", [(0, 0), (3, 3), (6, 5), (9, 7), (12, 26), (15, 28), (22, 30), (27, 33), (32, 36), (36, 38)])),
    "wispimp": (v_wispimp, 19, 20, 1.55, dash("wispimp/ghost_fire", [0, 3, 5, 8, 11], [12, 13], 17, [25, 28], [31, 34, 37], 214, 12)),
    "soulking": (v_soulking, 13, 20, 1.6, stand("soulking/soul_blaze", [(0, 0), (3, 2), (6, 4), (9, 5), (12, 30), (14, 31), (22, 32), (26, 34), (31, 36), (35, 38)])),
    "tidesprite": (v_tidesprite, 12, 20, None, None),
    "tsunamisprite": (v_tsunamisprite, 14, 20, None, None),
    "streamserpent": (v_streamserpent, 18, 19, None, None),
    "lightdragon": (v_lightdragon, 18, 19, None, "blade"),
    "jellyking": (v_jellyking, 18, 19, None, None),
    "swampgator": (v_swampgator, 19, 20, None, None),
}


def save(cells, path):
    h, w = cells[0].shape[:2]
    sheet = np.zeros((-(-len(cells) // 5) * h, 5 * w, 4), np.float32)
    for i, c in enumerate(cells):
        sheet[i // 5 * h:i // 5 * h + h, i % 5 * w:i % 5 * w + w] = c
    a = sheet[..., 3:]
    sheet[..., :3] = np.where(a > 0, sheet[..., :3] * 255 / np.maximum(a, 1), 0)
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet.clip(0, 255).round().astype(np.uint8)).save(path, quality=92, method=4, exact=False)


def bounds(cells, step=1):
    hit = np.max([c[..., 3] for c in cells], 0) > 3
    ys, xs = np.nonzero(hit.any(1))[0], np.nonzero(hit.any(0))[0]
    return max(0, xs[0] - 3), max(0, ys[0] - 3), min(hit.shape[1], xs[-1] + 4), min(hit.shape[0], ys[-1] + 4)


def caster(plan):
    """기술 시트의 칸을 옮겨 새 시전 시트를 만든다."""
    key, steps = plan
    X, Y, W, H = -110, -121, 604, 208
    cells = []
    for f, dx, dy in steps:
        src, info = cell(key, f)
        big = np.zeros((H, W, 4), np.float32)
        ox, oy = info["offset_x"] - X + dx, info["offset_y"] - Y + dy
        ix, iy = int(np.floor(ox)), int(np.floor(oy))
        moved = nd.shift(np.pad(src, ((0, 1), (0, 1), (0, 0))), (oy - iy, ox - ix, 0), order=1)
        h, w = moved.shape[:2]
        w, h = min(w, W - ix), min(h, H - iy)
        big[iy:iy + h, ix:ix + w] = moved[:h, :w]
        cells.append(big)
    x0, y0, x1, y1 = bounds(cells)
    return [c[y0:y1, x0:x1] for c in cells], X + x0, Y + y0


def dragon():
    """광룡 시트에 구워진 네온 궤적과 보라색 테두리를 걷어 낸다. 물보라는 이펙트 층이 맡는다."""
    cells = []
    for f in range(FRAMES):
        c, _ = cell("lightdragon/basic", 14 if 15 <= f <= 18 else f)
        if 19 <= f <= 23:
            r, g, b, a = [c[..., i] for i in range(4)]
            lab, n = nd.label((a > 200) & (b > 215) & (g > 200) & (r < 235))
            size = nd.sum(lab > 0, lab, np.arange(1, n + 1)) if n else np.zeros(1)
            if size.max() > 700:
                core = lab == 1 + int(np.argmax(size))
                xs = np.nonzero(core)[1]
                c[nd.binary_dilation(core, iterations=6)] = 0
                c[nd.binary_dilation(core, iterations=26) & (r * 1.05 > g) & (b > g)] = 0
                c[:, xs.max() - 8:] = 0
                keep = largest(c, 3, 2)
                top = np.arange(c.shape[0])[:, None] < np.nonzero(largest(c, 0, 5)[..., 3].any(1))[0][0] - 4
                c[:] = np.where(top[..., None], 0, keep)
        cells.append(c)
    return cells


def build(name):
    paint, start, impact, seconds, plan = MOVES[name]
    old = DATA[name]["casts"].get("basic")
    info = dict(old) if old else {}
    here = OUT / "assets/spirit_previews" / name
    if plan == "blade":
        save(dragon(), here / "basic.webp")
    elif plan:
        cells, ox, oy = caster(plan)
        save(cells, here / "basic.webp")
        info = {"frame_width": cells[0].shape[1], "frame_height": cells[0].shape[0], "frames": FRAMES, "offset_x": int(ox), "offset_y": int(oy),
                "seconds": seconds, "release": start / FRAMES, "impact": impact / FRAMES, "sync_hit": True}
    total = info["frames"]
    cells = []
    for i in range((total - start) * RATE):
        c = np.zeros((Y1 - Y0, X1 - X0, 4), np.float32)
        paint(c, start + (i + 0.5) / RATE)
        cells.append(c)
    while cells[-1][..., 3].max() < 4:
        cells.pop()
    x0, y0, x1, y1 = bounds(cells)
    save([c[y0:y1, x0:x1] for c in cells], here / "basic_vfx.webp")
    info["effect"] = {"frame_width": int(x1 - x0), "frame_height": int(y1 - y0), "frames": len(cells), "offset_x": int(X0 + x0),
                      "offset_y": int(Y0 + y0), "start_frame": start, "impact_frame": (impact - start) * RATE, "rate": RATE}
    target = OUT / "data/spirit_previews.json"
    with open(target, "r+") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        data = json.load(f)
        data[name]["casts"]["basic"] = info
        f.seek(0)
        f.write(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")
        f.truncate()
    print(name, info["frame_width"], info["frame_height"], info["effect"])


if __name__ == "__main__":
    for name in sys.argv[1:] or MOVES:
        build(name)
