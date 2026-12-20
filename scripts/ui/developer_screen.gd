class_name DeveloperScreen
extends ColorRect
## Read-only previews backed by temporary characters.

const WalkPreview = preload("res://scripts/ui/field_motion_preview.gd")
const TABS := ["캐릭터", "기술", "걷기 모션"]
const SUPPORT_RESULTS := {"heal": "회복", "cure": "정화", "buff": "강화", "debuff": "약화"}

var _roster: Dictionary = {}
var _selected := ""
var _category := 0
var _tab := 0
var _action_index := 0
var _roster_touch := -1
var _spirit: Spirit
var _search: LineEdit
var _characters: ItemList
var _level: SpinBox
var _selection: Label
var _tabs: Array[Button] = []
var _detail: VBoxContainer
var _duel: DuelView


static func open(parent: Control) -> void:
	if not parent.has_node("DeveloperScreen"):
		parent.add_child(DeveloperScreen.new())


func _ready() -> void:
	name = "DeveloperScreen"
	color = UIKit.BG_COLOR
	z_index = 60
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = GameData.theme
	_build_roster()
	var shell := UIKit.screen(self, 32, 26, false)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	shell.add_child(header)
	header.add_child(UIKit.label("개발자 모드", 42, UIKit.GOLD))
	var close := UIKit.button("닫기", _close, false, 55)
	close.custom_minimum_size.x = 104
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(close)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 10)
	shell.add_child(filters)
	_search = LineEdit.new()
	_search.placeholder_text = "캐릭터 이름 또는 ID"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.custom_minimum_size.y = 56
	_search.clear_button_enabled = true
	_search.name = "CharacterSearch"
	_search.text_changed.connect(func(_value: String): _refresh_roster())
	filters.add_child(_search)
	var categories := OptionButton.new()
	for title in ["전체", "정령사", "정령"]:
		categories.add_item(title)
	categories.custom_minimum_size.x = 132
	categories.item_selected.connect(func(index: int):
		_category = index
		_refresh_roster())
	filters.add_child(categories)

	_characters = ItemList.new()
	_characters.name = "CharacterList"
	_characters.custom_minimum_size.y = 202
	_characters.add_theme_constant_override("v_separation", 11)
	_characters.item_selected.connect(func(index: int): _select(str(_characters.get_item_metadata(index))))
	shell.add_child(_characters)

	var selected_row := HBoxContainer.new()
	selected_row.add_theme_constant_override("separation", 12)
	shell.add_child(selected_row)
	_selection = UIKit.label("", 28, UIKit.GOLD)
	_selection.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_selection.autowrap_mode = TextServer.AUTOWRAP_OFF
	selected_row.add_child(_selection)
	_level = SpinBox.new()
	_level.name = "PreviewLevel"
	_level.min_value = 1
	_level.max_value = 99
	_level.prefix = "Lv."
	_level.custom_minimum_size = Vector2(128, 48)
	_level.value_changed.connect(func(_value: float): _show_selection())
	selected_row.add_child(_level)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	shell.add_child(tab_row)
	var group := ButtonGroup.new()
	for i in TABS.size():
		var tab := UIKit.button(TABS[i], _set_tab.bind(i), false, 60)
		tab.toggle_mode = true
		tab.button_group = group
		tab.add_theme_color_override("font_pressed_color", UIKit.GOLD)
		tab.set_pressed_no_signal(i == _tab)
		_tabs.append(tab)
		tab_row.add_child(tab)
	_detail = UIKit.scroll_list(shell)
	_detail.name = "PreviewContent"
	_detail.add_theme_constant_override("separation", 12)
	_refresh_roster()


func _build_roster() -> void:
	for element in GameState.HEROES:
		var hero: Dictionary = GameState.HEROES[element]
		_roster["summoner_" + element] = {"name": hero["name"], "en": hero["en"], "element": element, "summoner": true}
	var species := GameData.dex_order().duplicate()
	for id in GameData.species:
		if not species.has(id):
			species.append(id)
	for id in species:
		_roster[id] = GameData.species[id]


func _refresh_roster() -> void:
	_characters.clear()
	var query := _search.text.strip_edges().to_lower()
	var match_index := -1
	for id in _roster:
		var data: Dictionary = _roster[id]
		var summoner := bool(data.get("summoner", false))
		if (_category == 1 and not summoner) or (_category == 2 and summoner):
			continue
		var element := GameData.element_name(data["element"])
		var title := "%s  ·  %s%s" % [data["name"], element, " 정령사" if summoner else ""]
		if not query.is_empty() and not (str(id) + " " + title + " " + str(data.get("en", ""))).to_lower().contains(query):
			continue
		var index := _characters.add_item(title)
		_characters.set_item_metadata(index, id)
		if id == _selected:
			match_index = index
	if _characters.item_count == 0:
		_select("")
		return
	_characters.select(maxi(0, match_index))
	_characters.ensure_current_is_visible()
	_select(str(_characters.get_item_metadata(maxi(0, match_index))))


