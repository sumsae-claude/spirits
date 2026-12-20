extends RefCounted
## 전투 연출 창의 모션·이펙트 프로파일
##   1) MOTION_TYPES  유형별 공통 모션: 몸놀림의 큰 틀 (네발 민첩형, 무거운형, 비행형 …)
##   2) SPECIES       정령별 파라미터: 유형 하나 + 그 정령만의 값(발광색·잔상색·플래시 등) + 고유 이펙트(fx)
##   3) FX            고유 스킬 이펙트: 꼬리 불꽃·VFX 시트·후속 폭발·타격 동기화 등 (BY_SKILL로 기술에 직접 걸 수도)
## 합치는 순서: DEFAULT ← MOTION_TYPES[유형] ← SPECIES 값 ← FX (뒤가 앞을 덮어씀)
## V3의 타격값과 V4의 신체 설정을 따로 해결한다. V4는 V4_RIGS에 등록한 정령에 적용한다.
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

## 1) 유형별 공통 모션. puppet은 아래 V4 공통 물리에 덮어쓰는 값이다.
const MOTION_TYPES := {
	## 네발 민첩형 (여우·늑대·쥐): 낮게 웅크렸다 번개처럼 튀어나가 쏘고 반동으로 물러남, 짧은 히트스톱·강한 흔들림
	"beast_agile": {"crouch": 0.16, "crouch_drop": 10.0, "dash": 0.3, "recoil": 20.0, "afterimage": 4,
		"hitstop": 0.08, "shake": SHAKE_STRONG, "shake_time": 0.42, "knock": 24.0,
		"puppet": {"spring_stiffness": 210.0, "spring_damping": 15.0}},
	## 네발 무거운형 (곰·거북·바위·악어): 깊게 웅크리고 짧게 밀어붙임, 잔상 없음, 긴 히트스톱·묵직한 흔들림
	"beast_heavy": {"crouch": 0.12, "crouch_drop": 14.0, "dash": 0.18, "recoil": 8.0, "afterimage": 0,
		"hitstop": 0.1, "shake": SHAKE_STRONG, "shake_time": 0.5, "knock": 14.0,
		"puppet": {"spring_stiffness": 138.0, "spring_damping": 18.0, "physics_speed": 0.92, "travel_scale": Vector2(0.53, 0.48),
			"dodge_scale": Vector2(0.8, 0.65), "pose_scale": Vector3(0.31, 0.23, 0.0), "recoil_delay": 0.30,
			"action_motions": {"dive": "thrust"}}},
	## 비행형 (새·박쥐·나방·잠자리): 떠오르며 돌진, 잔상 많고 가벼운 타격
	"flyer": {"crouch": 0.05, "crouch_drop": -8.0, "dash": 0.35, "recoil": 14.0, "afterimage": 5,
		"hitstop": 0.05, "shake": 9.0, "shake_time": 0.3, "knock": 18.0,
		"puppet": {"spring_stiffness": 235.0, "spring_damping": 18.0, "physics_speed": 1.06, "travel_scale": Vector2(0.94, 1.35),
			"pose_scale": Vector3(0.51, 0.35, 0.0), "hover_px": 5.0, "hover_frequency": 5.0,
			"action_motions": {"sweep": "dive"}}},
	## 수중·말랑형 (물방울·해파리·젤리·진흙): 크게 눌렸다 튕겨 나감
	"blob": {"crouch": 0.22, "crouch_drop": 6.0, "dash": 0.22, "recoil": 12.0, "afterimage": 2,
		"hitstop": 0.06, "shake": 9.0, "shake_time": 0.32, "knock": 16.0,
		"puppet": {"spring_stiffness": 153.0, "spring_damping": 12.0, "travel_scale": Vector2(0.78, 1.06),
			"pose_scale": Vector3(0.37, 0.9, 0.0), "breath_amp": 0.021}},
	## 술사형 (요정·마법사·도깨비·정령왕): 제자리에서 기를 모아 쏨, 돌진 없음, 발광 강함
	"caster": {"crouch": 0.04, "crouch_drop": 0.0, "dash": 0.0, "recoil": 10.0, "afterimage": 0, "charge_glow": 0.5,
		"hitstop": 0.07, "shake": 10.0, "shake_time": 0.34, "knock": 18.0,
		"puppet": {"travel_scale": Vector2(0.42, 0.77), "pose_scale": Vector3(0.28, 0.28, 0.0),
			"rim_strength": 1.15}},
	## 사람형 무사 (개구리 기사·가시 기사·사마귀·검): 크게 디뎌 베어 들어감
	"warrior": {"crouch": 0.1, "crouch_drop": 8.0, "dash": 0.45, "recoil": 16.0, "afterimage": 3,
		"hitstop": 0.09, "shake": 12.0, "shake_time": 0.38, "knock": 20.0,
		"puppet": {"spring_stiffness": 225.0, "spring_damping": 16.0, "travel_scale": Vector2(1.03, 0.84),
			"pose_scale": Vector3(0.58, 0.37, 0.0)}},
	"aquatic": {"puppet": {"spring_stiffness": 145.0, "spring_damping": 13.0, "travel_scale": Vector2(0.70, 0.90),
		"dodge_scale": Vector2(1.12, 1.20), "pose_scale": Vector3(0.38, 0.42, 0.0), "hover_px": 4.0, "hover_frequency": 3.0,
		"foot_uv": Vector2(0.5, 0.72), "breath_amp": 0.017}},
	"anchored": {"puppet": {"spring_stiffness": 128.0, "spring_damping": 19.0, "travel_scale": Vector2(0.26, 0.18),
		"dodge_scale": Vector2(1.7, 1.2), "deform_strength": 0.0, "recoil_delay": 0.29}},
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
	"heaven_descent": {"species": "heavenfox",
		"puppet_action": "heaven_descent", "dash": 0.0, "recoil": 12.0, "afterimage": 0, "embers": 18,
		"sheet": "res://assets/battle/vfx/fire_v3_sheet.png", "windup_extra": 0.46, "tail_extra": 0.65,
		"sync_hit": true, "field_flash": 0.6, "glow_col": Color(1.7, 1.15, 0.45)},
}

