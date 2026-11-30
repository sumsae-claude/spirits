"""아이템·합성표 생성기 (원작 구조 참고: 무기/장비/약품/특수/이벤트 탭, 재료 A + 재료 B = 결과).
이름·구성은 새로 만든 것. 수치 규모는 원작 데이터 시트(아이템 약 365개, 조합 약 640개)를 참고해 줄인 것.
사용: python3 tools/data/gen_items.py  → data/items.json, data/recipes.json
"""
import json, os
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
items = {}
recipes = []

EL = ["fire", "water", "wind", "grass"]
EL_KO = {"fire": "불", "water": "물", "wind": "바람", "grass": "풀"}
EL_STAT = {"fire": "str", "water": "mp", "wind": "agi", "grass": "def"}  # 속성 → 대표 능력치
EL_COL = {"fire": "#e8613f", "water": "#4a8cf0", "wind": "#9fe0ee", "grass": "#62c652"}


# 장비 밸런스 (사용자 요청: 장비 하나로 피해가 확 뛰지 않게) — 능력치 보너스는 표의 절반, HP·MP는 0.6배
BONUS_SCALE = {"str": 0.5, "agi": 0.5, "def": 0.5, "int": 0.5, "hp": 0.6, "mp": 0.6}


def add(iid, name, kind, tab, icon, color, price, desc, **kw):
    assert iid not in items, iid
    d = {"name": name, "kind": kind, "tab": tab, "icon": icon, "color": color, "price": price, "desc": desc}
    if "bonus" in kw:
        b = {}
        for k, v in kw["bonus"].items():
            if k in BONUS_SCALE and v > 0:
                v = max(1, int(round(v * BONUS_SCALE[k])))
            b[k] = v
        kw["bonus"] = b
    d.update(kw)
    items[iid] = d


def rec(a, b, out):
    assert a in items and b in items and out in items, (a, b, out)
    key = tuple(sorted([a, b]))
    for r in recipes:
        if tuple(sorted(r["in"])) == key:
            raise Exception("dup recipe %s" % (key,))
    recipes.append({"in": [a, b], "out": out})


# ------------------------------------------------------------------ 재료 (특수 탭에 보임: 원작도 꽃·가루·결정이 특수/약품 칸)
add("herb", "약초", "material", "medical", "leaf", "#7ccf5a", 6, "어디서나 자라는 약초. 물에 우리면 약이 된다.")
add("spirit_stone", "정령석", "material", "special", "stone", "#c8b6ff", 60, "정령의 힘이 굳은 돌. 무언가를 굳히거나 힘을 더할 때 쓴다.")
add("ember_shard", "불씨 조각", "material", "special", "shard", EL_COL["fire"], 12, "불 정령이 남긴 따뜻한 조각.", element="fire")
add("dew_crystal", "이슬 결정", "material", "special", "shard", EL_COL["water"], 12, "물 정령이 남긴 맑은 결정.", element="water")
add("gale_plume", "바람 깃털", "material", "special", "feather", EL_COL["wind"], 12, "바람 정령이 남긴 가벼운 깃털.", element="wind")
add("sprout_leaf", "새싹 잎", "material", "special", "leaf", EL_COL["grass"], 12, "풀 정령이 남긴 싱싱한 잎.", element="grass")
# 나뭇가지·원석: 재료지만 약간의 능력치가 있어 장착도 된다 (원작 상점처럼)
add("twig", "마른 나뭇가지", "equip", "equip", "twig", "#a77b4f", 2, "가볍다. 들고 있으면 몸이 조금 가볍다.", bonus={"agi": 1})
add("oak_twig", "참나무 가지", "equip", "equip", "twig", "#7a5a34", 4, "단단한 가지.", bonus={"str": 1})
add("pine_twig", "솔가지", "equip", "equip", "twig", "#3f7a4a", 5, "송진 냄새가 나는 가지.", bonus={"def": 1})
add("rough_ore", "거친 원석", "equip", "equip", "ore", "#9a9a9a", 30, "아무렇게나 깨진 원석.", bonus={"agi": 1})
add("white_ore", "흰 원석", "equip", "equip", "ore", "#e8e8f0", 80, "맑은 기운이 도는 흰 돌.", bonus={"mp": 2})
add("iron_ore", "철광석", "equip", "equip", "ore", "#7b6f66", 40, "벼리면 무기가 된다.", bonus={"str": 2})
# 기본 재료 (상점·채집): 합성에 자연스러운 연결고리
add("rope", "노끈", "material", "special", "rope", "#c8a46a", 8, "질긴 끈. 돌이나 잎을 꿰어 목에 걸거나, 가지에 매면 쓸 데가 많다.")
add("clear_water", "맑은 물", "material", "medical", "bottle", "#bfe6ff", 5, "샘에서 뜬 물. 약초나 꽃, 결정을 우려내기 좋다.")
add("empty_bottle", "빈 병", "material", "special", "bottle", "#e6eef5", 10, "무언가를 담아 두기 좋은 병.")
add("leather", "가죽 조각", "material", "special", "leather", "#9a6a40", 15, "부드러운 가죽. 신이나 장갑, 갑옷 조각을 만들 수 있다.")
add("cloth", "천 조각", "material", "special", "cloth", "#d8d0f0", 12, "튼튼한 천. 옷이나 띠, 부적 종이로 쓴다.")
add("sharp_stone", "날카로운 돌", "material", "special", "shard", "#a8a8b0", 6, "깨진 면이 날카롭다. 가지에 묶으면 칼날이 된다.")

