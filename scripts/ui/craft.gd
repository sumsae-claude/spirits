class_name CraftScreen
extends ColorRect
## 아이템 합성 창 (원작처럼): 왼쪽 위 = 재료 A + 재료 B = 결과, 아래 = 탭별 아이템 칸, 맨 아래 = 상세.
## 레시피는 비공개 — 결과 칸은 이미 알아낸 조합일 때만 보이고 나머지는 "?". 섞이지 않는 조합은 거절(재료 그대로).
## 재료 A를 올리면 '이미 성공해 본 조합'의 짝에만 ★ 표시. 레시피 표의 모르는 칸은 "[반지] + [결정] → ?" 힌트.
## '레시피 표': 만들 수 있는 결과물 전부, 모르는 건 "?" (원작 합성표처럼).

signal closed

var a := ""
var b := ""
var looking := ""          # 상세 칸에 보여 줄 아이템
var message := ""
var message_color := UIKit.GOOD
var _body: VBoxContainer
var _grid: ItemGrid


static func open(parent: Node) -> CraftScreen:
	var w := CraftScreen.new()
	parent.add_child(w)
	return w


func _ready() -> void:
	color = Color(0.02, 0.02, 0.05, 0.97)
	z_index = 50   # 뒤 화면이 다시 그려져도 위에
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = GameData.theme
	_body = UIKit.screen(self, 48, 28, false)
	_rebuild()


func _left(iid: String) -> int:
	var n := GameState.item_count(iid)
	if iid == a:
		n -= 1
	if iid == b:
		n -= 1
	return n


func _rebuild() -> void:
	UIKit.clear(_body)
	_body.add_child(UIKit.label("아이템 합성", 34, UIKit.GOLD, true))
	_body.add_child(UIKit.label("섞이지 않는 조합은 재료를 잃지 않아요. 설명과 레시피 표의 힌트를 참고하세요.", 16, UIKit.MUTED, true))
	# 재료 A + 재료 B = 결과
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	row.add_child(_slot(a, "재료 A", _clear_a))
	row.add_child(_big("+"))
	row.add_child(_slot(b, "재료 B", _clear_b))
	row.add_child(_big("="))
	var out := ""
	if a != "" and b != "" and GameState.recipe_known(a, b):
		out = str(GameData.recipes[GameState.find_recipe(a, b)]["out"])
	row.add_child(_slot(out, "?" if a != "" and b != "" else "결과", Callable(), true))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	_body.add_child(btns)
	var go := UIKit.button("⚗ 합성하기", _craft, a == "" or b == "", 60)
	go.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	btns.add_child(go)
	btns.add_child(UIKit.button("비우기", _clear_all, a == "" and b == "", 60))
	btns.add_child(UIKit.button("레시피 표 (%d/%d)" % [GameState.known_recipes.size(), GameData.recipes.size()], _open_book, false, 60))
	if message != "":
		_body.add_child(UIKit.label(message, 20, message_color, true))
	# 아이템 칸
	var counts := {}
	for o in GameState.inventory:
		counts[str(o)] = int(counts.get(str(o), 0)) + 1
	var entries := []
	var partners := GameState.known_partners(a) if a != "" and b == "" else []
	for iid in counts:
		var left := _left(iid)
		var en := {"id": iid, "count": left, "total": GameState.item_total(iid), "dim": left <= 0}
		if partners.has(iid):
			en["note"] = "★짝"
		entries.append(en)
	entries.sort_custom(func(x, y): return str(x["id"]) < str(y["id"]))
	_grid = ItemGrid.new()
	_grid.selected = looking
	_grid.setup(entries, "craft")
	_grid.picked.connect(_pick)
	_body.add_child(_grid)
	# 상세
	var det := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.07)
	st.border_color = UIKit.GOLD.darkened(0.5)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	det.add_theme_stylebox_override("panel", st)
	det.custom_minimum_size = Vector2(0, 110)
	_body.add_child(det)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	det.add_child(hb)
	if looking != "":
		hb.add_child(ItemPopup.icon_for(looking, 64.0))
	hb.add_child(UIKit.label(ItemGrid.detail_text(looking) if looking != "" else "아이템을 누르면 재료 칸에 들어가고, 여기에 자세한 설명이 나옵니다.", 17, Color(0.88, 0.9, 1.0)))
	_body.add_child(UIKit.button("닫기", _close, false, 60))


