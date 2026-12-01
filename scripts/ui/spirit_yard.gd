class_name SpiritYard
extends VBoxContainer
## 정령 보관소 '마당' (원작처럼): 돌바닥 위에 계약 정령 도트가 모여 서 있다.
## 위에 속성 탭(전체·불·바람·풀·물). 진화할 수 있는 정령 머리 위엔 "OK!", 선봉은 ★.
## 정령을 누르면 picked(spirit). 고른 탭은 GameState.flags["list_filter_hub"]를 SpiritList와 같이 쓴다.

signal picked(spirit)

const ELEMENTS := ["all", "fire", "wind", "grass", "water"]
const COLS := 4
const CELL := Vector2(150, 150)

var spirits: Array = []
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _floor: Control
var _units: Array = []    # [{"spr": TextureRect, "base": Vector2, "phase": float}]
var _t := 0.0


func setup(p_spirits: Array) -> void:
	spirits = p_spirits
	if is_inside_tree():
		_rebuild()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 14
	add_child(_scroll)
	_floor = Control.new()
	_floor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_floor.draw.connect(_draw_floor)
	_floor.resized.connect(_floor.queue_redraw)
	_scroll.add_child(_floor)
	_rebuild()


func filter() -> String:
	return str(GameState.flags.get("list_filter_hub", "all"))


func _rebuild() -> void:
	if _floor == null:
		return
	UIKit.clear(_tabs)
	for c in _floor.get_children():
		c.queue_free()
	_units = []
	var counts := {"all": spirits.size()}
	for o in spirits:
		var el := (o as Spirit).element()
		counts[el] = int(counts.get(el, 0)) + 1
	for key in ELEMENTS:
		var label := "전체" if key == "all" else GameData.element_name(key)
		var b := UIKit.button("%s %d" % [label, int(counts.get(key, 0))], _set_filter.bind(key), false, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", UIKit.GOLD if key == filter() else (GameData.element_color(key).lightened(0.35) if key != "all" else Color.WHITE))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(b)
	var shown := []
	for o in spirits:
		if filter() == "all" or (o as Spirit).element() == filter():
			shown.append(o)
	# 진화 가능 → 선봉 먼저 보이게 정렬하지 않고 계약 순서 그대로 (마당 느낌)
	var rows := maxi(1, ceili(float(shown.size()) / COLS))
	_floor.custom_minimum_size = Vector2(0, rows * CELL.y + 30.0)
	for i in shown.size():
		var s: Spirit = shown[i]
		var col := i % COLS
		var row := i / COLS
		# 엇갈려 서게 (줄마다 반 칸 밀기)
		var base := Vector2(20.0 + col * CELL.x + (CELL.x * 0.5 if row % 2 == 1 else 0.0) * 0.5, 30.0 + row * CELL.y)
		var spr := TextureRect.new()
		spr.texture = GameData.summoner_walk(s.element()) if s is Summoner else GameData.sprite_for(s)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if s is Summoner else CanvasItem.TEXTURE_FILTER_NEAREST
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.size = Vector2(96, 96)
		spr.position = base
		spr.flip_h = (i * 7) % 3 == 0
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_floor.add_child(spr)
		_units.append({"spr": spr, "base": base, "phase": float(i) * 0.9})
		var name_l := UIKit.label("%s%s Lv%d" % ["♥" if s.affinity >= Spirit.HEART_AFFINITY else "", s.display_name(), s.level], 15, GameData.element_color(s.element()).lightened(0.45), true)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_l.size = Vector2(130, 20)
		name_l.position = base + Vector2(-17, 96)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_floor.add_child(name_l)
		var vanguard: bool = not GameState.party.is_empty() and GameState.party[0] == s
		if s.can_evolve() or vanguard:
			var mark := UIKit.label(("OK!" if s.can_evolve() else "") + (" ★" if vanguard else ""), 26 if s.can_evolve() else 22,
				Color(1.0, 0.95, 0.75) if s.can_evolve() else UIKit.GOLD, true)
			mark.autowrap_mode = TextServer.AUTOWRAP_OFF
			mark.add_theme_constant_override("outline_size", 6)
			mark.add_theme_color_override("font_outline_color", Color(0.35, 0.15, 0.05))
			mark.size = Vector2(130, 30)
			mark.position = base + Vector2(-17, -26)
			mark.rotation = -0.12 if s.can_evolve() else 0.0
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_floor.add_child(mark)
		# 누르는 자리 (끌면 스크롤, 짧게 누르면 선택)
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.mouse_filter = Control.MOUSE_FILTER_PASS
		hit.position = base + Vector2(-10, -10)
		hit.size = Vector2(116, 130)
		hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		hit.pressed.connect(func(): picked.emit(s))
		_floor.add_child(hit)
	if shown.is_empty():
		var l := UIKit.label("이 속성의 정령이 없습니다.", 20, UIKit.MUTED, true)
		l.position = Vector2(0, 40)
		l.size = Vector2(640, 30)
		_floor.add_child(l)
	_floor.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for u in _units:
		var spr: TextureRect = u["spr"]
		if is_instance_valid(spr):
			spr.position = u["base"] + Vector2(0, -absf(sin(_t * 2.2 + float(u["phase"]))) * 4.0)


## 돌바닥: 비스듬한 벽돌 무늬 + 정령마다 옅은 그림자
func _draw_floor() -> void:
	var sz := _floor.size
	_floor.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.36, 0.34, 0.31))
	var c1 := Color(0.42, 0.4, 0.36)
	var c2 := Color(0.3, 0.28, 0.26)
	var step := 26.0
	var y := -sz.x
	while y < sz.y + sz.x:
		_floor.draw_line(Vector2(0, y), Vector2(sz.x, y + sz.x * 0.5), c1, 1.5)
		_floor.draw_line(Vector2(0, y + step * 0.5), Vector2(sz.x, y + step * 0.5 - sz.x * 0.5), c2, 1.0)
		y += step
	for u in _units:
		var b: Vector2 = u["base"]
		_floor.draw_set_transform(b + Vector2(48, 92), 0.0, Vector2(1.0, 0.35))
		_floor.draw_circle(Vector2.ZERO, 36.0, Color(0, 0, 0, 0.3))
		_floor.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _set_filter(key: String) -> void:
	GameState.flags["list_filter_hub"] = key
	_rebuild.call_deferred()
