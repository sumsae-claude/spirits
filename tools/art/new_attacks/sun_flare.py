"""태양콩 '태양 불꽃': 햇빛을 손에 모으는 원본 영상에서 긴 빛줄기가 나오기 전까지만 쓰고,
손에서 떠오른 태양이 몸 앞에서 이글거리다 폭발하게 한다.
python3 sun_flare.py <원본.mp4> <fire_motion 폴더>  → sunbean/solar_flare_v2.webp (5열, 360×208, 39칸, 몸 중심 x=90)"""
import sys, cv2, numpy as np
from PIL import Image
v = cv2.VideoCapture(sys.argv[1]); Q = sys.argv[2] + '/'; K = []
while len(K) < 36: K.append(v.read()[1][..., ::-1].astype(np.float32))
def cut(f):
    H, W = f.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; e = np.zeros((H, W), bool); e[:16] = e[-16:] = 1; e[:, :16] = e[:, -16:] = 1
    C = np.linalg.lstsq(np.stack([np.ones(e.sum()), xx[e] / W, yy[e] / H], 1), f[e], rcond=None)[0]; bg = C[0] + (xx / W)[..., None] * C[1] + (yy / H)[..., None] * C[2]
    d = f - bg; warm = (f[..., 0] - f[..., 2])                       # 몸은 노랑·갈색, 배경은 파랑
    s = ((warm > 30) & (np.linalg.norm(d, axis=-1) > 95)).astype(np.uint8); n, l, st, _ = cv2.connectedComponentsWithStats(s); s = (l == 1 + np.argmax(st[1:, 4])).astype(np.uint8)
    n, l, st, _ = cv2.connectedComponentsWithStats(1 - s, connectivity=4)
    for q in range(1, n):
        if st[q, 4] < 200: s[l == q] = 1
    b = cv2.GaussianBlur(cv2.erode(s, np.ones((2, 2))).astype(np.float32), (0, 0), .8)[..., None]
    L = np.maximum(d - 9, 0); L[..., 2] = np.minimum(L[..., 2], L[..., 1] * .7); a = np.clip(L.max(-1, keepdims=True) * 1.5 / 255, 0, 1); a[a < .03] = 0      # 나머지는 빛으로만 더한다
    c = f.copy(); ed = b[..., 0] < .97; c[..., 2] = np.where(ed, np.minimum(c[..., 2], c[..., 1] * .85), c[..., 2])
    lc = L / np.maximum(L.max(-1, keepdims=True), 1) * 255
    A = b + a * (1 - b); return np.dstack([c * b + lc * a * (1 - b), A * 255])          # 알파를 곱한 색
order = list(range(0, 34, 2)) + [34, 34, 33, 32, 33, 32, 33, 32, 33, 32, 31, 30, 29] + list(range(26, 0, -3)); F = {k: cut(K[k]) for k in set(order)}
q = F[0][..., 3] > 128; ys, xs = np.nonzero(q); y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
pt = np.asarray(Image.open(Q + 'sunbean/portrait.webp'))[..., 3] > 128; r = np.nonzero(pt.sum(1) > 2)[0]; Z = (r[-1] + 1 - r[0]) * .4375 / (y1 - y0); cx = (x0 + x1) / 2
def sun(R, ang, op, burst=0., cr=3):
    """반지름 R의 태양: 불꽃 왕관 두 겹이 엇갈려 돌고 가운데는 하얗게 빛난다. 192칸 기준, 알파를 곱한 색."""
    C = np.zeros((208, 208, 4), np.float32); yy, xx = np.mgrid[0:208, 0:208] - 104.; d = np.hypot(xx, yy); st = lambda x, p, q: np.clip((x - p) / (q - p), 0, 1)
    def over(rgb, a):
        a = np.clip(a, 0, 1)[..., None]; C[:] = np.dstack([np.broadcast_to(np.asarray(rgb, np.float32), (208, 208, 3)) * a, a * 255]) + C * (1 - a)
    over((255, 176, 40), (.5 - .5 * burst) * np.clip(1 - d / (R * 2.1), 0, 1) ** 1.6 * op)
    for sg, z, tint in ((1, 1.0, (1., .80, .5)), (-1.4, .8, (1., 1.05, .8))):
        c = cv2.warpAffine(crown[cr], cv2.getRotationMatrix2D((96, 96), ang * sg, R * z / 52) + np.float32([[0, 0, 8], [0, 0, 8]]), (208, 208), flags=cv2.INTER_CUBIC).clip(0, 255) * op
        c[..., :3] = np.minimum(c[..., :3] * np.float32(tint), c[..., 3:]); C[:] = c + C * (1 - c[..., 3:] / 255)
    t = d / (R * .62); wob = .06 * np.sin(6 * np.arctan2(yy, xx) + ang / 9); k = st(t + wob, 1.05, .82) * (1 - burst) * op
    col = np.stack([np.interp(t, (0, .45, .8, 1.05), q) for q in ((255, 255, 255, 250), (252, 236, 200, 140), (225, 140, 60, 20))], -1); over(col, k)
    return C
