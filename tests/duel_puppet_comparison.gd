extends Control
## Records the in-game duel popup twice with the same fixture, once per outcome.

const Roster = preload("res://tests/duel_puppet_roster.gd")
const BG = preload("res://assets/battle/bg_grass.png")
const NOTES := [
	"웅크림 뒤 화염구 발사 · 반동과 꼬리 움직임",
	"몸을 띄운 채 시전 · 꼬리지느러미에 남는 물결",
	"얼굴과 지팡이 유지 · 하체 불꽃의 움직임",
	"형태가 고정된 바위 몸체 · 짧은 체중 이동",
	"상승 후 급강하 · 바람칼날 발사와 복귀",
	"왕관과 눈 유지 · 몸통과 촉수의 수축과 팽창",
]

const ROLLOUT_NOTES := {
	"ashfox": "민첩하게 몸을 낮추고 불꽃을 쏩니다",
	"cindernewt": "낮은 무게중심으로 불씨를 뱉고 물러섭니다",
	"glowfairy": "공중에서 가루를 뿌리고 위로 피합니다",
	"emberbear": "묵직하게 앞으로 나가 용암을 내려칩니다",
	"firesnake": "감긴 몸을 유지하며 내밀고 뒤로 피합니다",
	"goldlion": "몸을 낮춘 뒤 앞으로 튀어나가 포효합니다",
	"abysswhale": "떠 있는 몸이 크게 움직이며 해일을 부릅니다",
	"tadpole": "물에 뜬 듯 흔들리며 꼬리로 방향을 틉니다",
	"froggeneral": "창을 잡은 자세를 유지한 채 앞으로 돌진합니다",
	"gatoregg": "껍질 모양을 유지하며 짧게 박치기합니다",
	"swampgator": "갑옷과 턱을 유지하며 묵직하게 내딛습니다",
	"minnow": "물에 뜬 채 움직이고 꼬리지느러미가 따라옵니다",
	"pearlclam": "조개껍질 모양을 유지하며 짧게 물러섭니다",
	"frostwolf": "빠르게 몸을 낮추고 반동으로 물러섭니다",
	"flowerfairy": "가볍게 떠오르며 꽃잎 칼날을 날립니다",
	"mudball": "몸이 오므라들었다 펴지며 공격합니다",
	"leafkid": "재빠르게 내딛고 망토가 움직입니다",
	"thornknight": "창과 갑옷을 유지하며 앞으로 내딛습니다",
	"stonegate": "단단한 문틀을 유지하며 충격에 물러섭니다",
	"whirlmouse": "빠르게 내딛고 바람 꼬리가 흔들립니다",
	"galemouse": "등 뒤의 바람이 휘며 짧게 몸을 내밉니다",
	"thundereagle": "날개 끝이 휘며 상승했다가 급강하합니다",
	"fluffball": "솜 외곽을 누르며 튕겨 나갑니다",
	"cloudfluff": "공중에서 구름과 숄 끝이 부드럽게 일렁입니다",
	"skyfluff": "날개 끝을 움직이며 가볍게 떠오릅니다",
	"batling": "양쪽 막날개 끝이 휘며 앞으로 파고듭니다",
	"nightbat": "바깥 날개가 휘고 앞으로 파고듭니다",
	"shadowbat": "큰 날개 끝을 휘며 급강하합니다",
	"kingdragonfly": "바깥 날개가 휘며 빠르게 방향을 바꿉니다",
	"emberbean": "껍질은 유지하고 불꽃 끝이 휘어집니다",
	"blazebean": "두 주먹을 유지한 채 바깥 불꽃이 흔들립니다",
	"sunbean": "얼굴과 구슬을 유지하며 몸이 떠오릅니다",
	"wispimp": "불꽃이 일렁이며 위로 떠서 피합니다",
	"dewdrop": "나선 껍질은 고정되고 머리 끝이 휘어집니다",
	"tidesprite": "팔과 얼굴을 유지한 채 하체 물결이 흐릅니다",
	"jellykid": "갓과 얼굴 아래에서 촉수가 휘어집니다",
	"pebble": "바닥을 디디고 머리 위 두 잎을 흔듭니다",
	"budling": "봉오리 아래 가느다란 줄기가 따라옵니다",
	"mudlump": "바닥 가까이에서 느리게 몸을 밀어냅니다",
	"toadstool": "얼굴과 버섯 갓을 유지하며 망토 끝을 흔듭니다",
	"thundercloud": "번개 무늬를 유지하고 아래 구름을 흔듭니다",
	"flamemoth": "가슴과 얼굴을 유지하며 바깥 날개를 접습니다",
	"skyfiremoth": "장식의 모양을 유지하면서 위쪽 날개 끝을 접습니다",
	"icefairy": "수정 날개를 유지하며 뜨고 치마 끝이 흔들립니다",
	"dragonfly": "위로 날아오르며 가는 날개와 배 끝을 움직입니다",
	"stormdragonfly": "번개 날개를 유지한 채 급강하하며 배 끝을 휩니다",
	"lavanewt": "단단한 등판 위로 불꽃 꼬리 끝이 일렁입니다",
	"boulder": "육중하게 내딛고 머리 옆 덩굴이 따라옵니다",
	"mossturtle": "등껍질 위의 풀잎이 내려앉았다 펴집니다",
	"oaktortoise": "줄기를 고정하고 나뭇잎 끝을 흔듭니다",
	"rockling": "돌 몸체는 형태를 유지하고 위쪽 이끼가 움직입니다",
	"rockshell": "무겁게 움직이고 등 위 이끼의 윤곽이 흔들립니다",
	"torchimp": "횃불을 쥔 손을 유지하고 불꽃 끝을 흔듭니다",
	"soulking": "왕관과 손을 유지한 채 푸른 하체 불꽃이 흐릅니다",
	"matchkid": "성냥을 쥔 자세에서 붉은 스카프 끝이 휘어집니다",
	"infernomage": "지팡이를 든 자세를 유지하며 하체 불꽃이 휘어집니다",
	"gardenqueen": "지팡이와 관을 유지하며 치마 바깥 꽃잎이 움직입니다",
	"ginsengsage": "지팡이를 든 손은 유지하고 인삼 뿌리가 움직입니다",
	"stormdjinn": "금 장식 아래에서 구름 끝이 일렁입니다",
	"windflower": "꽃 중심을 유지하면서 몸 아래 잎이 휘어집니다",
	"frogknight": "검을 쥔 자세로 내딛고 망토 끝이 따라옵니다",
	"leafwarrior": "잎 검과 방패를 유지하면서 머리 위 잎이 흔들립니다",
	"mantisblade": "앞다리의 날을 유지한 채 더듬이 끝이 움직입니다",
	"mistwhale": "배와 얼굴을 유지한 채 꼬리지느러미를 휩니다",
	"streamserpent": "등의 색 경계를 유지하고 꼬리지느러미를 흔듭니다",
	"cloudegg": "알의 균열은 그대로인 채 구름이 작게 움직입니다",
	"typhoonmouse": "얼굴 위쪽에 감긴 바람이 휘며 솟구칩니다",
	"guardian_fire": "갈기 불꽃이 흔들리며 지면 쪽으로 강하게 밀고 나갑니다",
	"guardian_water": "물결을 모으고 몸을 띄운 뒤 큰 지느러미가 따라옵니다",
	"guardian_grass": "뿔과 꽃의 형태를 유지하면서 길게 내디딥니다",
	"guardian_wind": "날개 끝을 접으며 상승한 뒤 아래로 급강하합니다",
	"companion_grass": "바구니를 든 손을 유지한 채 치맛자락이 움직입니다",
	"companion_wind": "활과 활시위 모양을 유지하며 스카프 끝이 흔들립니다",
	"heavenfox": "얼굴과 구슬을 유지하면서 바깥 꼬리 묶음이 휘어집니다",
	"volcadrake": "바위 등판을 유지하며 꼬리 위 불꽃을 흔듭니다",
	"oceanwhale": "이마 장식과 배를 유지한 채 큰 꼬리지느러미를 휩니다",
	"worldtortoise": "몸은 낮게 움직이고 등에 난 숲의 잎 끝이 흔들립니다",
	"rockfort": "성벽과 깃대는 그대로 두고 깃발 끝을 흔듭니다",
	"lanternfairy": "등불 꽃봉오리를 유지하고 아래 꽃잎이 움직입니다",
	"tsunamisprite": "손과 얼굴을 유지하며 아래쪽 파도를 휩니다",
	"venomjelly": "갓의 반점과 눈 아래에서 긴 촉수 끝이 움직입니다",
	"mudgiant": "주먹을 유지하며 낮게 내딛고 진흙 외곽을 움직입니다",
	"babygator": "주둥이와 발톱을 유지하며 등 뒤로 말린 꼬리를 휩니다",
	"lightdragon": "뿔과 날개 뿌리를 유지하며 꼬리지느러미를 휩니다",
	"breezebird": "발을 낮게 유지하며 몸 뒤쪽 꼬리깃을 흔듭니다",
	"whitecrane": "목 장식을 유지하며 날개 끝과 꼬리깃을 움직입니다",
	"cloudpegasus": "발굽과 가슴 장식을 유지하며 날개와 구름 꼬리를 움직입니다",
	"galeblade": "검과 두 손을 유지하고 뒤편의 바람 자락을 움직입니다",
}

