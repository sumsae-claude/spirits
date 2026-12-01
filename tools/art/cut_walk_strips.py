"""정령사 걷기 프레임 띠(가로 8프레임, 흰 배경) → 128×128 × 8 투명 띠 PNG.
 - 프레임 경계: k×(너비/8) 근처에서 그림이 가장 적은 세로줄 (망치 등이 칸을 넘어도 잘리지 않게)
 - 배경: 가장자리와 이어진 흰색만 투명 (cut_summoners.py와 같은 방식), 이웃 프레임 조각 제거
 - 정렬: 가로는 머리(위 45%) 중심, 세로는 원본 그대로 (걸을 때 출렁임 유지) → 8프레임 공통 상자로 잘라 128 칸에 맞춤
사용: python3 tools/art/cut_walk_strips.py 원본.jpg 결과.png"""
import sys
import numpy as np
from PIL import Image
sys.path.insert(0, "tools/art")
from cut_summoners import cut   # noqa: E402

FRAMES = 8
CELL = 128
HOLE = 95      # 작은 그림이라 막힌 흰 영역 기준도 작게 (활 안쪽 ~115px은 지우고 깃털 ~70px·눈동자는 남김)

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(int)
W, H = im.size
ink = (a.min(2) < 215).sum(0)
cuts = [0]
step = W / FRAMES
for k in range(1, FRAMES):
    lo, hi = int(k * step - 34), int(k * step + 34)
    cuts.append(lo + int(np.argmin(ink[lo:hi])))
cuts.append(W)
frames = []
for k in range(FRAMES):
    tile = im.crop((cuts[k], 0, cuts[k + 1], H))
    r = np.asarray(cut(tile, HOLE)).copy()
    alpha = r[..., 3]
    ys, xs = np.nonzero(alpha > 40)
    top = ys.min()
    head = (ys < top + (ys.max() - top) * 0.45)
    hx = xs[head].mean()
    frames.append((r, hx))
# 머리 중심을 같은 x에 두고 겹쳐 놓을 때의 공통 상자
left = min(-hx for _, hx in frames)
right = max(r.shape[1] - hx for r, hx in frames)
cw = int(np.ceil(right - left))
canvas = []
for r, hx in frames:
    c = np.zeros((H, cw, 4), np.uint8)
    ox = int(round(-left - hx))
    c[:, ox:ox + r.shape[1]] = np.maximum(c[:, ox:ox + r.shape[1]], r)
    canvas.append(c)
stack = np.maximum.reduce([c[..., 3] for c in canvas])
ys, xs = np.nonzero(stack > 40)
box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
bw, bh = box[2] - box[0], box[3] - box[1]
k = min((CELL - 4) / bw, (CELL - 4) / bh)
out = Image.new("RGBA", (CELL * FRAMES, CELL), (0, 0, 0, 0))
for i, c in enumerate(canvas):
    f = Image.fromarray(c, "RGBA").crop(box)
    f = f.resize((max(1, int(bw * k)), max(1, int(bh * k))), Image.LANCZOS)
    out.alpha_composite(f, (i * CELL + (CELL - f.width) // 2, CELL - 2 - f.height))
out.save(dst)
# 작게 그리는 곳(전투 맵·지도 말·아이콘, 최근접 필터)용 64px 띠
small = out.resize((CELL // 2 * FRAMES, CELL // 2), Image.LANCZOS)
small.save(dst.replace(".png", "_64.png"))
print(dst, "cuts", cuts, "box", box)