# 속성 계열: 꽃 → 향수 → 가루 → 결정 → 보주 (결정·보주는 장착하면 속성 능력치)
FLOWER = {"fire": "불꽃잎꽃", "water": "물망울꽃", "wind": "깃바람꽃", "grass": "이슬잎꽃"}
for e in EL:
    st = EL_STAT[e]
    add(e + "_flower", FLOWER[e], "material", "special", "flower", EL_COL[e], 4, "%s 기운을 머금은 꽃. 물에 우리거나 빻아 쓴다." % EL_KO[e], element=e)
    add(e + "_perfume", "%s의 향수" % EL_KO[e], "material", "special", "bottle", EL_COL[e], 30, "꽃을 우려낸 향수. 천에 먹이거나 다른 향과 섞는다.", element=e)
    add(e + "_powder", "%s의 가루" % EL_KO[e], "material", "special", "pouch", EL_COL[e], 45, "꽃을 빻은 고운 가루. 정령석에 굳히면…", element=e)
    add(e + "_crystal", "%s의 결정" % EL_KO[e], "equip", "special", "crystal", EL_COL[e], 60, "%s 기운이 굳은 결정. 장착하면 조금 강해진다. 반지에 박거나 모아 볼 것." % EL_KO[e], element=e, bonus={st: 1 if st != "mp" else 2})
    add(e + "_orb", "%s의 보주" % EL_KO[e], "equip", "special", "orb", EL_COL[e], 300, "%s 기운이 가득한 구슬." % EL_KO[e], element=e, bonus={st: 8 if st != "mp" else 12})