## 누가 쓰든 이 이펙트를 쓰는 기술 (잿불여우의 숨은 기술 여우불 춤 등)
const BY_SKILL := {"foxfire_dance": "fox_flame", "heaven_descent": "heaven_descent"}


## 이 시전에 쓸 프로파일 (DEFAULT 위에 덮어쓴 사전)
static func resolve(caster: Spirit, action: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	var sid := "" if caster == null or caster is Summoner else caster.species_id
	var fx_name := ""
	var kind := str(action.get("type", ""))
	match kind:
		"attack":
			fx_name = str(SPECIES.get(sid, {}).get("fx", ""))
		"skill":
			var skid := str(action.get("skill_id", ""))
			if BY_SKILL.has(skid):
				fx_name = str(BY_SKILL[skid])
			elif SPECIES.has(sid) and GameData.skills.has(skid) and str(GameData.skills[skid].get("element", "")) == caster.element():
				fx_name = str(SPECIES[sid].get("fx", ""))   # 자기 속성 기술 (홍련여우의 화염폭발·업화 등)
	if kind == "attack" or kind == "skill":
		var rig: Dictionary = V4_RIGS.get(sid, {})
		out.merge(rig.get("presentation", {}), true)
	var effect: Dictionary = FX.get(fx_name, {})
	if not effect.is_empty():
		# 빌려 쓰는 값은 V3 타격 연출에만 쓰인다. 신체 설정은 puppet_for에서 실제 정령만 읽는다.
		var legacy: Dictionary = SPECIES.get(sid, SPECIES.get(str(effect.get("species", "")), {}))
		var motion: Dictionary = MOTION_TYPES.get(str(legacy.get("type", "")), {})
		for key in motion:
			if key != "puppet":
				out[key] = motion[key]
		for key in legacy:
			if key != "type" and key != "fx":
				out[key] = legacy[key]
		for key in effect:
			if key != "species":
				out[key] = effect[key]
		out["name"] = fx_name
	var preview := GameData.spirit_preview_cast(caster, action)
	if not preview.is_empty():
		# 스프라이트 프레임에 이미 동작과 불꽃이 들어 있다.
		out["cast_preview"] = preview
		out["afterimage"] = 0
	return out



## V4 적용 목록. 새 정령은 {"preset": "flyer"}처럼 한 줄로 시작할 수 있다.
const V4_RIGS := {
	"crimsonfox": {
		"preset": "beast_agile", "pose_scale": Vector3.ONE, "use_skill_motion": false, "sync_impact": false,
		"chest_center": Vector2(0.23, 0.52),
		"tail_root": Vector2(0.47, 0.61), "tail_tip": Vector2(0.82, 0.29), "tail_radius": 0.40,
		"spring_stiffness": 210.0, "spring_damping": 15.0,
		"breath_amp": 0.025, "breath_freq": 2.6, "tail_wave_amp": 0.13, "tail_wave_freq": 3.6,
	},
	"moonmermaid": {"preset": "aquatic", "deform_region": Vector4(0.66, 0.74, 0.38, 0.33),
		"tail_root": Vector2(0.40, 0.56), "tail_tip": Vector2(0.83, 0.85), "tail_radius": 0.26},
	"flamemage": {"preset": "caster", "deform_region": Vector4(0.41, 0.83, 0.35, 0.25), "hover_px": 3.0},
	"earthgiant": {"preset": "beast_heavy", "deform_strength": 0.0},
	"stormhawk": {"preset": "flyer", "deform_region": Vector4(0.76, 0.38, 0.25, 0.39),
		"portrait_faces_left": true},
	"jellyking": {"preset": "blob", "deform_region": Vector4(0.50, 0.75, 0.56, 0.44), "hover_px": 4.5,
		"protect_region": Vector4(0.52, 0.32, 0.27, 0.145),
		"tail_root": Vector2(0.50, 0.52), "tail_tip": Vector2(0.55, 0.94)},
	# E1: 원화 테스트에서 얼굴·무기가 움직인 경우에만 UV 변형 범위를 좁힌다.
	"ashfox": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.63, 0.63, 0.31, 0.30)},
	"cindernewt": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.66, 0.73, 0.31, 0.26)},
	"glowfairy": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.74, 0.48, 0.28, 0.32)},
	"emberbear": {"preset": "beast_heavy",
		"deform_region": Vector4(0.36, 0.70, 0.30, 0.27)},
	"firesnake": {"preset": "anchored", "portrait_faces_left": true},
	"goldlion": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.69, 0.66, 0.33, 0.29)},
	"abysswhale": {"preset": "aquatic",
		"deform_region": Vector4(0.35, 0.68, 0.33, 0.28)},
	"tadpole": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.73, 0.31, 0.27, 0.31)},
	"froggeneral": {"preset": "warrior",
		"deform_region": Vector4(0.65, 0.77, 0.35, 0.28)},
	"gatoregg": {"preset": "anchored"},
	# E2: 얼굴·무기·갑옷을 피해 지느러미, 바깥 털, 망토 등을 움직인다.
	"swampgator": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.865, 0.68, 0.14, 0.19)},
	"minnow": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.83, 0.55, 0.17, 0.23)},
	"pearlclam": {"preset": "anchored"},
	"frostwolf": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.745, 0.22, 0.23, 0.185)},
	"flowerfairy": {"preset": "flyer",
		"deform_region": Vector4(0.26, 0.29, 0.21, 0.24)},
	"mudball": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.59, 0.285, 0.36, 0.20)},
	"leafkid": {"preset": "warrior", "portrait_faces_left": true,
		"deform_region": Vector4(0.80, 0.61, 0.16, 0.18)},
	"thornknight": {"preset": "warrior", "portrait_faces_left": true,
		"deform_region": Vector4(0.875, 0.49, 0.145, 0.22)},
	"stonegate": {"preset": "anchored"},
	"whirlmouse": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.70, 0.175, 0.23, 0.111)},
	# E3: 얼굴·장식을 고정하고 바깥 날개와 바람결 등 움직이는 부분의 범위를 확보한다.
	"galemouse": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.64, 0.215, 0.36, 0.19)},
	"thundereagle": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.80, 0.40, 0.23, 0.38),
		"protect_region": Vector4(0.285, 0.41, 0.37, 0.37),
		"wing_left": Vector4(0.27, 0.43, 0.08, 0.14), "wing_right": Vector4(0.43, 0.55, 0.92, 0.20),
		"wing_width": Vector2(0.23, 0.36), "wing_amplitude": 0.39, "wing_frequency": 1.15},
	"fluffball": {"preset": "blob", "portrait_faces_left": true,
		"protect_region": Vector4(0.42, 0.38, 0.45, 0.49)},
	"cloudfluff": {"preset": "blob",
		"protect_region": Vector4(0.62, 0.37, 0.49, 0.64), "hover_px": 3.0},
	"skyfluff": {"preset": "flyer",
		"protect_region": Vector4(0.48, 0.36, 0.51, 0.60)},
	"batling": {"preset": "flyer",
		"protect_region": Vector4(0.46, 0.55, 0.36, 0.29),
		"protect_region_2": Vector4(0.45, 0.435, 0.49, 0.24),
		"wing_left": Vector4(0.39, 0.62, 0.05, 0.58), "wing_right": Vector4(0.58, 0.62, 0.95, 0.41),
		"wing_width": Vector2(0.26, 0.26), "wing_amplitude": 0.49, "wing_frequency": 2.35},
	"nightbat": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.79, 0.35, 0.27, 0.31),
		"protect_region": Vector4(0.565, 0.505, 0.22, 0.30)},
	"shadowbat": {"preset": "flyer", "portrait_faces_left": true,
		"protect_region": Vector4(0.49, 0.44, 0.48, 0.53),
		"wing_left": Vector4(0.38, 0.54, 0.09, 0.22), "wing_right": Vector4(0.58, 0.50, 0.91, 0.20),
		"wing_width": Vector2(0.28, 0.32), "wing_amplitude": 0.43, "wing_frequency": 1.60},
	"kingdragonfly": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.65, 0.26, 0.36, 0.28),
		"protect_region": Vector4(0.505, 0.54, 0.31, 0.32)},
	# E4: 불꽃, 물결, 잎 등 원화에서 실제로 휘어지는 부위를 기준으로 보정한다.
	"emberbean": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.54, 0.20, 0.32, 0.22),
		"pose_scale": Vector3(0.82, 0.76, 0.0)},
	"blazebean": {"preset": "blob",
		"deform_region": Vector4(0.58, 0.22, 0.42, 0.285),
		"pose_scale": Vector3(0.67, 1.05, 0.0)},
	"sunbean": {"preset": "blob",
		"protect_region": Vector4(0.53, 0.62, 0.55, 0.52),
		"travel_scale": Vector2(0.57, 1.38), "pose_scale": Vector3(0.55, 0.80, 0.0), "hover_px": 4.0},
	"wispimp": {"preset": "blob", "portrait_faces_left": true,
		"protect_region": Vector4(0.47, 0.63, 0.48, 0.35),
		"travel_scale": Vector2(0.58, 1.46), "pose_scale": Vector3(0.70, 1.06, 0.0), "hover_px": 4.5},
	"dewdrop": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.57, 0.24, 0.23, 0.225),
		"pose_scale": Vector3(0.72, 1.12, 0.0), "spring_damping": 16.0},
	"tidesprite": {"preset": "blob",
		"deform_region": Vector4(0.32, 0.80, 0.40, 0.21), "hover_px": 4.0,
		"tail_root": Vector2(0.41, 0.60), "tail_tip": Vector2(0.16, 0.86), "tail_radius": 0.32,
		"pose_scale": Vector3(0.50, 1.0, 0.82)},
	"jellykid": {"preset": "blob",
		"deform_region": Vector4(0.40, 0.81, 0.45, 0.26), "hover_px": 5.0,
		"travel_scale": Vector2(0.62, 1.25), "pose_scale": Vector3(0.50, 1.09, 0.44),
		"tail_root": Vector2(0.52, 0.59), "tail_tip": Vector2(0.35, 0.90), "tail_radius": 0.40},
	"pebble": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.53, 0.245, 0.43, 0.22),
		"travel_scale": Vector2(0.63, 0.75), "pose_scale": Vector3(0.78, 0.60, 0.0)},
	"budling": {"preset": "blob",
		"deform_region": Vector4(0.29, 0.83, 0.31, 0.25), "hover_px": 3.5,
		"tail_root": Vector2(0.52, 0.59), "tail_tip": Vector2(0.27, 0.92), "tail_radius": 0.32,
		"pose_scale": Vector3(0.45, 0.86, 0.80)},
	"mudlump": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.82, 0.515, 0.18, 0.24),
		"travel_scale": Vector2(0.55, 0.37), "spring_stiffness": 135.0, "spring_damping": 17.0},
	"toadstool": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.77, 0.705, 0.17, 0.078),
		"travel_scale": Vector2(0.73, 0.86), "pose_scale": Vector3(0.62, 0.86, 0.0)},
	"thundercloud": {"preset": "blob",
		"deform_region": Vector4(0.52, 0.82, 0.25, 0.16), "hover_px": 4.0,
		"travel_scale": Vector2(0.67, 1.37), "spring_stiffness": 205.0},
	"flamemoth": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.77, 0.49, 0.27, 0.46),
		"protect_region": Vector4(0.34, 0.48, 0.33, 0.38),
		"wing_left": Vector4(0.28, 0.48, 0.06, 0.40), "wing_right": Vector4(0.45, 0.50, 0.86, 0.30),
		"wing_width": Vector2(0.15, 0.29), "wing_amplitude": 0.35, "wing_frequency": 1.9},
	# E5: 수정 날개와 암석 몸통은 유지하고 바깥 부위와 무게중심을 조정한다.
	"skyfiremoth": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.77, 0.24, 0.25, 0.22),
		"wing_left": Vector4(0.26, 0.46, 0.08, 0.27), "wing_right": Vector4(0.58, 0.48, 0.92, 0.12),
		"wing_width": Vector2(0.09, 0.12), "wing_amplitude": 0.25, "wing_frequency": 1.45,
		"protect_region": Vector4(0.49, 0.47, 0.54, 0.36),
		"protect_region_2": Vector4(0.325, 0.44, 0.30, 0.28)},
	"icefairy": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.36, 0.72, 0.18, 0.18),
		"travel_scale": Vector2(0.62, 1.26), "pose_scale": Vector3(0.62, 0.55, 0.0)},
	"dragonfly": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.70, 0.75, 0.14, 0.24),
		"wing_right": Vector4(0.55, 0.39, 0.95, 0.16),
		"wing_width": Vector2(0.0, 0.17), "wing_amplitude": 0.27, "wing_frequency": 2.45,
		"travel_scale": Vector2(0.87, 1.46)},
	"stormdragonfly": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.78, 0.79, 0.19, 0.20),
		"travel_scale": Vector2(1.02, 1.55), "pose_scale": Vector3(0.74, 0.68, 0.0),
		"tail_root": Vector2(0.53, 0.58), "tail_tip": Vector2(0.82, 0.88), "tail_radius": 0.20},
	"lavanewt": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.71, 0.17, 0.33, 0.16),
		"tail_root": Vector2(0.89, 0.42), "tail_tip": Vector2(0.55, 0.14), "tail_radius": 0.28,
		"travel_scale": Vector2(0.71, 0.50)},
	"boulder": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.19, 0.22, 0.235, 0.195),
		"pose_scale": Vector3(0.59, 0.46, 0.0), "spring_damping": 20.0},
	"mossturtle": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.52, 0.23, 0.25, 0.17),
		"pose_scale": Vector3(0.57, 0.47, 0.0), "travel_scale": Vector2(0.50, 0.42)},
	"oaktortoise": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.57, 0.16, 0.42, 0.14),
		"pose_scale": Vector3(0.53, 0.47, 0.0), "travel_scale": Vector2(0.41, 0.30)},
	"rockling": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.70, 0.21, 0.19, 0.12), "pose_scale": Vector3(0.57, 0.46, 0.0),
		"travel_scale": Vector2(0.58, 0.37), "spring_stiffness": 166.0},
	"rockshell": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.50, 0.28, 0.112, 0.07),
		"pose_scale": Vector3(0.61, 0.52, 0.0), "travel_scale": Vector2(0.38, 0.30)},
	"torchimp": {"preset": "caster",
		"deform_region": Vector4(0.78, 0.15, 0.22, 0.15),
		"pose_scale": Vector3(0.66, 0.62, 0.0), "travel_scale": Vector2(0.44, 0.92)},
	"soulking": {"preset": "caster", "portrait_faces_left": true,
		"deform_region": Vector4(0.45, 0.79, 0.49, 0.20),
		"tail_root": Vector2(0.56, 0.65), "tail_tip": Vector2(0.34, 0.90), "tail_radius": 0.31,
		"pose_scale": Vector3(0.43, 0.59, 0.73), "hover_px": 4.0},
	"matchkid": {"preset": "caster", "portrait_faces_left": true,
		"deform_region": Vector4(0.80, 0.63, 0.18, 0.14),
		"pose_scale": Vector3(0.64, 0.58, 0.0), "travel_scale": Vector2(0.54, 0.94)},
	# E6: 지팡이·손·갑옷과 알의 윤곽을 보호하며 하체, 천, 지느러미를 움직인다.
	"infernomage": {"preset": "caster",
		"deform_region": Vector4(0.49, 0.825, 0.41, 0.17),
		"tail_root": Vector2(0.53, 0.65), "tail_tip": Vector2(0.45, 0.92), "tail_radius": 0.32,
		"pose_scale": Vector3(0.51, 0.60, 0.65), "hover_px": 3.6},
	"gardenqueen": {"preset": "caster",
		"deform_region": Vector4(0.69, 0.80, 0.29, 0.17),
		"pose_scale": Vector3(0.49, 0.66, 0.0), "travel_scale": Vector2(0.43, 0.52)},
	"ginsengsage": {"preset": "caster",
		"deform_region": Vector4(0.575, 0.81, 0.23, 0.18),
		"tail_root": Vector2(0.53, 0.64), "tail_tip": Vector2(0.62, 0.93), "tail_radius": 0.25,
		"pose_scale": Vector3(0.44, 0.59, 0.64), "hover_px": 3.0},
	"stormdjinn": {"preset": "caster",
		"deform_region": Vector4(0.78, 0.845, 0.22, 0.14),
		"pose_scale": Vector3(0.52, 0.68, 0.0), "travel_scale": Vector2(0.53, 1.24), "hover_px": 4.5},
	"windflower": {"preset": "caster",
		"deform_region": Vector4(0.51, 0.76, 0.32, 0.22),
		"tail_root": Vector2(0.55, 0.55), "tail_tip": Vector2(0.42, 0.91), "tail_radius": 0.27,
		"pose_scale": Vector3(0.45, 0.62, 0.72), "travel_scale": Vector2(0.57, 1.18), "hover_px": 3.5},
	"frogknight": {"preset": "warrior", "portrait_faces_left": true,
		"deform_region": Vector4(0.80, 0.53, 0.16, 0.18),
		"pose_scale": Vector3(0.78, 0.59, 0.0), "travel_scale": Vector2(1.07, 0.95)},
	"leafwarrior": {"preset": "warrior", "portrait_faces_left": true,
		"deform_region": Vector4(0.49, 0.16, 0.30, 0.145),
		"pose_scale": Vector3(0.72, 0.55, 0.0), "spring_stiffness": 241.0},
	"mantisblade": {"preset": "warrior", "portrait_faces_left": true,
		"deform_region": Vector4(0.64, 0.16, 0.27, 0.14),
		"pose_scale": Vector3(0.85, 0.49, 0.0), "travel_scale": Vector2(1.10, 0.86)},
	"mistwhale": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.79, 0.41, 0.24, 0.27),
		"tail_root": Vector2(0.66, 0.54), "tail_tip": Vector2(0.91, 0.33), "tail_radius": 0.22,
		"pose_scale": Vector3(0.42, 0.50, 0.73), "travel_scale": Vector2(0.67, 1.01), "hover_px": 5.0},
	"streamserpent": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.805, 0.78, 0.20, 0.21),
		"tail_root": Vector2(0.58, 0.71), "tail_tip": Vector2(0.91, 0.89), "tail_radius": 0.26,
		"pose_scale": Vector3(0.45, 0.56, 0.82), "travel_scale": Vector2(0.80, 1.03)},
	"cloudegg": {"preset": "anchored",
		"deform_strength": 0.85, "deform_region": Vector4(0.23, 0.85, 0.20, 0.14),
		"pose_scale": Vector3(0.50, 0.68, 0.0), "foot_uv": Vector2(0.50, 0.66),
		"travel_scale": Vector2(0.32, 0.55), "hover_px": 3.6, "hover_frequency": 2.6},
	"typhoonmouse": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.57, 0.145, 0.42, 0.14),
		"pose_scale": Vector3(0.72, 0.59, 0.0), "travel_scale": Vector2(1.06, 1.20), "hover_px": 3.0},
	# E7: 수호 정령의 준비와 타격은 기존 시퀀스·스프링 설정으로 구분한다.
	"guardian_fire": {"preset": "beast_heavy",
		"deform_region": Vector4(0.14, 0.51, 0.135, 0.29),
		"tail_root": Vector2(0.26, 0.74), "tail_tip": Vector2(0.16, 0.40), "tail_radius": 0.18,
		"pose_scale": Vector3(0.59, 0.58, 0.76), "travel_scale": Vector2(0.72, 0.63),
		"spring_stiffness": 156.0, "recoil_delay": 0.38,
		"action_motions": {"spiral": "thrust", "fall": "thrust", "arc": "thrust"},
		"presentation": {"windup_extra": 0.23, "hitstop": 0.10, "shake": 14.0, "shake_time": 0.42, "field_flash": 0.27}},
	"guardian_water": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.81, 0.42, 0.185, 0.23),
		"tail_root": Vector2(0.65, 0.53), "tail_tip": Vector2(0.90, 0.33), "tail_radius": 0.25,
		"pose_scale": Vector3(0.54, 0.62, 0.71), "travel_scale": Vector2(0.94, 1.29),
		"spring_stiffness": 123.0, "spring_damping": 17.0,
		"action_motions": {"surge": "spiral", "thrust": "spiral"},
		"presentation": {"windup_extra": 0.29, "hitstop": 0.08, "shake": 11.0, "shake_time": 0.53, "field_flash": 0.18}},
	"guardian_grass": {"preset": "beast_agile", "portrait_faces_left": true,
		"deform_region": Vector4(0.72, 0.48, 0.15, 0.14),
		"tail_root": Vector2(0.63, 0.57), "tail_tip": Vector2(0.80, 0.42), "tail_radius": 0.19,
		"pose_scale": Vector3(0.59, 0.61, 0.80), "travel_scale": Vector2(0.98, 0.78),
		"spring_stiffness": 179.0, "spring_damping": 19.0, "recoil_delay": 0.32,
		"action_motions": {"tether": "thrust", "spiral": "thrust"},
		"presentation": {"windup_extra": 0.18, "hitstop": 0.095, "shake": 12.0, "shake_time": 0.40, "field_flash": 0.16}},
	"guardian_wind": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.54, 0.79, 0.35, 0.20), "protect_region": Vector4(0.37, 0.40, 0.46, 0.41),
		"wing_left": Vector4(0.28, 0.55, 0.06, 0.24), "wing_right": Vector4(0.48, 0.56, 0.91, 0.20),
		"wing_width": Vector2(0.17, 0.23), "wing_amplitude": 0.37, "wing_frequency": 1.35,
		"pose_scale": Vector3(0.55, 0.58, 0.0), "travel_scale": Vector2(0.84, 1.30),
		"spring_stiffness": 193.0, "spring_damping": 17.0,
		"action_motions": {"fall": "dive", "sweep": "dive", "spiral": "dive"},
		"presentation": {"windup_extra": 0.25, "hitstop": 0.085, "shake": 12.0, "shake_time": 0.36, "field_flash": 0.21}},
	"companion_grass": {"preset": "caster",
		"deform_region": Vector4(0.64, 0.812, 0.22, 0.125),
		"pose_scale": Vector3(0.57, 0.61, 0.0), "travel_scale": Vector2(0.45, 0.63)},
	"companion_wind": {"preset": "warrior",
		"deform_region": Vector4(0.18, 0.245, 0.135, 0.14),
		"pose_scale": Vector3(0.67, 0.52, 0.0), "travel_scale": Vector2(0.57, 0.66),
		"action_motions": {"volley": "thrust"}},
	"heavenfox": {"preset": "beast_agile", "portrait_faces_left": true, "use_skill_motion": false,
		"deform_region": Vector4(0.77, 0.35, 0.25, 0.34),
		"tail_root": Vector2(0.53, 0.55), "tail_tip": Vector2(0.91, 0.24), "tail_radius": 0.30,
		"pose_scale": Vector3(0.58, 0.62, 0.78), "tail_wave_amp": 0.09},
	"volcadrake": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.855, 0.44, 0.135, 0.15),
		"tail_root": Vector2(0.77, 0.65), "tail_tip": Vector2(0.91, 0.37), "tail_radius": 0.15,
		"pose_scale": Vector3(0.52, 0.52, 0.60), "travel_scale": Vector2(0.66, 0.47)},
	"oceanwhale": {"preset": "aquatic", "portrait_faces_left": true,
		"deform_region": Vector4(0.79, 0.27, 0.21, 0.23),
		"tail_root": Vector2(0.73, 0.47), "tail_tip": Vector2(0.86, 0.15), "tail_radius": 0.25,
		"pose_scale": Vector3(0.52, 0.55, 0.80), "travel_scale": Vector2(0.78, 1.03), "spring_damping": 17.0},
	"worldtortoise": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.57, 0.145, 0.37, 0.13),
		"pose_scale": Vector3(0.53, 0.64, 0.0), "travel_scale": Vector2(0.39, 0.32),
		"spring_stiffness": 126.0, "spring_damping": 20.0},
	# E8: 겹친 부위는 기둥·얼굴·손과 분리되는 외곽만 변형한다.
	"rockfort": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.706, 0.095, 0.109, 0.060),
		"pose_scale": Vector3(0.91, 0.70, 0.0), "travel_scale": Vector2(0.38, 0.31),
		"spring_stiffness": 126.0, "spring_damping": 21.0},
	"lanternfairy": {"preset": "flyer",
		"deform_region": Vector4(0.375, 0.835, 0.21, 0.142),
		"pose_scale": Vector3(0.60, 0.54, 0.0), "travel_scale": Vector2(0.64, 1.16), "hover_px": 3.8},
	"tsunamisprite": {"preset": "blob",
		"deform_region": Vector4(0.55, 0.805, 0.44, 0.19),
		"tail_root": Vector2(0.53, 0.59), "tail_tip": Vector2(0.87, 0.86), "tail_radius": 0.32,
		"pose_scale": Vector3(0.55, 0.95, 0.71), "travel_scale": Vector2(0.74, 1.30), "hover_px": 4.0},
	"venomjelly": {"preset": "blob",
		"deform_region": Vector4(0.50, 0.76, 0.46, 0.22),
		"tail_root": Vector2(0.54, 0.51), "tail_tip": Vector2(0.34, 0.90), "tail_radius": 0.43,
		"pose_scale": Vector3(0.59, 0.96, 0.64), "travel_scale": Vector2(0.66, 1.25), "hover_px": 4.6},
	"mudgiant": {"preset": "blob", "portrait_faces_left": true,
		"deform_region": Vector4(0.775, 0.79, 0.205, 0.17),
		"spring_stiffness": 131.0, "spring_damping": 20.0, "physics_speed": 0.9,
		"travel_scale": Vector2(0.52, 0.43), "pose_scale": Vector3(0.48, 0.71, 0.0)},
	"babygator": {"preset": "beast_heavy", "portrait_faces_left": true,
		"deform_region": Vector4(0.815, 0.43, 0.18, 0.21),
		"tail_root": Vector2(0.66, 0.56), "tail_tip": Vector2(0.86, 0.34), "tail_radius": 0.23,
		"pose_scale": Vector3(0.56, 0.59, 0.70), "travel_scale": Vector2(0.66, 0.53)},
	"lightdragon": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.67, 0.835, 0.30, 0.16),
		"tail_root": Vector2(0.66, 0.63), "tail_tip": Vector2(0.38, 0.885), "tail_radius": 0.28,
		"pose_scale": Vector3(0.58, 0.60, 0.78), "travel_scale": Vector2(0.87, 1.30)},
	"breezebird": {"preset": "flyer", "portrait_faces_left": true,
		"deform_region": Vector4(0.78, 0.63, 0.22, 0.18),
		"pose_scale": Vector3(0.74, 0.58, 0.0), "travel_scale": Vector2(0.78, 0.86), "hover_px": 0.0},
	"whitecrane": {"preset": "flyer", "portrait_faces_left": true,
		"protect_region": Vector4(0.39, 0.435, 0.45, 0.65),
		"deform_region": Vector4(0.675, 0.74, 0.29, 0.24),
		"wing_left": Vector4(0.30, 0.52, 0.065, 0.27), "wing_right": Vector4(0.49, 0.48, 0.925, 0.12),
		"wing_width": Vector2(0.15, 0.21), "wing_amplitude": 0.33, "wing_frequency": 1.7},
	"cloudpegasus": {"preset": "flyer", "portrait_faces_left": true,
		"protect_region": Vector4(0.36, 0.56, 0.42, 0.48),
		"protect_region_2": Vector4(0.295, 0.39, 0.50, 0.56),
		"deform_region": Vector4(0.83, 0.68, 0.16, 0.21),
		"wing_right": Vector4(0.55, 0.39, 0.92, 0.13), "wing_width": Vector2(0.0, 0.17),
		"wing_amplitude": 0.34, "wing_frequency": 1.4,
		"pose_scale": Vector3(0.63, 0.58, 0.0), "travel_scale": Vector2(0.92, 1.22)},
	"galeblade": {"preset": "warrior",
		"deform_region": Vector4(0.17, 0.51, 0.17, 0.17),
		"pose_scale": Vector3(0.75, 0.68, 0.0), "travel_scale": Vector2(0.78, 1.19), "hover_px": 4.0,
		"action_motions": {"sweep": "dive"}},
}


