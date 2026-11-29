# 정령 도트 시안 (48x48) — 입체 음영(왼쪽 위 빛, 4단계) + 색 외곽선 + 캐릭터마다 다른 얼굴·체형
# 사용: python3 tools/art/hd_sprites.py <출력 폴더>
import math, sys
from PIL import Image

N = 48
L = (-0.55, -0.65, 0.52)  # 빛 방향 (왼쪽 위 앞)
_l = math.sqrt(sum(c * c for c in L)); L = tuple(c / _l for c in L)

def hexc(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

# 램프: [외곽선, 그림자, 기본, 밝음, 하이라이트]
RAMPS = {
    "fire":   ["#5a1a14", "#b8382a", "#e8603a", "#ff9a52", "#ffd88a"],
    "flame":  ["#7a2a10", "#e86a1c", "#ffa22a", "#ffd23c", "#fff6b0"],
    "cream":  ["#6a3a28", "#e0a070", "#f6c88e", "#ffe2b0", "#fff4dc"],
    "ember":  ["#3a1410", "#7a2a20", "#9e3a2a", "#c25238", "#e07050"],
    "water":  ["#173a7a", "#2f6ccc", "#4f9af0", "#8ec8ff", "#e4f6ff"],
    "aqua":   ["#1c4a8a", "#5aa6f0", "#8cd0ff", "#c4ecff", "#ffffff"],
    "leaf":   ["#1c4a1c", "#2f8a34", "#4cb84a", "#86dc6a", "#d0f8a0"],
    "leaf2":  ["#1a3e22", "#3a7a3a", "#5aa050", "#8cc86a", "#c8ec9a"],
    "fur":    ["#3e2a1c", "#7a5232", "#a0703e", "#c8935a", "#e8c08a"],
    "tan":    ["#5a3c24", "#c89a6a", "#e8c08e", "#f8dcb0", "#fff2dc"],
    "sky":    ["#24506e", "#5a9cc0", "#86c4e2", "#b8e4f6", "#f0fcff"],
    "white":  ["#4a6070", "#b8ccd8", "#dceaf0", "#f4fbff", "#ffffff"],
    "beak":   ["#6a3a10", "#d88a20", "#f4b030", "#ffd860", "#fff2b0"],
    "dark":   ["#120c18", "#1e1428", "#2a1f33", "#3c2e48", "#5a4a68"],
    "eye":    ["#120c18", "#d8e0ea", "#ffffff", "#ffffff", "#ffffff"],
    "blush":  ["#a04050", "#e87080", "#ff8fa0", "#ffb0bc", "#ffd0d8"],
}

class Canvas:
    def __init__(self):
        self.px = {}      # (x,y) -> (ramp, tone 0..4)
        self.lock = set() # 외곽선을 덧그리지 않을 칸

    def put(self, x, y, ramp, tone):
        if 0 <= x < N and 0 <= y < N:
            self.px[(x, y)] = (ramp, max(1, min(4, tone)))

    def shade_tone(self, nx, ny, nz, bias=0.0):
        d = nx * L[0] + ny * L[1] + nz * L[2] + bias
        if d > 0.86: return 4
        if d > 0.55: return 3
        if d > 0.12: return 2
        return 1

    def ellipse(self, cx, cy, rx, ry, ramp, bias=0.0, flat=None):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                nx = (x + 0.5 - cx) / rx; ny = (y + 0.5 - cy) / ry
                r = nx * nx + ny * ny
                if r <= 1.0:
                    if flat is not None:
                        self.put(x, y, ramp, flat); continue
                    nz = math.sqrt(max(0.0, 1 - r))
                    self.put(x, y, ramp, self.shade_tone(nx, ny, nz, bias))

    def poly(self, pts, ramp, tone=None, grad=None):
        """다각형 채우기. tone 고정, 또는 grad=(y_top, y_bottom): 위가 밝고 아래가 어두움"""
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            for x in range(int(min(xs)), int(max(xs)) + 1):
                if self._inside(x + 0.5, y + 0.5, pts):
                    if tone is not None:
                        t = tone
                    elif grad:
                        k = (y - grad[0]) / max(1, grad[1] - grad[0])
                        t = 4 if k < 0.2 else 3 if k < 0.45 else 2 if k < 0.8 else 1
                    else:
                        t = 2
                    self.put(x, y, ramp, t)

    @staticmethod
    def _inside(x, y, pts):
        c = False; j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]; xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi:
                c = not c
            j = i
        return c

    def line(self, pts, ramp, tone):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
            for i in range(n + 1):
                t = i / max(1, n)
                self.put(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), ramp, tone)

    def dot(self, x, y, ramp, tone, lock=False):
        self.put(x, y, ramp, tone)
        if lock: self.lock.add((x, y))

    def render(self, outline_mode="color"):
        img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        p = img.load()
        for (x, y), (ramp, tone) in self.px.items():
            p[x, y] = hexc(RAMPS[ramp][tone])
        # 색 외곽선: 빈 칸 중 채워진 칸과 닿은 곳 = 이웃 램프의 외곽선 색
        out = img.copy(); po = out.load()
        for y in range(N):
            for x in range(N):
                if (x, y) in self.px: continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    q = (x + dx, y + dy)
                    if q in self.px:
                        po[x, y] = hexc(RAMPS[self.px[q][0]][0]); break
        return out


