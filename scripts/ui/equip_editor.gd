class_name EquipEditor
extends VBoxContainer
## 소지창 편집 (거점 상세·전투 소환 창 공통): 3칸에 장비·도구 아무거나.
## 칸을 누르면 바로 아래 [장비 해제] + 가방의 장비·도구 칸 목록. 아이템을 누르면 바로 끼우지 않고
## '미리보기'(능력치 지금 → 장착 후, 공격 기술의 피해·명중 변화)를 보여 주고 [장착하기]로 확정.
## 같은 장비 여러 개 가능 (능력치는 쌓임, 특수 효과는 전투마다 한 번). 재료는 가방에만.

signal changed
signal preview_changed(items: Array)   # 미리보기 중인 소지품 배열 (미리보기 없으면 빈 배열)

var spirit: Spirit = null
var picking := -1
var preview := ""        # 미리보기 중인 아이템
var compact := false     # 전투 소환 창: 글자 작게
var show_diff_text := true   # false면 미리보기 창에 능력치 변화 글자를 안 씀 (화면의 숫자가 대신 바뀜)


func set_spirit(s: Spirit) -> void:
	if s != spirit:
		picking = -1
		preview = ""
	spirit = s
	_rebuild()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_rebuild()


func _rebuild() -> void:
	UIKit.clear(self)
	if spirit == null:
		return
	var fs := 18 if compact else 22
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for i in GameData.HOLD_SLOTS:
		var iid := str(spirit.items[i])
		row.add_child(AttackCard.item_card(iid, picking == i, _toggle.bind(i), 80.0 if compact else 96.0))
	if picking >= 0:
		_build_picker(picking, fs)
		_scroll_into_view.call_deferred()


## 칸을 열면 화면 아래에 숨지 않게 스크롤해서 보여 준다
func _scroll_into_view() -> void:
	var n: Node = get_parent()
	while n != null and not (n is ScrollContainer):
		n = n.get_parent()
	if n != null and is_inside_tree():
		await get_tree().process_frame
		var sc := n as ScrollContainer
		var target := self as Control
		if get_child_count() > 1:
			target = get_child(1) as Control
		sc.ensure_control_visible(target)
		# 미리보기·해제 버튼이 위에 오게 조금 더 내림
		var top := target.get_global_rect().position.y - sc.get_global_rect().position.y
		sc.scroll_vertical += int(maxf(0.0, top - 140.0))


func _build_picker(idx: int, fs: int) -> void:
	var current := str(spirit.items[idx])
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	if current != "":
		# 장비 해제: 칸 바로 아래 넓은 버튼 (사용자 요청 — 오른쪽 위 작은 '가방에 넣기'는 알기 어려움)
		var ub := UIKit.button("✕ %s 장비 해제" % GameData.item_name(current), _unequip.bind(idx), false, 52 if compact else 60)
		ub.focus_mode = Control.FOCUS_NONE
		ub.add_theme_font_size_override("font_size", fs)
		ub.add_theme_color_override("font_color", Color(1.0, 0.7, 0.6))
		box.add_child(ub)
	if preview != "":
		box.add_child(_preview_box(idx, preview, fs))
	var counts := {}
	for item in GameState.inventory:
		var iid := str(item)
		if GameData.holdable(iid):
			counts[iid] = int(counts.get(iid, 0)) + 1
	var entries := []
	for iid in counts:
		var note := _diff_text(current, iid) if GameData.item_kind(iid) == "equip" else ""
		entries.append({"id": iid, "count": int(counts[iid]), "total": GameState.item_total(iid), "note": note if note != "능력치 변화 없음" else ""})
	entries.sort_custom(func(x, y): return str(x["id"]) < str(y["id"]))
	if entries.is_empty():
		box.add_child(UIKit.label("가방에 장비·도구가 없습니다.", fs - 2, UIKit.MUTED))
		return
	box.add_child(UIKit.label("끼울 것을 누르면 위에 미리보기가 나옵니다.", fs - 5, UIKit.MUTED))
	var grid := ItemGrid.new()
	grid.columns = 2 if compact else 3
	grid.selected = preview
	grid.custom_minimum_size = Vector2(0, 260 if compact else 320)
	grid.setup(entries, "equip_pick")
	grid.picked.connect(_pick_preview)
	box.add_child(grid)


