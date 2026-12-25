"""복구한 불 12종 기술 시트(효과가 몸 바로 앞에서 끝남)를 상대까지 닿는 몸/이펙트 시트로 바꾼다.
python3 fire_reach.py <fire_motion 폴더> <출력 폴더>  → <출력>/<id>/<기술>.webp, _vfx.webp, casts.json
좌표 원점은 시전 정령 중심, 상대 중심은 (328, 0)."""
import json, os, sys
import numpy as np
from multiprocessing import Pool
from PIL import Image
R, O = sys.argv[1] + '/', sys.argv[2] + '/'
M = json.load(open(R + 'motion.json'))
X0, Y0, W, H, D, FPS, T = -150, -121, 644, 208, 328, 18, 9
COMET = {'flame_burst': 30, 'inferno': 26, 'ember_spit': 12, 'glow_dust': 20, 'match_flick': 8}
FADE = {('blazebean', 'inferno'): 12, ('sunbean', 'inferno'): 24}   # 몸 쪽에 남는 불꽃 뿌리를 지운다
SOFT = {('flamemage', 'match_flick'): 24, ('sunbean', 'inferno'): 26}   # 빛무리가 넓은 기술은 경계를 넓게 흐린다
# (종족, 기술): 방식, 자르는 x, 이동 시작 칸, 이동 끝 칸, 명중 칸, 명중 크기, 타격 효과 배율, 바닥에 붙는가
J = {
 ('emberbean','bean_firework'): ('fly',87,21,25,26,2.3,2.1,0), ('blazebean','flame_burst'): ('fly',109,23,24,25,1.25,0,0),
 ('blazebean','inferno'): ('fly',(74,86,66),15,21,22,1.25,1.2,1), ('sunbean','inferno'): ('fly',104,16,19,20,1.4,1.5,0),
 ('sunbean','solar_flare'): ('orb',(46,108,86),11,11,24,2.0,1.9,0), ('cindernewt','ember_spit'): ('fly',122,19,22,23,2.0,2.0,0),
 ('cindernewt','magma_tail'): ('dash',0,9,18,22,1,1.3,0), ('lavanewt','ember_spit'): ('fly',127,18,21,22,1.9,1.9,0),
 ('lavanewt','lava_breath'): ('breath',107,0,0,14,0,1.4,0), ('volcadrake','lava_breath'): ('breath',107,0,0,18,0,1.4,0),
 ('volcadrake','volcano_roar'): ('at',(73,86,113),0,0,15,1.05,0,1), ('glowfairy','glow_dust'): ('fly',92,15,19,20,1.9,1.9,0),
 ('glowfairy','moth_dance'): ('fly',84,18,22,23,1.15,1.2,0), ('flamemoth','glow_dust'): ('fly',103,14,18,19,1.2,1.5,0),
 ('flamemoth','wing_flare'): ('dash',0,9,17,20,1,1.2,0), ('skyfiremoth','wing_flare'): ('dash',0,5,12,15,1,1.2,0),
 ('skyfiremoth','sky_flare'): ('at',82,0,0,23,1.2,0,0), ('matchkid','match_flick'): ('fly',114,14,19,20,2.6,2.4,0),
 ('matchkid','magic_trick'): ('fly',72,24,24,25,3.2,2.2,0), ('flamemage','match_flick'): ('fly',122,17,21,23,1.2,1.3,0),
 ('flamemage','fire_ring'): ('ring',(137,69,30,52,.55),16,22,24,1.15,1.4,0),
 ('infernomage','fire_ring'): ('ring',(168,70,37,60,.6),16,22,24,1.1,1.4,0), ('infernomage','hellfire'): ('fly',125,14,16,17,1.15,1.3,0),
}
ease = lambda u: u * u * (3 - 2 * u)

def premul(a):
    a = a.astype(np.float32); a[..., :3] *= a[..., 3:] / 255; return a
def clean(a, feet):
    """효과를 따라다니는 바닥 그림자를 지우고, 불빛 가장자리에 남은 파란 배경색을 뺀다."""
    a = a.astype(np.float32).copy(); c, al = a[..., :3], a[..., 3]; hi, lo = c.max(-1), c.min(-1)
    g = np.zeros(al.shape, bool); g[max(0, feet - 14):] = True
    al[g & (hi < 185) & ((hi - lo) < .42 * hi) & (al < 215)] = 0
    al[g & (c[..., 2] > c[..., 0] - 4)] = 0
    al[g & (hi < 185) & ((hi - lo) < .3 * hi) & (c[..., 2] >= c[..., 1] - 2)] = 0
    e = al < 245; c[..., 2] = np.where(e, np.minimum(c[..., 2], c[..., 1] * .92), c[..., 2])
    return a
def warm(a, soft=False):
    """불꽃 둘레의 보랏빛·회색 테두리(원본 파란 배경과 섞인 곳)를 투명하게 한다. 하얗게 빛나는 곳은 남긴다."""
    al = np.maximum(a[..., 3:], 1) / 255; c = a[..., :3] / al; hi, lo = c.max(-1), c.min(-1); st = lambda x, p, q: np.clip((x - p) / (q - p), 0, 1)
    cool = st(c[..., 2] - c[..., 1], -18, 14)                         # 파랑이 초록보다 세면 보랏빛
    if soft: k = 1 - cool * (1 - st(hi, 225, 250))
    else: k = np.maximum(st((c[..., 0] - c[..., 2]) / np.maximum(hi, 1), .22, .5) * (1 - cool), st(lo, 165, 215))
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

