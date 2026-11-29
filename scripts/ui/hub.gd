extends Control
## 거점 화면: 정령사 정보, 보관함(계약 정령 전부, 속성 탭·정렬), 선봉 지정, 진화, 장비 장착, 전투 출발.

var selected: Spirit = null
var message := ""


func _ready() -> void:
	theme = GameData.theme
	message = GameState.hub_message
	GameState.hub_message = ""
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
		yard.setup(GameState.party)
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
	vb.add_child(row2)


## 정령사 카드: 누르면 상세(장비 변경) 화면
func _summoner_card() -> Button:
	var m := GameState.summoner
	var text := "%s\nHP %d · MP %d · 공 %d · 방 %d · 이동 %d   EXP %d/%d\n동시 소환 %d · 소지: %s\n▸ 눌러서 소지품 변경" % [
		m.summary(), m.max_hp(), m.max_mp(), m.stat("atk"), m.stat("def"), m.stat("mov"),
		m.xp, m.xp_to_next(), m.summon_limit(), _items_short(m)]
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
	return {
		"tag": " ".join(tags),
		"line": "HP %d · 공 %d · 방 %d · 속 %d" % [s.max_hp(), s.stat("atk"), s.stat("def"), s.stat("spd")],
		"score": (1000 if vanguard else 0) + (100 if s.can_evolve() else 0),
		"gold": s.can_evolve(),
	}


func _spirit_button(s: Spirit, vanguard: bool = false) -> Button:
	var text := "%s%s\nHP %d · 공 %d · 방 %d · 속 %d · 소환 MP %d   EXP %d/%d" % [
		"★ " if vanguard else "", s.summary(), s.max_hp(), s.stat("atk"), s.stat("def"), s.stat("spd"),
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
	var tex := GameData.portrait_for(s)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(0, 240)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not GameData.has_illustration(s):
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 도트는 또렷하게
		vb.add_child(pic)
	# 이름 줄 (전투 유닛정보와 같은 모양: 이름 · Lv · 속성 태그)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var nm := UIKit.label(s.display_name(), 40, Color.WHITE)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(nm)
	var lv := UIKit.label("Lv.%d" % s.level, 24, UIKit.MUTED)
	lv.autowrap_mode = TextServer.AUTOWRAP_OFF
	lv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(lv)
	head.add_child(UnitCard.tag(GameData.element_name(s.element()), GameData.element_color(s.element()).darkened(0.35)))
	head.add_child(UnitCard.tag("정령사" if is_summoner else ("동반자" if s == GameState.companion else "아군"), Color(0.2, 0.3, 0.45)))
	if not is_summoner and s.affinity >= Spirit.HEART_AFFINITY:
		head.add_child(UnitCard.tag("♥", Color(0.95, 0.45, 0.65)))
	if message != "":
		vb.add_child(UIKit.label(message, 22, UIKit.GOOD))

	var list := UIKit.scroll_list(vb)
	list.add_child(UIKit.label(str(s.species()["desc"]), 20, UIKit.MUTED))
	list.add_child(UnitCard.vital_bar("HP", s.hp, s.max_hp(), Color(0.4, 0.9, 0.45)))
	list.add_child(UnitCard.vital_bar("MP", s.mp, s.max_mp(), Color(0.45, 0.62, 1.0)))
	# 능력치 4칸
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	list.add_child(stats)
	for pair in [["공격", s.stat("atk")], ["방어", s.stat("def")], ["속도", s.stat("spd")], ["이동", s.stat("mov")]]:
		stats.add_child(UnitCard.stat_box(str(pair[0]), int(pair[1])))

	# 공격 (아이콘 카드, 꾹 누르면 내용)
	list.add_child(UIKit.label("공격 · 꾹 누르면 내용", 18, UIKit.MUTED))
	var tip: Array = UnitCard.tip_box()
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 6)
	list.add_child(arow)
	var tab := UnitCard.attack_tab(s)
	for o in tab:
		arow.add_child(UnitCard.attack_chip(UnitCard.attack_info(s, o), tip[1]))
	if not is_summoner:
		var ups := s.upcoming_skills()
		for k in range(tab.size(), 3):
			var idx := k - tab.size()
			var t := "🔒 Lv.%d" % int(ups[idx]["level"]) if idx < ups.size() else ("🔒 진화 후" if not s.next_evolution().is_empty() else "—")
			arow.add_child(UnitCard.locked_chip(t))
	list.add_child(tip[0])

	if is_summoner:
		var m: Summoner = s
		list.add_child(UIKit.label("소환 %d마리까지 · 라운드당 MP +%d · 디스펠 기본 %d%%" % [m.summon_limit(), m.mp_regen(), int(round(m.dispel_base() * 100.0))], 18, UIKit.MUTED))
		# 보유 스킬은 눌러서 펼치기
		var open := bool(GameState.flags.get("hub_skills_open", false))
		list.add_child(UIKit.button("보유 스킬 %d개 %s" % [m.support_skill_ids().size(), "▾" if open else "▸"], _toggle_skills, false, 56))
		if open:
			for o in m.support_skill_ids():
				var sk: Dictionary = GameData.summoner_skills[str(o)]
				list.add_child(UIKit.label("· %s (MP %d) — %s" % [sk["name"], int(sk["mp"]), sk.get("desc", "")], 20))
	else:
		if s == GameState.companion:
			list.add_child(UIKit.label("동반자 · 전투마다 함께 나옴 · 유지 MP 없음 · EXP %d/%d" % [s.xp, s.xp_to_next()], 18, UIKit.MUTED))
		else:
			list.add_child(UIKit.label("♥ %d · 유지 MP %d · 소환 MP %d · EXP %d/%d" % [s.affinity, s.upkeep(), GameState.summoner.summon_cost(s), s.xp, s.xp_to_next()], 18, UIKit.MUTED))
		# 진화
		var evo := s.next_evolution()
		if evo.is_empty():
			list.add_child(UIKit.label("진화: 최종 단계", 22, UIKit.MUTED))
		else:
			var evo_name := str(GameData.species[evo["species"]]["name"])
			list.add_child(UIKit.label("진화: Lv.%d부터 %s(으)로 진화 가능" % [int(evo["level"]), evo_name], 22, UIKit.GOLD))
			if s.can_evolve():
				list.add_child(_evolve_compare(s, str(evo["species"])))
				list.add_child(UIKit.button("✦ %s(으)로 진화시키기" % evo_name, _open_evolve_window))
			if s.hidden_skill_level() > 0 and not s.has_hidden_skill():
				list.add_child(UIKit.label("진화하지 않고 Lv.%d까지 키우면 숨은 기술을 익힌다는데…" % s.hidden_skill_level(), 20, UIKit.MUTED))

	# 소지창 3칸 (전투 소환 창과 같음)
	list.add_child(UIKit.label("소지품 (3칸 · 장비·도구)", 22, UIKit.MUTED))
	var ed := EquipEditor.new()
	ed.set_spirit(s)
	ed.changed.connect(_refresh)
	list.add_child(ed)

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
	for key in ["hp", "mp", "atk", "def", "spd"]:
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