## 미리보기: 바뀌는 능력치 + 공격 기술의 피해(기준치)·명중 변화 + [장착하기]
func _preview_box(idx: int, iid: String, fs: int) -> Control:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.11, 0.06)
	st.border_color = UIKit.GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(ItemPopup.icon_for(iid, 40.0))
	head.add_child(UIKit.label("미리보기: %s — %s" % [GameData.item_name(iid), GameData.item_short(iid)], fs - 2, UIKit.GOLD))
	if not show_diff_text:
		vb.add_child(UIKit.label(str(GameData.items[iid].get("desc", "")), fs - 5, UIKit.MUTED))
		_preview_buttons(vb, iid)
		return panel
	var before := _snapshot()
	var old := str(spirit.items[idx])
	spirit.items[idx] = iid
	var after := _snapshot()
	spirit.items[idx] = old
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	vb.add_child(grid)
	var any := false
	for key in before["stats"]:
		var a := int(before["stats"][key])
		var b := int(after["stats"][key])
		if a == b:
			continue
		any = true
		grid.add_child(_diff_label("%s %d → %d" % [key, a, b], b - a, fs - 3))
	for k in range((before["skills"] as Array).size()):
		var sa: Dictionary = before["skills"][k]
		var sb: Dictionary = after["skills"][k]
		if int(sa["dmg"]) == int(sb["dmg"]) and int(sa["hit"]) == int(sb["hit"]):
			continue
		any = true
		var txt := "%s 피해 %d→%d · 명중 %d→%d%%" % [sa["name"], int(sa["dmg"]), int(sb["dmg"]), int(sa["hit"]), int(sb["hit"])]
		grid.add_child(_diff_label(txt, (int(sb["dmg"]) - int(sa["dmg"])) + (int(sb["hit"]) - int(sa["hit"])), fs - 4))
	if before["skills"] != after["skills"]:
		vb.add_child(UIKit.label("피해·명중은 방어 10, 민첩 10인 상대 기준", fs - 5, UIKit.MUTED))
	if not any:
		vb.add_child(UIKit.label("능력치 변화 없음" + (" (전투 중에 쓰는 도구)" if GameData.item_kind(iid) == "tool" else ""), fs - 4, UIKit.MUTED))
	vb.add_child(UIKit.label(str(GameData.items[iid].get("desc", "")), fs - 5, UIKit.MUTED))
	_preview_buttons(vb, iid)
	return panel


