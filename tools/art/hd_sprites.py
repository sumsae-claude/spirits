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
    # 사용자 그림 기준 색
    "chest":  ["#3a1e18", "#6a3a2c", "#8a5040", "#a86a52", "#c88a6a"],   # 밤껍질
    "face":   ["#6a3418", "#d88a3a", "#f0a850", "#ffc870", "#ffe6a0"],   # 밤 속 얼굴
    "shell":  ["#3e2620", "#7a5440", "#9c7058", "#ba8c70", "#d8ac8c"],   # 달팽이 껍데기
    "jelly":  ["#2e3a78", "#6a7ac8", "#8c9ce8", "#b4c2f8", "#e8eeff"],   # 보랏빛 물
    "frill":  ["#6a5a48", "#d8ccb0", "#f0e8d0", "#fff8e8", "#ffffff"],
    "seed":   ["#4a3020", "#a07a52", "#c49a6c", "#dcb888", "#f2d8b0"],
    "bigleaf":["#2a3a18", "#6a8a3a", "#8eaa50", "#b0c870", "#e0eeb0"],
    "teal":   ["#1e3a3a", "#4a8a84", "#6aaaa2", "#90c8c0", "#c8eae4"],
    "curl":   ["#2e4a40", "#8ab8a8", "#a8d0c0", "#c8e6d8", "#eefaf4"],
    "feet":   ["#2e1e18", "#5a3e2e", "#7a5a44", "#9a765a", "#b89070"],
}

class Canvas:
    def __init__(self):
        self.px = {}      # (x,y) -> (ramp, tone 0..4)
        self.lock = set() # 외곽선을 덧그리지 않을 칸

    def put(self, x, y, ramp, tone):
        if 0 <= x < N and 0 <= y < N:
            self.px[(x, y)] = (ramp, max(0, min(4, tone)))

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


