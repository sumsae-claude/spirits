class_name AttackCard
extends RefCounted
## 공격 칸 그리기 (사용자 확정 디자인): 아이콘 틀 + 이름 + 큰 명중% / 아래에 사거리(파랑)·피해·MP(마나 플라스크).
## card() = 유닛정보 카드형, row() = 공격 탭·공격 선택 창의 한 줄형.
## info: {"icon": Texture2D, "name", "hit": int, "rng": "2~3", "dmg": "40", "mp": int, "col": Color, "note": 선택}


static func _bg(col: Color, selected: bool, dim: bool) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(col.darkened(0.72), 0.97) if not dim else Color(0.1, 0.1, 0.13, 0.9)
	st.border_color = UIKit.GOLD if selected else (Color(col, 0.6) if not dim else Color(0.3, 0.3, 0.36))
	st.set_border_width_all(3 if selected else 2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 7
	st.content_margin_bottom = 7
	st.shadow_color = Color(UIKit.GOLD, 0.35) if selected else Color(0, 0, 0, 0.3)
	st.shadow_size = 6 if selected else 3
	return st


static func _icon_frame(tex: Texture2D, col: Color, size: float) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.035, 0.06)
	st.border_color = Color(col, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", st)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.custom_minimum_size = Vector2(size - 10.0, size - 10.0)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tr)
	return p


static func _lbl(t: String, size: int, col: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_constant_override("outline_size", 1)
		l.add_theme_color_override("font_outline_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _mini_icon(name: String, size: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = GameData.ui_tex(name)
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


const RANGE_COL := Color(0.49, 0.75, 1.0)
const DMG_COL := Color(1.0, 0.86, 0.6)
const MP_COL := Color(0.66, 0.76, 1.0)


const CARD_H := 104.0
const UP_COL := Color(0.45, 1.0, 0.55)
const DOWN_COL := Color(1.0, 0.45, 0.4)


## 카드형 (유닛정보) — 위: 기술 이름 · 사정거리 / 원작처럼 [아이콘] 옆에 명중% / 피해 / 소모 MP를 큼직하게.
## info에 "d_hit"/"d_dmg"(장비 미리보기 증감)가 있으면 그 숫자를 초록(▲)/빨강(▼)으로.
static func card(info: Dictionary, selected: bool, dim: bool, cb: Callable) -> Button:
	var col: Color = info["col"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, CARD_H)
	b.clip_contents = true
	var st := _bg(col, selected, dim)
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if cb.is_valid():
		b.pressed.connect(cb)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 6
	vb.offset_right = -6
	vb.offset_top = 4
	vb.offset_bottom = -4
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	# 위 줄: 기술 이름 + 사정거리(파랑)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var nm := _lbl(str(info["name"]), 15, Color(0.97, 0.92, 0.82), true)
	nm.clip_text = true
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var rg := _lbl(str(info["rng"]) + "칸", 15, RANGE_COL, true)
	rg.size_flags_horizontal = Control.SIZE_SHRINK_END
	top.add_child(rg)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hb)
	var fr := _icon_frame(info["icon"], col, 50.0)
	fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(fr)
	var nums := VBoxContainer.new()
	nums.add_theme_constant_override("separation", -3)
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(nums)
	# 1줄: 명중% + 사정거리(파랑)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 0)
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nums.add_child(r1)
	var dh := int(info.get("d_hit", 0))
	r1.add_child(_lbl(str(info["hit"]), 22, UP_COL if dh > 0 else (DOWN_COL if dh < 0 else Color.WHITE), true))
	var pc := _lbl("%", 13, Color.WHITE, true)
	pc.size_flags_vertical = Control.SIZE_SHRINK_END
	r1.add_child(pc)

	# 2줄: 피해
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 2)
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nums.add_child(r2)
	var dd := int(info.get("d_dmg", 0))
	r2.add_child(_lbl(str(info["dmg"]), 22, UP_COL if dd > 0 else (DOWN_COL if dd < 0 else DMG_COL), true))
	var pt := _lbl("피해" if str(info["dmg"]) != "GET" else "", 11, Color(0.7, 0.66, 0.56))
	pt.size_flags_vertical = Control.SIZE_SHRINK_END
	r2.add_child(pt)
	# 3줄: 소모 MP
	nums.add_child(_lbl("%d MP" % int(info["mp"]), 15, MP_COL, true))
	if dim:
		b.modulate = Color(1, 1, 1, 0.55)
	return b


## 한 줄형 (공격 탭 메뉴·공격 선택 창)
static func row(info: Dictionary, selected: bool, dim: bool, cb: Callable, min_w: float = 0.0) -> Button:
	var col: Color = info["col"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = dim
	b.custom_minimum_size = Vector2(min_w, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := _bg(col, selected, dim)
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if cb.is_valid():
		b.pressed.connect(cb)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 7
	hb.offset_right = -6
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var fr := _icon_frame(info["icon"], col, 44.0)
	fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(fr)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	# 위 줄: 이름 (+ 사유) · 오른쪽 위에 사정거리
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)
	var title := str(info["name"]) + ((" · " + str(info["note"])) if str(info.get("note", "")) != "" else "")
	var tl := _lbl(title, 15, Color(0.97, 0.92, 0.82), true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	top.add_child(tl)
	top.add_child(_lbl(str(info["rng"]) + "칸", 14, RANGE_COL, true))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(chips)
	# 공격: 아이콘 피해(명중%) — 예: 🗡 14 (87%)
	chips.add_child(_chip("icon_dmg", "%s (%d%%)" % [str(info["dmg"]), int(info["hit"])], DMG_COL))
	chips.add_child(_chip("icon_mp", str(info["mp"]), MP_COL))
	if dim:
		b.modulate = Color(1, 1, 1, 0.5)
	return b


static func _chip(icon: String, t: String, col: Color, light: bool = false) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.12) if light else Color(0, 0, 0, 0.45)
	st.set_corner_radius_all(9)
	st.content_margin_left = 6
	st.content_margin_right = 7
	p.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		var ic := _mini_icon(icon, 13.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	h.add_child(_lbl(t, 13, col, true))
	return p


## 아직 못 익힌 공격 칸: 물음표 카드 (이름·레벨은 숨김 — 익히면 열림)
static func mystery(height: float = CARD_H) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, height)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _bg(Color(0.4, 0.42, 0.52), false, true)
	st.border_color = Color(0.36, 0.38, 0.48)
	st.draw_center = true
	p.add_theme_stylebox_override("panel", st)
	var q := _lbl("?", int(height * 0.36), Color(0.55, 0.58, 0.7), true)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(q)
	return p


## 장비 칸 (공격 카드와 같은 틀): 아이콘 + 이름 + 효과 요약. 빈 칸이면 iid = ""
static func item_card(iid: String, selected: bool, cb: Callable, height: float = 96.0) -> Button:
	var kind := GameData.item_kind(iid) if iid != "" else ""
	var col := Color(0.62, 0.5, 0.95) if kind == "tool" else (UIKit.GOLD.darkened(0.15) if iid != "" else Color(0.35, 0.37, 0.45))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, height)
	b.clip_contents = true
	var st := _bg(col, selected, iid == "")
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if cb.is_valid():
		b.pressed.connect(cb)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 7
	hb.offset_right = -6
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	if iid == "":
		var e := _lbl("빈 칸", 15, Color(0.55, 0.58, 0.68), true)
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(e)
		return b
	var fr := _icon_frame(GameData.item_icon(iid), col, 44.0)
	fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(fr)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var nm := _lbl(GameData.item_name(iid), 13, Color(0.97, 0.92, 0.82), true)
	nm.clip_text = true
	vb.add_child(nm)
	var eff := _lbl(GameData.item_short(iid), 16, DMG_COL if kind != "tool" else Color(0.85, 0.78, 1.0), true)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(eff)
	return b
