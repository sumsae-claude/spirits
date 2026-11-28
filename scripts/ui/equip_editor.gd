class_name EquipEditor
extends VBoxContainer
## 소지창 편집 (거점 상세·전투 소환 창 공통): 3칸에 장비·도구 아무거나.
## 칸을 누르면 가방의 장비·도구 목록이 열리고, 장비는 지금 칸의 것과 비교한 능력치 변화(공+3▲)를 보여 준다.
## 같은 장비 여러 개 가능 (능력치는 쌓임, 특수 효과는 전투마다 한 번). 재료는 가방에만.

signal changed

var spirit: Spirit = null
var picking := -1
var compact := false   # 전투 소환 창: 글자 작게


func set_spirit(s: Spirit) -> void:
	if s != spirit:
		picking = -1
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
		var kind := GameData.item_kind(iid)
		var tag := "" if iid == "" else ("[도구]" if kind == "tool" else "[장비]")
		var b := UIKit.button("%s %d %s\n%s" % ["▾" if picking == i else "▸", i + 1, tag, GameData.item_name(iid) if iid != "" else "비어 있음"],
			_toggle.bind(i), false, 62 if compact else 72)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_font_size_override("font_size", fs)
		if picking == i:
			b.add_theme_color_override("font_color", UIKit.GOLD)
		elif kind == "tool":
			b.add_theme_color_override("font_color", Color(0.8, 0.7, 1.0))
		row.add_child(b)
	if picking >= 0:
		_build_picker(picking, fs)


func _build_picker(idx: int, fs: int) -> void:
	var current := str(spirit.items[idx])
	var counts := {}
	for item in GameState.inventory:
		var iid := str(item)
		if GameData.holdable(iid):
			counts[iid] = int(counts.get(iid, 0)) + 1
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	if current != "":
		# 빼기 버튼을 맨 위에 (목록 아래에 있으면 스크롤해야 보여 못 빼는 것 같음)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		box.add_child(top)
		var cur := UIKit.label("지금: " + GameData.item_name(current) + " — " + GameData.item_short(current), fs - 3, UIKit.MUTED)
		top.add_child(cur)
		var ub := UIKit.button("가방에 넣기", _unequip.bind(idx), false, 48 if compact else 54)
		ub.focus_mode = Control.FOCUS_NONE
		ub.custom_minimum_size = Vector2(150, 48 if compact else 54)
		ub.size_flags_horizontal = Control.SIZE_SHRINK_END
		ub.add_theme_font_size_override("font_size", fs - 2)
		ub.add_theme_color_override("font_color", UIKit.GOLD)
		top.add_child(ub)
	var entries := []
	for iid in counts:
		var note := _diff_text(current, iid) if GameData.item_kind(iid) == "equip" else ""
		entries.append({"id": iid, "count": int(counts[iid]), "total": GameState.item_total(iid), "note": note if note != "능력치 변화 없음" else ""})
	entries.sort_custom(func(x, y): return str(x["id"]) < str(y["id"]))
	var grid := ItemGrid.new()
	grid.columns = 2 if compact else 3
	grid.custom_minimum_size = Vector2(0, 260 if compact else 320)
	grid.setup(entries, "equip_pick")
	grid.picked.connect(_equip)
	box.add_child(grid)
	if entries.is_empty() and current == "":
		box.add_child(UIKit.label("가방에 장비·도구가 없습니다.", fs - 2, UIKit.MUTED))


## 지금 칸의 것 → 새 장비로 바꿀 때 능력치 변화: "공+3▲ 속-1▼"
static func _diff_text(current: String, new_eid: String) -> String:
	var cur: Dictionary = GameData.equipment[current].get("bonus", {}) if GameData.equipment.has(current) else {}
	var nxt: Dictionary = GameData.equipment[new_eid].get("bonus", {}) if GameData.equipment.has(new_eid) else {}
	var parts := PackedStringArray()
	for key in Spirit.STAT_KEYS:
		var d := int(nxt.get(key, 0)) - int(cur.get(key, 0))
		if d != 0:
			parts.append("%s%s%d%s" % [str(Spirit.STAT_NAMES[key]).left(1), "+" if d > 0 else "-", absi(d), "▲" if d > 0 else "▼"])
	return " ".join(parts) if not parts.is_empty() else "능력치 변화 없음"


func _toggle(idx: int) -> void:
	picking = -1 if picking == idx else idx
	_rebuild.call_deferred()


func _equip(eid: String) -> void:
	GameState.equip(spirit, eid, picking)
	picking = -1
	GameState.save_game()
	_rebuild.call_deferred()
	changed.emit()


func _unequip(idx: int) -> void:
	GameState.unequip(spirit, idx)
	picking = -1
	GameState.save_game()
	_rebuild.call_deferred()
	changed.emit()
