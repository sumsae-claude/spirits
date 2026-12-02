extends Control
## 거점 화면: 정령사 정보, 보관함(계약 정령 전부, 속성 탭·정렬), 선봉 지정, 진화, 장비 장착, 전투 출발.

var selected: Spirit = null
var message := ""


func _ready() -> void:
	theme = GameData.theme
	message = GameState.hub_message
	GameState.hub_message = ""
	GameState.heal_all()   # 거점에서는 늘 HP·MP 가득 (최대치가 바뀐 옛 저장도 맞춰 줌)
	_rebuild()


func _refresh() -> void:
	_rebuild.call_deferred()


func _rebuild() -> void:
	UIKit.clear(self)
	var vb := UIKit.screen(self, 56, 36)
	if selected == null:
		_build_list(vb)
	else:
		_build_detail(vb)


# ---------------------------------------------------------------- 목록

func _build_list(vb: VBoxContainer) -> void:
	vb.add_child(UIKit.label("거점", 44, UIKit.GOLD))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var g := UIKit.gold_badge(GameState.gold, 24)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(g)
	top.add_child(UIKit.label("승리 %d회 · 파티 평균 Lv.%d · 가방 %d개" % [
		GameState.battles_won, GameState.average_party_level(), GameState.inventory.size()], 22, UIKit.MUTED))
	vb.add_child(top)
	if message != "":
		vb.add_child(UIKit.label(message, 22, UIKit.GOOD))

	vb.add_child(UIKit.label("정령사 (쓰러지면 패배)", 24))
	vb.add_child(_summoner_card())
	var comp: Spirit = GameState.companion
	if comp != null:
		var cb := UIKit.button("동반자  %s Lv.%d (%s) — %s\n▸ 눌러서 소지품 변경 · 정령이 아니라 디스펠·유지비 없음" % [comp.display_name(), GameState.summoner.level,
			GameData.element_name(comp.element()), _items_short(comp)], func(): _select(comp), false, 84)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_set_icon(cb, comp)
		cb.add_theme_font_size_override("font_size", 20)
		vb.add_child(cb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var hl := UIKit.label("정령 보관소 (%d) · OK! = 진화 가능 · ★ 선봉" % GameState.party.size(), 21)
	head.add_child(hl)
	var yard_on := str(GameState.flags.get("hub_view", "yard")) == "yard"
	var vt := UIKit.button("목록으로" if yard_on else "마당으로", _toggle_view, false, 46)
	vt.custom_minimum_size = Vector2(130, 46)
	vt.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(vt)
	vb.add_child(head)
	if yard_on:
		var yard := SpiritYard.new()
		yard.setup(([GameState.summoner] if GameState.summoner != null else []) + GameState.party)   # 정령사도 마당에서 걷는다
		yard.picked.connect(_select)
		vb.add_child(yard)
	else:
		var sl := SpiritList.new()
		sl.setup("hub", GameState.party, _storage_info, ["기본순", "레벨순", "이름순"])
		sl.picked.connect(_select)
		vb.add_child(sl)

	var adv := UIKit.button("모험 — %s" % str(GameState.chapter_data(GameState.active_chapter).get("title", "지도")), _on_adventure, false, 84)
	adv.add_theme_font_size_override("font_size", 30)
	adv.add_theme_color_override("font_color", UIKit.GOLD)
	vb.add_child(adv)
	var row0 := HBoxContainer.new()
	row0.add_theme_constant_override("separation", 12)
	var cb := UIKit.button("⚗ 가방 · 합성", _on_craft, false, 72)
	cb.add_theme_color_override("font_color", Color(0.8, 0.7, 1.0))
	row0.add_child(cb)
	var db := UIKit.button("📖 정령 도감 %d/%d" % [GameState.dex_caught.size(), GameData.dex_order().size()], _open_dex, false, 72)
	row0.add_child(db)
	vb.add_child(row0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UIKit.button("사냥터 (야생)", _on_explore))
	row.add_child(UIKit.button("연습 대결", _on_rival))
	vb.add_child(row)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	row2.add_child(UIKit.button("저장", _on_save, false, 64))
	row2.add_child(UIKit.button("타이틀", _on_title, false, 64))
	row2.add_child(UIKit.button("개발자 모드", DeveloperScreen.open.bind(self), false, 64))
	vb.add_child(row2)


## 정령사 카드: 누르면 상세(장비 변경) 화면
func _summoner_card() -> Button:
	var m := GameState.summoner
	var text := "%s   EXP %d/%d\nHP %d · MP %d · 이동 %d · 동시 소환 %d\n힘 %d · 민첩 %d · 방어 %d · 지능 %d\n소지: %s  ▸ 눌러서 변경" % [
		m.summary(), m.xp, m.xp_to_next(), m.max_hp(), m.max_mp(), m.stat("mov"), m.summon_limit(),
		m.stat("str"), m.stat("agi"), m.stat("def"), m.stat("int"), _items_short(m)]
	var b := UIKit.button(text, func(): _select(m), false, 140)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_set_icon(b, m)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", GameData.element_color(m.element()).lightened(0.4))
	return b


## 버튼 왼쪽에 도트 스프라이트 아이콘
func _set_icon(b: Button, s: Spirit) -> void:
	var tex := GameData.sprite_for(s)
	if tex == null:
		return
	b.icon = tex
	b.expand_icon = true
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("icon_max_width", 72)


func _items_short(s: Spirit) -> String:
	var names := PackedStringArray()
	for o in s.items:
		if str(o) != "":
			names.append(GameData.item_name(str(o)))
	return " / ".join(names) if not names.is_empty() else "없음"


## 보관함 카드 정보: 기본순 = 선봉 → 진화 가능 → 레벨
func _storage_info(s: Spirit) -> Dictionary:
	var vanguard: bool = not GameState.party.is_empty() and GameState.party[0] == s
	var tags := PackedStringArray()
	if vanguard:
		tags.append("★선봉")
	if s.can_evolve():
		tags.append("진화 가능")
	if s.affinity >= Spirit.HEART_AFFINITY:
		tags.append("♥")
	tags.append("HP %d" % s.max_hp())
	return {
		"tag": " ".join(tags),
		"line": "힘%d  민첩%d  방어%d  지능%d" % [s.stat("str"), s.stat("agi"), s.stat("def"), s.stat("int")],
		"score": (1000 if vanguard else 0) + (100 if s.can_evolve() else 0),
		"gold": s.can_evolve(),
	}


func _spirit_button(s: Spirit, vanguard: bool = false) -> Button:
	var text := "%s%s\nHP %d · 힘 %d · 민첩 %d · 방어 %d · 지능 %d · 소환 MP %d   EXP %d/%d" % [
		"★ " if vanguard else "", s.summary(), s.max_hp(), s.stat("str"), s.stat("agi"), s.stat("def"), s.stat("int"),
		GameState.summoner.summon_cost(s), s.xp, s.xp_to_next()]
	var b := UIKit.button(text, func(): _select(s), false, 100)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_set_icon(b, s)
	b.add_theme_color_override("font_color", GameData.element_color(s.element()).lightened(0.35))
	b.add_theme_font_size_override("font_size", 24)
	return b


func _toggle_view() -> void:
	GameState.flags["hub_view"] = "list" if str(GameState.flags.get("hub_view", "yard")) == "yard" else "yard"
	_refresh()


func _select(s: Spirit) -> void:
	selected = s
	message = ""
	_refresh()


func _on_adventure() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/world_map.tscn")


func _on_explore() -> void:
	GameState.save_game()
	GameState.start_battle("wild")


func _on_rival() -> void:
	GameState.save_game()
	GameState.start_battle("rival")


func _on_save() -> void:
	SaveSlots.open(self, "save")


func _on_title() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


# ---------------------------------------------------------------- 상세

func _build_detail(vb: VBoxContainer) -> void:
	var s := selected
	var is_summoner := s is Summoner
	# 위: [초상화] [이름 줄 · 설명 · HP/MP · 능력치]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	vb.add_child(top)
	var walk := GameData.summoner_walk(s.element()) if is_summoner else null
	var tex := walk if walk != null else GameData.portrait_for(s)   # 정령사는 제자리 걷기 그림
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(260, 260)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if walk == null and not GameData.has_illustration(s):
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 도트는 또렷하게
		top.add_child(pic)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 6)
	top.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	info.add_child(head)
	var nm := UIKit.label(s.display_name(), 36, Color.WHITE)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(nm)
	var lv := UIKit.label("Lv.%d" % s.level, 22, UIKit.MUTED)
	lv.autowrap_mode = TextServer.AUTOWRAP_OFF
	lv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(lv)
	if not is_summoner and s != GameState.companion:
		head.add_child(UnitCard.heart_button(s.affinity))
	head.add_child(UnitCard.tag(GameData.element_name(s.element()), GameData.element_color(s.element()).darkened(0.35)))
	head.add_child(UnitCard.tag("정령사" if is_summoner else ("동반자" if s == GameState.companion else "아군"), Color(0.2, 0.3, 0.45)))
	_cm_holder = HBoxContainer.new()
	info.add_child(_cm_holder)
	info.add_child(UIKit.label(str(s.species()["desc"]), 18, UIKit.MUTED))
	_live = VBoxContainer.new()
	_live.add_theme_constant_override("separation", 6)
	info.add_child(_live)
	if message != "":
		vb.add_child(UIKit.label(message, 22, UIKit.GOOD))

	var list := UIKit.scroll_list(vb)

	# 공격 3칸 (아이콘 카드, 꾹 누르면 설명) — 못 익힌 칸은 ? 카드
	list.add_child(UIKit.label("공격", 20, UIKit.MUTED))
	_tip = UnitCard.tip_box()
	_arow = HBoxContainer.new()
	_arow.add_theme_constant_override("separation", 6)
	list.add_child(_arow)
	list.add_child(_tip[0])
	_fill_live(s, [])

	# 장비 3칸 (공격과 같은 틀, 누르면 고르기)
	list.add_child(UIKit.label("장비", 20, UIKit.MUTED))
	var ed := EquipEditor.new()
	ed.set_spirit(s)
	ed.changed.connect(_refresh)
	ed.show_diff_text = false   # 장비 미리보기는 위의 숫자(능력치·공격 칸)가 바로 바뀌는 것으로 보여 준다
	ed.preview_changed.connect(func(items: Array): _fill_live(selected, items))
	list.add_child(ed)

	if is_summoner:
		var m: Summoner = s
		list.add_child(UIKit.label("소환 %d마리까지 · 라운드당 MP +%d · 디스펠 기본 %d%%" % [m.summon_limit(), m.mp_regen(), int(round(m.dispel_base() * 100.0))], 18, UIKit.MUTED))
		# 스킬은 맨 아래, 눌러서 펼치기
		var open := bool(GameState.flags.get("hub_skills_open", false))
		list.add_child(UIKit.button("스킬 %d개 %s" % [m.support_skill_ids().size(), "▾" if open else "▸"], _toggle_skills, false, 56))
		if open:
			for o in m.support_skill_ids():
				var sk: Dictionary = GameData.summoner_skills[str(o)]
				list.add_child(UIKit.label("· %s (MP %d) — %s" % [sk["name"], int(sk["mp"]), sk.get("desc", "")], 20))
	else:
		if s == GameState.companion:
			list.add_child(UIKit.label("동반자 · 전투마다 함께 나옴 · 유지 MP 없음", 18, UIKit.MUTED))
		# 진화 조건은 알려 주지 않는다 (도감에서만). 진화할 수 있게 되면 그때 비교·버튼
		var evo := s.next_evolution()
		if not evo.is_empty() and s.can_evolve():
			var evo_name := str(GameData.species[evo["species"]]["name"])
			list.add_child(_evolve_compare(s, str(evo["species"])))
			list.add_child(UIKit.button("✦ %s(으)로 진화시키기" % evo_name, _open_evolve_window))

	if is_summoner:
		vb.add_child(UIKit.button("뒤로", _on_back))
		return

	if s == GameState.companion:
		vb.add_child(UIKit.button("뒤로", _on_back))
		return

	# 선봉
	if GameState.party.has(s):
		var is_vanguard: bool = GameState.party[0] == s
		list.add_child(UIKit.button("★ 선봉" if is_vanguard else "선봉으로 지정 (전투 시작 때 자동 소환)", _on_vanguard, is_vanguard))

	vb.add_child(UIKit.button("뒤로", _on_back))


