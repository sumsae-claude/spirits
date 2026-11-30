class_name UnitCard
extends RefCounted
## 전투 밖(거점 상세 등)에서 쓰는 유닛 카드 조각 — 전투 유닛정보(`battle.gd _status_card`)와 같은 모양.
## 태그 · HP/MP 막대 · 능력치 칸 · 공격 아이콘 카드(꾹 누르면 설명) · 잠긴 칸.


static func tag(text: String, col: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(9)
	st.content_margin_left = 8
	st.content_margin_right = 8
	p.add_theme_stylebox_override("panel", st)
	var l := UIKit.label(text, 16, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	return p


static func stat_box(name_text: String, v: int) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.105, 0.12, 0.17)
	st.set_corner_radius_all(8)
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	p.add_child(vb)
	var n := UIKit.label(str(v), 26, Color.WHITE, true)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(n)
	var l := UIKit.label(name_text, 15, UIKit.MUTED, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(l)
	return p


static func vital_bar(label: String, cur: int, mx: int, col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var t := UIKit.label(label, 16, UIKit.MUTED)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.custom_minimum_size = Vector2(30, 0)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(t)
	var bar := ProgressBar.new()
	bar.max_value = maxi(1, mx)
	bar.value = cur
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.15, 0.2)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	var n := UIKit.label("%d/%d" % [cur, mx], 16, Color.WHITE)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.custom_minimum_size = Vector2(76, 0)
	n.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(n)
	return row


## 공격 탭 (전투와 같음): 정령 = 기본 공격 + 익힌 스킬, 정령사 = 기본 공격 + 공격 마법 + 디스펠
static func attack_tab(s: Spirit) -> Array:
	var tab: Array = [{"type": "attack"}]
	if s is Summoner:
		var sid := (s as Summoner).attack_skill_id()
		if sid != "":
			tab.append({"type": "sskill", "skill_id": sid})
		tab.append({"type": "dispel"})
	else:
		for sid in s.known_skills():
			tab.append({"type": "skill", "skill_id": sid})
	return tab


## 공격 칸 정보 (AttackCard용) + 꾹 눌렀을 때 보여 줄 설명
static func attack_info(s: Spirit, action: Dictionary) -> Dictionary:
	var kind := str(action.get("type", ""))
	var el := s.element()
	var name := "기본 공격"
	var power := BattleLogic.BASIC_ATTACK_POWER
	var base_hit := 90.0
	var mp := 0
	var rmin := 1
	var rmax := BattleLogic.BASIC_ATTACK_RANGE
	var desc := "가까이 붙어서 치는 기본 공격. MP를 쓰지 않는다."
	var status := ""
	if s is Summoner and kind == "attack":
		power = (s as Summoner).attack_power()
	match kind:
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			name = str(sk["name"]); power = int(sk["power"]); base_hit = float(sk.get("hit", 80))
			mp = maxi(0, int(sk["mp"]) + s.extra_bonus("mp_use"))
			rmin = int(sk["range_min"]); rmax = int(sk["range_max"]); el = str(sk["element"])
			desc = str(sk.get("desc", ""))
			var st: Dictionary = sk.get("status", {})
			if not st.is_empty():
				status = "%s %d%%" % [BattleUnit.STATUS_NAMES.get(str(st.get("type", "")), str(st.get("type", ""))), int(st.get("chance", 0))]
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			name = str(ssk["name"]); base_hit = float(ssk.get("hit", 85))
			power = int(round(float(ssk.get("power", 0)) * (s as Summoner).power_mult()))
			mp = int(ssk["mp"]); rmin = int(ssk.get("range_min", 1)); rmax = int(ssk.get("range_max", 1))
			el = str(ssk.get("element", el)); desc = str(ssk.get("desc", ""))
		"dispel":
			var m := s as Summoner
			var info := {"icon": GameData.skill_icon("dispel"), "name": "디스펠", "mp": m.dispel_cost(),
				"rng": "1~%d" % m.dispel_range(), "hit": int(round(m.dispel_base() * 100.0)), "dmg": "GET", "col": UIKit.GOLD}
			info["desc"] = "약해진 야생 정령의 엉킨 실을 풀어 계약한다.\n기본 성공률 %d%% — 대상 HP가 낮을수록, 레벨이 낮을수록 잘 걸린다." % info["hit"]
			return info
	var hit := mini(99, int(base_hit + s.level * 0.5) + s.extra_bonus("hit"))
	var dmg := EquipEditor._base_dmg(float(s.stat("atk")), power)
	var icon := "basic_%s" % s.element() if kind == "attack" else "skill_%s" % el
	var info := {"icon": GameData.skill_icon(icon), "name": name, "mp": mp, "hit": hit, "dmg": str(dmg),
		"rng": str(rmax) if rmin == rmax else "%d~%d" % [rmin, rmax], "col": GameData.element_color(el)}
	var lines := ["%s · %s 속성" % [name, GameData.element_name(el)],
		"위력 %d · 명중 %d%% · 사거리 %s · MP %d" % [power, hit, info["rng"], mp]]
	if status != "":
		lines.append("상태이상: " + status)
	if desc != "":
		lines.append(desc)
	info["desc"] = "\n".join(lines)
	return info


## 공격 아이콘 카드. 꾹 누르고 있는 동안 설명 말풍선(tip)에 내용이 뜬다.
static func attack_chip(info: Dictionary, tip: Label) -> Button:
	var b := AttackCard.card(info, false, false, Callable())
	b.button_down.connect(func():
		tip.text = str(info.get("desc", ""))
		tip.get_parent().visible = true)
	b.button_up.connect(func():
		tip.get_parent().visible = false)
	return b


## 꾹 누를 때 뜨는 설명 칸 (처음엔 숨김). 반환: [칸, 글 Label]
static func tip_box() -> Array:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.07, 0.04, 0.96)
	st.border_color = UIKit.GOLD.darkened(0.2)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st)
	p.visible = false
	var l := UIKit.label("", 20, Color(1.0, 0.93, 0.75))
	p.add_child(l)
	return [p, l]


static func locked_chip(text: String) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 118)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.085, 0.11, 0.9)
	st.border_color = Color(0.3, 0.32, 0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	p.add_theme_stylebox_override("panel", st)
	var l := UIKit.label(text, 17, UIKit.MUTED, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