func _slot(iid: String, empty_text: String, cb: Callable, result: bool = false) -> Control:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(120, 104)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.13, 0.2) if not result else Color(0.16, 0.12, 0.22)
	st.border_color = UIKit.GOLD.darkened(0.2) if iid != "" else Color(0.3, 0.32, 0.42)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	for k in ["normal", "hover", "pressed", "disabled"]:
		btn.add_theme_stylebox_override(k, st)
	if cb.is_valid():
		btn.pressed.connect(cb)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	if iid != "":
		var ic := ItemPopup.icon_for(iid, 52.0)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(ic)
		var l := UIKit.label(GameData.item_name(iid), 14, Color.WHITE, true)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.clip_text = true
		vb.add_child(l)
	else:
		vb.add_child(UIKit.label(empty_text, 30 if empty_text == "?" else 16, UIKit.MUTED, true))
	return btn


func _big(t: String) -> Label:
	var l := UIKit.label(t, 34, UIKit.GOLD)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _pick(iid: String) -> void:
	looking = iid
	message = ""
	if _left(iid) > 0 and GameData.item_tab(iid) != "event":
		if a == "":
			a = iid
		elif b == "":
			b = iid
	_rebuild.call_deferred()


func _clear_a() -> void:
	a = b
	b = ""
	_rebuild.call_deferred()


func _clear_b() -> void:
	b = ""
	_rebuild.call_deferred()


func _clear_all() -> void:
	a = ""
	b = ""
	_rebuild.call_deferred()


func _craft() -> void:
	var res := GameState.craft(a, b)
	if res.has("error"):
		_say(str(res["error"]), UIKit.BAD)
		return
	if bool(res["ok"]):
		var out := str(res["out"])
		looking = out
		_say("성공! %s을(를) 만들었습니다.%s" % [GameData.item_name(out), "  ✦ 새 레시피!" if bool(res.get("new", false)) else ""], UIKit.GOOD)
		if _left(a) < 0 or _left(b) < 0 or GameState.item_count(a) < (2 if a == b else 1) or GameState.item_count(b) < 1:
			a = ""
			b = ""
	else:
		_say("%s와(과) %s은(는) 섞이지 않는다. (재료는 그대로)" % [GameData.item_name(a), GameData.item_name(b)], Color(1.0, 0.8, 0.5))
		b = ""


## 레시피 표: 결과물 전부 (모르는 건 ?), 아는 걸 누르면 재료를 채운다
func _open_book() -> void:
	var ov := ColorRect.new()
	ov.color = Color(0.02, 0.02, 0.05, 0.98)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ov)
	var vb := UIKit.screen(ov, 60, 40, false)
	vb.add_child(UIKit.label("레시피 표 — 알아낸 %d / %d" % [GameState.known_recipes.size(), GameData.recipes.size()], 28, UIKit.GOLD, true))
	vb.add_child(UIKit.label("[ ] = 아직 모르는 조합의 재료 종류 힌트. 아는 칸을 누르면 재료 칸에 넣습니다.", 17, UIKit.MUTED, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for ri in GameData.recipes.size():
		var r: Dictionary = GameData.recipes[ri]
		var known := GameState.known_recipes.has(ri)
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 58)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 15)
		btn.clip_text = true
		if known:
			btn.text = "%s + %s → %s" % [GameData.item_name(str(r["in"][0])), GameData.item_name(str(r["in"][1])), GameData.item_name(str(r["out"]))]
			btn.icon = GameData.item_icon(str(r["out"]))
			btn.expand_icon = false
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			btn.pressed.connect(func():
				a = str(r["in"][0])
				b = str(r["in"][1])
				looking = str(r["out"])
				ov.queue_free()
				_rebuild.call_deferred())
		else:
			var hint: Array = r.get("hint", ["?", "?"])
			btn.text = "[%s] + [%s] → ?" % [str(hint[0]), str(hint[1])]
			btn.disabled = true
		grid.add_child(btn)
	vb.add_child(UIKit.button("닫기", ov.queue_free, false, 60))


func _say(text: String, col: Color) -> void:
	message = text
	message_color = col
	_rebuild.call_deferred()


func _close() -> void:
	closed.emit()
	queue_free()
