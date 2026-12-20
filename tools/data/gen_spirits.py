"""정령 88종 데이터 생성기 (B단계). roster.py 목록 → data/spirits.json, data/skills.json 에 합침.
- 지금 있는 16종의 능력치·기술은 그대로 두고, 1차 진화 레벨만 Lv10으로, 2단계에 3단계 진화를 이어 붙인다.
- 새 정령 능력치 = 역할 틀 × 단계 배율 × 속성 성향 (원작 시트 규모 참고: 진화 Lv10/20, 1~3기술 명중 약 85/75/65)
- 수호 정령·동반자는 건드리지 않음
사용: python3 tools/data/gen_spirits.py
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from roster import ROSTER
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
SP = os.path.join(ROOT, "data", "spirits.json")
SK = os.path.join(ROOT, "data", "skills.json")
species = json.load(open(SP, encoding="utf-8"))
skills = json.load(open(SK, encoding="utf-8"))
EXISTING = {k for k in species if not species[k].get("guardian") and not species[k].get("companion")}

# ---------------------------------------------------------------- 역할 틀 (1단계 기준)
ROLE = {
    # HP는 사용자 요청으로 낮춤 (기본 ×0.7, 성장 ×0.45 — 최종 진화 무렵 99에 가까워지게)
    "balance": ({"hp": 21, "mp": 12, "str": 11, "def": 7, "agi": 9, "mov": 3}, {"hp": 2.25, "mp": 1.4, "str": 2.4, "def": 1.4, "agi": 1.1}),
    "rush":    ({"hp": 18, "mp": 12, "str": 12, "def": 5, "agi": 13, "mov": 4}, {"hp": 1.89, "mp": 1.3, "str": 2.8, "def": 1.0, "agi": 1.6}),
    "tank":    ({"hp": 27, "mp": 12, "str": 9, "def": 11, "agi": 6, "mov": 3}, {"hp": 2.61, "mp": 1.3, "str": 1.8, "def": 2.0, "agi": 0.8}),
    "wall":    ({"hp": 28, "mp": 10, "str": 7, "def": 15, "agi": 4, "mov": 2}, {"hp": 2.7, "mp": 1.1, "str": 1.4, "def": 2.8, "agi": 0.6}),
    "ranged":  ({"hp": 18, "mp": 16, "str": 11, "def": 5, "agi": 10, "mov": 3}, {"hp": 1.8, "mp": 2.0, "str": 2.4, "def": 1.0, "agi": 1.2}),
    "support": ({"hp": 21, "mp": 18, "str": 8, "def": 7, "agi": 9, "mov": 3}, {"hp": 2.16, "mp": 2.4, "str": 1.6, "def": 1.4, "agi": 1.1}),
    "hex":     ({"hp": 20, "mp": 16, "str": 9, "def": 6, "agi": 10, "mov": 3}, {"hp": 1.98, "mp": 2.0, "str": 2.0, "def": 1.2, "agi": 1.3}),
    "brute":   ({"hp": 22, "mp": 10, "str": 14, "def": 7, "agi": 8, "mov": 3}, {"hp": 2.34, "mp": 1.1, "str": 3.2, "def": 1.3, "agi": 1.0}),
}
EL = {  # 속성 성향 (성장치 배율) — 지금 데이터와 같은 규칙
    "fire": {"str": 1.3, "def": 1.2, "mp": 0.8},
    "wind": {"agi": 1.4, "mp": 1.2, "str": 0.85, "hp": 0.85},
    "grass": {"def": 1.4, "hp": 1.2, "str": 1.1, "mp": 0.8, "agi": 0.8},
    "water": {"mp": 1.5, "agi": 1.1, "str": 0.85, "hp": 0.85},
}
STAGE_BASE = [1.0, 1.35, 1.7]
STAGE_GROW = [1.0, 1.2, 1.4]

# ---------------------------------------------------------------- 기술 (새 계열마다 1·2·3단계 + 숨은 기술, 단일은 2개)
# (id, 이름, 사거리 min~max, 상태이상, 설명)
T = {}
def fam(key, el, t1, t2, t3, hid):
    T[key] = (el, t1, t2, t3, hid)
# 불
fam("cindernewt", "fire", ("ember_spit", "불씨뱉기", 1, 2, "", "작은 불씨를 뱉는다."), ("lava_breath", "용암 숨결", 1, 2, "", "뜨거운 용암 숨을 내뿜는다."), ("volcano_roar", "화산 포효", 1, 3, "", "화산처럼 불길을 뿜어 낸다."), ("magma_tail", "용암 꼬리치기", 1, 1, "petrify", "굳은 용암 꼬리로 내리쳐 굳게 만든다."))
fam("torchimp", "fire", ("wisp_light", "도깨비 불빛", 1, 3, "confusion", "홀리는 불빛을 띄운다."), ("ghost_fire", "귀화", 2, 3, "", "푸른 귀화를 날린다."), ("soul_blaze", "혼불 폭발", 2, 4, "sleep", "혼불을 터뜨려 넋을 잃게 한다."), ("torch_swing", "횃불 휘두르기", 1, 2, "confusion", "횃불을 빙빙 돌려 정신을 빼놓는다."))
fam("glowfairy", "fire", ("glow_dust", "반딧불 가루", 1, 3, "confusion", "반짝이는 가루를 뿌린다."), ("wing_flare", "불꽃 날갯짓", 2, 3, "", "날갯짓으로 불꽃을 흩뿌린다."), ("sky_flare", "염천 섬광", 2, 4, "confusion", "하늘을 물들이는 불꽃 섬광."), ("moth_dance", "나비 불춤", 1, 3, "sleep", "나풀거리는 춤으로 졸음을 부른다."))
fam("matchkid", "fire", ("match_flick", "성냥 튕기기", 2, 3, "", "불붙은 성냥을 튕겨 던진다."), ("fire_ring", "불꽃 고리", 2, 4, "", "불꽃 고리를 던진다."), ("hellfire", "업화의 마법", 2, 4, "", "모든 것을 태우는 대마법."), ("magic_trick", "불꽃 마술", 1, 3, "confusion", "펑! 하고 터지는 불꽃 마술."))
fam("ashfox3", "fire", None, None, ("heaven_descent", "천화강림", 1, 3, "confusion", "금빛 고리를 열어 하늘불을 쏘아 보낸다."), None)
fam("emberbean3", "fire", None, None, ("solar_flare", "태양 불꽃", 1, 3, "", "작은 태양처럼 눈부신 불꽃."), None)
# 물
fam("jellykid", "water", ("jelly_bump", "말랑 박치기", 1, 3, "", "말랑한 몸으로 통 튕긴다."), ("venom_sting", "독침 쏘기", 2, 4, "poison", "독침을 멀리 쏜다."), ("jelly_storm", "해파리 폭풍", 2, 4, "poison", "독 촉수를 휘몰아친다."), ("jelly_glow", "해파리 불빛", 1, 3, "sleep", "흔들리는 불빛으로 잠을 부른다."))
fam("tadpole", "water", ("tail_flick", "꼬리 튕기기", 1, 1, "", "꼬리로 철썩 친다."), ("frog_slash", "개구리 검법", 1, 2, "", "날렵한 검으로 벤다."), ("lance_charge", "장군의 창돌격", 1, 2, "", "창을 앞세워 돌격한다."), ("tongue_lash", "혀 채찍", 1, 2, "slow", "긴 혀로 휘감아 느리게 한다."))
fam("gatoregg", "water", ("shell_bump", "알껍질 박치기", 1, 1, "", "알껍질째 들이받는다."), ("jaw_bite", "악어 물기", 1, 1, "", "단단한 턱으로 문다."), ("swamp_crush", "늪 짓누르기", 1, 2, "slow", "늪으로 끌어들여 짓누른다."), ("death_roll", "회전 물기", 1, 1, "petrify", "물고 빙빙 돌아 꼼짝 못 하게 한다."))
fam("minnow", "water", ("bubble_shot", "물방울 쏘기", 1, 3, "", "작은 물방울을 쏜다."), ("stream_whip", "물살 채찍", 2, 3, "slow", "물살을 채찍처럼 휘두른다."), ("aqua_beam", "물빛 광선", 2, 4, "", "맑은 물빛 광선을 쏜다."), ("scale_flash", "비늘 반짝임", 1, 3, "confusion", "비늘을 반짝여 눈을 어지럽힌다."))
fam("dewdrop3", "water", None, None, ("great_tsunami", "대해일", 1, 3, "sleep", "모든 것을 덮는 큰 해일."), None)
fam("mistwhale3", "water", None, None, ("ocean_song", "창해의 노래", 1, 3, "sleep", "깊은 바다의 노래가 잠을 부른다."), None)
# 풀
fam("rockling", "grass", ("pebble_toss", "조약돌 던지기", 1, 2, "", "조약돌을 던진다."), ("shell_slam", "등껍질 박치기", 1, 1, "", "바위 등껍질로 들이받는다."), ("fortress_quake", "성채 진동", 1, 2, "slow", "온몸으로 땅을 울린다."), ("stone_skin", "돌 피부", 1, 1, "petrify", "부딪힌 상대를 돌처럼 굳힌다."))
fam("mudball", "grass", ("mud_splash", "흙탕물 튀기기", 1, 2, "slow", "흙탕물을 튀긴다."), ("mud_hug", "진흙 껴안기", 1, 1, "slow", "끈적하게 껴안아 붙잡는다."), ("mudslide", "진흙 사태", 1, 3, "slow", "진흙이 쏟아져 내린다."), ("mud_shower", "진흙비", 1, 3, "poison", "더러운 진흙비를 뿌린다."))
fam("leafkid", "grass", ("leaf_cut", "잎새 베기", 1, 1, "", "날카로운 잎으로 벤다."), ("leaf_shield", "잎방패 치기", 1, 1, "", "잎 방패로 밀쳐 낸다."), ("thorn_lance", "가시창", 1, 2, "poison", "독가시 창으로 찌른다."), ("leaf_storm", "잎새 폭풍", 1, 2, "confusion", "잎사귀를 소용돌이치게 한다."))
fam("budling", "grass", ("seed_missile", "씨앗 미사일", 2, 4, "", "씨앗을 멀리 쏘아 날린다."), ("petal_blade", "꽃잎 칼날", 2, 4, "", "꽃잎을 칼날처럼 날린다."), ("garden_bloom", "화원 개화", 2, 5, "sleep", "꽃이 활짝 피며 향기로 재운다."), ("pollen_cloud", "꽃가루 구름", 1, 3, "sleep", "꽃가루로 졸음을 부른다."))
fam("pebble3", "grass", None, None, ("earth_rumble", "대지 울림", 1, 2, "slow", "숲 전체가 흔들린다."), None)
fam("mossturtle3", "grass", None, None, ("worldtree_shell", "세계수 등껍질", 1, 2, "petrify", "세계수의 힘으로 내리찍는다."), None)
# 바람
fam("cloudegg", "wind", ("egg_roll", "알 굴리기", 1, 1, "", "데굴데굴 굴러 부딪힌다."), ("zap_kick", "번개 발차기", 1, 2, "", "찌릿한 발차기."), ("storm_lamp", "폭풍 항아리", 2, 4, "confusion", "항아리에서 폭풍이 쏟아진다."), ("thunder_crack", "벼락 금", 1, 3, "confusion", "알껍질 틈으로 벼락이 친다."))
fam("fluffball", "wind", ("fluff_puff", "솜털 날리기", 1, 3, "confusion", "솜털을 후 불어 날린다."), ("cloud_bounce", "구름 통통", 1, 2, "", "구름처럼 통통 튀어 부딪힌다."), ("sky_fluff_wind", "하늘솜 바람", 2, 4, "sleep", "포근한 바람으로 잠을 부른다."), ("cotton_wrap", "솜이불 감싸기", 1, 2, "sleep", "솜으로 감싸 재운다."))
fam("batling", "wind", ("bat_bite", "박쥐 물기", 1, 1, "", "작은 송곳니로 문다."), ("night_wing", "밤날개 베기", 1, 2, "sleep", "어둠의 날개로 벤다."), ("shadow_dive", "그림자 급강하", 1, 3, "sleep", "그림자 속에서 덮친다."), ("sonic_cry", "초음파", 1, 3, "confusion", "귀를 찢는 초음파."))
fam("dragonfly", "wind", ("wing_buzz", "날개 진동", 1, 1, "", "윙윙 날개로 들이받는다."), ("needle_tail", "바늘 꼬리", 1, 2, "poison", "독바늘 꼬리로 찌른다."), ("storm_wings", "폭풍 날개", 1, 3, "poison", "번개 날개로 휘몰아친다."), ("compound_eye", "겹눈 응시", 1, 3, "confusion", "수많은 눈으로 노려본다."))
fam("breezebird3", "wind", None, None, ("thunder_dive", "뇌우 급강하", 1, 3, "", "번개를 두르고 내리꽂힌다."), None)
fam("whirlmouse3", "wind", None, None, ("typhoon_tail", "태풍 꼬리", 1, 2, "slow", "태풍을 일으키는 꼬리."), None)
# 단일 정령: (t1, t2)
SINGLE = {
    "lanternfairy": (("lantern_bonk", "초롱 콩", 1, 1, "", "초롱으로 콩 때린다."), ("lantern_blaze", "초롱 불벼락", 1, 3, "", "작은 초롱에서 큰 불벼락이 쏟아진다.")),
    "emberbear": (("bear_paw", "불곰 앞발", 1, 1, "", "불붙은 앞발로 후려친다."), ("magma_maul", "용암 내려치기", 1, 1, "", "용암처럼 무겁게 내려친다.")),
    "firesnake": (("fang_strike", "불송곳니", 1, 1, "poison", "불뜨거운 독니로 문다."), ("medusa_glare", "석화의 눈", 1, 3, "petrify", "노려보아 돌처럼 굳힌다.")),
    "goldlion": (("lion_claw", "사자 발톱", 1, 1, "", "금빛 발톱으로 벤다."), ("golden_roar", "금염 포효", 1, 2, "confusion", "갈기를 태우며 포효한다.")),
    "pearlclam": (("pearl_shot", "진주 쏘기", 1, 3, "", "진주를 쏘아 맞힌다."), ("tide_heal", "물결 치유", 1, 2, "", "상대를 치며 물결을 일으킨다.")),
    "icefairy": (("snow_flake", "눈꽃 날리기", 1, 3, "slow", "눈꽃이 휘날린다."), ("frost_lullaby", "서리 자장가", 1, 3, "sleep", "차가운 자장가.")),
    "frostwolf": (("frost_fang", "서리 송곳니", 1, 1, "slow", "얼어붙는 송곳니."), ("blizzard_howl", "눈보라 울음", 1, 2, "slow", "눈보라를 부르는 울음.")),
    "moonmermaid": (("moon_ripple", "달빛 물결", 1, 3, "", "달빛이 비친 물결."), ("moon_song", "달의 노래", 2, 4, "sleep", "아름다운 노래로 잠재운다.")),
    "toadstool": (("spore_puff", "웃음 포자", 1, 2, "confusion", "킥킥 웃게 만드는 포자."), ("mush_dance", "버섯 춤", 1, 3, "confusion", "이상한 춤으로 정신을 빼놓는다.")),
    "ginsengsage": (("root_whip", "뿌리 채찍", 1, 2, "", "뿌리를 휘둘러 친다."), ("elixir_mist", "약초 안개", 1, 3, "sleep", "약초 향 안개로 졸음을 부른다.")),
    "mantisblade": (("twin_scythe", "쌍낫 베기", 1, 1, "", "두 낫으로 연달아 벤다."), ("mantis_rush", "사마귀 돌진", 1, 2, "", "낫을 세우고 돌진한다.")),
    "stonegate": (("gate_slam", "돌문 닫기", 1, 1, "", "쾅 하고 닫히며 부딪힌다."), ("ancient_seal", "고대 봉인", 1, 2, "petrify", "고대 문양으로 묶어 굳힌다.")),
    "windflower": (("petal_breeze", "꽃잎 바람", 1, 3, "", "꽃잎을 실은 바람."), ("dancing_gale", "춤추는 돌풍", 1, 3, "confusion", "빙글빙글 도는 돌풍.")),
    "whitecrane": (("crane_peck", "학 부리", 1, 1, "", "긴 부리로 쫀다."), ("white_feather", "흰 깃털 비", 2, 4, "", "흰 깃털을 비처럼 날린다.")),
    "galeblade": (("wind_cut", "바람 베기", 1, 1, "", "바람 검으로 벤다."), ("gale_slash", "칼바람 일섬", 1, 2, "", "칼바람으로 한 번에 벤다.")),
    "cloudpegasus": (("cloud_hoof", "구름 발굽", 1, 1, "", "구름 발굽으로 걷어찬다."), ("sky_charge", "천마 돌격", 1, 3, "", "하늘을 가르며 돌격한다.")),
}
TIER = [(55, 3, 85), (80, 6, 75), (115, 10, 65)]
HIDDEN = (100, 8, 75)


def add_skill(entry, el, tier, power_mult=1.0):
    sid, name, rmin, rmax, st, desc = entry
    if sid in skills:
        return sid
    pw, mp, hit = TIER[tier] if tier >= 0 else HIDDEN
    s = {"name": name, "element": el, "power": int(round(pw * power_mult)), "mp": mp, "hit": hit,
         "range_min": rmin, "range_max": rmax, "desc": desc}
    if rmax >= 4:            # 사거리가 길면 위력을 조금 낮춤
        s["power"] = int(round(s["power"] * 0.9))
    if st:
        s["status"] = {"type": st, "chance": {"poison": 40, "sleep": 30, "confusion": 30, "slow": 40, "petrify": 20}[st], "turns": 3}
    if tier < 0:
        s["hidden"] = True
    skills[sid] = s
    return sid


ROLEKEY = [("방어 극대", "wall"), ("탱커", "tank"), ("돌격", "rush"), ("원거리", "ranged"), ("지원", "support"),
           ("방해", "hex"), ("강공", "brute"), ("균형", "balance")]


def role_of(text):
    for k, v in ROLEKEY:
        if k in text:
            return v
    return "balance"


INT_PER_MP = {"water": 0.9, "wind": 0.7, "grass": 0.5, "fire": 0.4}


def add_int(el, base, growth):
    base.setdefault("int", round(base["mp"] * INT_PER_MP[el]))
    growth.setdefault("int", round(growth["mp"] * INT_PER_MP[el], 2))


def stats(el, role, stage, rare=False, single=False):
    b, g = ROLE[role]
    mult = EL[el]
    sb = STAGE_BASE[stage] if not single else 1.45
    sg = STAGE_GROW[stage] if not single else 1.25
    if rare:
        sb *= 1.12
        sg *= 1.1
    base = {}
    for k, v in b.items():
        if k == "mov":
            base[k] = v + (1 if el == "wind" else 0) + (1 if stage == 2 and role in ("rush", "ranged") else 0)
        else:
            base[k] = int(round(v * sb))
    grow = {k: round(v * sg * mult.get(k, 1.0), 2) for k, v in g.items()}
    add_int(el, base, grow)
    return base, grow


ROLE_DESC = {"balance": "고르게 잘 싸운다.", "rush": "빠르게 파고들어 공격한다.", "tank": "튼튼해서 앞에 세우기 좋다.",
             "wall": "무엇보다 단단해서 쉽게 쓰러지지 않는다.", "ranged": "멀리서 공격하는 것이 특기다.",
             "support": "동료를 돕는 힘이 있다.", "hex": "상태이상으로 상대를 괴롭힌다.", "brute": "한 방이 묵직하다."}

for el, lines in ROSTER.items():
    for st, role_text, lv, bench in lines:
        role = role_of(role_text)
        rare = "희귀" in st[0][2]
        single = not lv
        first = st[0][0]
        if single:
            sid, name, motif = st[0]
            if sid in EXISTING:
                continue
            base, grow = stats(el, role, 1, rare, True)
            t1, t2 = SINGLE[sid]
            k1 = add_skill(t1, el, 0, 1.05 if rare else 1.0)
            k2 = add_skill(t2, el, 1, 1.1 if (rare or sid == "lanternfairy") else 1.0)
            if sid == "lanternfairy":
                base["str"] = int(base["str"] * 1.3)
                grow["str"] = round(grow["str"] * 1.35, 2)
            if sid in ("frostwolf", "galeblade"):
                base["str"] = int(base["str"] * 1.25)
                grow["str"] = round(grow["str"] * 1.3, 2)
            if sid == "cloudpegasus":
                base["mov"] += 2
            species[sid] = {"name": name, "element": el, "wild": True, "rare": rare, "catch": 0.5 if rare else 0.8,
                            "desc": "%s 모습의 정령. %s" % (motif.replace(" ★희귀", ""), ROLE_DESC[role]),
                            "base": base, "growth": grow, "cost": 3 if rare else 2,
                            "skills": [{"id": k1, "level": 1}, {"id": k2, "level": 12}], "evolves_to": "", "evolve_level": 0}
            continue
        fam_key = first if first in T else None
        for i, (sid, name, motif) in enumerate(st):
            nxt = st[i + 1][0] if i + 1 < len(st) else ""
            evo = lv[i] if i < len(lv) else 0
            if sid in EXISTING:
                # 지금 있는 정령: 능력치·기술 유지, 진화 레벨만 원작처럼 Lv10 / 3단계 연결
                species[sid]["evolves_to"] = nxt
                species[sid]["evolve_level"] = evo if nxt else 0
                continue
            base, grow = stats(el, role, i)
            sk = []
            hid = ""
            if fam_key:
                _, t1, t2, t3, hd = T[fam_key]
                if i == 0:
                    sk = [{"id": add_skill(t1, el, 0), "level": 5}]
                    hid = add_skill(hd, el, -1)
                elif i == 1:
                    sk = [{"id": add_skill(t1, el, 0), "level": 1}, {"id": add_skill(t2, el, 1), "level": 15}]
                else:
                    sk = [{"id": add_skill(t2, el, 1), "level": 1}, {"id": add_skill(t3, el, 2), "level": 25}]
            else:
                # 지금 있는 계열의 3단계: 2단계 기술 중 강한 것 + 새 최종기
                prev = species[st[i - 1][0]]
                t3 = T[first + "3"][3]
                keep = [s for s in prev.get("skills", [])][-1:]
                sk = [{"id": keep[0]["id"], "level": 1}] if keep else []
                sk.append({"id": add_skill(t3, el, 2), "level": 25})
            e = {"name": name, "element": el, "wild": i == 0, "catch": [1.0, 0.7, 0.45][i],
                 "desc": "%s 모습의 정령. %s" % (motif, ROLE_DESC[role]),
                 "base": base, "growth": grow, "cost": i + 1, "skills": sk,
                 "evolves_to": nxt, "evolve_level": evo if nxt else 0}
            if hid:
                e["hidden_skill"] = hid
            species[sid] = e

# 소환 MP: 레벨과 상관없이 정령마다 고정 (사용자 요청) — 단계/희귀도(cost 1·2·3)에 따라 6·10·15
SUMMON_MP = {1: 6, 2: 10, 3: 15}
for k, v in species.items():
    for section in ("base", "growth"):
        block = v[section]
        if "atk" in block or "spd" in block:
            renamed = {"atk": "str", "spd": "agi"}
            v[section] = {renamed.get(key, key): value for key, value in block.items()}
    add_int(v["element"], v["base"], v["growth"])
    if v.get("guardian") or v.get("companion"):
        continue
    v.setdefault("summon_mp", SUMMON_MP.get(int(v.get("cost", 1)), 10))
json.dump(species, open(SP, "w", encoding="utf-8"), ensure_ascii=False, indent="\t")
json.dump(skills, open(SK, "w", encoding="utf-8"), ensure_ascii=False, indent="\t")
n = len([k for k in species if not species[k].get("guardian") and not species[k].get("companion")])
print(n, "spirits,", len(skills), "skills")