def cute_eye(c, x, y, w=4, h=6, look=-1, closed=False, sleepy=False):
    """귀여운 큰 눈: 둥근 검은 눈동자 + 큰 반짝임(2x2) + 작은 반짝임. sleepy = 위 절반이 눈꺼풀"""
    if closed:
        for i, dy in enumerate((2, 1, 1, 2)):
            c.dot(x + i, y + dy, "dark", 2, True)
        return
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            corner = (yy in (y, y + h - 1)) and (xx in (x, x + w - 1))
            if not corner:
                c.dot(xx, yy, "dark", 2, True)
    if sleepy:
        # 눈꺼풀: 위쪽 절반을 몸 색 대신 진한 선 + 아래만 눈동자
        for yy in range(y, y + h // 2):
            for xx in range(x, x + w):
                c.px[(xx, yy)] = c.px.get((xx + w + 2, yy), ("water", 3)); c.lock.discard((xx, yy))
        for xx in range(x - 1, x + w + 1):
            c.dot(xx, y + h // 2 - 1, "dark", 1, True)
        c.dot(x + (0 if look < 0 else w - 1), y + h // 2, "eye", 4, True)
        return
    hx = x if look < 0 else x + w - 2
    for dx in (0, 1):
        for dy in (1, 2):
            c.dot(hx + dx, y + dy, "eye", 4, True)
    c.dot(x + w - 1 if look < 0 else x, y + h - 2, "eye", 3, True)


def ring_arc(c, cx, cy, ro, ri, a0, a1, ramp, tone, sy=1.0):
    """굵은 고리 호 (각도는 도, 0 = 오른쪽, 시계 방향 = 아래)"""
    for y in range(int(cy - ro * sy - 2), int(cy + ro * sy + 3)):
        for x in range(int(cx - ro - 2), int(cx + ro + 3)):
            dx = x + 0.5 - cx; dy = (y + 0.5 - cy) / sy
            r = math.hypot(dx, dy)
            if ri <= r <= ro:
                a = math.degrees(math.atan2(dy, dx)) % 360
                if (a0 <= a <= a1) if a0 <= a1 else (a >= a0 or a <= a1):
                    c.put(x, y, ramp, tone)


def cheeks(c, pts, ramp="blush"):
    for x, y in pts:
        c.dot(x, y, ramp, 2, True); c.dot(x + 1, y, ramp, 3, True)


# ------------------------------------------------------------------ 불씨콩: 신난 개구쟁이 불씨 (팔 번쩍, 불꽃 앞머리)

def emberbean():
    c = Canvas()
    # 동그랗게 말린 불꽃 머리 (뒤 큰 불꽃 + 앞 작은 불꽃 컬)
    c.poly([(24, 3), (29, 9), (31, 16), (25, 19), (18, 17), (20, 10)], "flame", grad=(3, 19))
    c.poly([(30, 9), (35, 12), (34, 18), (29, 18)], "flame", grad=(9, 18))
    c.poly([(16, 11), (19, 14), (19, 19), (14, 18)], "flame", grad=(11, 19))
    c.poly([(24, 8), (27, 12), (26, 17), (22, 16)], "flame", tone=4)
    c.dot(23, 3, "flame", 3); c.dot(22, 4, "flame", 3)            # 끝이 살짝 말림
    # 몸통: 머리 큰 2등신 콩
    c.ellipse(24, 30, 13.5, 12.5, "fire")
    c.ellipse(24, 36, 7, 5, "cream", bias=0.15)                   # 배
    # 짧은 다리
    c.ellipse(18, 43, 3.2, 2, "ember"); c.ellipse(30, 43, 3.2, 2, "ember")
    # 만세 하는 팔
    c.ellipse(9, 25, 2.6, 3.6, "fire", bias=0.25)
    c.ellipse(39, 25, 2.6, 3.6, "fire", bias=0.1)
    c.dot(8, 21, "flame", 4); c.dot(40, 21, "flame", 4)           # 손끝 불똥
    # 불똥
    c.dot(6, 15, "flame", 3); c.dot(42, 12, "flame", 4); c.dot(38, 6, "flame", 3)
    # 얼굴: 반짝이는 큰 눈 + 활짝 웃는 입 + 송곳니
    cute_eye(c, 16, 24, 4, 6, look=1); cute_eye(c, 27, 24, 4, 6, look=1)
    for p in [(21, 32), (22, 33), (23, 33), (24, 33), (25, 33), (26, 32)]:
        c.dot(*p, "dark", 2, True)
    for p in [(22, 34), (23, 34), (24, 34), (25, 34)]:
        c.dot(*p, "blush", 1, True)                                # 벌린 입 안
    c.dot(25, 33, "eye", 3, True)                                  # 송곳니
    cheeks(c, [(14, 31), (31, 31)])
    return c.render()


# ------------------------------------------------------------------ 물방울이: 늘 졸린 젤리 (콧방울 + 꾸벅)

def dewdrop():
    c = Canvas()
    # 한쪽으로 휜 물방울 꼭지
    c.poly([(19, 19), (23, 11), (28, 5), (31, 3), (32, 5), (30, 9), (31, 14), (31, 19)], "water", grad=(3, 19))
    c.dot(27, 8, "aqua", 4); c.dot(26, 10, "aqua", 4); c.dot(25, 12, "aqua", 3)
    # 말랑한 몸통 (아래로 살짝 퍼짐)
    c.ellipse(25, 31, 14, 13, "water")
    c.ellipse(21, 27, 7, 6, "aqua", bias=0.1)                      # 비치는 속
    # 반사광
    for x in range(27, 37):
        y = int(31 + math.sqrt(max(0, 1 - ((x + 0.5 - 25) / 14) ** 2)) * 12.5) - 2
        c.dot(x, y, "aqua", 2)
    c.dot(16, 22, "aqua", 4); c.dot(17, 21, "aqua", 4); c.dot(15, 23, "aqua", 3)
    # 작은 지느러미 손
    c.ellipse(10, 35, 3, 2, "aqua", bias=0.1); c.ellipse(40, 35, 3, 2, "water")
    # 얼굴: 반쯤 감긴 졸린 눈 + 작은 입
    cute_eye(c, 17, 27, 4, 6, sleepy=True); cute_eye(c, 28, 27, 4, 6, sleepy=True)
    c.dot(24, 35, "dark", 2, True); c.dot(25, 35, "dark", 2, True)
    cheeks(c, [(14, 33), (33, 33)])
    # Zz
    c.line([(37, 18), (40, 18), (37, 21), (40, 21)], "white", 4)
    c.line([(42, 13), (44, 13), (42, 15), (44, 15)], "white", 3)
    return c.render()


# ------------------------------------------------------------------ 새싹이: 부끄럼쟁이 꼬마 고슴도치 (잎을 꼭 안음)

def sprout():
    c = Canvas()
    # 등의 둥근 잎 가시
    for lx, ly, a in [(37, 22, 0.9), (33, 17, 0.5), (27, 15, 0.15), (21, 16, -0.25), (40, 29, 1.25)]:
        dx, dy = math.sin(a) * 6, -math.cos(a) * 6
        c.ellipse(lx + dx * 0.3, ly + dy * 0.3, 3.4, 4.4, "leaf", bias=0.1)
        c.line([(lx, ly + 2), (lx + dx * 0.5, ly + dy * 0.5)], "leaf2", 2)
    # 동글동글 몸통 + 큰 머리
    c.ellipse(27, 32, 13, 10.5, "fur")
    c.ellipse(19, 30, 9.5, 9, "tan", bias=0.1)                     # 얼굴 (밝은 털)
    c.ellipse(11, 32, 3, 2.4, "tan", bias=0.2)                     # 짧은 주둥이
    c.ellipse(9, 31.5, 1.6, 1.3, "dark"); c.dot(8, 31, "dark", 4, True)
    # 머리 위 새싹
    c.line([(20, 21), (20, 16)], "leaf2", 2)
    c.ellipse(16.5, 15, 3.2, 1.8, "leaf", bias=0.2); c.ellipse(23.5, 14, 3.2, 1.8, "leaf", bias=0.2)
    # 꼭 안고 있는 잎 한 장
    c.poly([(16, 36), (22, 33), (27, 36), (22, 41)], "leaf", grad=(33, 41))
    c.line([(17, 37), (25, 36)], "leaf2", 1)
    c.ellipse(16, 37, 2, 1.6, "tan", bias=0.1); c.ellipse(26, 37, 2, 1.6, "tan")   # 손
    # 발
    c.ellipse(20, 43, 2.6, 1.6, "fur", bias=-0.2); c.ellipse(32, 43, 2.6, 1.6, "fur", bias=-0.2)
    # 얼굴: 옆을 힐끔 보는 큰 눈 + 커다란 볼터치 + 작은 입
    cute_eye(c, 13, 25, 4, 6, look=-1); cute_eye(c, 20, 25, 4, 6, look=-1)
    c.dot(17, 33, "dark", 2, True); c.dot(18, 34, "dark", 2, True); c.dot(19, 33, "dark", 2, True)
    cheeks(c, [(11, 29), (12, 30), (23, 31), (24, 32)])
    # 부끄러움 땀방울
    c.ellipse(28, 23, 1.2, 1.8, "aqua", flat=3)
    return c.render()


# ------------------------------------------------------------------ 산들새: 으쓱대는 꼬마 매 (가슴 쭉, 날개로 브이)

def breezebird():
    c = Canvas()
    # 꼬리깃
    c.poly([(33, 36), (42, 39), (41, 42), (32, 39)], "sky", grad=(36, 42))
    # 브이 하듯 치켜든 날개
    c.poly([(31, 25), (38, 13), (42, 10), (43, 14), (41, 19), (43, 20), (39, 25), (40, 27), (34, 31)], "sky", grad=(10, 31))
    c.line([(40, 14), (35, 22)], "sky", 1); c.line([(41, 20), (36, 26)], "sky", 1)
    # 통통한 몸 (머리가 큰 2등신)
    c.ellipse(24, 29, 13, 12.5, "sky")
    c.ellipse(22, 35, 8, 6.5, "white", bias=0.15)                  # 쭉 내민 하얀 가슴
    # 솜털 머리깃 (회오리 한 가닥)
    c.poly([(21, 18), (22, 11), (27, 9), (30, 12), (27, 13), (25, 17)], "sky", grad=(9, 18))
    c.dot(28, 10, "white", 4); c.dot(24, 11, "white", 3)
    c.poly([(18, 19), (15, 14), (20, 16)], "sky", grad=(14, 19))
    # 작게 굽은 부리
    c.poly([(16, 31), (11, 31), (10, 33), (12, 34), (16, 34)], "beak", grad=(31, 34))
    c.dot(10, 34, "beak", 1)
    # 얼굴: 자신만만한 눈 (한쪽 눈썹만 쓱) + 볼터치
    cute_eye(c, 14, 23, 4, 6, look=-1); cute_eye(c, 23, 23, 4, 6, look=-1)
    c.line([(23, 21), (27, 20)], "dark", 2)
    cheeks(c, [(12, 29), (27, 30)])
    # 발
    for fx in (20, 27):
        c.line([(fx, 41), (fx, 43)], "beak", 2)
        c.dot(fx - 1, 44, "beak", 1); c.dot(fx + 1, 44, "beak", 1)
    # 반짝 바람
    c.line([(4, 20), (8, 18), (10, 19)], "white", 3); c.line([(44, 30), (46, 28)], "white", 4)
    return c.render()


# ================================================================== 사용자 그림 → 같은 디자인을 이 방식으로

def u_emberbean():
    """밤톨 불씨: 갈색 밤껍질 후드 + 주황 얼굴 + 오른쪽으로 휘날리는 불꽃 + 작은 불씨 조각"""
    c = Canvas()
    # 불꽃 (뒤에서 오른쪽으로 휘날림)
    # 오른쪽 위로 크게 휘날리는 불꽃 깃 (바깥 주황 → 안쪽 노랑 → 심지 흰빛)
    c.poly([(13, 19), (12, 13), (15, 8), (17, 11), (19, 5), (23, 8), (26, 2), (29, 6), (34, 3), (33, 8), (37, 7), (33, 13), (28, 18), (20, 20)], "fire", grad=(2, 20))
    c.poly([(15, 18), (15, 13), (18, 14), (21, 8), (24, 11), (27, 6), (29, 10), (32, 9), (28, 15), (21, 18)], "flame", grad=(6, 18))
    c.poly([(18, 18), (19, 14), (22, 15), (24, 12), (25, 16)], "flame", tone=4)
    c.poly([(37, 5), (40, 1), (43, 2), (41, 6), (38, 8)], "flame", grad=(1, 8))   # 떨어진 불씨
    c.dot(40, 3, "flame", 4)
    # 밤껍질 몸통
    c.ellipse(24, 29, 13, 12.5, "chest")
    # 얼굴 (밤 속살)
    c.ellipse(21, 28, 8.5, 7.5, "face", bias=0.1)
    # 앞으로 모은 크림색 손
    c.ellipse(14, 34, 3.4, 2.4, "frill", bias=0.15)
    c.ellipse(20, 36, 3.2, 2.2, "frill", bias=0.05)
    c.dot(17, 35, "frill", 1)
    # 짧은 다리
    c.ellipse(17, 42, 2.8, 2, "feet"); c.ellipse(28, 43, 2.8, 2, "feet")
    # 얼굴: 반짝 큰 눈 + 벌린 입
    cute_eye(c, 16, 25, 3, 5, look=1); cute_eye(c, 23, 25, 3, 5, look=1)
    c.dot(20, 31, "dark", 2, True); c.dot(21, 32, "dark", 2, True); c.dot(22, 31, "dark", 2, True)
    c.dot(21, 31, "blush", 1, True)
    cheeks(c, [(13, 29), (26, 29)])
    return c.render()


def u_dewdrop():
    """달팽이 물방울: 보랏빛 물방울이 달팽이 껍데기 위에 올라앉음, 하얀 주름 깃, 휘어진 꼭지"""
    c = Canvas()
    # 달팽이 껍데기 (나선)
    c.ellipse(29, 35, 13, 9.5, "shell")
    # 나선 무늬: 바깥 고리 → 안쪽 고리 → 가운데 점 (진한 선)
    ring_arc(c, 33, 35, 7.6, 6.5, 200, 160, "shell", 0, 0.85)
    ring_arc(c, 32.5, 35, 4.6, 3.5, 20, 340, "shell", 0, 0.85)
    c.dot(32, 35, "shell", 0); c.dot(33, 35, "shell", 0)
    ring_arc(c, 33, 34, 6.2, 5.2, 200, 300, "shell", 4, 0.85)    # 윗면 반짝임
    # 물방울 몸 (위로 휘어진 꼭지)
    c.poly([(26, 12), (28, 6), (32, 3), (36, 4), (34, 7), (32, 10), (31, 16)], "jelly", grad=(3, 16))
    c.ellipse(24, 22, 12, 10, "jelly")
    c.ellipse(12, 33, 3.6, 4, "jelly", bias=0.1)                   # 왼팔
    # 반짝이 무늬
    for x, y in ((17, 16), (18, 15), (27, 14), (31, 19), (32, 18)):
        c.dot(x, y, "jelly", 4)
    # 하얀 주름 깃 (몸과 껍데기 사이)
    c.poly([(13, 28), (35, 27), (34, 32), (31, 30), (28, 33), (25, 30), (22, 33), (19, 30), (16, 33), (14, 31)], "frill", grad=(27, 33))
    # 얼굴: 동그란 눈
    cute_eye(c, 18, 19, 3, 5); cute_eye(c, 26, 19, 3, 5)
    c.dot(23, 26, "dark", 2, True); c.dot(24, 26, "dark", 2, True)
    cheeks(c, [(15, 24), (30, 24)])
    return c.render()


def u_sprout():
    """씨앗 새싹: 동글한 씨앗 몸 + 머리 위 큰 잎 두 장 + 앞으로 모은 손"""
    c = Canvas()
    # 줄기
    c.line([(26, 22), (27, 16), (29, 12)], "leaf2", 2)
    # 큰 잎 (왼쪽, 아래로 늘어짐)
    c.poly([(26, 18), (18, 10), (10, 9), (5, 13), (6, 20), (12, 26), (20, 25)], "bigleaf", grad=(9, 26))
    c.line([(25, 18), (16, 15), (9, 15)], "bigleaf", 4)
    c.line([(16, 15), (13, 19)], "bigleaf", 4)
    # 작은 잎 (오른쪽 위)
    c.poly([(29, 13), (33, 6), (40, 4), (44, 7), (42, 13), (35, 17)], "bigleaf", grad=(4, 17))
    c.line([(30, 13), (38, 8)], "bigleaf", 4)
    # 씨앗 몸
    c.ellipse(26, 33, 13, 10.5, "seed")
    c.dot(22, 26, "seed", 4); c.dot(23, 25, "seed", 4)
    # 앞으로 모은 손
    c.ellipse(21, 39, 3.6, 2.8, "seed", bias=0.25); c.ellipse(28, 39, 3.6, 2.8, "seed", bias=0.15)
    c.line([(24, 37), (24, 41)], "seed", 1)
    # 발
    c.ellipse(15, 43, 3, 1.6, "seed", bias=-0.1); c.ellipse(36, 43, 3, 1.6, "seed", bias=-0.2)
    # 얼굴: 작은 눈 + 점 입
    for ex in (20, 29):
        for yy in (30, 31, 32):
            c.dot(ex, yy, "dark", 2, True); c.dot(ex + 1, yy, "dark", 2, True)
        c.dot(ex, 30, "eye", 4, True)
    c.dot(25, 34, "dark", 2, True)
    cheeks(c, [(16, 34), (31, 34)])
    return c.render()


def u_breezebird():
    """청록 꼬마새: 머리 위 돌돌 말린 깃 + 크림색 얼굴·배 + 벌린 주황 부리 + 들어 올린 날개"""
    c = Canvas()
    # 돌돌 말린 머리깃
    # 줄기가 위로 솟아 오른쪽으로 돌돌 말림
    c.line([(19, 19), (18, 15), (17, 11), (17, 8)], "curl", 2)
    c.line([(20, 19), (19, 15), (18, 11), (18, 8)], "curl", 3)
    ring_arc(c, 22, 7, 5.2, 3.2, 180, 100, "curl", 3)            # 위를 돌아 오른쪽 아래까지
    ring_arc(c, 22, 7, 5.2, 4.3, 190, 300, "curl", 4)            # 윗면 빛
    c.ellipse(21.5, 8.5, 1.3, 1.3, "curl", flat=3)               # 말린 끝
    # 들어 올린 날개 (오른쪽)
    c.poly([(30, 26), (38, 21), (44, 22), (42, 26), (45, 28), (40, 32), (42, 34), (34, 36)], "teal", grad=(21, 36))
    c.line([(43, 26), (36, 29)], "teal", 1); c.line([(41, 31), (35, 33)], "teal", 1)
    # 몸통
    c.ellipse(24, 30, 11, 11.5, "teal")
    # 머리 털 삐침
    c.poly([(16, 21), (18, 16), (21, 19), (24, 15), (26, 19), (29, 17), (30, 22)], "teal", grad=(15, 22))
    # 크림색 얼굴·배
    c.ellipse(21, 27, 7, 6, "frill", bias=0.1)
    c.ellipse(22, 36, 6.5, 5.5, "frill", bias=0.05)
    # 벌린 부리
    c.poly([(21, 30), (25, 29), (25, 32), (22, 33)], "beak", grad=(29, 33))
    c.dot(23, 31, "blush", 1, True)
    # 다리
    c.line([(20, 41), (20, 43)], "feet", 2); c.line([(27, 41), (27, 43)], "feet", 2)
    c.ellipse(19, 44, 2.4, 1.2, "feet"); c.ellipse(28, 44, 2.4, 1.2, "feet")
    # 눈
    cute_eye(c, 16, 24, 3, 5, look=-1); cute_eye(c, 25, 24, 3, 5, look=-1)
    cheeks(c, [(14, 30), (28, 30)])
    return c.render()


SPRITES = (("emberbean", emberbean), ("dewdrop", dewdrop), ("pebble", sprout), ("breezebird", breezebird),
           ("u_emberbean", u_emberbean), ("u_dewdrop", u_dewdrop), ("u_pebble", u_sprout), ("u_breezebird", u_breezebird))

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    for name, fn in SPRITES:
        im = fn()
        im.save(f"{out}/{name}_48.png")
        im.resize((N * 8, N * 8), Image.NEAREST).save(f"{out}/{name}_x8.png")
    print("done")