func _select(id: String) -> void:
	if _selected != id:
		_action_index = 0
	_selected = id
	_show_selection()


func _show_selection() -> void:
	_level.editable = not _selected.is_empty()
	for tab in _tabs:
		tab.disabled = _selected.is_empty()
	if _selected.is_empty():
		_spirit = null
		_selection.text = "검색 결과 없음"
	else:
		var data: Dictionary = _roster[_selected]
		_spirit = _make_character(_selected, data, int(_level.value))
		_selection.text = _spirit.display_name()
	_show_tab()


func _make_character(id: String, data: Dictionary, test_level: int) -> Spirit:
	if data.get("summoner", false):
		return Summoner.create_summoner(data["name"], data["element"], test_level)
	# Preview the chosen form even above its evolution level.
	var spirit := Spirit.new()
	spirit.species_id = id
	spirit.level = test_level
	spirit.full_heal()
	return spirit


func _set_tab(index: int) -> void:
	_tab = index
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
	_show_tab()


func _show_tab() -> void:
	UIKit.clear(_detail)
	(_detail.get_parent() as ScrollContainer).scroll_vertical = 0
	if _spirit == null:
		return
	match _tab:
		0: _build_character()
		1: _build_skills()
		2: _build_walk()


func _build_character() -> void:
	var col := GameData.element_color(_spirit.element())
	var panel := _panel(col)
	_detail.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	panel.add_child(columns)
	var art := TextureRect.new()
	art.name = "CharacterPortrait"
	art.texture = GameData.portrait_for(_spirit)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = Control.TEXTURE_FILTER_LINEAR
	art.custom_minimum_size = Vector2(238, 250)
	columns.add_child(art)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_child(info)
	var data := _spirit.species()
	var subtitle := GameData.element_name(_spirit.element())
	if _spirit is Summoner:
		subtitle += " · " + str(GameState.HEROES[_spirit.element()]["weapon"])
	var element := UIKit.label(subtitle, 24, col.lightened(0.4))
	info.add_child(element)
	info.add_child(UIKit.label(_selected, 16, UIKit.MUTED))
	info.add_child(UIKit.label(str(data["desc"]), 19))
	info.add_child(UnitCard.vital_bar("HP", _spirit.hp, _spirit.max_hp(), UIKit.GOOD))
	info.add_child(UnitCard.vital_bar("MP", _spirit.mp, _spirit.max_mp(), Color(0.55, 0.74, 1.0)))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	_detail.add_child(stats)
	for key in Spirit.ATTRIBUTES + ["mov"]:
		stats.add_child(UnitCard.stat_box(Spirit.STAT_NAMES[key], _spirit.stat(key)))


func _build_skills() -> void:
	var actions := _preview_actions()
	_action_index = mini(_action_index, actions.size() - 1)
	var picker := OptionButton.new()
	picker.name = "SkillPicker"
	picker.custom_minimum_size.y = 61
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for action in actions:
		var title := _action_name(action)
		if action.has("learn_level"):
			title += "  ·  Lv.%d" % action["learn_level"]
		picker.add_item(title)
	picker.select(_action_index)
	_detail.add_child(picker)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	_detail.add_child(body)
	_show_skill(body, actions[_action_index])
	picker.item_selected.connect(func(index: int):
		_action_index = index
		_show_skill(body, actions[index]))


func _preview_actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = [{"type": "attack"}]
	if _spirit is Summoner:
		actions.append({"type": "dispel"})
		for id in GameData.summoner_skills:
			var skill: Dictionary = GameData.summoner_skills[id]
			if str(skill.get("element_req", "")) in ["", _spirit.element()]:
				actions.append({"type": "sskill", "skill_id": id, "learn_level": int(skill.get("learn_level", 1))})
	else:
		for entry in _spirit.species().get("skills", []):
			actions.append({"type": "skill", "skill_id": entry["id"], "learn_level": entry["level"]})
		var hidden := _spirit.hidden_skill()
		if hidden != "" and not actions.any(func(action): return action.get("skill_id") == hidden):
			actions.append({"type": "skill", "skill_id": hidden, "learn_level": _spirit.hidden_skill_level()})
	return actions