# ------------------------------------------------------------------ 무기 (공격 위주)
W = [  # id, 이름, 아이콘, 공격, 기타, 가격, 설명
    ("wood_wand", "나무 지팡이", "staff", 3, {}, 30, "초보 정령사의 지팡이."),
    ("stone_blade", "돌칼날", "sword", 5, {}, 60, "돌을 갈아 만든 칼날."),
    ("iron_claw", "강철 발톱", "claw", 6, {}, 90, "날카롭게 벼린 발톱."),
    ("bronze_dagger", "청동 단검", "sword", 8, {"agi": 1}, 130, "가볍고 손에 잘 맞는 단검."),
    ("crystal_rod", "수정 막대", "staff", 4, {"mp": 6, "int": 3}, 120, "마력이 깃든 수정."),
    ("conductor_staff", "정령사의 지휘봉", "staff", 3, {"mp": 6, "int": 2}, 110, "정령과 마음을 잇는 지휘봉. 정령사에게 잘 맞는다."),
    ("steel_sword", "강철 검", "sword", 12, {}, 220, "잘 벼린 강철 검."),
    ("silver_sword", "은빛 검", "sword", 18, {}, 380, "달빛처럼 빛나는 검."),
    ("star_sword", "별빛 검", "sword", 26, {"agi": 2}, 620, "별 조각을 녹여 만든 검."),
    ("spirit_sword", "정령검", "sword", 36, {"mp": 6}, 1000, "정령의 실로 묶은 전설의 검."),
    ("storm_feather", "폭풍 깃털", "feather", 4, {"agi": 3}, 140, "바람을 머금은 깃털."),
    ("ember_fang", "불씨 송곳니", "claw", 8, {}, 260, "식지 않는 불씨가 깃든 송곳니."),
    ("reed_flute", "갈대 피리", "staff", 5, {"agi": 2}, 210, "불면 정령의 발걸음이 가벼워진다."),
]
for iid, nm, ic, a, extra, pr, ds in W:
    b = {"str": a}
    b.update(extra)
    add(iid, nm, "equip", "weapon", ic, "#c9ced8" if ic == "sword" else "#c79a5a", pr, ds, bonus=b)
EW = {  # 속성 무기 (2단계)
    "fire": [("flame_spear", "열화의 창", "spear", {"str": 14}), ("blaze_halberd", "업화의 도끼창", "spear", {"str": 24})],
    "water": [("wave_staff", "물결 지팡이", "staff", {"str": 8, "mp": 10, "int": 5}), ("abyss_trident", "심해의 삼지창", "spear", {"str": 15, "mp": 16})],
    "wind": [("gale_bow", "바람깃 활", "bow", {"str": 10, "agi": 3}), ("tempest_bow", "폭풍의 활", "bow", {"str": 17, "agi": 6})],
    "grass": [("thorn_whip", "가시 덩굴채찍", "whip", {"str": 10, "def": 3}), ("oak_hammer", "고목의 망치", "hammer", {"str": 18, "def": 6})],
}
for e in EL:
    for i, (iid, nm, ic, b) in enumerate(EW[e]):
        add(iid, nm, "equip", "weapon", ic, EL_COL[e], 240 if i == 0 else 560, "%s 기운이 깃든 무기." % EL_KO[e], element=e, bonus=b)

# ------------------------------------------------------------------ 장비 (반지·목걸이·옷)
add("brass_ring", "놋쇠 반지", "equip", "equip", "ring", "#d8a840", 50, "아무 무늬 없는 반지. 보석을 박을 수 있다.", bonus={})
add("silver_ring", "은 반지", "equip", "equip", "ring", "#dfe3ea", 80, "은으로 만든 반지.", bonus={"mp": 2, "int": 2})
RING = {"fire": "홍옥 반지", "water": "청옥 반지", "wind": "하늘옥 반지", "grass": "녹옥 반지"}
BIGRING = {"fire": "태양의 반지", "water": "샘의 반지", "wind": "구름의 반지", "grass": "숲의 반지"}
for e in EL:
    st = EL_STAT[e]
    add(e + "_ring", RING[e], "equip", "equip", "ring", EL_COL[e], 150, "%s 결정을 박은 반지." % EL_KO[e], element=e, bonus={st: 3 if st != "mp" else 5})
    add(e + "_ring2", BIGRING[e], "equip", "equip", "ring", EL_COL[e], 500, "%s 보주를 박은 반지." % EL_KO[e], element=e, bonus={st: 12 if st != "mp" else 18})