def eye(c, x, y, h=4, look=-1, lid=False, sharp=False):
    """눈: 흰자 2칸 폭 + 동공. look=-1 왼쪽을 봄. lid=반쯤 감긴 눈, sharp=날카로운 눈"""
    for yy in range(y, y + h):
        for xx in (x, x + 1, x + 2):
            c.dot(xx, yy, "eye", 2, True)
    px = x if look < 0 else x + 1
    for yy in range(y + (1 if not lid else 2), y + h):
        c.dot(px, yy, "dark", 2, True); c.dot(px + 1, yy, "dark", 2, True)
    c.dot(px, y + (1 if not lid else 2), "eye", 4, True)   # 반짝임
    if lid:
        for xx in (x, x + 1, x + 2):
            c.dot(xx, y, "dark", 3, True); c.dot(xx, y + 1, "dark", 3, True)
    if sharp:
        c.dot(x + 2, y, "dark", 1, True); c.dot(x, y + h - 1, "dark", 1, True)


# ------------------------------------------------------------------ 불씨콩: 장난꾸러기 불씨 콩

def emberbean():
    c = Canvas()
    # 머리 불꽃 (세 갈래, 뒤에서 앞으로)
    c.poly([(26, 4), (31, 12), (30, 19), (22, 19), (23, 12)], "flame", grad=(4, 19))
    c.poly([(17, 8), (22, 14), (22, 20), (14, 20), (14, 14)], "flame", grad=(8, 20))
    c.poly([(34, 10), (36, 16), (33, 21), (28, 20), (31, 15)], "flame", grad=(10, 21))
    c.poly([(25, 10), (28, 15), (27, 19), (23, 19), (24, 15)], "flame", tone=4)
    # 몸통 (콩 모양: 두 타원)
    c.ellipse(24, 30, 13, 11, "fire")
    c.ellipse(19, 33, 9, 8, "fire", bias=0.05)
    # 배
    c.ellipse(20, 35, 6, 5, "cream", bias=0.1)
    # 다리
    c.ellipse(16, 42, 3, 2.2, "ember"); c.ellipse(29, 42, 3, 2.2, "ember")
    # 팔 (왼팔 번쩍)
    c.ellipse(9, 27, 2.6, 3.4, "fire", bias=0.2)
    c.ellipse(36, 34, 2.4, 2.8, "fire", bias=-0.1)
    # 불똥
    c.dot(8, 21, "flame", 4); c.dot(38, 8, "flame", 3); c.dot(40, 18, "flame", 4)
    # 얼굴: 치켜뜬 눈썹 + 씩 웃는 입 + 송곳니
    eye(c, 15, 26, 4, look=-1); eye(c, 23, 26, 4, look=-1)
    c.line([(14, 24), (17, 25)], "dark", 2); c.line([(22, 25), (25, 24)], "dark", 2)
    for i in c.lock.copy(): pass
    c.line([(16, 32), (18, 33), (22, 33), (24, 32)], "dark", 2)
    for p in [(16, 32), (17, 33), (18, 33), (19, 33), (20, 33), (21, 33), (22, 33), (23, 33), (24, 32)]:
        c.lock.add(p)
    c.dot(21, 34, "eye", 3, True)  # 송곳니
    c.dot(13, 31, "blush", 2, True); c.dot(14, 31, "blush", 2, True)
    c.dot(26, 31, "blush", 2, True); c.dot(27, 31, "blush", 2, True)
    return c.render()


