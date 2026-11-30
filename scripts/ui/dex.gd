class_name DexScreen
extends ColorRect
## 정령 도감: 속성 탭별로 88종 칸. 계약한 정령 = 그림·이름, 만나기만 한 정령 = 그림(어둡게)·이름, 모르는 정령 = 검은 실루엣 "???".
## 칸을 누르면 아래에 설명(속성·진화·능력치 모양·기술).

signal closed

var tab := "fire"
var picked := ""
var _body: VBoxContainer


static func open(parent: Node) -> DexScreen:
	var w := DexScreen.new()
	parent.add_child(w)
	return w


func _ready() -> void:
	color = Color(0.03, 0.035, 0.06, 0.97)
	z_index = 50
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = GameData.theme
	_body = UIKit.screen(self, 48, 28, false)
	_rebuild()


func _rebuild() -> void:
	UIKit.clear(_body)
	var all := GameData.dex_order()
	var seen := 0
	var caught := 0
	for sid in all:
		if GameState.dex_seen.has(sid):
			seen += 1
		if GameState.dex_caught.has(sid):
			caught += 1
	_body.add_child(UIKit.label("정령 도감", 34, UIKit.GOLD, true))
	_body.add_child(UIKit.label("계약 %d · 만남 %d · 전체 %d" % [caught, seen, all.size()], 19, UIKit.MUTED, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_body.add_child(tabs)
	for el in ["fire", "water", "grass", "wind"]:
		var n := 0
		var c := 0
		for sid in all:
			if str(GameData.species[sid]["element"]) == el:
				n += 1
				if GameState.dex_caught.has(sid):
					c += 1
		var b := UIKit.button("%s %d/%d" % [GameData.element_name(el), c, n], _set_tab.bind(el), false, 50)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", UIKit.GOLD if el == tab else GameData.element_color(el).lightened(0.35))
		tabs.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	var no := 0
	for sid in all:
		no += 1
		if str(GameData.species[sid]["element"]) != tab:
			continue
		grid.add_child(_cell(sid, no))
	# 상세
	var det := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.07, 0.11)
	st.border_color = UIKit.GOLD.darkened(0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	det.add_theme_stylebox_override("panel", st)
	det.custom_minimum_size = Vector2(0, 150)
	_body.add_child(det)
	det.add_child(UIKit.label(_detail(picked) if picked != "" else "칸을 누르면 설명이 나옵니다. 아직 만나지 못한 정령은 ???", 18, Color(0.88, 0.9, 1.0)))
	_body.add_child(UIKit.button("닫기", _close, false, 60))


func _cell(sid: String, no: int) -> Button:
	var e: Dictionary = GameData.species[sid]
	var seen := GameState.dex_seen.has(sid)
	var caught := GameState.dex_caught.has(sid)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 132)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var stl := StyleBoxFlat.new()
	stl.bg_color = Color(0.1, 0.11, 0.17) if sid != picked else Color(0.22, 0.18, 0.08)
	stl.border_color = (UIKit.GOLD if bool(e.get("rare", false)) else GameData.element_color(str(e["element"])).darkened(0.2)) if seen else Color(0.25, 0.26, 0.32)
	stl.set_border_width_all(3 if sid == picked else 2)
	stl.set_corner_radius_all(10)
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, stl)
	b.pressed.connect(_pick.bind(sid))
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var noL := UIKit.label("No.%03d%s" % [no, " ★" if bool(e.get("rare", false)) and seen else ""], 12, UIKit.MUTED, true)
	noL.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(noL)
	var tex := TextureRect.new()
	var probe := Spirit.new()
	probe.species_id = sid
	tex.texture = GameData.portrait_for(probe)
	tex.custom_minimum_size = Vector2(76, 76)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not seen:
		tex.modulate = Color(0, 0, 0, 0.85)      # 실루엣
	elif not caught:
		tex.modulate = Color(0.55, 0.55, 0.6)    # 만나기만 함
	vb.add_child(tex)
	var nm := UIKit.label(str(e["name"]) if seen else "???", 15, Color.WHITE if caught else UIKit.MUTED, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.clip_text = true
	vb.add_child(nm)
	return b


func _detail(sid: String) -> String:
	var e: Dictionary = GameData.species[sid]
	if not GameState.dex_seen.has(sid):
		return "??? — 아직 만나지 못한 정령입니다. %s 속성 어딘가에 있을지도…" % GameData.element_name(str(e["element"]))
	var lines := PackedStringArray()
	var stage := GameData.stage_of(sid)
	var kind := "희귀 · 진화 없음" if bool(e.get("rare", false)) else ("진화 없음" if str(e.get("evolves_to", "")) == "" and stage == 0 else "%d단계" % (stage + 1))
	lines.append("%s  [%s · %s · 코스트 %d]" % [e["name"], GameData.element_name(str(e["element"])), kind, int(e.get("cost", 1))])
	lines.append(str(e.get("desc", "")))
	if str(e.get("evolves_to", "")) != "":
		var nxt := str(e["evolves_to"])
		lines.append("Lv.%d에 %s(으)로 진화" % [int(e["evolve_level"]), str(GameData.species[nxt]["name"]) if GameState.dex_seen.has(nxt) else "???"])
	if GameState.dex_caught.has(sid):
		var specimen := Spirit.create(sid, 1)
		var stats := PackedStringArray()
		for key in Spirit.STAT_KEYS:
			stats.append("%s %d" % [Spirit.STAT_NAMES[key], specimen.stat(key)])
		lines.append("Lv.1 기본 능력치: " + " · ".join(stats))
		var sk := PackedStringArray()
		for o in e.get("skills", []):
			sk.append("%s(Lv.%d)" % [GameData.skills[str(o["id"])]["name"], int(o["level"])])
		if not sk.is_empty():
			lines.append("기술: " + ", ".join(sk))
	else:
		lines.append("계약하면 능력치와 기술을 볼 수 있습니다.")
	return "\n".join(lines)


func _set_tab(el: String) -> void:
	tab = el
	picked = ""
	_rebuild.call_deferred()


func _pick(sid: String) -> void:
	picked = sid
	_rebuild.call_deferred()


func _close() -> void:
	closed.emit()
	queue_free()