## 진화 전 → 후 능력치 비교 + 새로 쓰는 공격
func _evolve_compare(s: Spirit, to_species: String) -> Control:
	var after := Spirit.new()
	after.species_id = to_species
	after.level = s.level
	after.items = s.items.duplicate()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for o in [s, after]:
		var icon := TextureRect.new()
		icon.texture = GameData.sprite_for(o)
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		if o == s:
			var arrow := UIKit.label("→", 34, UIKit.GOLD)
			arrow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(arrow)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	box.add_child(grid)
	for key in Spirit.STAT_KEYS:
		var a := s.stat(key)
		var b := after.stat(key)
		var col := UIKit.GOOD if b > a else (Color(1.0, 0.55, 0.5) if b < a else Color.WHITE)
		grid.add_child(UIKit.label("%s %d → %d%s" % [Spirit.STAT_NAMES[key], a, b, ("  (+%d)" % (b - a)) if b > a else ""], 22, col))
	var new_skills := PackedStringArray()
	for sid in after.known_skills():
		if not s.known_skills().has(sid):
			new_skills.append(str(GameData.skills[sid]["name"]))
	if not new_skills.is_empty():
		box.add_child(UIKit.label("새 공격: " + ", ".join(new_skills), 22, UIKit.GOLD))
	return box