EQ = [
    ("leaf_charm", "잎사귀 부적", "amulet", "#7ccf5a", 70, {"hp": 10}, "생명력을 북돋는 부적."),
    ("stone_amulet", "돌 목걸이", "amulet", "#9a9a9a", 80, {"def": 4}, "몸을 단단하게 해준다."),
    ("wind_boots", "바람 신발", "boots", EL_COL["wind"], 100, {"mov": 1, "agi": 1}, "한 칸 더 멀리 움직인다."),
    ("swift_greaves", "질풍 각반", "boots", EL_COL["wind"], 300, {"mov": 2}, "두 칸 더 멀리 움직인다."),
    ("sage_robe", "현자의 로브", "cloak", "#8a7ad8", 140, {"hp": 8, "mp": 10}, "마력을 지켜주는 로브. 정령사에게 잘 맞는다."),
    ("mana_pearl", "마력 진주", "pearl", "#e8e0ff", 110, {"mp": 8, "def": 1}, "마력이 샘솟는 진주."),
    ("tide_ring", "물결 반지", "ring", EL_COL["water"], 180, {"mp": 6, "def": 2, "int": 4}, "잔잔한 물결 무늬가 새겨진 반지."),
    ("mist_cloak", "안개 망토", "cloak", "#b8c4d8", 240, {"hp": 6, "def": 5}, "안개처럼 공격을 흘려보내는 망토."),
    ("swift_band", "질풍 띠", "band", EL_COL["wind"], 150, {"agi": 4}, "몸이 바람처럼 가벼워진다."),
    ("bond_knot", "인연의 매듭", "amulet", "#ffb0c8", 100, {"cost": -1}, "이 정령의 소환 유지비 −1."),
    ("pact_ribbon", "계약의 리본", "band", "#ff9ec0", 180, {"summon": -2}, "이 정령을 소환할 때 드는 MP −2."),
    ("bond_ring", "인연의 고리", "ring", "#ffb0c8", 420, {"summon": -3, "cost": -1}, "소환 MP −3, 유지비 −1. 정령과 마음이 이어진 고리."),
    ("straw_sandals", "가벼운 짚신", "boots", "#c8a060", 160, {"mov": 1}, "발이 가벼워져 한 칸 더 움직인다."),
    ("gale_boots", "질풍 장화", "boots", EL_COL["wind"], 380, {"mov": 2, "agi": 4}, "바람을 차고 달리는 장화. 이동 +2."),
    ("thrift_bead", "절약의 구슬", "pearl", "#a8e8d0", 150, {"mp_use": -1}, "기술에 드는 MP −1."),
    ("far_lens", "멀리보기 렌즈", "lens", "#d0e8ff", 200, {"range": 1}, "사거리 2 이상인 기술의 사거리 +1."),
    ("life_seed", "생명의 씨앗", "seed", "#7ccf5a", 180, {"hp_regen": 3}, "라운드마다 HP 3 회복."),
    ("mana_spring", "마력의 샘물병", "bottle", "#6b9cff", 200, {"mp_regen": 2}, "라운드마다 MP 2 회복."),
    ("guard_shell", "수호의 껍질", "shell", "#d8c090", 260, {"def": 6, "hp": 6}, "단단한 껍질로 만든 갑옷 조각."),
    ("aim_band", "조준 머리띠", "band", "#f0a050", 120, {"hit": 5, "agi": 1}, "이마를 동여매면 눈이 또렷해진다. 명중 +5."),
    ("hawk_bead", "매눈 구슬", "pearl", "#ffd070", 220, {"hit": 8}, "매의 눈처럼 멀리까지 보인다. 명중 +8."),
    ("star_lens", "별빛 렌즈", "lens", "#c8e0ff", 420, {"hit": 12, "mp": 4}, "별빛을 모은 렌즈. 명중 +12."),
]
for iid, nm, ic, col, pr, b, ds in EQ:
    add(iid, nm, "equip", "equip", ic, col, pr, ds, bonus=b)
