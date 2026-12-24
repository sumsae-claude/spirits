"""물방울 계열 5기술의 시전자·이펙트 시트를 원본 영상에서 다시 뽑는다.

예전 시트는 합성 상대(송사리)를 지우려고 이펙트를 사각형으로 도려냈다.
여기서는 송사리 실루엣만 지우고 주변 물로 메운 뒤, 전투창(시전자 기준 y -121~87) 안에
이펙트 전체가 들어오도록 바닥 쪽만 살짝 눌러 담는다.

실행: python tools/art/attack_fx_water.py   (ffmpeg, numpy, opencv-python-headless, Pillow)
"""
import json
import math
import subprocess
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art/attack_sources"
OUT = ROOT / "assets/spirit_previews"
SCALE = 0.572                      # 원본 1px → 게임 px
OX, OY = -85, -140                 # 원본 왼쪽 위의 게임 좌표 (시전자 기준)
TOP, BOTTOM = -121, 87             # 전투 이펙트 층의 세로 범위
CAST_W, FX_W = 220, 494

# frames: 프레임 수, step: 원본 간격, reach: 이펙트가 송사리에 닿는 프레임, impact: 명중,
# hidden: 송사리가 물에 완전히 덮인 구간, late: 물이 가라앉아 송사리가 다시 드러나는 프레임,
# squash: (이 y부터 아래를 누름, 원래 최저점)
MOVES = {
    "tidesprite/water_lance": dict(frames=48, step=2.0, reach=20, impact=24, hidden=None, late=33, squash=(50, 106)),
    "tidesprite/tidal_crash": dict(frames=53, step=1.6, reach=25, impact=31, hidden=None, late=40, squash=(50, 97)),
    "tsunamisprite/tidal_crash": dict(frames=53, step=1.6, reach=20, impact=36, hidden=(38, 42), late=43, squash=(50, 109)),
    "tsunamisprite/great_tsunami": dict(frames=53, step=1.6, reach=22, impact=27, hidden=(27, 41), late=42, squash=(0, 137)),
    "dewdrop/drop_fall": dict(frames=53, step=1.6, reach=39, impact=41, hidden=(42, 45), late=48, squash=(50, 99)),
}


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def decode(path):
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height",
        "-of", "csv=p=0", str(path)], check=True, capture_output=True, text=True).stdout.strip().split(",")
    w, h = int(probe[0]), int(probe[1])
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, h, w, 3)