const PUPPET_DEFAULT := {
	"spring_stiffness": 190.0, "spring_damping": 16.0, "physics_speed": 1.0,
	"portrait_faces_left": false, "action_motions": {},
	"travel_scale": Vector2.ONE, "dodge_scale": Vector2.ONE,
	"pose_scale": Vector3(0.56, 0.56, 0.0), "recoil_delay": 0.26,
	"hover_px": 0.0, "hover_frequency": 3.0, "rim_strength": 1.0, "use_skill_motion": true, "sync_impact": true,
	"chest_center": Vector2(0.50, 0.52), "foot_uv": Vector2(0.50, 0.94),
	"breath_amp": 0.012, "breath_freq": 2.4, "tail_wave_amp": 0.0, "tail_wave_freq": 3.2,
	"deform_strength": 1.0, "deform_region": Vector4.ZERO, "protect_region": Vector4.ZERO, "protect_region_2": Vector4.ZERO,
}

# 기술 궤적이 요구하는 짧은 몸 동작은 체형의 위치·속도에 겹쳐 적용한다.
const PUPPET_ACTIONS := {
	"heaven_descent": {"windup_travel": Vector2(-4.0, -11.0), "windup_pose": Vector3(-0.10, 0.08, 0.36),
		"attack_scale": Vector2(0.52, 0.8), "attack_lift": -12.0, "attack_drop": 12.0,
		"drop_after": 0.15, "recoil_delay": 0.34},
	"dive": {"attack_scale": Vector2(1.08, 1.2), "attack_lift": -14.0, "attack_drop": 11.0,
		"drop_after": 0.12, "recoil_delay": 0.32},
	"thrust": {"attack_scale": Vector2(1.18, 0.75)},
	"chant": {"attack_scale": Vector2(0.38, 0.74), "recoil_delay": 0.22},
	"spiral": {"attack_scale": Vector2(0.67, 1.10), "attack_lift": -5.0},
	"fall": {"attack_scale": Vector2(0.50, 0.78), "recoil_delay": 0.23},
}


