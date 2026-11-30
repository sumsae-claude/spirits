extends RefCounted
## 전투 연출 창의 모션·이펙트 프로파일 — 88종을 효율적으로 관리하기 위한 3층 구조
##   1) MOTION_TYPES  유형별 공통 모션: 몸놀림의 큰 틀 (네발 민첩형, 무거운형, 비행형 …)
##   2) SPECIES       정령별 파라미터: 유형 하나 + 그 정령만의 값(발광색·잔상색·플래시 등) + 고유 이펙트(fx)
##   3) FX            고유 스킬 이펙트: 꼬리 불꽃·VFX 시트·후속 폭발·타격 동기화 등 (BY_SKILL로 기술에 직접 걸 수도)
## 합치는 순서: DEFAULT ← MOTION_TYPES[유형] ← SPECIES 값 ← FX (뒤가 앞을 덮어씀)
## SPECIES에 없는 정령은 DEFAULT = 예전 기본 연출 그대로 (그림체·판정·밸런스는 이 표와 무관).
##
## 값 설명
##  - 준비: crouch(웅크림 찌그러짐), crouch_drop(몸을 낮추는 px), charge_glow(발광 세기 0~1), glow_col
##  - 발사: dash(상대 쪽 돌진 비율, -1 = 기존 궤적 규칙), recoil(발사 직후 뒤로 튕기는 px), afterimage(잔상 수), ghost_col
##  - 타격: hitstop(명중 순간 정지 초), shake(흔들림 px), shake_time, knock(피격 밀림 px), flash(피격 플래시 색)
##  - 이펙트: tails(준비 때 펼치는 불꽃 꼬리 수), core(화염구 하얀 심), after_bursts(후속 폭발 수), embers(잔불 수)
##  - 스프라이트: sheet(4×4 VFX 시트 경로), windup_extra/tail_extra(마법진·여운 추가 초)
##  - 타격 동기화: sync_hit(폭발 순간에 피격 반응·숫자, 명중/빗나감 다르게), field_flash(명중 순간 창 전체 흰 번쩍 세기)

const SHAKE_NORMAL := 6.0
const SHAKE_STRONG := 15.0

const DEFAULT := {
	"name": "",
	"crouch": 0.07, "crouch_drop": 0.0, "charge_glow": 0.0, "glow_col": Color(1.5, 0.95, 0.6),
	"dash": -1.0, "recoil": 0.0, "afterimage": 0, "ghost_col": Color(1.0, 0.5, 0.25, 0.55),
	"hitstop": 0.0, "shake": SHAKE_NORMAL, "shake_time": 0.28, "knock": 8.0, "flash": Color(1.0, 0.4, 0.4),
	"tails": 0, "core": false, "after_bursts": 0, "embers": 0,
	"sheet": "", "windup_extra": 0.0, "tail_extra": 0.0, "sync_hit": false, "field_flash": 0.0,
}

## 1) 유형별 공통 모션. beast_agile만 쓰이고, 나머지는 배정 대기 (HANDOFF.md '전투 연출 개발 방향' 참고)
const MOTION_TYPES := {
	## 네발 민첩형 (여우·늑대·쥐): 낮게 웅크렸다 번개처럼 튀어나가 쏘고 반동으로 물러남, 짧은 히트스톱·강한 흔들림
	"beast_agile": {"crouch": 0.16, "crouch_drop": 10.0, "dash": 0.3, "recoil": 20.0, "afterimage": 4,
		"hitstop": 0.08, "shake": SHAKE_STRONG, "shake_time": 0.42, "knock": 24.0},
	## 네발 무거운형 (곰·거북·바위·악어): 깊게 웅크리고 짧게 밀어붙임, 잔상 없음, 긴 히트스톱·묵직한 흔들림
	"beast_heavy": {"crouch": 0.12, "crouch_drop": 14.0, "dash": 0.18, "recoil": 8.0, "afterimage": 0,
		"hitstop": 0.1, "shake": SHAKE_STRONG, "shake_time": 0.5, "knock": 14.0},
	## 비행형 (새·박쥐·나방·잠자리): 떠오르며 돌진, 잔상 많고 가벼운 타격
	"flyer": {"crouch": 0.05, "crouch_drop": -8.0, "dash": 0.35, "recoil": 14.0, "afterimage": 5,
		"hitstop": 0.05, "shake": 9.0, "shake_time": 0.3, "knock": 18.0},
	## 수중·말랑형 (물방울·해파리·젤리·진흙): 크게 눌렸다 튕겨 나감
	"blob": {"crouch": 0.22, "crouch_drop": 6.0, "dash": 0.22, "recoil": 12.0, "afterimage": 2,
		"hitstop": 0.06, "shake": 9.0, "shake_time": 0.32, "knock": 16.0},
	## 술사형 (요정·마법사·도깨비·정령왕): 제자리에서 기를 모아 쏨, 돌진 없음, 발광 강함
	"caster": {"crouch": 0.04, "crouch_drop": 0.0, "dash": 0.0, "recoil": 10.0, "afterimage": 0, "charge_glow": 0.5,
		"hitstop": 0.07, "shake": 10.0, "shake_time": 0.34, "knock": 18.0},
	## 사람형 무사 (개구리 기사·가시 기사·사마귀·검): 크게 디뎌 베어 들어감
	"warrior": {"crouch": 0.1, "crouch_drop": 8.0, "dash": 0.45, "recoil": 16.0, "afterimage": 3,
		"hitstop": 0.09, "shake": 12.0, "shake_time": 0.38, "knock": 20.0},
}