def build(key):
    i, k = key; mode, cut, a, z, b, size, burst, ground = J[key]; c = M[i]['casts'][k]
    s = np.asarray(Image.open(f'{R}{i}/{k}.webp').convert('RGBA')); w, h = c['frame_width'], c['frame_height']; ox, oy = c['offset_x'], c['offset_y']
    f0 = s[:h, :w, 3] > 200; feet = int(np.nonzero(f0.sum(1) > 2)[0][-1]) + 1
    F = [premul(clean(s[f // 5 * h:f // 5 * h + h, f % 5 * w:f % 5 * w + w], feet)) for f in range(40)]
    # 대기 그림(256px 초상화를 112px로 표시)과 몸 크기·발 높이를 맞춘다
    def box(im): q = np.nonzero((im[..., 3] > 128).sum(1) > 2)[0]; return q[0], q[-1] + 1
    pt = box(np.asarray(Image.open(f'{R}{i}/portrait.webp').convert('RGBA'))); bt = box(F[0])
    Z = float(np.clip((pt[1] - pt[0]) * .4375 / (bt[1] - bt[0]), .95, 1.75))
    w2, h2 = round(w * Z), round(h * Z)
    if Z != 1: F = [np.clip(np.stack([np.asarray(Image.fromarray(x[..., q]).resize((w2, h2), Image.BICUBIC)) for q in range(4)], -1), 0, 255) for x in F]
    ox *= Z; oy = pt[1] * .4375 - 56 - bt[1] * Z
    gx, gy = np.meshgrid(np.arange(w2) / Z, np.arange(h2) / Z)
    def split(f):
        if mode == 'dash': return F[f], F[f] * 0
        if mode == 'ring' and f <= 25:
            cx, cy, rx, ry, inn = cut; r = np.hypot((gx - cx) / rx, (gy - cy) / ry)
            band = lambda t: (gx < cx + 8) & (np.abs(gy - cy - 4) < t)          # 고리 안으로 들어간 지팡이
            m = ((gx > cx - rx - 2) & ~((r < inn) & band(12))).astype(np.float32)
            if f < a: m = m * 0
            keep = np.maximum(1 - m, ((r >= inn) & band(7) & (gx < cx)).astype(np.float32))
            keep = keep * (1 - np.clip((gx - cx + rx + 7) / 6, 0, 1)) if f >= a else keep   # 지팡이 불빛을 부드럽게 끊는다
            return F[f] * keep[..., None], F[f] * m[..., None]
        else:
            x = cut if mode != 'ring' else cut[0] - cut[2] + 4
            if k == 'volcano_roar' and f >= 17: x = (73, 86, 104)
            if isinstance(x, tuple): x = np.where(gy < x[0], x[1], x[2])          # (경계 높이, 위쪽 x, 아래쪽 x)
            q = SOFT.get(key, 8); m = np.clip((gx - x + q / 2) / q, 0, 1).astype(np.float32)
        if mode in ('fly', 'ring', 'orb') and f < a: m = m * 0     # 떠나기 전에는 몸에 붙여 둔다
        if k == 'hellfire' and f > 26: m = m * 0                    # 이후 오른쪽 그림은 들어 올린 지팡이다
        b_ = 1 - m
        if mode == 'fly' and k in COMET and f <= b: m = np.clip((gx - x) / COMET[k], 0, 1).astype(np.float32) ** 1.5 * (m > 0)   # 불꼬리를 부드럽게
        if key in FADE and f >= a: b_ = b_ * (1 - np.clip((gx - x + FADE[key]) / FADE[key], 0, 1) * (gy > 55))
        return F[f] * b_[..., None], F[f] * m[..., None]
    cut_ = split
    def split(f):
        body, fx = cut_(f)
        body = np.where((body[..., 3:] < 238) | (i in ('glowfairy', 'flamemoth', 'skyfiremoth')), warm(body, True), body)      # 몸 둘레의 반투명한 빛만
        if key in GOLD or k == 'bean_firework' and f >= b: return body, gold(fx)
        return body, warm(fx, k == 'volcano_roar')
    def mid(f):
        e = split(f)[1][..., 3]; e = np.where(e > 90, e, 0); t = e.sum() + 1e-6
        ys, xs = np.nonzero(e > 0)
        if len(xs) == 0: return None
        return (xs.min() + xs.max()) / 2 + ox, float((e * gy).sum() / t) * Z + oy
    cx, cy = mid(b) if mode in ('fly', 'ring', 'at') else (0, 0)
    dy = 0 if ground else -cy * .85
    if k == 'sky_flare': pre = [f for f in range(1, b) if not 13 <= f <= 22 or f in (13, 14)]; pre = [min(f, 12) for f in pre]   # 가는 빛 화살은 뺀다
    else: pre = list(range(1, b))
    tl = [(f, 0.) for f in range(2, a)] if mode in ('fly', 'ring', 'orb') else [(f, 0.) for f in pre]
    if mode in ('fly', 'ring', 'orb'): tl += [(a + round((z - a) * n / (T - 1)), (n + 1) / (T + 1)) for n in range(T)]
    hitn = len(tl); tl += [(f, 1.) for f in range(b, 39)]
    n0 = next((n for n, (f, u) in enumerate(tl) if u > 0), 0)
    if burst: imp = np.asarray(Image.open(f"{R}impacts/{c['reach']['impact_style']}_impact.png").convert('RGBA'))
    B, E = [], []
    for n, (f, u) in enumerate(tl):
        body, fx = split(f); cb, ce = np.zeros((H, W, 4), np.float32), np.zeros((H, W, 4), np.float32); bx = by = 0
        if mode == 'dash':                                          # 뛰어들어 휘두르고 돌아온다
            go, back = np.clip((f - a) / (z - a), 0, 1), np.clip((f - 28) / 9, 0, 1); q = ease(go) - ease(back)
            bx, by = (D - 88) * q, -34 * (np.sin(np.pi * go) + np.sin(np.pi * back))
        put(cb, body, 1, ox + bx, 1, oy + by)
        if mode in ('fly', 'ring'):
            g0 = 1.8 if k == 'bean_firework' else 1; g = g0 + (size - g0) * u; p = mid(f)
            if u and p and f <= b: px, py = p
            elif u: px, py = cx, cy
            if u:
                e = u ** 1.25; tx, ty = px + (D - px) * e, py + (0 if ground else (-py * .85) * e)
                if ground: ax_y = oy + h2 - 6 * Z                        # 바닥 기준으로 커진다
                else: ax_y = py
                put(ce, fx, g, tx + g * (ox - px), g, (ax_y if ground else ty) + g * (oy - ax_y))
        elif mode == 'at':
            ay_ = oy + h2 - 6 * Z if ground else cy
            fx = fx * min(1, n / 4)
            put(ce, fx, size, D + size * (ox - cx), size, (ay_ if ground else 0) + size * (oy - ay_))
        elif mode == 'orb':
            if 0 < u < 1:
                o = split(a)[1]; p = mid(a); e = u ** 1.25
                for lag, op in ((.10, .25), (.05, .5), (0, 1)):     # 잔광
                    v = max(0, e - lag); g = 1 + (size - 1) * v
                    put(ce, o, g, p[0] + (D - p[0]) * v + g * (ox - p[0]), g, p[1] * (1 - v) + g * (oy - p[1]), op)
        elif mode == 'breath':
            r = c['reach']; mx = cut * Z + ox; tip = r['tip'] * Z + ox; my = oy + Z * (86 if i == 'lavanewt' else 62)
            ty = oy + Z * (45 if i == 'lavanewt' else 55); g = (D + 30 - mx) / (tip - mx); v = 1.55
            sh = -(ty - my) * v / (D - mx)
            put(ce, fx, g, mx + g * (ox - mx), v, my + v * (oy - my) - sh * mx, 1, sh)
        if burst and 0 <= n - hitn < 10:
            q = c['reach']['impact_width'] * burst / 192; m = n - hitn
            put(ce, (gold if c['reach']['impact_style'] == 'lotus' else lambda q: q)(premul(imp[:, m * 192:m * 192 + 192])), q, D - 96 * q, q, -96 * q)
        ce *= min(1, (len(tl) - n) / 6)                             # 끝에서 뚝 끊기지 않게 사라진다
        B.append(cb); E.append(ce)
    os.makedirs(O + i, exist_ok=True); N = len(tl)
    e = sheet(E, f'{O}{i}/{k}_vfx.webp'); d = sheet(B, f'{O}{i}/{k}.webp')
    rel = n0 if n0 else max(0, hitn - 6)
    d.update(seconds=round(N / FPS, 3), release=round(rel / N, 4), impact=round(hitn / N, 4), sync_hit=True, effect=dict(e, start_frame=0, impact_frame=hitn))
    if k == list(M[i]['casts'])[0]:
        i0 = np.zeros((H, W, 4), np.float32); put(i0, F[0], 1, ox, 1, oy); q = sheet([i0], f'{O}{i}/tmp.webp')
        im = Image.open(f'{O}{i}/tmp.webp').convert('RGBA').crop((0, 0, q['frame_width'], q['frame_height'])); im.save(f'{O}{i}/duel_idle.webp', quality=92); os.remove(f'{O}{i}/tmp.webp')
        d['idle'] = dict(offset_x=q['offset_x'], offset_y=q['offset_y'])
    print(i, k, 'x%.2f' % Z); return i, k, d

if __name__ == '__main__':
    out = {}
    with Pool(4) as p:
        for i, k, d in p.imap(build, J): 
            e = out.setdefault(i, {'hit': True, 'casts': {}}); e['duel_idle'] = d.pop('idle', None) or e.get('duel_idle'); e['casts'][k] = d
    json.dump(out, open(O + 'casts.json', 'w'), indent=1); print(len(J), '개')