def backdrop(image):
    """단색에 가까운 배경을 2차 곡면으로 추정한다."""
    h, w = image.shape[:2]
    small = cv2.resize(image, (w // 8, h // 8), interpolation=cv2.INTER_AREA).astype(np.float32)

    def basis(rows, cols):
        y, x = np.mgrid[0:rows, 0:cols].astype(np.float32)
        x, y = x / cols, y / rows
        return np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)

    a, c = basis(*small.shape[:2]).reshape(-1, 6), small.reshape(-1, 3)
    border = np.ones(small.shape[:2], bool)
    border[3:-3, 3:-3] = False
    keep = np.abs(c - np.median(c[border.reshape(-1)], 0)).max(1) < 14
    for _ in range(4):
        k = np.linalg.lstsq(a[keep], c[keep], rcond=None)[0]
        keep = np.abs(a @ k - c).max(1) < 6
    return (basis(h, w) @ k).astype(np.float32)


def key(image, shadow_right=None):
    """배경을 뺀 RGBA (0~1, 색에 알파를 곱하지 않음)."""
    base, color = backdrop(image), image.astype(np.float32)
    diff = color - base
    dist = np.linalg.norm(diff, axis=2)
    need = np.maximum(diff / (255 - base), -diff / np.maximum(base, 1)).max(2)
    gy = np.arange(image.shape[0])[:, None] * SCALE + OY
    gx = np.arange(image.shape[1])[None, :]
    dark = (diff.max(2) < 8) & (diff.mean(2) < 0) & (np.abs(diff).max(2) < 50)
    shadow = dark & (gy > 66)
    if shadow_right is not None:
        shadow |= dark & (gy > 25) & (gx > shadow_right)
    red_drop = -diff[..., 0]       # 청록 물속·눈동자는 붉은 값이 배경보다 낮다 → 불투명
    solid = np.maximum(smooth(48, 88, dist), np.where(gy <= 66, smooth(8, 20, red_drop), smooth(20, 32, red_drop)))
    count, label, stats, _ = cv2.connectedComponentsWithStats((solid < 0.5).astype(np.uint8), connectivity=4)
    solid[np.isin(label, [i for i in range(1, count) if stats[i, 4] < 60])] = 1
    soft = np.clip(need - 0.05, 0, 1) * smooth(8, 18, dist)
    glow_floor = (gy > 70) & (need < 0.45) & (diff[..., 1] < 60)
    soft = np.where(glow_floor, soft * 0.2, soft)
    alpha = np.clip(np.maximum(solid, soft), 0, 1)
    alpha[shadow] = 0
    fore = (color - (1 - alpha[..., None]) * base) / np.maximum(alpha[..., None], 0.04)
    return np.dstack([np.clip(fore, 0, 255) / 255, alpha]).astype(np.float32)


class Fish:
    """첫 프레임에서 송사리를 떼어 이후 위치를 따라간다."""

    def __init__(self, first):
        mask = (key(first)[..., 3] > 0.4).astype(np.uint8)
        mask[:, :560] = 0
        _, label, stats, _ = cv2.connectedComponentsWithStats(mask)
        i = 1 + int(np.argmax(stats[1:, 4]))
        x, y, w, h = (int(v) for v in stats[i, :4])
        self.box = (x - 4, y - 4, x + w + 4, y + h + 4)
        x0, y0, x1, y1 = self.box
        self.mask = (label == i).astype(np.uint8)[y0:y1, x0:x1]
        self.image = first[y0:y1, x0:x1].astype(np.float32)
        self.at = (30, 30)

    def locate(self, image):
        x0, y0, x1, y1 = self.box
        area = image[y0 - 30:y1 + 30, x0 - 30:min(image.shape[1], x1 + 45)].astype(np.float32)
        score = cv2.matchTemplate(area, self.image, cv2.TM_SQDIFF, mask=self.mask.astype(np.float32))
        yy, xx = np.mgrid[0:score.shape[0], 0:score.shape[1]]
        score = np.sqrt(np.maximum(score, 0) / self.mask.sum() / 3) + 0.4 * np.hypot(xx - self.at[0], yy - self.at[1]) \
            + 0.3 * np.hypot(xx - 32, yy - 30)
        self.at = cv2.minMaxLoc(score.astype(np.float32))[2]
        full = np.zeros(image.shape[:2], np.uint8)
        px, py = x0 - 30 + self.at[0], y0 - 30 + self.at[1]
        part = self.mask[:, :min(self.mask.shape[1], image.shape[1] - px)]
        full[py:py + part.shape[0], px:px + part.shape[1]] = part
        return cv2.dilate(full, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 27)))


def fill(rgba, mask):
    """mask 자리를 둘레의 색과 불투명도로 번져 채운다."""
    pre = rgba.copy()
    pre[..., :3] *= pre[..., 3:]
    keep = (mask == 0).astype(np.float32)
    total, weight = np.zeros_like(pre), np.zeros_like(keep)
    for sigma, amount in ((4, 1.0), (10, 0.03), (26, 0.0006)):
        total += cv2.GaussianBlur(pre * keep[..., None], (0, 0), sigma) * amount
        weight += cv2.GaussianBlur(keep, (0, 0), sigma) * amount
    patch = total / np.maximum(weight[..., None], 1e-7)
    patch *= smooth(0.25, 0.6, patch[..., 3:])          # 둘레가 대부분 배경이면 비워 둔다
    edge = cv2.GaussianBlur(mask.astype(np.float32), (0, 0), 2.0)[..., None]
    out = pre * (1 - edge) + patch * edge
    out[..., :3] /= np.maximum(out[..., 3:], 0.02)
    return np.clip(out, 0, 1).astype(np.float32)


def to_game(rgba, squash=None, everywhere=False):
    """원본 → 게임 크기 (알파를 곱한 색). squash는 바닥 쪽 세로 압축."""
    pre = rgba.copy()
    pre[..., :3] *= pre[..., 3:]
    h, w = pre.shape[:2]
    small = cv2.resize(pre, (round(w * SCALE), round(h * SCALE)), interpolation=cv2.INTER_AREA)
    canvas = np.zeros((BOTTOM - TOP, FX_W, 4), np.float32)
    y, x = np.mgrid[0:canvas.shape[0], 0:FX_W].astype(np.float32)
    y += TOP
    source = y
    if squash is not None:
        start, lowest = squash
        ratio = (BOTTOM - 3 - start) / (lowest - start)
        pressed = np.where(y <= start, y, start + (y - start) / ratio)
        if everywhere:                                  # 화면 위로 넘는 물결도 함께 누른다
            pressed = np.where(y < -70, -70 + (y + 70) * (70 / 48), pressed)
            source = pressed
        else:
            amount = smooth(110 - OX, 170 - OX, x)      # 시전자 발밑은 그대로 둔다
            source = y + (pressed - y) * amount
    canvas = cv2.remap(small, x, (source - OY).astype(np.float32), cv2.INTER_LINEAR, borderValue=0)
    canvas *= 1 - smooth(BOTTOM - 5, BOTTOM - 1, y)[..., None]
    canvas *= 1 - smooth(FX_W - 14, FX_W - 1, x)[..., None]
    return canvas