func _preview_buttons(vb: VBoxContainer, iid: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var ok := UIKit.button("장착하기", _equip.bind(iid), false, 52 if compact else 58)
	ok.add_theme_color_override("font_color", UIKit.GOLD)
	ok.focus_mode = Control.FOCUS_NONE
	row.add_child(ok)
	var no := UIKit.button("취소", _cancel_preview, false, 52 if compact else 58)
	no.focus_mode = Control.FOCUS_NONE
	row.add_child(no)


func _emit_preview() -> void:
	if preview == "" or picking < 0 or spirit == null:
		preview_changed.emit([])
		return
	var it := spirit.items.duplicate()
	it[picking] = preview
	preview_changed.emit(it)


func _diff_label(t: String, d: int, size: int) -> Label:
	var col := UIKit.GOOD if d > 0 else (Color(1.0, 0.55, 0.5) if d < 0 else Color.WHITE)
	return UIKit.label(t + ("  ▲" if d > 0 else ("  ▼" if d < 0 else "")), size, col)


## 지금 장비 기준 능력치·공격 기술 수치 (피해는 방어 10짜리 보통 상대 기준)
func _snapshot() -> Dictionary:
	var stats := {}
	for key in Spirit.STAT_KEYS:
		stats[Spirit.STAT_NAMES[key]] = spirit.stat(key)
	stats["명중+"] = spirit.extra_bonus("hit")
	stats["라운드 MP 회복"] = spirit.mp_regen() + spirit.extra_bonus("mp_regen")
	var skills := []
	var atk := float(spirit.stat("str"))
	if spirit is Summoner:
		var m: Summoner = spirit
		skills.append({"name": "기본 공격", "dmg": _base_dmg(atk, m.attack_power(), spirit.level), "hit": BattleLogic.preview_hit(spirit, 90.0)})
		var sid := m.attack_skill_id()
		if sid != "":
			var ssk: Dictionary = GameData.summoner_skills[sid]
			skills.append({"name": str(ssk["name"]), "dmg": _base_dmg(atk, int(round(float(ssk["power"]) * m.power_mult())), spirit.level), "hit": BattleLogic.preview_hit(spirit, float(ssk.get("hit", 85)))})
	else:
		skills.append({"name": "기본 공격", "dmg": _base_dmg(atk, BattleLogic.BASIC_ATTACK_POWER, spirit.level), "hit": BattleLogic.preview_hit(spirit, 90.0)})
		for sid in spirit.known_skills():
			var sk: Dictionary = GameData.skills[sid]
			skills.append({"name": str(sk["name"]), "dmg": _base_dmg(atk, int(sk["power"]), spirit.level), "hit": BattleLogic.preview_hit(spirit, float(sk.get("hit", 80)))})
	return {"stats": stats, "skills": skills}


static func _base_dmg(atk: float, power: int, level: int = 1) -> int:
	# atk = 힘 (버프 배율 포함). 방어 10인 상대 기준 기대 피해
	return maxi(1, int(round(BattleLogic.attack_value(atk, level) * float(power) / 40.0 * 20.0 / 30.0)))


## 지금 칸의 것 → 새 장비로 바꿀 때 능력치 변화: "힘+3▲ 민-1▼"
static func _diff_text(current: String, new_eid: String) -> String:
	var cur: Dictionary = GameData.equipment[current].get("bonus", {}) if GameData.equipment.has(current) else {}
	var nxt: Dictionary = GameData.equipment[new_eid].get("bonus", {}) if GameData.equipment.has(new_eid) else {}
	var parts := PackedStringArray()
	for key in Spirit.STAT_KEYS:
		var d := int(nxt.get(key, 0)) - int(cur.get(key, 0))
		if d != 0:
			parts.append("%s%s%d%s" % [str(Spirit.STAT_NAMES[key]).left(1), "+" if d > 0 else "-", absi(d), "▲" if d > 0 else "▼"])
	var dh := int(nxt.get("hit", 0)) - int(cur.get("hit", 0))
	if dh != 0:
		parts.append("명%s%d%s" % ["+" if dh > 0 else "-", absi(dh), "▲" if dh > 0 else "▼"])
	return " ".join(parts) if not parts.is_empty() else "능력치 변화 없음"


func _toggle(idx: int) -> void:
	picking = -1 if picking == idx else idx
	preview = ""
	_rebuild.call_deferred()
	_emit_preview()


func _pick_preview(iid: String) -> void:
	preview = "" if preview == iid else iid
	_rebuild.call_deferred()
	_emit_preview()


func _cancel_preview() -> void:
	preview = ""
	_rebuild.call_deferred()
	_emit_preview()


func _equip(eid: String) -> void:
	GameState.equip(spirit, eid, picking)
	picking = -1
	preview = ""
	GameState.save_game()
	_rebuild.call_deferred()
	changed.emit()


func _unequip(idx: int) -> void:
	GameState.unequip(spirit, idx)
	picking = -1
	preview = ""
	GameState.save_game()
	_rebuild.call_deferred()
	changed.emit()
