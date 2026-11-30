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


## 능력치 칸: 장비로 달라졌으면 원작처럼 "15(12)" — 괄호 = 장비를 뺀 값
static func stat_box(name_text: String, v: int, base: int = -1, delta: int = 0) -> Control:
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
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	vb.add_child(row)
	var ncol := Color(0.55, 0.95, 0.75) if base >= 0 and base != v else Color.WHITE
	if delta != 0:
		ncol = AttackCard.UP_COL if delta > 0 else AttackCard.DOWN_COL
	var n := UIKit.label(str(v) + ("▲" if delta > 0 else ("▼" if delta < 0 else "")), 26, ncol, true)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(n)
	if base >= 0 and base != v:
		var b := UIKit.label("(%d)" % base, 16, UIKit.MUTED, true)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(b)
	var l := UIKit.label(name_text, 15, UIKit.MUTED, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(l)
	return p


## HP·MP 막대 (전체 = 99)
static func vital_bar(label: String, cur: int, mx: int, col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var t := UIKit.label(label, 16, UIKit.MUTED)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.custom_minimum_size = Vector2(30, 0)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(t)
	var bar := VitalBar99.new()
	bar.cur = cur
	bar.mx = mx
	bar.col = col
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var n := UIKit.label("%d/%d" % [cur, mx], 16, Color.WHITE)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.custom_minimum_size = Vector2(76, 0)
	n.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(n)
	return row


## 이름 아래 한 줄: 정령 = COST(소환 MP) · 이동거리 · 경험치, 정령사·동반자 = 이동거리 · 경험치
static func cost_move_row(s: Spirit) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if not (s is Summoner) and s != GameState.companion:
		row.add_child(_pill("COST", str(GameState.summoner.summon_cost(s)), "", Color(0.66, 0.76, 1.0)))
	var mv := s.stat("mov")
	var bmv := s.base_stat("mov")
	row.add_child(_pill("이동거리", str(mv) + ("(%d)" % bmv if bmv != mv else ""), "", Color(0.55, 0.95, 0.75)))
	row.add_child(_pill("EXP", "%d/%d" % [s.xp, s.xp_to_next()], "", Color(1.0, 0.86, 0.55)))
	return row


## 친밀도 하트: 수치에 따라 모양·색이 달라지고, 누르면 숫자가 나온다
static func heart_style(aff: int) -> Array:
	if aff >= 90:
		return ["♥", Color(1.0, 0.3, 0.55)]      # 진한 분홍
	if aff >= Spirit.HEART_AFFINITY:
		return ["♥", Color(1.0, 0.55, 0.72)]     # 분홍 (원작처럼 하트가 뜨는 단계)
	if aff >= 40:
		return ["♥", Color(0.85, 0.7, 0.78)]     # 옅은 하트
	return ["♡", Color(0.62, 0.62, 0.7)]         # 빈 하트


static func heart_button(aff: int, size: int = 26) -> Button:
	var st: Array = heart_style(aff)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = str(st[0])
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, st[1])
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		b.text = str(st[0]) if b.text.length() > 1 else "%s %d" % [st[0], aff])
	return b


static func _pill(key: String, val: String, sub: String, col: Color) -> Control:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.09, 0.13)
	st.border_color = Color(col, 0.5)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	var k := UIKit.label(key, 15, UIKit.MUTED, true)
	k.autowrap_mode = TextServer.AUTOWRAP_OFF
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(k)
	var v := UIKit.label(val, 22, col, true)
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(v)
	if sub != "":
		var su := UIKit.label(sub, 14, UIKit.MUTED)
		su.autowrap_mode = TextServer.AUTOWRAP_OFF
		su.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(su)
	return p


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
	var hit := BattleLogic.preview_hit(s, base_hit)
	var dmg := EquipEditor._base_dmg(float(s.stat("str")), power, s.level)
	var icon := "basic_%s" % s.element() if kind == "attack" else "skill_%s" % el
	var info := {"icon": GameData.skill_icon(icon), "name": name, "mp": mp, "hit": hit, "dmg": str(dmg),
		"rng": str(rmax) if rmin == rmax else "%d~%d" % [rmin, rmax], "col": GameData.element_color(el)}
	var lines := ["%s · %s 속성" % [name, GameData.element_name(el)],
		"위력 %d · 명중 %d%% · 사거리 %s · MP %d (상대 민첩 10 기준)" % [power, hit, info["rng"], mp]]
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