# ------------------------------------------------------------------ 물방울이: 느긋한 젤리 물방울

def dewdrop():
    c = Canvas()
    # 위로 말려 올라간 꼭지
    c.poly([(20, 19), (24, 11), (28, 5), (31, 3), (32, 5), (30, 9), (31, 14), (32, 19)], "water", grad=(3, 19))
    c.dot(27, 9, "aqua", 4); c.dot(26, 11, "aqua", 3)
    # 몸통
    c.ellipse(25, 30, 14, 13, "water")
    # 속이 비치는 밝은 속살
    c.ellipse(22, 27, 7, 6, "aqua", bias=0.05)
    # 아래쪽 반사광 (오른쪽 아래 테두리 안쪽)
    for x in range(26, 36):
        y = int(30 + math.sqrt(max(0, 1 - ((x + 0.5 - 25) / 14) ** 2)) * 13) - 2
        c.dot(x, y, "aqua", 2)
    # 지느러미 팔
    c.ellipse(10, 33, 3, 2.2, "aqua", bias=0.1); c.ellipse(39, 32, 2.6, 2, "water")
    # 기포
    for bx, by in ((31, 24), (33, 36), (19, 37)):
        c.dot(bx, by, "aqua", 4); c.dot(bx + 1, by, "aqua", 3)
    # 하이라이트
    c.dot(17, 21, "aqua", 4); c.dot(18, 20, "aqua", 4); c.dot(16, 22, "aqua", 3)
    # 떠다니는 물방울
    c.ellipse(8, 18, 1.6, 2, "water"); c.ellipse(42, 14, 1.2, 1.6, "aqua")
    # 얼굴: 반쯤 감긴 졸린 눈 + 작은 o 입
    eye(c, 17, 28, 4, look=-1, lid=True); eye(c, 26, 28, 4, look=-1, lid=True)
    c.dot(22, 34, "dark", 2, True); c.dot(23, 34, "dark", 2, True)
    c.dot(22, 35, "dark", 2, True); c.dot(23, 35, "dark", 2, True)
    c.dot(15, 33, "blush", 2, True); c.dot(16, 33, "blush", 2, True)
    c.dot(29, 33, "blush", 2, True); c.dot(30, 33, "blush", 2, True)
    return c.render()


# ------------------------------------------------------------------ 새싹이: 잎사귀 가시 고슴도치

def sprout():
    c = Canvas()
    # 등의 잎 가시 (뒤쪽부터)
    leaves = [(38, 22, 0.9), (35, 17, 0.6), (30, 14, 0.3), (24, 13, 0.0), (41, 29, 1.2), (19, 15, -0.3)]
    for lx, ly, a in leaves:
        dx, dy = math.sin(a) * 7, -math.cos(a) * 7
        bx, by = lx - dx * 0.4, ly - dy * 0.4
        tip = (lx + dx, ly + dy)
        side = (-dy * 0.38, dx * 0.38)
        c.poly([(bx - side[0], by - side[1]), tip, (bx + side[0], by + side[1]), (bx - dx * 0.5, by - dy * 0.5)], "leaf", grad=(ly - 7, ly + 6))
        c.line([(bx, by), (lx + dx * 0.6, ly + dy * 0.6)], "leaf2", 1)
    # 몸통
    c.ellipse(27, 31, 14, 10.5, "fur")
    # 등 쪽 잎 덮개 (몸 위를 덮는 짧은 잎)
    for i, (lx, ly) in enumerate([(30, 22), (35, 24), (25, 21), (39, 28)]):
        c.ellipse(lx, ly, 3.4, 2.6, "leaf", bias=0.1)
    # 주둥이 (앞 왼쪽)
    c.ellipse(15, 33, 7, 5.5, "tan", bias=0.05)
    c.ellipse(9, 33, 2, 1.6, "dark")            # 코
    c.dot(8, 32, "dark", 4, True)
    # 머리 새싹
    c.line([(20, 22), (20, 16)], "leaf2", 2)
    c.ellipse(16, 15, 3.6, 2, "leaf", bias=0.15); c.ellipse(24, 13, 3.6, 2, "leaf", bias=0.15)
    # 발
    c.ellipse(18, 41, 3, 1.8, "fur", bias=-0.2); c.ellipse(32, 41, 3, 1.8, "fur", bias=-0.2)
    for fx in (16, 18, 20, 30, 32, 34):
        c.dot(fx, 43, "dark", 3)
    # 얼굴: 결심한 눈 (한쪽은 살짝 가려진 3/4 시점)
    eye(c, 16, 27, 4, look=-1); eye(c, 22, 26, 4, look=-1)
    c.line([(15, 25), (18, 26)], "dark", 2); c.line([(22, 25), (25, 24)], "dark", 2)
    c.line([(11, 36), (14, 37)], "dark", 2)     # 입
    c.dot(19, 32, "blush", 2, True); c.dot(20, 32, "blush", 2, True)
    return c.render()


