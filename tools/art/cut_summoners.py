"""정령사 일러스트(2×2 한 장, 흰 배경)를 잘라 초상화로: 가장자리에서 이어진 흰 배경만 투명(눈·털 등 안쪽 흰색은 유지),
경계는 부드럽게, 512×512 가운데 아래 정렬. 사용: python3 tools/art/cut_summoners.py 원본.jpg 출력폴더"""
import sys
import numpy as np
from PIL import Image, ImageFilter
from collections import deque

BIG_HOLE = 15000      # 사방이 막힌 흰 영역이 이보다 크면 배경 (활과 시위 사이 등). 낫 날·눈·깃털은 이보다 작다


def label(mask):
    """4방향 연결 영역 번호 매기기 → (번호 배열, 크기 목록)"""
    h, w = mask.shape
    lab = np.zeros((h, w), np.int32)
    sizes = [0]
    n = 0
    for y0 in range(h):
        for x0 in np.nonzero(mask[y0] & (lab[y0] == 0))[0]:
            if lab[y0, x0]:
                continue
            n += 1
            lab[y0, x0] = n
            q = deque([(y0, x0)])
            c = 0
            while q:
                y, x = q.popleft()
                c += 1
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = n
                        q.append((ny, nx))
            sizes.append(c)
    return lab, sizes

ORDER = [("fire", 0, 0, True), ("water", 1, 0, False), ("grass", 0, 1, False), ("wind", 1, 1, False)]  # (속성, 열, 행, 좌우반전)


def cut(tile: Image.Image, big_hole: int = BIG_HOLE) -> Image.Image:
    a = np.asarray(tile).astype(np.int16)
    h, w, _ = a.shape
    mx, mn = a.max(axis=2), a.min(axis=2)
    whiteish = (mn > 222) & ((mx - mn) < 30)          # 배경(종이) 색: 밝고 무채색
    bg = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if whiteish[y, x] and not bg[y, x]:
                bg[y, x] = True; q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if whiteish[y, x] and not bg[y, x]:
                bg[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and whiteish[ny, nx]:
                bg[ny, nx] = True; q.append((ny, nx))
    # 사방이 막힌 큰 흰 영역도 배경
    lab, sizes = label(whiteish & ~bg)
    for i, sz in enumerate(sizes):
        if i and sz > big_hole:
            bg |= lab == i
    # 칸 테두리에 닿은 그림 조각 = 이웃 칸 캐릭터의 일부 → 지움
    #  (본체도 테두리에 닿을 수 있으니, 가장 큰 덩어리의 5%보다 작은 조각만)
    fg_lab, fg_sizes = label(~bg)
    biggest = max(fg_sizes) if fg_sizes else 0
    edge_ids = set(np.unique(np.concatenate([fg_lab[0], fg_lab[-1], fg_lab[:, 0], fg_lab[:, -1]]))) - {0}
    for i in edge_ids:
        if fg_sizes[i] < biggest * 0.05:
            bg |= fg_lab == i
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    # 경계 부드럽게: 배경과 맞닿은 밝은 테두리 픽셀은 밝기에 따라 반투명
    am = Image.fromarray(alpha).filter(ImageFilter.MinFilter(3))
    edge = (np.asarray(am) == 0) & (alpha == 255)
    light = (mn - 150).clip(0, 105) / 105.0
    alpha = np.where(edge, (255 * (1.0 - light * 0.85)).astype(np.uint8), alpha)
    alpha = np.asarray(Image.fromarray(alpha).filter(ImageFilter.GaussianBlur(0.6)))
    rgba = np.dstack([a.astype(np.uint8), alpha])
    return Image.fromarray(rgba, "RGBA")


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    im = Image.open(src).convert("RGB")
    W, H = im.size
    for el, cx, cy, flip in ORDER:
        tile = im.crop((cx * W // 2, cy * H // 2, (cx + 1) * W // 2, (cy + 1) * H // 2))
        r = cut(tile)
        # 작은 잡티(떨어진 파편) 무시하고 본체 경계 상자
        bbox = r.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        r = r.crop(bbox)
        if flip:
            r = r.transpose(Image.FLIP_LEFT_RIGHT)   # 모두 오른쪽을 보게 (대화창·전투에서 상대를 향함)
        k = min(476 / r.width, 476 / r.height)
        r = r.resize((int(r.width * k), int(r.height * k)), Image.LANCZOS)
        canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        canvas.alpha_composite(r, ((512 - r.width) // 2, 494 - r.height))
        canvas.save(f"{out}/summoner_{el}.png")
        print(el, r.size)
