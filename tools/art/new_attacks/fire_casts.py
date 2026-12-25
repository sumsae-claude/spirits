"""복구한 불 12종 기술 시트를 게임 규격(casts + _vfx)으로 옮긴다.
원본 동작은 자르거나 옮기지 않고 그대로 재생하고, 상대에게는 타격 효과만 따로 넣는다.
python3 fire_casts.py <fire_motion 폴더> <출력 폴더>  → <출력>/<id>/<기술>.webp, _vfx.webp, duel_idle.webp, casts.json
좌표 원점은 시전 정령 중심, 상대 중심은 (328, 0)."""
import json, os, sys
import cv2
import numpy as np
from multiprocessing import Pool
from PIL import Image
R, O = sys.argv[1] + '/', sys.argv[2] + '/'
M = json.load(open(R + 'motion.json'))
X0, Y0, W, H, D, FPS = -150, -121, 644, 208, 328, 18
# (종족, 기술): 효과가 시작되는 x(색 보정 경계, None은 몸과 겹침), 효과가 몸을 떠나는 칸, 명중 칸, 타격 효과 배율
J = {
 ('emberbean','bean_firework'): (87,21,27,2.7), ('blazebean','flame_burst'): (109,23,27,1.5), ('blazebean','inferno'): (74,15,22,1.4),
 ('sunbean','inferno'): (104,16,21,1.6), ('sunbean','solar_flare'): (None,0,20,2.3), ('cindernewt','ember_spit'): (122,19,24,2.6),
 ('cindernewt','magma_tail'): (None,0,23,1.4), ('lavanewt','ember_spit'): (127,18,23,2.7), ('lavanewt','lava_breath'): (107,0,16,1.6),
 ('volcadrake','lava_breath'): (107,0,19,2.0), ('volcadrake','volcano_roar'): (None,0,17,1.7), ('glowfairy','glow_dust'): (92,15,21,1.8),
 ('glowfairy','moth_dance'): (84,18,24,1.4), ('flamemoth','glow_dust'): (103,14,20,1.6), ('flamemoth','wing_flare'): (None,0,21,1.4),
 ('skyfiremoth','wing_flare'): (None,0,16,1.4), ('skyfiremoth','sky_flare'): (82,0,23,1.7), ('matchkid','match_flick'): (114,14,21,2.6),
 ('matchkid','magic_trick'): (72,24,27,2.7), ('flamemage','match_flick'): (122,17,24,2.7), ('flamemage','fire_ring'): (109,16,25,1.5),
 ('infernomage','fire_ring'): (133,16,24,1.7), ('infernomage','hellfire'): (125,14,19,1.5),
}

def premul(a):
    a = a.astype(np.float32); a[..., :3] *= a[..., 3:] / 255; return a
def clean(a, feet, rock=False):
    """효과를 따라다니는 바닥 그림자를 지우고, 불빛 가장자리에 남은 파란 배경색을 뺀다."""
    a = a.astype(np.float32).copy(); c, al = a[..., :3], a[..., 3]; hi, lo = c.max(-1), c.min(-1)
    g = np.zeros(al.shape, bool); g[max(0, feet - 14):] = True
    al[g & (hi < 185) & ((hi - lo) < .42 * hi) & (al < 215)] = 0
    al[g & (c[..., 2] > c[..., 0] - 4)] = 0
    al[g & (hi < 185) & ((hi - lo) < .3 * hi) & (c[..., 2] >= c[..., 1] - 2)] = 0
    below = np.zeros(al.shape, bool); below[feet + 1:] = True; dull = c[..., 0] - c[..., 2] < 80
    al[below & (dull | (al < 130))] = 0                               # 뜬 몸 아래 그림자와 그 테두리
    if not rock: al[g & (hi < 200) & ((hi - lo) < .32 * hi)] = 0
    al[g & (al < 90) & (hi < 215)] = 0
    e = al < 245; c[..., 2] = np.where(e, np.minimum(c[..., 2], c[..., 1] * .92), c[..., 2])
    return a
