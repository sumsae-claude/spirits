extends RefCounted
## 전투 연출 창의 '모션 프로파일': 정령·기술마다 준비·발사·타격의 손맛을 바꾼다.
##  - 준비: crouch(웅크림 찌그러짐), crouch_drop(몸을 낮추는 px), charge_glow(발광 세기 0~1)
##  - 발사: dash(상대 쪽으로 돌진하는 비율, -1 = 기존 궤적 규칙), recoil(발사 직후 뒤로 튕기는 px), afterimage(잔상 수)
##  - 타격: hitstop(명중 순간 정지 초), shake(흔들림 px), shake_time(흔들림 시간), knock(피격 밀림 px), flash(피격 플래시 색)
##  - 이펙트: tails(준비할 때 펼치는 불꽃 꼬리 수), core(화염구 하얀 심), after_bursts(후속 폭발 수), embers(잔불 수)
##  - 스프라이트: sheet(4×4 VFX 시트 경로), windup_extra/tail_extra(마법진·여운 추가 초)
##  - 타격 동기화: sync_hit(폭발 순간에 피격 반응·숫자, 명중/빗나감 다르게), field_flash(명중 순간 창 전체 흰 번쩍 세기)
## 프로파일이 없는 정령·기술은 DEFAULT = 예전 연출 그대로. 다른 정령도 BY_SPECIES / BY_SKILL에 한 줄 넣으면 같은 틀을 쓴다.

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

const PROFILES := {
	## 홍련여우: 낮게 웅크려 아홉 꼬리에 불을 모으고 → 번개처럼 튀어나가 쏘고 반동으로 물러난다 →
	## 짧은 히트스톱과 강한 흔들림, 화염구 뒤로 후속 폭발과 잔불이 흩날린다.
	"fox_flame": {
		"crouch": 0.16, "crouch_drop": 10.0, "charge_glow": 0.6, "glow_col": Color(1.7, 0.85, 0.5),
		"dash": 0.3, "recoil": 20.0, "afterimage": 4, "ghost_col": Color(1.0, 0.45, 0.25, 0.55),
		"hitstop": 0.08, "shake": SHAKE_STRONG, "shake_time": 0.42, "knock": 24.0, "flash": Color(1.9, 0.5, 0.35),
		"tails": 9, "core": true, "after_bursts": 2, "embers": 18,
		## V3 화염 스프라이트 시트 (4×4: 마법진 / 화염구 / 폭발 / 연기·잔불) — 마법진을 오래 모으고 폭발·연기를 길게
		"sheet": "res://assets/battle/vfx/fire_v3_sheet.png", "windup_extra": 0.6, "tail_extra": 1.0,
		## 폭발 순간에 피격(밀림·플래시·숫자)을 맞춘다: 명중이면 창이 하얗게 번쩍, 빗나감이면 뒤쪽 땅에 작게 터지고 피함
		"sync_hit": true, "field_flash": 0.6,
	},
}

## 기본 공격·자기 속성 기술에 프로파일을 쓰는 정령
const BY_SPECIES := {"crimsonfox": "fox_flame", "heavenfox": "fox_flame"}
## 누가 쓰든 프로파일을 쓰는 기술
const BY_SKILL := {"foxfire_dance": "fox_flame", "nine_tail_fire": "fox_flame"}


## 이 시전에 쓸 프로파일 (DEFAULT 위에 덮어쓴 사전)
static func resolve(caster: Spirit, action: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	var pick := ""
	var sid := "" if caster == null or caster is Summoner else caster.species_id
	match str(action.get("type", "")):
		"attack":
			pick = str(BY_SPECIES.get(sid, ""))
		"skill":
			var skid := str(action.get("skill_id", ""))
			if BY_SKILL.has(skid):
				pick = str(BY_SKILL[skid])
			elif BY_SPECIES.has(sid) and GameData.skills.has(skid) and str(GameData.skills[skid].get("element", "")) == caster.element():
				pick = str(BY_SPECIES[sid])   # 자기 속성 기술 (홍련여우의 화염폭발·업화 등)
	if pick != "" and PROFILES.has(pick):
		out.merge(PROFILES[pick], true)
		out["name"] = pick
	return out