def save(frames, path):
    h, w = frames[0].shape[:2]
    atlas = np.zeros((math.ceil(len(frames) / 5) * h, w * 5, 4), np.float32)
    for i, frame in enumerate(frames):
        atlas[i // 5 * h:(i // 5 + 1) * h, i % 5 * w:(i % 5 + 1) * w] = frame
    alpha = atlas[..., 3:]
    rgb = np.where(alpha > 0.004, atlas[..., :3] / np.maximum(alpha, 0.004), 0)
    data = (np.dstack([np.clip(rgb, 0, 1), np.where(alpha > 0.012, alpha, 0)]) * 255).round().astype(np.uint8)
    Image.fromarray(data, "RGBA").save(path, quality=90, method=4, exact=False)


def build(move):
    cfg = MOVES[move]
    video = decode(SRC / (move.replace("/", "_") + ".mp4"))
    loop = move == "tsunamisprite/great_tsunami"
    fish = Fish(video[0])
    casts, effects = [], []
    ys, xs = np.mgrid[0:video.shape[1], 0:video.shape[2]].astype(np.float32)
    gx, gy = xs * SCALE + OX, ys * SCALE + OY
    if loop:
        # 고리는 시전자 둘레를 돈다. 몸통 영역만 시전자 층에 남긴다.
        body = 1 - smooth(0.92, 1.02, (np.abs((gx - 24) / 101) ** 2.4 + np.abs((gy - 4) / 90) ** 2.4))
    for f in range(cfg["frames"]):
        image = video[min(len(video) - 1, round(f * cfg["step"]))]
        rgba = key(image, 540)
        hidden = cfg["hidden"]
        if f < cfg["reach"]:
            if loop:
                rgba[285:378, 590:776, 3] = 0
            else:
                rgba[270:410, 560:810, 3] = 0
        elif f >= cfg["late"]:
            rgba[..., 3] *= smooth(0.8, 1.15, ((xs - 698) / 112) ** 2 + ((ys - 325) / 62) ** 2)
        elif hidden is None or not hidden[0] <= f <= hidden[1]:
            rgba = fill(rgba, fish.locate(image))
        # 끝으로 갈수록 남은 물결을 사라지게 한다
        tail = 1 - float(smooth(cfg["frames"] - 8, cfg["frames"] - 1, f))
        # 두 층을 겹쳤을 때 원본과 같은 불투명도가 되도록 나눈다
        share = body if loop else 1 - smooth(116, 132, gx)
        cast, effect, whole = rgba.copy(), rgba.copy(), rgba[..., 3]
        cast[..., 3] = whole * share
        effect[..., 3] = np.where(share < 0.999, (whole - cast[..., 3]) / np.maximum(1 - cast[..., 3], 0.001), 0)
        casts.append(to_game(cast)[:, :CAST_W])
        effects.append(to_game(effect, cfg["squash"], loop) * tail)
    folder, skill = move.split("/")
    save(casts, OUT / folder / f"{skill}.webp")
    save(effects, OUT / folder / f"{skill}_vfx.webp")
    return move


def main():
    with ProcessPoolExecutor() as pool:
        for move in pool.map(build, MOVES):
            print(move)
    path = ROOT / "data/spirit_previews.json"
    data = json.loads(path.read_text())
    for move in MOVES:
        spirit, skill = move.split("/")
        entry = data[spirit]["casts"][skill]
        entry.update(frame_width=CAST_W, frame_height=BOTTOM - TOP, offset_x=float(OX), offset_y=float(TOP))
        entry["effect"].update(frame_width=FX_W, frame_height=BOTTOM - TOP, offset_x=float(OX), offset_y=float(TOP))
    path.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")


if __name__ == "__main__":
    main()