def warm(a, soft=False):
    """불꽃 둘레의 보랏빛·회색 테두리(원본 파란 배경과 섞인 곳)를 투명하게 한다. 하얗게 빛나는 곳은 남긴다."""
    al = np.maximum(a[..., 3:], 1) / 255; c = a[..., :3] / al; hi, lo = c.max(-1), c.min(-1); st = lambda x, p, q: np.clip((x - p) / (q - p), 0, 1)
    cool = st(c[..., 2] - c[..., 1], -18, 14)                         # 파랑이 초록보다 세면 보랏빛
    if soft: k = 1 - cool * (1 - st(hi, 225, 250))
    else: k = np.maximum(st((c[..., 0] - c[..., 2]) / np.maximum(hi, 1), .22, .5) * (1 - cool), np.maximum(st(lo, 165, 215), st(np.minimum(c[..., 0], c[..., 1]), 180, 215)))
    return a * k[..., None]
def gold(a):
    """색이 옅은 빛가루·빛고리를 밝기에 따라 주황→금빛→흰빛으로 다시 물들인다."""
    al = np.maximum(a[..., 3:], 1) / 255; c = a[..., :3] / al; v = c.mean(-1); st = lambda x, p, q: np.clip((x - p) / (q - p), 0, 1)
    A = a[..., 3] * st(v, 95, 165) * (1 - st(c[..., 2] - c[..., 0], 0, 25)); t = st(v, 120, 240)
    rgb = np.stack([np.interp(t, (0, .5, 1), q) for q in ((255, 255, 255), (138, 205, 250), (30, 80, 215))], -1)
    return np.dstack([rgb * A[..., None] / 255, A]).astype(np.float32)
GOLD = {('glowfairy', 'glow_dust'), ('flamemoth', 'glow_dust'), ('skyfiremoth', 'sky_flare'), ('sunbean', 'solar_flare'), ('matchkid', 'magic_trick'), ('matchkid', 'match_flick'), ('cindernewt', 'ember_spit')}
def put(cv, a, ax, bx, ay, by, k=1.0, shear=0.0):
    """a의 (x,y)를 화면 x'=ax*x+bx, y'=ay*y+by+shear*x' 로 옮겨 cv에 겹친다."""
    if a[..., 3].max() < 4: return
    M6 = (1 / ax, 0, (X0 - bx) / ax, -shear / ay, 1 / ay, (Y0 - by - shear * X0) / ay)
    ch = [Image.fromarray(a[..., c]).transform((W, H), Image.AFFINE, M6, Image.BICUBIC) for c in range(4)]
    b = np.clip(np.stack([np.asarray(c) for c in ch], -1), 0, 255) * k
    cv[...] = b + cv * (1 - b[..., 3:] / 255)