add("revive_feather", "부활의 깃털", "equip", "equip", "feather", "#fff0a0", 600, "쓰러지면 HP가 가득 찬 채 되살아난다. 여러 개를 들어도 전투마다 한 번.", bonus={"hp": 2}, special="revive")
add("spirit_bell", "계약의 방울", "equip", "equip", "bell", "#ffd973", 320, "디스펠 성공률 +10%. 정령사가 들면 효과가 있다.", bonus={"mp": 4}, special="bind")

# ------------------------------------------------------------------ 약품 (전투 중 쓰는 회복 도구)
MED = [  # id, 이름, 아이콘, 색, 가격, 효과, 사거리, 범위, 설명
    ("bitter_herb", "쓴풀", "leaf", "#5aa84a", 8, {"type": "heal", "amount": 8}, [0, 1], 0, "씹으면 쓰지만 기운이 난다. HP 8 회복."),
    ("sweet_leaf", "단잎", "leaf", "#9ad86a", 12, {"type": "heal", "amount": 12}, [0, 1], 0, "달큰한 잎. HP 12 회복."),
    ("red_berry", "붉은 열매", "fruit", "#e04848", 18, {"type": "heal", "amount": 15}, [0, 1], 0, "새콤한 열매. HP 15 회복."),
    ("gold_gourd", "황금 박", "fruit", "#e8b030", 25, {"type": "mp", "amount": 10}, [0, 1], 0, "속이 꽉 찬 박. MP 10 회복."),
    ("honey_cake", "꿀떡", "cake", "#f0d090", 60, {"type": "heal", "amount": 30}, [0, 1], 0, "마을 할머니의 꿀떡. HP 30 회복."),
    ("berry_juice", "열매즙", "bottle", "#e85060", 40, {"type": "heal", "amount": 22}, [0, 1], 0, "붉은 열매를 물에 짠 즙. HP 22 회복."),
    ("gourd_tea", "박차", "bottle", "#e8c060", 45, {"type": "mp", "amount": 15}, [0, 1], 0, "황금 박을 우린 차. MP 15 회복."),
    ("herb_potion", "회복약", "potion", "#e85a6a", 30, {"type": "heal", "amount": 25}, [0, 1], 0, "자신이나 옆 칸 1명의 HP를 25 회복."),
    ("herb_potion2", "상급 회복약", "potion", "#f07080", 90, {"type": "heal", "amount": 35}, [0, 1], 1, "고른 칸과 그 둘레 아군의 HP를 35 회복."),
    ("herb_potion3", "최상급 회복약", "potion", "#ff90a0", 240, {"type": "heal", "amount": 50}, [0, 2], 2, "2칸 안을 골라 반경 2칸 아군의 HP를 50 회복."),
    ("elixir", "생명의 비약", "potion", "#fff0a0", 500, {"type": "heal", "amount": 99}, [0, 1], 0, "HP를 가득 회복."),
    ("mana_water", "마력수", "bottle", "#6b9cff", 50, {"type": "mp", "amount": 20}, [0, 1], 0, "자신이나 옆 칸 1명의 MP를 20 회복."),
    ("mana_water2", "진한 마력수", "bottle", "#4a7aff", 140, {"type": "mp", "amount": 35}, [0, 1], 1, "고른 칸과 그 둘레 아군의 MP를 35 회복."),
    ("clean_herb", "정화초", "leaf", "#c8f0a0", 40, {"type": "cure"}, [0, 1], 0, "자신이나 옆 칸 1명의 상태이상을 푼다."),
    ("clean_incense", "정화의 향", "incense", "#e0f8c8", 120, {"type": "cure"}, [0, 1], 1, "고른 칸과 그 둘레 아군의 상태이상을 푼다."),
]
for iid, nm, ic, col, pr, eff, rg, ar, ds in MED:
    add(iid, nm, "tool", "medical", ic, col, pr, ds, effect=eff, range=rg, area=ar)