const WING_REVIEW := ["thundereagle", "shadowbat", "batling"]

var _heading: Label
var _subtitle: Label
var _note: Label
var _pending := 0


func _ready() -> void:
	call_deferred("_record")


func _record() -> void:
	Engine.time_scale = 1.0
	var background := ColorRect.new()
	background.color = Color("#111622")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_label("정령 전투 연출 비교", 36, 21, Color("#d6bf91"))
	_heading = _label("", 82, 52, Color.WHITE)
	_subtitle = _label("", 153, 28, Color("#d6bf91"))
	_label("명중  ·  HP 감소", 226, 26, Color("#ffba8f"))
	_label("빗나감  ·  HP 유지", 700, 26, Color("#9bdaff"))
	_note = _label("", 1205, 24, Color("#e4d4b1"))

	var batch := "t5"
	var args := OS.get_cmdline_user_args()
	for id in Roster.ROLLOUT_SKILLS:
		if "--" + id in args:
			batch = id
			break
	var wing_review := "--wing-review" in args
	if wing_review:
		batch = "e3"
	var rollout: Dictionary = Roster.ROLLOUT_SKILLS.get(batch, {})
	var species := Roster.SPECIES if rollout.is_empty() else rollout.keys()
	var tag := batch.to_upper()
	if wing_review:
		species = WING_REVIEW
		tag = "WING"
	for i in species.size():
		var id: String = species[i]
		var skill_id: String = Roster.SAMPLE_SKILLS[i] if rollout.is_empty() else rollout[id]
		var skill: Dictionary = GameData.skills.get(skill_id, {})
		var test_level := 16
		for entry in GameData.species[id]["skills"]:
			if entry["id"] == skill_id:
				test_level = maxi(test_level, int(entry["level"]))
		if not rollout.is_empty():
			test_level = Roster.review_spirit(id).level
		print(tag, "_VIDEO_CHAPTER ", id, " frame=", Engine.get_process_frames())
		_heading.text = GameData.species[id]["name"]
		_subtitle.text = str(skill.get("name", "기본 공격"))
		_note.text = NOTES[i] if rollout.is_empty() else ROLLOUT_NOTES[id]
		var landed := _make_duel(id, test_level, 270.0)
		var avoided := _make_duel(id, test_level, 744.0)
		var show_intro := batch in ["e4", "e5", "e6", "e7", "e8"]
		if not show_intro:
			await get_tree().create_timer(1.34 if wing_review else 0.56).timeout
		_pending = 2
		var side := 0 if rollout.is_empty() else i % 2
		_cast(landed, skill_id, side, true, show_intro)
		_cast(avoided, skill_id, 1 if id == "crimsonfox" else side, false, show_intro)
		while _pending > 0 or landed._tails > 0 or avoided._tails > 0:
			await get_tree().process_frame
		await get_tree().create_timer(0.46).timeout
		landed.queue_free()
		avoided.queue_free()
		await get_tree().process_frame
	print(tag, "_VIDEO_PASS ", species.size(), " pairs")
	get_tree().quit()