## 진화 확인 창 (원작처럼): 진화 전 ↔ 후 상태창을 나란히 + OK / CANCEL
func _open_evolve_window() -> void:
	var s := selected
	var evo := s.next_evolution()
	if evo.is_empty():
		return
	var after := Spirit.new()
	after.species_id = str(evo["species"])
	after.level = s.level
	after.items = s.items.duplicate()
	var ov := ColorRect.new()
	ov.color = Color(0, 0, 0, 0.75)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ov)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.09, 0.14)
	st.border_color = UIKit.GOLD
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(UIKit.label("진화", 30, UIKit.GOLD, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	row.add_child(_evo_card(s, null))
	var arrow := UIKit.label("▶", 40, UIKit.GOLD)
	arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	row.add_child(_evo_card(after, s))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	vb.add_child(btns)
	var ok := UIKit.button("OK", func():
		ov.queue_free()
		_on_evolve(), false, 64)
	ok.add_theme_color_override("font_color", UIKit.GOLD)
	btns.add_child(ok)
	btns.add_child(UIKit.button("CANCEL", ov.queue_free, false, 64))


## 진화 창의 상태 카드 한쪽 (before가 있으면 오른 값은 초록)
func _evo_card(x: Spirit, before: Spirit) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(290, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.13, 0.2)
	st.border_color = GameData.element_color(x.element()).darkened(0.1)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	p.add_child(vb)
	var icon := TextureRect.new()
	icon.texture = GameData.sprite_for(x)
	icon.custom_minimum_size = Vector2(96, 96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vb.add_child(icon)
	vb.add_child(UIKit.label("%s  Lv.%d" % [x.display_name() if before == null else str(x.species()["name"]), x.level], 22, Color.WHITE, true))
	vb.add_child(UIKit.label("코스트 %d · 이동 %d" % [x.upkeep(), x.stat("mov")], 17, UIKit.MUTED, true))
	for key in ["hp", "mp"] + Spirit.ATTRIBUTES:
		var v := x.stat(key)
		var d := v - before.stat(key) if before != null else 0
		vb.add_child(UIKit.label("%s %d%s" % [Spirit.STAT_NAMES[key], v, ("  +%d" % d) if d > 0 else ""], 19,
			UIKit.GOOD if d > 0 else Color.WHITE))
	var names := PackedStringArray()
	for sid in x.known_skills():
		names.append(str(GameData.skills[sid]["name"]))
	vb.add_child(UIKit.label("공격: 기본 공격" + ((", " + ", ".join(names)) if not names.is_empty() else ""), 16, UIKit.GOLD))
	return p


func _on_evolve() -> void:
	var msg := selected.try_evolve()
	if msg != "":
		GameState.see_spirit(selected.species_id, true)
		message = msg
		GameState.save_game()
		await _evolve_flash()
	_refresh()


## 진화 연출: 화면이 하얗게 번쩍
func _evolve_flash() -> void:
	var fl := ColorRect.new()
	fl.color = Color(1.0, 0.97, 0.85, 0.0)
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fl)
	var tw := create_tween()
	tw.tween_property(fl, "color:a", 0.95, 0.35)
	tw.tween_property(fl, "color:a", 0.0, 0.5)
	await tw.finished
	fl.queue_free()


func _skill_text(sid: String) -> String:
	var sk: Dictionary = GameData.skills[sid]
	var hit := int(sk.get("hit", 80)) + (selected.extra_bonus("hit") if selected != null else 0)
	return "· %s%s [%s] 위력 %d · 명중 %d%% · MP %d · 사거리 %d~%d" % [
		sk["name"], " (숨은 기술)" if bool(sk.get("hidden", false)) else "", GameData.element_name(sk["element"]), int(sk["power"]), hit, int(sk["mp"]),
		int(sk["range_min"]), int(sk["range_max"])]


## 위쪽 숫자(COST·이동거리, HP/MP, 능력치)와 공격 칸. preview가 있으면 그 장비를 꼈을 때의 값으로, 바뀐 숫자는 초록/빨강
var _live: VBoxContainer = null
var _cm_holder: HBoxContainer = null
var _arow: HBoxContainer = null
var _tip: Array = []


func _fill_live(s: Spirit, preview: Array) -> void:
	if _live == null or not is_instance_valid(_live):
		return
	var tab := UnitCard.attack_tab(s)
	var cur_stats := {}
	var cur_infos := []
	for key in Spirit.ATTRIBUTES:
		cur_stats[key] = s.stat(key)
	for o in tab:
		cur_infos.append(UnitCard.attack_info(s, o))
	var saved := s.items.duplicate()
	if not preview.is_empty():
		s.items = preview.duplicate()
	UIKit.clear(_cm_holder)
	_cm_holder.add_child(UnitCard.cost_move_row(s))
	UIKit.clear(_live)
	_live.add_child(UnitCard.vital_bar("HP", mini(s.hp, s.max_hp()), s.max_hp(), Color(0.4, 0.9, 0.45)))
	_live.add_child(UnitCard.vital_bar("MP", mini(s.mp, s.max_mp()), s.max_mp(), Color(0.45, 0.62, 1.0)))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	_live.add_child(stats)
	for key in Spirit.ATTRIBUTES:
		var v := s.stat(key)
		stats.add_child(UnitCard.stat_box(Spirit.STAT_NAMES[key], v, s.base_stat(key), v - int(cur_stats[key])))
	UIKit.clear(_arow)
	for i in tab.size():
		var info := UnitCard.attack_info(s, tab[i])
		if not preview.is_empty():
			info["d_hit"] = int(info["hit"]) - int(cur_infos[i]["hit"])
			if str(info["dmg"]).is_valid_int():
				info["d_dmg"] = int(info["dmg"]) - int(cur_infos[i]["dmg"])
		_arow.add_child(UnitCard.attack_chip(info, _tip[1]))
	for k in range(tab.size(), 3):
		_arow.add_child(AttackCard.mystery())
	s.items = saved


func _toggle_skills() -> void:
	GameState.flags["hub_skills_open"] = not bool(GameState.flags.get("hub_skills_open", false))
	_refresh()


func _open_dex() -> void:
	var w := DexScreen.open(self)
	w.closed.connect(_refresh)


func _on_craft() -> void:
	var w := CraftScreen.open(self)
	w.closed.connect(_refresh)


func _on_vanguard() -> void:
	GameState.set_vanguard(selected)
	message = "%s이(가) 선봉이 되었습니다." % selected.display_name()
	GameState.save_game()
	_refresh()


func _on_back() -> void:
	selected = null
	message = ""
	_refresh()
