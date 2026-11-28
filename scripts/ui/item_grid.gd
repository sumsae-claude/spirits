class_name ItemGrid
extends VBoxContainer
## 아이템 칸 목록 (합성창·상점·소지창 고르기 공통, 원작처럼):
## 위에 탭(무기·장비·약품·특수·이벤트), 아래에 칸(아이콘 + 이름 + 짧은 효과 + 개수/가격).
## setup(entries, context) — entries: [{"id", "count"(선택), "price"(선택), "dim"(선택), "note"(선택)}]
## 칸을 누르면 picked(id). 고른 탭은 GameState.flags["item_tab_<context>"]에 기억.

signal picked(iid)

var entries: Array = []
var context := "bag"
var selected := ""
var columns := 3
var _tabs: HBoxContainer
var _grid: GridContainer


func setup(p_entries: Array, p_context: String = "bag") -> void:
	entries = p_entries
	context = p_context
	if is_inside_tree():
		_rebuild()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	scroll.get_v_scroll_bar().custom_minimum_size = Vector2(14, 0)
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)
	_rebuild()


func tab() -> String:
	var t := str(GameState.flags.get("item_tab_" + context, ""))
	var has_t := false
	for o in entries:
		if GameData.item_tab(str(o["id"])) == t:
			has_t = true
			break
	if t == "" or (not has_t and not entries.is_empty()):   # 기억한 탭이 비어 있으면 물건이 있는 탭
		# 처음엔 물건이 있는 첫 탭
		for k in GameData.TABS:
			for o in entries:
				if GameData.item_tab(str(o["id"])) == k:
					return k
		return "weapon"
	return t


func refresh() -> void:
	_rebuild()


func _rebuild() -> void:
	if _grid == null:
		return
	UIKit.clear(_tabs)
	UIKit.clear(_grid)
	var counts := {}
	for o in entries:
		var t := GameData.item_tab(str(o["id"]))
		counts[t] = int(counts.get(t, 0)) + 1
	for k in GameData.TABS:
		var b := Button.new()
		b.text = "%s %d" % [GameData.TAB_NAMES[k], int(counts.get(k, 0))]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override("font_size", 17)
		var on: bool = k == tab()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.3, 0.24, 0.1, 0.95) if on else Color(0.08, 0.09, 0.13, 0.9)
		st.border_color = UIKit.GOLD if on else UIKit.GOLD.darkened(0.5)
		st.set_border_width_all(2)
		st.corner_radius_top_left = 10
		st.corner_radius_top_right = 10
		for sk in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(sk, st)
		b.add_theme_color_override("font_color", UIKit.GOLD if on else Color(0.8, 0.82, 0.9))
		b.pressed.connect(_set_tab.bind(k))
		_tabs.add_child(b)
	var any := false
	for o in entries:
		var e: Dictionary = o
		if GameData.item_tab(str(e["id"])) != tab():
			continue
		any = true
		_grid.add_child(_card(e))
	if not any:
		_grid.add_child(UIKit.label("이 탭에는 없습니다.", 19, UIKit.MUTED))


func _card(e: Dictionary) -> Button:
	var iid := str(e["id"])
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 74)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.disabled = bool(e.get("dim", false))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.12, 0.2) if iid != selected else Color(0.24, 0.2, 0.08)
	st.border_color = UIKit.GOLD if iid == selected else Color(0.25, 0.28, 0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	for sk in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(sk, st)
	b.pressed.connect(func(): picked.emit(iid))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -4
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon := ItemPopup.icon_for(iid, 44.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = Color(1, 1, 1, 0.45) if b.disabled else Color.WHITE
	var icon_box := Control.new()
	icon_box.custom_minimum_size = Vector2(56, 66)
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(2, 8)
	icon_box.add_child(icon)
	row.add_child(icon_box)
	# 아이콘 위 숫자: 오른쪽 위 = 전체 보유, 아래 = 남은 수(아직 아무도 안 든 것)
	if e.has("total"):
		var tot := _badge(str(int(e["total"])), Color(0.2, 0.22, 0.32), Color.WHITE)
		tot.position = Vector2(30, 0)
		icon_box.add_child(tot)
		var fr := _badge("남음 %d" % int(e.get("count", 0)), Color(0.25, 0.2, 0.06) if int(e.get("count", 0)) > 0 else Color(0.3, 0.1, 0.1), UIKit.GOLD if int(e.get("count", 0)) > 0 else Color(1.0, 0.6, 0.55))
		fr.position = Vector2(-2, 44)
		icon_box.add_child(fr)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)
	var nm := _lbl(GameData.item_name(iid), 15, Color.WHITE if not b.disabled else Color(0.6, 0.6, 0.65))
	vb.add_child(nm)
	vb.add_child(_lbl(GameData.item_short(iid), 14, Color(1.0, 0.85, 0.55)))
	var tail := ""
	if e.has("price"):
		tail = "%dG" % int(e["price"])
	elif e.has("count") and not e.has("total"):
		tail = "×%d" % int(e["count"])
	if e.has("note"):
		tail = str(e["note"]) + ("  " + tail if tail != "" else "")
	if tail != "":
		vb.add_child(_lbl(tail, 13, UIKit.MUTED))
	return b


func _badge(t: String, bg: Color, fg: Color) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(bg, 0.95)
	st.border_color = Color(fg, 0.6)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 4
	st.content_margin_right = 4
	p.add_theme_stylebox_override("panel", st)
	var l := _lbl(t, 12, fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = false
	p.add_child(l)
	# 컨테이너 밖이라 크기를 직접 정한다 (글자 수에 맞춰)
	p.size = Vector2(10.0 + 8.0 * t.length() + (6.0 if t.length() > 2 else 0.0), 18.0)
	return p


func _lbl(t: String, size: int, col: Color) -> Label:
	var l := UIKit.label(t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _set_tab(k: String) -> void:
	GameState.flags["item_tab_" + context] = k
	_rebuild.call_deferred()


## 아래 상세 칸에 쓰는 자세한 설명 (원작 상세 칸처럼): 종류·속성·사거리·범위·효과·가격, 장비 수치 전부
static func detail_text(iid: String) -> String:
	if not GameData.items.has(iid):
		return ""
	var e: Dictionary = GameData.items[iid]
	var lines := PackedStringArray()
	var el := str(e.get("element", ""))
	lines.append("%s  [%s]%s  · 가격 %dG" % [e["name"], GameData.TAB_NAMES.get(str(e.get("tab", "")), ""),
		("  속성 " + GameData.element_name(el)) if el != "" else "", int(e.get("price", 0))])
	match str(e.get("kind", "")):
		"tool":
			var r: Array = e.get("range", [0, 1])
			lines.append("사거리 %d~%d칸 · 범위 %d칸 · 효과 %s" % [int(r[0]), int(r[1]), int(e.get("area", 0)), GameData.item_short(iid)])
		"equip":
			var b := GameData.bonus_text(e.get("bonus", {}))
			if e.has("special"):
				b += (" · " if b != "" else "") + GameData.special_name(str(e["special"]))
			lines.append("장착: " + (b if b != "" else "능력치 없음 (합성 재료)"))
		_:
			lines.append("합성 재료" if str(e.get("tab", "")) != "event" else "이야기 아이템 (팔 수 없음)")
	lines.append(str(e.get("desc", "")))
	return "\n".join(lines)