static func puppet_for(caster: Spirit) -> Dictionary:
	if caster == null or caster is Summoner or not V4_RIGS.has(caster.species_id):
		return {}
	var entry: Dictionary = V4_RIGS[caster.species_id]
	var species: Dictionary = SPECIES.get(caster.species_id, {})
	var profile := puppet_profile(entry, str(species.get("type", "")))
	if GameData.has_spirit_preview(caster):
		# 새 원화에는 기존 UV 좌표를 적용하지 않는다. 공통 반동·회피는 유지한다.
		profile["portrait_faces_left"] = false
		profile["deform_strength"] = 0.0
	return profile


static func puppet_profile(entry: Dictionary, species_type: String = "") -> Dictionary:
	var preset: Dictionary = MOTION_TYPES.get(str(entry.get("preset", species_type)), {})
	var result := PUPPET_DEFAULT.duplicate()
	result.merge(preset.get("puppet", {}), true)
	result.merge(entry, true)
	# 꼬리 좌표를 둘 다 지정한 경우에만 별도 부위 움직임을 활성화할 수 있다.
	var tail_enabled := entry.has("tail_root") and entry.has("tail_tip")
	result["tail_enabled"] = tail_enabled
	if tail_enabled and not entry.has("pose_scale"):
		var scale: Vector3 = result["pose_scale"]
		scale.z = 0.55
		result["pose_scale"] = scale
	if tail_enabled and not entry.has("tail_wave_amp"):
		result["tail_wave_amp"] = 0.08
	return result
