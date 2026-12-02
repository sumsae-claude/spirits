extends Control
## 타이틀 화면과 정령사 만들기.

var _message := ""
var _name_edit: LineEdit = null
var _title_label: Label = null


func _ready() -> void:
	theme = GameData.theme
	_show_title()


func _show_title() -> void:
	UIKit.clear(self)
	add_child(TitleBG.new())
	# 제목 (위)
	var title_box := VBoxContainer.new()
	title_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_top = 90
	title_box.add_theme_constant_override("separation", 6)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	var sub_top := UIKit.label("― 정령과 맺는 약속 ―", 24, Color(0.85, 0.8, 1.0), true)
	title_box.add_child(sub_top)
	var title := UIKit.label("정령계약자", 76, UIKit.GOLD, true)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.05))
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title_box.add_child(title)
	_title_label = title
	var sub := UIKit.label("디스펠로 계약하고, 소환해서 싸우는 헥스 전략 RPG", 22, Color(0.8, 0.82, 0.9), true)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title_box.add_child(sub)
	# 버튼 (아래)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.05, 0.1, 0.72)
	st.border_color = UIKit.GOLD.darkened(0.35)
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 18
	st.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", st)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -300
	panel.offset_right = 300
	panel.offset_bottom = -50
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	if _message != "":
		vb.add_child(UIKit.label(_message, 22, Color(1, 0.6, 0.5), true))
	var first := UIKit.button("새 게임", _on_new_game)
	first.add_theme_color_override("font_color", UIKit.GOLD)
	vb.add_child(first)
	vb.add_child(UIKit.button("이어하기 (최근 저장)", _on_continue, not GameState.has_save()))
	vb.add_child(UIKit.button("불러오기", _on_load, not GameState.has_save()))
	vb.add_child(UIKit.button("개발자 모드", DeveloperScreen.open.bind(self), false, 54))
	vb.add_child(UIKit.label("체험판 v0.9 (1~2장)", 18, UIKit.MUTED, true))
	# 제목이 살짝 떠오르며 나타남
	title_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(title_box, "modulate:a", 1.0, 0.8)
	panel.modulate.a = 0.0
	tw.parallel().tween_property(panel, "modulate:a", 1.0, 0.8).set_delay(0.3)


func _process(_d: float) -> void:
	# 제목이 천천히 숨 쉬듯 빛남
	if is_instance_valid(_title_label):
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 600.0)
		_title_label.add_theme_color_override("font_color", UIKit.GOLD.lerp(Color(1.0, 0.97, 0.8), k * 0.5))


func _on_new_game() -> void:
	_pick = ""
	_show_starters.call_deferred()


func _on_load() -> void:
	SaveSlots.open(self, "load")


func _on_continue() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://scenes/world_map.tscn")
	else:
		_message = "저장 데이터를 불러오지 못했습니다."
		_show_title.call_deferred()


## 새 게임: 정령사 네 명 중 하나를 고른다 (초상화·이름·무기·첫 정령). 이름은 바꿀 수 있다.
var _pick := ""


func _show_starters() -> void:
	UIKit.clear(self)
	_title_label = null
	var bg := TitleBG.new()
	bg.show_spirits = false
	bg.modulate = Color(0.75, 0.75, 0.75)
	add_child(bg)
	var vb := UIKit.screen(self, 60, 40, false)
	vb.add_child(UIKit.label("정령사 선택", 40, UIKit.GOLD, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)
	for el in ["fire", "water", "grass", "wind"]:
		grid.add_child(_hero_card(el))
	if _pick == "":
		vb.add_child(UIKit.label("함께 여행할 정령사를 고르세요", 24, UIKit.MUTED, true))
	else:
		var hero: Dictionary = GameState.HEROES[_pick]
		var sp: Dictionary = GameData.species[GameState.STARTERS[_pick]]
		var prof: Dictionary = (GameData.summoner_data.get("profiles", {}) as Dictionary).get(_pick, {})
		vb.add_child(UIKit.label("%s · %s" % [str(hero["desc"]), str(prof.get("desc", ""))], 20, Color(0.9, 0.88, 0.75)))
		vb.add_child(UIKit.label("첫 정령: %s — %s" % [sp["name"], sp["desc"]], 20, UIKit.MUTED))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UIKit.label("이름", 24))
		_name_edit = LineEdit.new()
		_name_edit.text = str(hero["name"])
		_name_edit.max_length = 8
		_name_edit.custom_minimum_size = Vector2(0, 64)
		_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_name_edit)
		vb.add_child(row)
		vb.add_child(UIKit.button("%s와 모험 시작" % str(hero["name"]), func(): _choose(_pick), false, 76))
	vb.add_child(UIKit.button("뒤로", _on_back, false, 60))


## 정령사 카드: 초상화 + 이름(영어 이름) + 속성·무기. 누르면 고름 (고른 카드는 금테)
func _hero_card(el: String) -> Control:
	var hero: Dictionary = GameState.HEROES[el]
	var col := GameData.element_color(el)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 330)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = col.darkened(0.72)
	st.border_color = UIKit.GOLD if _pick == el else col.darkened(0.2)
	st.set_border_width_all(5 if _pick == el else 2)
	st.set_corner_radius_all(14)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, st)
	b.pressed.connect(func():
		_pick = el
		_show_starters.call_deferred())
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	b.add_child(vb)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/portraits/summoner_%s.png" % el)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.custom_minimum_size = Vector2(0, 240)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _pick != "" and _pick != el:
		pic.modulate = Color(0.6, 0.6, 0.6)
	vb.add_child(pic)
	vb.add_child(UIKit.label("%s  %s" % [str(hero["name"]), str(hero["en"])], 26, col.lightened(0.45), true))
	vb.add_child(UIKit.label("%s · %s" % [GameData.element_name(el), str(hero["weapon"])], 19, UIKit.MUTED, true))
	return b


func _on_back() -> void:
	_show_title.call_deferred()


func _choose(element: String) -> void:
	GameState.new_game(_name_edit.text if _name_edit != null else "", element)
	get_tree().change_scene_to_file("res://scenes/world_map.tscn")
