"""카일(불 정령사) 걷기 원본의 망치 손잡이 보정: 손 뒤로 튀어나온 손잡이 토막(+금색 끝마개)을 지워
'망치 머리 바로 아래를 쥐고 나머지 손잡이는 팔·몸 뒤에 가려진' 모양으로. 잘린 장갑 쪽엔 검은 외곽선.
결과: art/concepts/walk/fire_fixed.png (원본은 그대로). 사용: python3 tools/art/fix_fire_hammer.py"""
import numpy as np
from PIL import Image

SRC = "art/concepts/walk/fire_src.jpg"
CUTS = [0, 129, 251, 378, 482, 606, 748, 888, 1024]
GRIP_LEN = 7      # 끝마개 오른쪽 끝에서 장갑까지 보이는 손잡이 길이(px)

im = np.asarray(Image.open(SRC).convert("RGB")).astype(int)
out = im.copy()
for i in range(8):
    x0 = CUTS[i]
    t = im[:, x0:CUTS[i + 1]]
    r, g, b = t[..., 0], t[..., 1], t[..., 2]
    # 금색 끝마개: 손잡이 높이(55~90)·프레임 왼쪽(45px 안)의 금빛 덩어리
    gold = (r > 190) & (g > 130) & (b < 120) & (r - b > 90)
    region = np.zeros_like(gold)
    region[55:90, :45] = True
    ys, xs = np.nonzero(gold & region)
    if len(xs) == 0:
        print(i, "끝마개 못 찾음")
        continue
    left, right = xs.min(), xs.max()
    top, bot = ys.min(), ys.max()
    cut = right + GRIP_LEN
    dark = t.mean(-1) < 110
    y0, y1 = top - 8, bot + 9
    # 지우기: 끝마개 테두리 바깥까지 ~ 장갑 직전, 손잡이 높이만 (위 망치 머리·아래 망토는 그대로)
    out[y0:y1, x0 + max(0, left - 10):x0 + cut] = 255
    # 잘린 장갑 왼쪽 끝 외곽선 (장갑이 있는 줄만)
    for y in range(y0, y1):
        if dark[y, cut] or dark[y, cut + 1] or dark[y, cut + 2]:
            out[y, x0 + cut] = (35, 22, 18)
            out[y, x0 + cut + 1] = np.minimum(out[y, x0 + cut + 1], (70, 48, 38))
    print(i, "끝마개 x%d~%d y%d~%d → x%d까지 지움" % (left, right, top, bot, cut))
Image.fromarray(out.astype(np.uint8)).save(SRC.replace("_src.jpg", "_fixed.png"))