# ------------------------------------------------------------------ 특수 (전투용 부적·가루·향)
SP = [
    ("ember_charm", "불씨 부적", "charm", EL_COL["fire"], 70, {"type": "damage", "amount": 18, "element": "fire"}, [1, 3], 0, "1~3칸 떨어진 적 하나에게 불 속성 18 피해(반드시 맞음)."),
    ("frost_charm", "물보라 부적", "charm", EL_COL["water"], 70, {"type": "damage", "amount": 18, "element": "water"}, [1, 3], 0, "1~3칸 떨어진 적 하나에게 물 속성 18 피해(반드시 맞음)."),
    ("gust_charm", "돌개바람 부적", "charm", EL_COL["wind"], 70, {"type": "damage", "amount": 18, "element": "wind"}, [1, 3], 0, "1~3칸 떨어진 적 하나에게 바람 속성 18 피해(반드시 맞음)."),
    ("vine_charm", "덩굴 부적", "charm", EL_COL["grass"], 70, {"type": "damage", "amount": 18, "element": "grass"}, [1, 3], 0, "1~3칸 떨어진 적 하나에게 풀 속성 18 피해(반드시 맞음)."),
    ("blaze_charm", "화염 부적", "charm", EL_COL["fire"], 200, {"type": "damage", "amount": 32, "element": "fire"}, [1, 3], 1, "적 하나와 그 둘레에 불 속성 32 피해."),
    ("tidal_charm", "해일 부적", "charm", EL_COL["water"], 200, {"type": "damage", "amount": 32, "element": "water"}, [1, 3], 1, "적 하나와 그 둘레에 물 속성 32 피해."),
    ("storm_charm", "폭풍 부적", "charm", EL_COL["wind"], 200, {"type": "damage", "amount": 32, "element": "wind"}, [1, 3], 1, "적 하나와 그 둘레에 바람 속성 32 피해."),
    ("thorn_charm", "가시숲 부적", "charm", EL_COL["grass"], 200, {"type": "damage", "amount": 32, "element": "grass"}, [1, 3], 1, "적 하나와 그 둘레에 풀 속성 32 피해."),
    ("sleep_powder", "잠의 가루", "pouch", "#a0b8ff", 90, {"type": "status", "status": "sleep", "chance": 70}, [1, 2], 0, "적 하나를 70% 확률로 잠재운다."),
    ("poison_powder", "독 가루", "pouch", "#b070e0", 80, {"type": "status", "status": "poison", "chance": 80}, [1, 2], 0, "적 하나를 80% 확률로 중독시킨다."),
    ("haze_incense", "혼란의 향", "incense", "#ffc070", 110, {"type": "status", "status": "confusion", "chance": 60}, [1, 2], 0, "적 하나를 60% 확률로 혼란시킨다."),
    ("bind_incense", "매듭 향", "incense", "#ffd973", 80, {"type": "bind", "amount": 20}, [0, 0], 0, "정령사 자신에게. 이번 전투의 다음 디스펠 성공률 +20%."),
    ("bind_incense2", "굳은 매듭 향", "incense", "#ffe9a0", 220, {"type": "bind", "amount": 35}, [0, 0], 0, "정령사 자신에게. 다음 디스펠 성공률 +35%."),
]
for iid, nm, ic, col, pr, eff, rg, ar, ds in SP:
    add(iid, nm, "tool", "special", ic, col, pr, ds, effect=eff, range=rg, area=ar)

# ------------------------------------------------------------------ 이벤트 (이야기 아이템: 팔 수 없음)
add("old_thread", "끊어진 실 한 가닥", "material", "event", "thread", "#ffd973", 0, "수호 정령에게서 풀려 나온 금빛 실. 무언가의 단서 같다.")
add("grey_badge", "회색 결사 배지", "material", "event", "badge", "#8a8a96", 0, "결사 정찰병이 떨어뜨린 배지.")