func _make_duel(id: String, test_level: int, top: float) -> DuelView:
	var left := Spirit.create(id, test_level)
	var right := Spirit.create(id, test_level)
	assert(left.species_id == id and right.species_id == id)
	var duel := DuelView.open(self, left, right, BG, Color.WHITE, Color.WHITE)
	duel.set_process_input(false)
	duel.set_header(left.display_name(), right.display_name())
	duel._panel.position.y = top
	var layout := duel._panel.get_child(0)
	layout.get_child(layout.get_child_count() - 1).hide()
	return duel


func _cast(duel: DuelView, id: String, side: int, hit: bool, show_intro: bool) -> void:
	var skill: Dictionary = GameData.skills.get(id, {})
	var action := {"type": "attack"} if id.is_empty() else {"type": "skill", "skill_id": id}
	var caster := duel._fighters[side]
	var element: String = skill.get("element", caster.element())
	var target := duel._fighters[1 - side]
	var before_mp := caster.mp
	caster.mp -= int(skill.get("mp", 0))
	assert(caster.mp >= 0)
	if before_mp > caster.mp:
		await duel.spend_mp(side, before_mp, caster.mp)
	if show_intro:
		await duel.intro()
	await duel.attack(side, action, GameData.element_color(element), str(skill.get("fx", "")), str(skill.get("name", "")), hit)
	if hit:
		var damage := mini(BattleLogic.calc_damage(caster, target, int(skill.get("power", BattleLogic.BASIC_ATTACK_POWER)), element), target.hp)
		target.hp -= damage
		await duel.show_hit(1 - side, damage, target.hp)
	else:
		await duel.show_miss(1 - side)
	_pending -= 1


func _label(content: String, top: float, font_size: int, tint: Color) -> Label:
	var label := UIKit.label(content, font_size, tint)
	label.position = Vector2(30.0, top)
	label.size.x = 660.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