## 2) 정령별 파라미터: 유형 + 고유 값 + 고유 이펙트
const SPECIES := {
	"crimsonfox": {"type": "beast_agile", "fx": "fox_flame",
		"charge_glow": 0.6, "glow_col": Color(1.7, 0.85, 0.5), "ghost_col": Color(1.0, 0.45, 0.25, 0.55), "flash": Color(1.9, 0.5, 0.35)},
	"heavenfox": {"type": "beast_agile", "fx": "fox_flame",
		"charge_glow": 0.6, "glow_col": Color(1.7, 0.85, 0.5), "ghost_col": Color(1.0, 0.45, 0.25, 0.55), "flash": Color(1.9, 0.5, 0.35)},
}

## 3) 고유 스킬 이펙트. "species" = SPECIES에 없는 정령이 이 이펙트를 쓸 때 함께 쓸 정령 값 (기술만 빌려 쓰는 경우)
const FX := {
	## 홍련여우 화염: 아홉 꼬리 불꽃 → V3 화염 시트(마법진 / 화염구 / 폭발 / 연기·잔불) → 폭발 순간 피격 동기화
	"fox_flame": {"species": "crimsonfox",
		"tails": 9, "core": true, "after_bursts": 2, "embers": 18,
		"sheet": "res://assets/battle/vfx/fire_v3_sheet.png", "windup_extra": 0.6, "tail_extra": 1.0,
		"sync_hit": true, "field_flash": 0.6},
}

## 누가 쓰든 이 이펙트를 쓰는 기술 (잿불여우의 숨은 기술 여우불 춤 등)
const BY_SKILL := {"foxfire_dance": "fox_flame", "nine_tail_fire": "fox_flame"}


## 이 시전에 쓸 프로파일 (DEFAULT 위에 덮어쓴 사전)
static func resolve(caster: Spirit, action: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	var sid := "" if caster == null or caster is Summoner else caster.species_id
	var fx_name := ""
	match str(action.get("type", "")):
		"attack":
			fx_name = str(SPECIES.get(sid, {}).get("fx", ""))
		"skill":
			var skid := str(action.get("skill_id", ""))
			if BY_SKILL.has(skid):
				fx_name = str(BY_SKILL[skid])
			elif SPECIES.has(sid) and GameData.skills.has(skid) and str(GameData.skills[skid].get("element", "")) == caster.element():
				fx_name = str(SPECIES[sid].get("fx", ""))   # 자기 속성 기술 (홍련여우의 화염폭발·업화 등)
	if fx_name == "" or not FX.has(fx_name):
		return out    # 고유 이펙트를 쓰지 않는 시전 = 기본 연출
	var fx: Dictionary = FX[fx_name]
	# 정령 값: 자기 SPECIES가 있으면 그것, 없으면 이펙트가 지정한 정령 값을 빌린다
	var sp: Dictionary = SPECIES.get(sid, SPECIES.get(str(fx.get("species", "")), {}))
	out.merge(MOTION_TYPES.get(str(sp.get("type", "")), {}), true)
	for k in sp:
		if k != "type" and k != "fx":
			out[k] = sp[k]
	for k in fx:
		if k != "species":
			out[k] = fx[k]
	out["name"] = fx_name
	return out


## Gemini GPU 퍼펫 시험 대상. 같은 V3 화염을 쓰는 다른 정령은 개별 등록해야 한다.
const V4_RIGS := {
	"crimsonfox": {
		"chest_center": Vector2(0.23, 0.52),
		"tail_root": Vector2(0.47, 0.61), "tail_tip": Vector2(0.82, 0.29), "tail_radius": 0.40,
		"spring_stiffness": 210.0, "spring_damping": 15.0,
		"breath_amp": 0.025, "breath_freq": 2.6, "tail_wave_amp": 0.13, "tail_wave_freq": 3.6,
	},
}