# ------------------------------------------------------------------ 합성표 (A + B = 결과) — 재료와 결과가 말이 되게 (사용자 요청)
shard = {"fire": "ember_shard", "water": "dew_crystal", "wind": "gale_plume", "grass": "sprout_leaf"}
charm1 = {"fire": "ember_charm", "water": "frost_charm", "wind": "gust_charm", "grass": "vine_charm"}
charm2 = {"fire": "blaze_charm", "water": "tidal_charm", "wind": "storm_charm", "grass": "thorn_charm"}
for e in EL:
    rec(e + "_flower", "clear_water", e + "_perfume")     # 꽃을 물에 우리면 향수
    rec(e + "_flower", e + "_flower", e + "_powder")      # 꽃을 빻으면 가루
    rec(e + "_powder", "spirit_stone", e + "_crystal")    # 가루를 정령석에 굳히면 결정
    rec(e + "_crystal", e + "_crystal", e + "_orb")       # 결정을 모으면 보주
    rec(e + "_crystal", "brass_ring", e + "_ring")        # 반지에 결정을 박음
    rec(e + "_orb", "silver_ring", e + "_ring2")          # 은 반지에 보주를 박음
    rec(shard[e], "cloth", charm1[e])                     # 천에 정령의 기운을 담은 부적
    rec(charm1[e], e + "_powder", charm2[e])              # 가루를 더해 센 부적
    rec(EW[e][0][0], e + "_orb", EW[e][1][0])             # 속성 무기에 보주를 박음
rec("oak_twig", "fire_crystal", "flame_spear")            # 자루 + 불 결정 창날
rec("crystal_rod", "water_crystal", "wave_staff")
rec("pine_twig", "rope", "gale_bow")                      # 가지 + 노끈 = 활
rec("rope", "grass_crystal", "thorn_whip")                # 노끈에 풀 기운 = 덩굴 채찍
# 무기
rec("twig", "oak_twig", "wood_wand")
rec("oak_twig", "sharp_stone", "stone_blade")             # 막대기 + 날카로운 돌 = 돌칼날
rec("leather", "iron_ore", "iron_claw")                   # 가죽 장갑 + 쇠 = 발톱
rec("stone_blade", "iron_ore", "bronze_dagger")
rec("bronze_dagger", "iron_ore", "steel_sword")
rec("steel_sword", "white_ore", "silver_sword")
rec("silver_sword", "spirit_stone", "star_sword")
rec("star_sword", "old_thread", "spirit_sword")           # 수호 정령의 금빛 실로 묶은 검
rec("wood_wand", "white_ore", "crystal_rod")
rec("wood_wand", "spirit_stone", "conductor_staff")
rec("gale_plume", "wind_powder", "storm_feather")
rec("iron_claw", "ember_shard", "ember_fang")
rec("twig", "gale_plume", "reed_flute")
# 장비
rec("rough_ore", "rough_ore", "brass_ring")
rec("brass_ring", "white_ore", "silver_ring")
rec("sprout_leaf", "rope", "leaf_charm")                  # 잎을 끈에 꿴 부적
rec("rough_ore", "rope", "stone_amulet")                  # 돌 + 노끈 = 돌 목걸이
rec("leather", "gale_plume", "wind_boots")                # 가죽 + 바람 깃털 = 바람 신발
rec("wind_boots", "wind_orb", "swift_greaves")
rec("cloth", "mana_water", "sage_robe")                   # 마력수에 적신 천
rec("white_ore", "water_powder", "mana_pearl")
rec("brass_ring", "dew_crystal", "tide_ring")
rec("cloth", "water_perfume", "mist_cloak")               # 물 향수를 먹인 천 망토
rec("cloth", "wind_powder", "swift_band")
rec("rope", "spirit_stone", "bond_knot")
rec("cloth", "bond_knot", "pact_ribbon")                  # 천 + 매듭 = 계약의 리본
rec("pact_ribbon", "silver_ring", "bond_ring")            # 리본을 은 반지에 = 인연의 고리
rec("rope", "leather", "straw_sandals")                   # 노끈 + 가죽 = 짚신
rec("straw_sandals", "wind_orb", "gale_boots")            # 짚신 + 바람의 보주 = 질풍 장화                  # 정령석을 맨 매듭
rec("mana_pearl", "spirit_stone", "thrift_bead")
rec("white_ore", "wind_crystal", "far_lens")
rec("sprout_leaf", "grass_crystal", "life_seed")
rec("empty_bottle", "water_crystal", "mana_spring")       # 병에 물 결정 = 마르지 않는 마력의 샘물병
rec("leather", "grass_crystal", "guard_shell")
rec("cloth", "fire_flower", "aim_band")                   # 붉은 꽃물 들인 천 머리띠
rec("white_ore", "gale_plume", "hawk_bead")               # 맑은 돌 + 매 깃털
rec("far_lens", "white_ore", "star_lens")
rec("herb", "spirit_stone", "bind_incense")               # 약초를 정령석 위에 피운 향
rec("bind_incense", "spirit_stone", "bind_incense2")
rec("gale_plume", "herb_potion3", "revive_feather")       # 최상급 회복약을 머금은 깃털
rec("iron_ore", "bind_incense", "spirit_bell")            # 매듭 향을 담은 쇠 방울
# 약품
rec("herb", "clear_water", "herb_potion")                 # 약초 + 맑은 물 = 회복약
rec("red_berry", "clear_water", "berry_juice")            # 열매 + 물 = 열매즙
rec("herb_potion", "herb_potion", "herb_potion2")         # 진하게 졸임
rec("herb_potion2", "spirit_stone", "herb_potion3")
rec("herb_potion3", "grass_orb", "elixir")
rec("dew_crystal", "clear_water", "mana_water")           # 이슬 결정 + 물 = 마력수
rec("mana_water", "mana_water", "mana_water2")
rec("gold_gourd", "clear_water", "gourd_tea")
rec("herb", "sprout_leaf", "clean_herb")
rec("clean_herb", "grass_perfume", "clean_incense")
# 특수
rec("water_powder", "bitter_herb", "sleep_powder")
rec("grass_powder", "bitter_herb", "poison_powder")
rec("fire_perfume", "wind_perfume", "haze_incense")