crown = []
for t in range(10):                                                 # 붉은 타격 효과를 금빛으로 물들여 왕관과 폭발에 쓴다
    c = np.asarray(Image.open(Q + 'impacts/scarlet_impact.png').convert('RGBA')).astype(np.float32)[:, t * 192:t * 192 + 192].copy(); c[..., 1] = np.clip(c[..., 1] * 1.25 + 25, 0, 255); c[..., :3] *= c[..., 3:] / 255; crown.append(c)
star = np.asarray(Image.open(Q + 'impacts/lotus_impact.png').convert('RGBA')).astype(np.float32); hit = order.index(34)
hx, hy = [(np.nonzero((F[32][..., :3].min(-1) > 215))[t]).mean() for t in (1, 0)]                 # 손에 든 빛의 중심
O = np.zeros((208 * ((len(order) + 4) // 5), 1800, 4), np.float32)
for n, k in enumerate(order):
    M = np.float32([[Z, 0, 90 - cx * Z], [0, Z, 200 - y1 * Z]]); c = cv2.warpAffine(F[k], M, (360, 208), flags=cv2.INTER_AREA)
    m = n - hit
    if 0 <= m < 4:                                                  # 손에서 햇살이 터진다
        s = star[:, :192].copy(); s[..., 3] *= (.8, 1, .6, .25)[m]; s[..., 2] = np.minimum(s[..., 2], s[..., 1] * .7); s[..., :3] *= s[..., 3:] / 255
        z = (.75, 1.0, 1.15, 1.25)[m]; px, py = hx * Z + 90 - cx * Z, hy * Z + 200 - y1 * Z
        s = cv2.warpAffine(s, np.float32([[z, 0, px - 96 * z], [0, z, py - 96 * z]]), (360, 208)); c = s + c * (1 - s[..., 3:] / 255)
    # 태양: 손에서 떠올라 앞으로 나가며 커지고, 이글거리다가 부풀며 터진다
    if 7 <= n < hit + 13:
        u = np.clip((n - 7) / (hit - 6), 0, 1); e = u * u * (3 - 2 * u); w = n - (hit + 6); b = np.clip(w / 6, 0, 1); hxx, hyy = hx * Z + 90 - cx * Z, hy * Z + 200 - y1 * Z
        R = 7 + 40 * e + 2.5 * np.sin(n * 1.7) * u + 14 * b; sx, sy = hxx + (222 - hxx) * e, hyy + (124 - hyy) * e
        q_ = cv2.warpAffine(sun(R, n * 13 if w < 1 else (hit + 6) * 13, 1, min(1, b * 3), 3 if w < 1 else min(9, 3 + w)), np.float32([[1, 0, sx - 104], [0, 1, sy - 104]]), (360, 208)); c = q_ + c * (1 - q_[..., 3:] / 255)
        if 0 <= w < 4:
            z = (1.0, 1.35, 1.6, 1.75)[w]; s = star[:, :192].copy(); s[..., 3] *= (1, .9, .5, .2)[w]; s[..., 2] = np.minimum(s[..., 2], s[..., 1] * .75); s[..., :3] *= s[..., 3:] / 255
            s = cv2.warpAffine(s, np.float32([[z, 0, sx - 96 * z], [0, z, sy - 96 * z]]), (360, 208)); c = s + c * (1 - s[..., 3:] / 255)
    O[n // 5 * 208:n // 5 * 208 + 208, n % 5 * 360:n % 5 * 360 + 360] = c
O[..., :3] = np.where(O[..., 3:] > 1, O[..., :3] * 255 / np.maximum(O[..., 3:], 1), 0)
Image.fromarray(np.clip(O + .5, 0, 255).astype(np.uint8)).save(Q + 'sunbean/solar_flare_v2.webp', quality=92); print(len(order), '칸, 번쩍임', hit)
