"""걷기 그림의 머리색을 초상화에 맞춤: 따뜻한 진한 색(머리·가죽, 색조 345~35°, 채도>0.45) 픽셀만 색조·채도·밝기 조정.
피부(채도 낮음)·초록 옷·크림 스카프는 그대로. 사용: python3 tools/art/match_walk_hair.py"""
import numpy as np
from PIL import Image

# 속성: (색조 더하기°, 채도 곱하기, 밝기 곱하기) — 초상화와 걷기 그림의 머리색 중앙값 차이로 정함
ADJUST = {"grass": (-3.0, 0.8, 1.12), "wind": (7.0, 0.95, 1.16)}


def adjust(path: str, dh: float, ks: float, kv: float = 1.0) -> None:
    a = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255.0
    rgb, al = a[..., :3], a[..., 3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    v = mx
    hh = np.where(h > 180, h - 360, h)                      # -15 ~ 35 처럼 이어지게
    # 부드러운 가중치: 따뜻한 색조 + 채도 0.45 이상 (가장자리는 서서히)
    w = np.clip((s - 0.4) / 0.1, 0, 1) * np.clip((35 - hh) / 6, 0, 1) * np.clip((hh + 15) / 6, 0, 1) * (al > 0)
    h2 = (hh + dh * w) % 360
    s2 = np.clip(s * (1 + (ks - 1) * w), 0, 1)
    v = np.clip(v * (1 + (kv - 1) * w), 0, 1)
    # HSV → RGB
    c = v * s2
    x = c * (1 - np.abs((h2 / 60) % 2 - 1))
    m = v - c
    k = (h2 // 60).astype(int)
    rp = np.select([k == 0, k == 1, k == 2, k == 3, k == 4, k == 5], [c, x, 0, 0, x, c])
    gp = np.select([k == 0, k == 1, k == 2, k == 3, k == 4, k == 5], [x, c, c, x, 0, 0])
    bp = np.select([k == 0, k == 1, k == 2, k == 3, k == 4, k == 5], [0, 0, x, c, c, x])
    out = np.dstack([rp + m, gp + m, bp + m, al])
    Image.fromarray((np.clip(out, 0, 1) * 255).round().astype(np.uint8), "RGBA").save(path)


for el, (dh, ks, kv) in ADJUST.items():
    for suffix in ("", "_64"):
        adjust(f"assets/sprites/summoner_walk/{el}{suffix}.png", dh, ks, kv)
        print("adjusted", el, suffix)