func _show_skill(body: VBoxContainer, action: Dictionary) -> void:
	UIKit.clear(body)
	var skill := _action_data(action)
	var support := _is_support(action, skill)
	var color := GameData.element_color(str(skill.get("element", _spirit.element())))
	var panel := _panel(color)
	body.add_child(panel)
	var info := "%s\nMP %d · %s" % [skill.get("desc", ""), int(skill.get("mp", 0)), SUPPORT_RESULTS.get(skill.get("type"), "")]
	if not support:
		info = UnitCard.attack_info(_spirit, action)["desc"]
	panel.add_child(UIKit.label(info, 22))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	body.add_child(controls)
	var dispel: bool = action["type"] == "dispel"
	controls.add_child(UIKit.button("재생" if support else ("성공 연출" if dispel else "명중 연출"),
		_play_skill.bind(action, true), false, 70))
	if not support:
		controls.add_child(UIKit.button("실패 연출" if dispel else "빗나감 연출", _play_skill.bind(action, false), false, 70))
	if GameData.spirit_preview_texture(_spirit, "hit") != null:
		controls.add_child(UIKit.button("피격 연출", _play_skill.bind({"type": "attack"}, true, true), false, 70))


func _action_name(action: Dictionary) -> String:
	match action["type"]:
		"attack": return "기본 공격"
		"dispel": return "디스펠"
	return str(_action_data(action)["name"])


func _action_data(action: Dictionary) -> Dictionary:
	match action["type"]:
		"skill": return GameData.skills[action["skill_id"]]
		"sskill": return GameData.summoner_skills[action["skill_id"]]
	return {}


func _is_support(action: Dictionary, skill: Dictionary) -> bool:
	return action["type"] == "sskill" and skill.get("type") != "attack"


func _play_skill(action: Dictionary, hit: bool, receiving: bool = false) -> void:
	if is_instance_valid(_duel):
		return
	var skill := _action_data(action)
	var title := _action_name(action)
	var test_spirit := _make_character("dewdrop", {}, _spirit.level)
	var caster := test_spirit if receiving else _spirit
	var target := _spirit if receiving else test_spirit
	var element := str(skill.get("element", caster.element()))
	var color := GameData.element_color(element)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.03, 0.05, 0.76)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var duel := DuelView.open(backdrop, caster, target, GameData.battle_tex("bg_grass"), color, Color.WHITE,
		"화면을 누르면 미리보기를 닫습니다.")
	_duel = duel
	duel.tree_exited.connect(func():
		_duel = null
		backdrop.queue_free())
	duel.set_header(caster.display_name(), target.display_name())
	if action["type"] == "dispel":
		await duel.attack(0, action, UIKit.GOLD, "", title)
		await duel.thread(0)
		if hit:
			await duel.seal(1)
		else:
			await duel.resist(1)
	else:
		var support := _is_support(action, skill)
		var mp := int(skill.get("mp", 0))
		if mp > 0:
			await duel.spend_mp(0, caster.mp, maxi(0, caster.mp - mp))
		await duel.attack(0, action, color, str(skill.get("fx", "")), title, hit)
		if support:
			var recipient := 1 if skill["type"] == "debuff" else 0
			await duel.show_text(recipient, SUPPORT_RESULTS[skill["type"]], color)
		elif hit:
			var power := int(skill.get("power", BattleLogic.BASIC_ATTACK_POWER))
			if caster is Summoner:
				var summoner := caster as Summoner
				power = summoner.attack_power() if action["type"] == "attack" else roundi(power * summoner.power_mult())
			var damage := mini(target.hp, BattleLogic.calc_damage(caster, target, power, element))
			await duel.show_hit(1, damage, target.hp - damage)
		else:
			await duel.show_miss(1)
	await duel.finish()


func _build_walk() -> void:
	var preview := WalkPreview.new()
	preview.name = "FieldWalkPreview"
	preview.setup(_spirit)
	var panel := _panel(GameData.element_color(_spirit.element()))
	panel.add_child(preview)
	_detail.add_child(panel)
	_detail.add_child(UIKit.label(preview.resource_label(), 19, UIKit.MUTED, true))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	_detail.add_child(controls)
	var toggle := Button.new()
	toggle.text = "대기로 전환"
	toggle.custom_minimum_size.y = 66
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.toggle_mode = true
	toggle.toggled.connect(func(idle: bool):
		preview.set_moving(not idle)
		toggle.text = "걷기 시작" if idle else "대기로 전환")
	controls.add_child(toggle)
	controls.add_child(UIKit.button("방향 전환", preview.reverse, false, 66))


func _panel(color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.13, 0.18)
	style.border_color = Color(color, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	for margin in ["content_margin_top", "content_margin_bottom", "content_margin_left", "content_margin_right"]:
		style.set(margin, 14.0)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _input(event: InputEvent) -> void:
	if is_instance_valid(_duel):
		return
	if event is InputEventScreenTouch:
		if event.pressed and _roster_touch == -1 and _characters.get_global_rect().has_point(event.position):
			_roster_touch = event.index
		elif not event.pressed and event.index == _roster_touch:
			_roster_touch = -1
	elif event is InputEventScreenDrag and event.index == _roster_touch:
		var scroll := _characters.get_v_scroll_bar()
		scroll.value -= event.relative.y
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not is_instance_valid(_duel):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if not is_instance_valid(_duel):
		queue_free()