# ------------------------------------------------------------------ 산들새: 꼬마 매

def breezebird():
    c = Canvas()
    # 꼬리깃
    c.poly([(34, 34), (44, 38), (43, 41), (33, 38)], "sky", grad=(34, 41))
    c.poly([(33, 37), (42, 43), (40, 45), (32, 40)], "sky", tone=1)
    # 뒤쪽 날개 (치켜든)
    c.poly([(30, 22), (44, 12), (46, 16), (42, 22), (44, 24), (38, 28), (40, 30), (32, 31)], "sky", grad=(12, 31))
    for fx, fy in ((42, 18), (39, 23), (36, 27)):
        c.line([(fx, fy), (fx - 6, fy + 4)], "sky", 1)
    # 몸통
    c.ellipse(24, 30, 12, 11.5, "sky")
    # 배 (흰 솜털 + V 깃털 무늬)
    c.ellipse(21, 34, 7.5, 7, "white", bias=0.1)
    for vx, vy in ((19, 33), (23, 35), (19, 37)):
        c.dot(vx, vy, "white", 1); c.dot(vx + 1, vy + 1, "white", 1); c.dot(vx + 2, vy, "white", 1)
    # 머리 깃 (회오리 세 가닥)
    c.poly([(22, 19), (20, 11), (25, 14), (26, 19)], "sky", grad=(11, 19))
    c.poly([(26, 19), (29, 10), (31, 15), (29, 20)], "sky", grad=(10, 20))
    c.poly([(18, 21), (13, 15), (19, 16), (21, 20)], "sky", grad=(15, 21))
    c.dot(28, 11, "white", 4); c.dot(20, 12, "white", 4)
    # 매 눈가 줄무늬 + 날카로운 눈
    eye(c, 15, 26, 4, look=-1, sharp=True); eye(c, 22, 25, 4, look=-1, sharp=True)
    c.line([(14, 25), (17, 25)], "dark", 2); c.line([(22, 24), (25, 23)], "dark", 2)
    # 짧게 굽은 부리
    c.poly([(14, 29), (9, 30), (8, 32), (10, 33), (14, 33)], "beak", grad=(29, 33))
    c.dot(8, 33, "beak", 1); c.dot(9, 34, "beak", 1)
    # 앞 날개 (접힌)
    c.ellipse(30, 32, 4.5, 6, "sky", bias=-0.15)
    # 발톱
    for fx in (19, 27):
        c.line([(fx, 41), (fx, 43)], "beak", 2)
        c.dot(fx - 1, 44, "beak", 1); c.dot(fx + 1, 44, "beak", 1)
    # 바람
    c.line([(3, 18), (8, 16), (11, 17)], "white", 3); c.line([(38, 44), (44, 46)], "white", 3)
    return c.render()


SPRITES = (("emberbean", emberbean), ("dewdrop", dewdrop), ("pebble", sprout), ("breezebird", breezebird))

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    for name, fn in SPRITES:
        im = fn()
        im.save(f"{out}/{name}_48.png")
        im.resize((N * 8, N * 8), Image.NEAREST).save(f"{out}/{name}_x8.png")
    print("done")