def sheet(fr, path):
    A = np.stack(fr); al = A[..., 3].max(0) > 3
    xs, ys = np.nonzero(al.any(0))[0], np.nonzero(al.any(1))[0]
    x0, x1, y0, y1 = xs[0], xs[-1] + 1, ys[0], ys[-1] + 1; w, h = x1 - x0, y1 - y0
    o = np.zeros(((len(fr) + 4) // 5 * h, 5 * w, 4), np.float32)
    for n in range(len(fr)): o[n // 5 * h:n // 5 * h + h, n % 5 * w:n % 5 * w + w] = A[n, y0:y1, x0:x1]
    o[..., :3] = np.where(o[..., 3:] > 0, o[..., :3] * 255 / np.maximum(o[..., 3:], 1), 0)
    Image.fromarray(np.clip(o + .5, 0, 255).astype(np.uint8)).save(path, quality=90, method=4)
    return dict(frame_width=int(w), frame_height=int(h), frames=len(fr), offset_x=int(x0) + X0, offset_y=int(y0) + Y0)

def breath(a, mx, my, S, pad=50):
    """입(mx,my)에서 멀어질수록 숨결을 S배까지 키운다. 몸은 그대로고 이음매가 없다."""
    h, w = a.shape[:2]; X, Y = np.meshgrid(np.arange(w + 130, dtype=np.float32), np.arange(h + 2 * pad, dtype=np.float32) - pad)
    u = np.arange(w + 130, dtype=np.float32) - mx; g = 1 + (S - 1) * np.clip(u / 45, 0, 1)
    dx = np.where(u > 0, np.cumsum(np.where(u > 0, 1 / g, 0)), u)          # 1배에서 S배로 서서히
    return np.maximum(cv2.remap(a, np.broadcast_to((mx + dx).astype(np.float32), X.shape).copy(), (my + (Y - my) / g).astype(np.float32), cv2.INTER_LINEAR), 0)
def rings(F):
    """업화대마법사: 불꽃 고리가 하나로 끝나지 않고 두 개 더 차례로 뻗어 나간다."""
    cx, cy = 168, 70; src = np.pad(F[21], ((0, 0), (0, 60), (0, 0))); q = src[:, cx:cx + 48]; yy, xx = np.mgrid[0:q.shape[0], 0:48]
    e = np.hypot(xx / 37, (yy - cy) / 57); q = q * ((e > .55) & (yy < 126))[..., None]; ring = np.concatenate([q[:, :0:-1], q], 1).astype(np.float32); out = []        # 지팡이가 겹치지 않은 오른쪽 절반을 뒤집어 온전한 고리를 만든다
    for f, a in enumerate(F):
        c = np.pad(a, ((20, 30), (0, 190), (0, 0))); H_, W_ = c.shape[:2]
        for n in (1, 2):
            t = np.clip((f - 14 - 2.5 * n) / 4, 0, 1)
            if t <= 0: continue
            z = (1 + .1 * n * t) * np.interp(f, (25 + n, 27 + n, 30 + n, 34 + n), (1, .85, .45, 0)); al = min(1, t * 2) * np.interp(f, (28 + n, 33 + n), (1, 0))
            if z < .06: continue
            px = cx + 56 * (n - 1 + t * (2 - t)); s = cv2.warpAffine(ring, np.float32([[z, 0, px - 47 * z], [0, z, 20 + cy - cy * z]]), (W_, H_), flags=cv2.INTER_LINEAR) * al
            c = s + c * (1 - s[..., 3:] / 255)
        out.append(c)
    return out
def build(key):
    i, k = key; cut, a, b, burst = J[key]; c = M[i]['casts'][k]
    v2 = os.path.exists(f'{R}{i}/{k}_v2.webp'); s = np.asarray(Image.open(f"{R}{i}/{k}{'_v2' if v2 else ''}.webp").convert('RGBA')); w, h = c['frame_width'], c['frame_height']; ox, oy = c['offset_x'], c['offset_y']
    if v2: w, h, ox = 240, 208, -90          # sun_flare.py가 만든 시트
    f0 = s[:h, :w, 3] > 200; feet = int(np.nonzero(f0.sum(1) > 2)[0][-1]) + 1; gx = np.arange(w)[None, :, None]
    def frame(f):
        y = s[f // 5 * h:f // 5 * h + h, f % 5 * w:f % 5 * w + w]
        x = premul(clean(y, feet, i == 'cindernewt' or k == 'volcano_roar') if k != 'magma_tail' else y)
        body = np.where((x[..., 3:] < 238) | (i in ('glowfairy', 'flamemoth', 'skyfiremoth')), warm(x, True), x)      # 몸 둘레의 보랏빛 테두리만 지운다
        if cut is None or f < a: return body
        m = np.clip((gx - cut) / 12 + .5, 0, 1).astype(np.float32)          # 위치는 그대로 두고 효과 쪽 색만 맑게 한다
        fx = gold(x) if key in GOLD or (k == 'bean_firework' and f >= 25) else warm(x)
        return body * (1 - m) + fx * m
    F = [premul(s[f // 5 * h:f // 5 * h + h, f % 5 * w:f % 5 * w + w]) if v2 else frame(f) for f in range(35 if v2 else 40)]
    # 대기 그림(256px 초상화를 112px로 표시)과 몸 크기·발 높이를 맞춘다
    def box(im): q = np.nonzero((im[..., 3] > 128).sum(1) > 2)[0]; return q[0], q[-1] + 1
    pt = box(np.asarray(Image.open(f'{R}{i}/portrait.webp').convert('RGBA'))); bt = box(F[0])
    Z = float(np.clip((pt[1] - pt[0]) * .4375 / (bt[1] - bt[0]), .95, 1.75)); ox *= Z; oy = pt[1] * .4375 - 56 - bt[1] * Z
    tl = list(range(35)) if v2 else list(range(1, 39))
    if key == ('volcadrake', 'lava_breath'): F = [breath(x, 103, 61, 1.5) for x in F]; oy -= 50 * Z
    if key == ('infernomage', 'fire_ring'): F = rings(F); oy -= 20 * Z
    if k == 'sky_flare': tl = [min(f, 12) if f < 15 else f for f in tl if not 15 <= f <= 22]          # 가는 빛 화살은 뺀다
    hitn, N = tl.index(b), len(tl); imp = np.asarray(Image.open(f"{R}impacts/{c['reach']['impact_style']}_impact.png").convert('RGBA')); B, E = [], []
    for n, f in enumerate(tl):
        cb, ce = np.zeros((H, W, 4), np.float32), np.zeros((H, W, 4), np.float32); bx = 0
        if k == 'magma_tail': bx = np.interp(f, (4, 16, 19, 22, 27, 35), (0, -12, -14, 22, 18, 0))      # 원본은 꼬리만 움직인다: 웅크렸다 통째로 내딛는다
        put(cb, F[f], Z, ox + bx, Z, oy)
        m = n - hitn
        if 0 <= m < 10:
            q = c['reach']['impact_width'] * burst / 192; t = premul(imp[:, m * 192:m * 192 + 192]); t = gold(t) if c['reach']['impact_style'] == 'lotus' else t
            put(ce, t, q, D - 96 * q, q, -96 * q)
        B.append(cb); E.append(ce)
    os.makedirs(O + i, exist_ok=True)
    e = sheet(E, f'{O}{i}/{k}_vfx.webp'); d = sheet(B, f'{O}{i}/{k}.webp')
    d.update(seconds=round(N / FPS, 3), release=round(max(0, hitn - 6) / N, 4), impact=round(hitn / N, 4), sync_hit=True, effect=dict(e, start_frame=0, impact_frame=hitn))
    if k == list(M[i]['casts'])[0]:
        i0 = np.zeros((H, W, 4), np.float32); put(i0, F[0], Z, ox, Z, oy); q = sheet([i0], f'{O}{i}/tmp.webp')
        im = Image.open(f'{O}{i}/tmp.webp').convert('RGBA').crop((0, 0, q['frame_width'], q['frame_height'])); im.save(f'{O}{i}/duel_idle.webp', quality=92); os.remove(f'{O}{i}/tmp.webp')
        d['idle'] = dict(offset_x=q['offset_x'], offset_y=q['offset_y'])
    print(i, k, 'x%.2f' % Z); return i, k, d

if __name__ == '__main__':
    out = {}
    with Pool(4) as p:
        for i, k, d in p.imap(build, J):
            e = out.setdefault(i, {'hit': True, 'casts': {}}); e['duel_idle'] = d.pop('idle', None) or e.get('duel_idle'); e['casts'][k] = d
    json.dump(out, open(O + 'casts.json', 'w'), indent=1); print(len(J), '개')