# 레시피 힌트용 낱말 (레시피 표의 모르는 칸: "[반지] + [결정] → ?")
WORD = {"ring": "반지", "crystal": "결정", "orb": "보주", "ore": "원석", "twig": "가지", "rope": "노끈", "bottle": "병·물",
        "leaf": "잎·풀", "flower": "꽃", "pouch": "가루", "shard": "조각", "feather": "깃털", "stone": "정령석", "potion": "회복약",
        "staff": "지팡이", "sword": "검", "claw": "발톱", "spear": "창", "bow": "활", "whip": "채찍", "hammer": "망치", "amulet": "목걸이",
        "boots": "신발", "cloak": "망토", "pearl": "구슬", "band": "띠", "lens": "렌즈", "seed": "씨앗", "shell": "껍질", "bell": "방울",
        "fruit": "열매", "cake": "떡", "charm": "부적", "incense": "향", "thread": "실", "badge": "배지", "leather": "가죽", "cloth": "천"}
for r in recipes:
    r["hint"] = ["%s" % WORD.get(items[x]["icon"], "재료") for x in r["in"]]

os.makedirs(os.path.join(ROOT, "data"), exist_ok=True)
json.dump(items, open(os.path.join(ROOT, "data", "items.json"), "w", encoding="utf-8"), ensure_ascii=False, indent="\t")
json.dump(recipes, open(os.path.join(ROOT, "data", "recipes.json"), "w", encoding="utf-8"), ensure_ascii=False, indent="\t")
from collections import Counter
print(len(items), "items", Counter(v["tab"] for v in items.values()), len(recipes), "recipes")
