extends Node
## 정적 게임 데이터(정령/스킬/장비)와 속성 상성, 공용 테마를 관리한다.

const ELEMENT_NAMES := {"fire": "불", "water": "물", "grass": "풀", "wind": "바람"}
const ELEMENT_COLORS := {
	"fire": Color(0.92, 0.38, 0.25),
	"water": Color(0.25, 0.55, 0.95),
	"grass": Color(0.38, 0.78, 0.32),
	"wind": Color(0.72, 0.9, 0.95),
}
## key 속성이 value 속성에 강하다: 바람 > 불 > 풀 > 물 > 바람
const STRONG_AGAINST := {"wind": "fire", "fire": "grass", "grass": "water", "water": "wind"}
const STRONG_MULT := 1.5
const WEAK_MULT := 0.75
## 소지창: 유닛마다 3칸 (장비·도구 아무거나). 나머지는 공용 가방(GameState.inventory)
const HOLD_SLOTS := 3
const KIND_NAMES := {"equip": "장비", "tool": "도구", "material": "재료"}
## 아이템 탭 (원작처럼): 무기 · 장비 · 약품 · 특수 · 이벤트
const TABS := ["weapon", "equip", "medical", "special", "event"]
const TAB_NAMES := {"weapon": "무기", "equip": "장비", "medical": "약품", "special": "특수", "event": "이벤트"}
## 장비 추가 효과 이름 (능력치 외)
const EXTRA_BONUS := {"hit": "명중", "summon": "소환MP", "cost": "유지비", "mp_use": "소비MP", "range": "사거리", "hp_regen": "HP재생", "mp_regen": "MP재생"}

var species: Dictionary = {}
var skills: Dictionary = {}
var items: Dictionary = {}      # 모든 아이템 (장비·도구·재료)
var equipment: Dictionary = {}  # 그중 장비만
var recipes: Array = []         # 합성표 (비공개, 성공하면 알게 됨)
var terrains: Dictionary = {}
var summoner_data: Dictionary = {}
var summoner_skills: Dictionary = {}
var chapter1: Dictionary = {}
## 챕터 목록 (chapter1, chapter2 …). 각 챕터에 "nodes"(지도 지점) 배열이 있다.
## chapter1의 stages는 한 줄로 이어진 전투 지점으로 자동 변환한다.
var chapters: Array = []

var ui_font: Font
var _sprite_cache: Dictionary = {}
var _walk_stills: Dictionary = {}   # AnimatedTexture → 별도 프레임 텍스처 목록 (summoner_still)
const SPIRIT_PREVIEW_DIR := "res://assets/spirit_previews"
const WALK_FRAMES := 8
const WALK_FPS := 5.0
var _spirit_previews: Dictionary = {}
var _spirit_sizes: Dictionary = {}      # 정령 크기 등급 (tools/art/spirit_scale.py가 만든다)
var _spirit_walk_frames: Dictionary = {}
var theme: Theme


func _ready() -> void:
	species = _load_json("res://data/spirits.json")
	skills = _load_json("res://data/skills.json")
	_spirit_previews = _load_json("res://data/spirit_previews.json")
	_spirit_sizes = _load_json("res://data/spirit_sizes.json")
	items = _load_json("res://data/items.json")
	for iid in items:
		if str(items[iid].get("kind", "")) == "equip":
			equipment[iid] = items[iid]
	var rf := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	if rf != null:
		var parsed = JSON.parse_string(rf.get_as_text())
		if typeof(parsed) == TYPE_ARRAY:
			recipes = parsed
	terrains = _load_json("res://data/terrain.json")
	summoner_data = _load_json("res://data/summoner.json")
	summoner_skills = _load_json("res://data/summoner_skills.json")
	chapter1 = _load_json("res://data/chapter1.json")
	_setup_chapters()
	_setup_theme()


func _setup_chapters() -> void:
	chapters = [chapter1]
	var ch2 := _load_json("res://data/chapter2.json")
	if not ch2.is_empty():
		chapters.append(ch2)
	# 1장: stages → nodes (일직선)
	var nodes: Array = []
	var stages: Array = chapter1.get("stages", [])
	for i in stages.size():
		var st: Dictionary = (stages[i] as Dictionary).duplicate()
		st["type"] = str(st.get("type", "boss" if st.has("guardian") else "battle"))   # 의뢰·마을 지점도 길 중간에 둘 수 있음
		st["pos"] = st.get("map_pos", st.get("pos", [0.5, 0.5]))
		st["links"] = [str(stages[i + 1]["id"])] if i + 1 < stages.size() else []
		if i == stages.size() - 1:
			st["goal"] = true
		nodes.append(st)
	# 곁가지 지점 (채집 등): "after" 지점에서 이어짐
	for o in chapter1.get("side_nodes", []):
		var side: Dictionary = (o as Dictionary).duplicate()
		side["links"] = []
		for n in nodes:
			if str(n["id"]) == str(side.get("after", "")):
				(n["links"] as Array).append(str(side["id"]))
		nodes.append(side)
	chapter1["nodes"] = nodes


## 모든 챕터에서 지점 찾기. {"node": Dictionary, "chapter": 번호}, 없으면 빈 딕셔너리.
func find_node(node_id: String) -> Dictionary:
	for ci in chapters.size():
		for n in (chapters[ci] as Dictionary).get("nodes", []):
			if str(n["id"]) == node_id:
				return {"node": n, "chapter": ci}
	return {}


## 소중한 물건 정의 (모든 챕터의 "key_items": {id: {name, desc}})
func key_item(kid: String) -> Dictionary:
	for ch in chapters:
		var all: Dictionary = (ch as Dictionary).get("key_items", {})
		if all.has(kid):
			return all[kid]
	return {}


func key_item_name(kid: String) -> String:
	return str(key_item(kid).get("name", kid))


## 대화 (모든 챕터의 dialogues에서 찾음)
func dialogue(key: String) -> Array:
	for ch in chapters:
		var all: Dictionary = (ch as Dictionary).get("dialogues", {})
		if all.has(key):
			return all[key]
	return []


## 전투 중 튜토리얼 (모든 챕터 합침)
func tutorials_for(stage_id: String) -> Array:
	var result: Array = []
	for ch in chapters:
		var all: Dictionary = (ch as Dictionary).get("tutorials", {})
		result.append_array(all.get(stage_id, []))
	result.append_array(chapter1.get("tutorials", {}).get("*", []))
	return result


func speaker_portrait_table() -> Dictionary:
	var table := {}
	for ch in chapters:
		table.merge((ch as Dictionary).get("speaker_portraits", {}), true)
	return table


func item_kind(iid: String) -> String:
	return str(items[iid].get("kind", "")) if items.has(iid) else ""


var _item_icon_cache: Dictionary = {}


## 아이템 아이콘 (assets/items/<id>.png, 없으면 null)
func item_icon(iid: String) -> Texture2D:
	if _item_icon_cache.has(iid):
		return _item_icon_cache[iid]
	var path := "res://assets/items/%s.png" % iid
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_item_icon_cache[iid] = tex
	return tex


func item_tab(iid: String) -> String:
	return str(items[iid].get("tab", "special")) if items.has(iid) else ""


func item_name(iid: String) -> String:
	return str(items[iid]["name"]) if items.has(iid) else "없음"


## 소지창에 넣을 수 있는가 (장비·도구. 재료는 가방에만)
func holdable(iid: String) -> bool:
	return item_kind(iid) == "equip" or item_kind(iid) == "tool"


## 아이템 가격 (items.json의 price, 없으면 능력치로 계산)
func equipment_price(eid: String) -> int:
	if not items.has(eid):
		return 0
	var e: Dictionary = items[eid]
	if e.has("price"):
		return int(e["price"])
	var weights := {"hp": 4, "mp": 5, "str": 16, "agi": 12, "def": 15, "int": 10, "mov": 70, "summon": -10}
	var total := 20
	for k in e.get("bonus", {}):
		total += int(weights.get(k, 10)) * int(e["bonus"][k])
	return int(round(total / 10.0)) * 10


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("데이터 파일을 열 수 없음: %s" % path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("JSON 파싱 실패: %s" % path)
		return {}
	return data


func _setup_theme() -> void:
	# 한글 표시를 위해 기기 시스템 폰트를 사용한다. (나중에 전용 폰트 파일로 교체 예정)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Noto Sans CJK KR", "Noto Sans KR", "Malgun Gothic", "Apple SD Gothic Neo",
		"NanumGothic", "sans-serif",
	])
	ui_font = sf
	theme = Theme.new()
	theme.default_font = sf
	theme.default_font_size = 28
	ThemeDB.fallback_font = sf
	ThemeDB.fallback_font_size = 28
	get_tree().root.theme = theme


## 전투용 도트 스프라이트 (assets/sprites). 없으면 null → 도형으로 대신 그린다.
func sprite_for(s: Spirit) -> Texture2D:
	var path := ""
	if s is Summoner:
		var walk := summoner_walk(s.element(), true)
		if walk != null:
			return walk
		path = "res://assets/sprites/summoner_%s.png" % s.element()
	else:
		path = "res://assets/sprites/spirits/%s.png" % s.species_id
	if _sprite_cache.has(path):
		return _sprite_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[path] = tex
	return tex


## 정령사 제자리 걷기 (천천히: 5fps): assets/sprites/summoner_walk/<속성>.png = 정사각 칸을 가로로 이은 띠 (칸 수 = 너비 ÷ 높이, 보통 8).
## AnimatedTexture라 그림을 쓰는 곳(전투 맵·전투 창·지도 말·마당·목록 아이콘·캐릭터 창)에서 저절로 움직인다.
## small = 64px 띠 (지도 말·아이콘처럼 작게, 최근접 필터로 그리는 곳), 아니면 128px (캐릭터 창·마당·전투 창)
func summoner_walk(element: String, small: bool = false) -> Texture2D:
	var path := "res://assets/sprites/summoner_walk/%s%s.png" % [element, "_64" if small else ""]
	var key := "walk:" + path
	if _sprite_cache.has(key):
		return _sprite_cache[key]
	var anim: AnimatedTexture = null
	if ResourceLoader.exists(path):
		# 프레임마다 따로 잘라 ImageTexture로 (AnimatedTexture는 AtlasTexture의 잘라 낸 영역을 무시하고 띠 전체를 그림)
		var img: Image = (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var cell := img.get_height()
		var n := img.get_width() / cell
		anim = AnimatedTexture.new()
		anim.frames = n
		var stills: Array[Texture2D] = []
		for i in n:
			var frame := img.get_region(Rect2i(i * cell, 0, cell, cell))
			if not small:
				frame.generate_mipmaps()
			anim.set_frame_texture(i, ImageTexture.create_from_image(frame))
			anim.set_frame_duration(i, 1.0 / WALK_FPS)
			# 한 프레임을 직접 고르는 곳(맵·전투 창·비교 카드)용 별도 텍스처. AnimatedTexture의 프레임 텍스처를 그대로 쓰면
			# GL Compatibility(안드로이드)에서 그 AnimatedTexture가 다른 곳(유닛 정보창 등)에서 재생될 때 같이 바뀌어 보인다.
			stills.append(ImageTexture.create_from_image(frame))
		_walk_stills[anim] = stills
	_sprite_cache[key] = anim
	return anim


## 걷기 시트의 한 프레임 (AnimatedTexture와 공유하지 않는 별도 텍스처) — 대기 정지·프레임 직접 제어용
func summoner_still(sheet: AnimatedTexture, frame: int) -> Texture2D:
	var stills: Array = _walk_stills.get(sheet, [])
	if stills.is_empty():
		return sheet.get_frame_texture(posmod(frame, sheet.frames))
	return stills[posmod(frame, stills.size())]


## 전투에서 원본 128px 정령사 시트를 맵·정보창·공격 창에 공통 사용한다.
func battle_sprite_for(s: Spirit) -> Texture2D:
	if s is Summoner:
		var walk := summoner_walk(s.element())
		if walk != null:
			return walk
	if has_spirit_preview(s):
		var preview := spirit_preview_texture(s, "portrait")
		if preview != null:
			return preview
	return sprite_for(s)


func has_spirit_preview(s: Spirit) -> bool:
	return not s is Summoner and _spirit_previews.has(s.species_id) and not bool(_spirit_previews[s.species_id].get("duel_only", false))


# 전투 전용 초상화 설정과 필드 걷기 시트 유무를 독립적으로 판별한다.
func has_spirit_walk(s: Spirit) -> bool:
	var sheet := spirit_preview_texture(s, "walk")
	return sheet != null and sheet.get_width() == WALK_FRAMES * sheet.get_height()


func spirit_preview_texture(s: Spirit, image_name: String) -> Texture2D:
	if s is Summoner or not _spirit_previews.has(s.species_id):
		return null
	if image_name != "duel_idle" and image_name != "walk" and not has_spirit_preview(s):
		return null
	var path := "%s/%s/%s.webp" % [SPIRIT_PREVIEW_DIR, s.species_id, image_name]
	if not _sprite_cache.has(path):
		_sprite_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _sprite_cache[path]


func spirit_preview_walk_frame(s: Spirit, frame: int) -> Texture2D:
	var id := s.species_id
	if not _spirit_walk_frames.has(id):
		var atlas := spirit_preview_texture(s, "walk")
		if atlas == null:
			return spirit_preview_texture(s, "portrait")
		var cell := atlas.get_height()
		var frames: Array[AtlasTexture] = []
		for i in WALK_FRAMES:
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = Rect2(i * cell, 0, cell, cell)
			texture.filter_clip = true
			frames.append(texture)
		_spirit_walk_frames[id] = frames
	return _spirit_walk_frames[id][posmod(frame, WALK_FRAMES)]


## 정령 크기 보정. 등급이 없는 정령·정령사는 빈 값이고 원래 크기로 그린다.
func spirit_size(s: Spirit) -> Dictionary:
	return {} if s == null or s is Summoner else _spirit_sizes.get(s.species_id, {})


## 지도에서 정령을 그릴 칸. rect는 등급이 없을 때의 칸이며, 발밑을 고정하고 배율만 바꾼다.
func spirit_map_rect(s: Spirit, rect: Rect2) -> Rect2:
	var fit := spirit_size(s)
	if fit.is_empty() or not has_spirit_walk(s):
		return rect
	var size := rect.size * float(fit["map"])
	var foot := float(fit["map_foot"])
	return Rect2(rect.position.x + (rect.size.x - size.x) * 0.5, rect.position.y + rect.size.y * foot - size.y * foot, size.x, size.y)


func spirit_preview_duel_idle(s: Spirit) -> Dictionary:
	if s is Summoner or not _spirit_previews.has(s.species_id):
		return {}
	return _spirit_previews[s.species_id].get("duel_idle", {})


func spirit_preview_cast(s: Spirit, action: Dictionary) -> Dictionary:
	if s == null or s is Summoner or not _spirit_previews.has(s.species_id) or action.get("type") not in ["attack", "skill"]:
		return {}
	var skill := "basic" if action["type"] == "attack" else str(action.get("skill_id", ""))
	var entry: Dictionary = _spirit_previews[s.species_id]["casts"].get(skill, {})
	if entry.is_empty():
		return {}
	var path := "%s/%s/%s.webp" % [SPIRIT_PREVIEW_DIR, s.species_id, skill]
	if not ResourceLoader.exists(path):
		return {}
	var clip := entry.duplicate()
	clip["path"] = path
	var fit := spirit_size(s)
	if not fit.is_empty():
		clip["fit"] = {"scale": fit["scale"], "foot": fit["foot"], "ground": fit.get("ground", 0.0)}
		(clip["fit"] as Dictionary).merge(fit["casts"].get(skill, {}), true)   # 힉스필드 공격(sized)은 자기 배율·발밑을 쓴다
	if clip.has("effect"):
		clip["effect_path"] = "%s/%s/%s_vfx.webp" % [SPIRIT_PREVIEW_DIR, s.species_id, skill]
	return clip


## 맵의 다른 도트 그림에는 최근접 필터를 유지한다. 정령사 프레임만 축소 필터를 적용한다.
func summoner_map_frame(sheet: AnimatedTexture, frame: int) -> Texture2D:
	var source := summoner_still(sheet, frame)
	if not _sprite_cache.has(source):
		var filtered := CanvasTexture.new()
		filtered.diffuse_texture = source
		filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sprite_cache[source] = filtered
	return _sprite_cache[source]


## 초상화: assets/portraits/<종족>.png(2D 일러스트)가 있으면 그것, 없으면 도트 스프라이트
func portrait_for(s: Spirit) -> Texture2D:
	if has_spirit_preview(s):
		var preview := spirit_preview_texture(s, "portrait")
		if preview != null:
			return preview
	var path := _portrait_path(s)
	if ResourceLoader.exists(path):
		return load(path)
	return sprite_for(s)


## assets/portraits/<key>.png 를 바로 불러온다 (NPC·정령사 등). 없으면 null.
func portrait_by_key(key: String) -> Texture2D:
	if key == "":
		return null
	var path := "res://assets/portraits/%s.png" % key
	if _sprite_cache.has(path):
		return _sprite_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[path] = tex
	return tex


## UI 아이콘 (assets/ui/<name>.png). 없으면 null.
## 공격 아이콘 (assets/skills/<name>.png: basic_<속성>, skill_<속성>, dispel)
func skill_icon(name: String) -> Texture2D:
	var path := "res://assets/skills/%s.png" % name
	if _sprite_cache.has(path):
		return _sprite_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[path] = tex
	return tex


func ui_tex(name: String) -> Texture2D:
	var path := "res://assets/ui/%s.png" % name
	if _sprite_cache.has(path):
		return _sprite_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[path] = tex
	return tex


## 전투 배경·지형 타일 (assets/battle/<name>.png). 없으면 null.
func battle_tex(name: String) -> Texture2D:
	var path := "res://assets/battle/%s.png" % name
	if _sprite_cache.has(path):
		return _sprite_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[path] = tex
	return tex


func has_illustration(s: Spirit) -> bool:
	return has_spirit_preview(s) or ResourceLoader.exists(_portrait_path(s))


func _portrait_path(s: Spirit) -> String:
	if s is Summoner:
		return "res://assets/portraits/summoner_%s.png" % s.element()
	return "res://assets/portraits/%s.png" % s.species_id


func element_multiplier(attack_element: String, defend_element: String) -> float:
	if STRONG_AGAINST.get(attack_element, "") == defend_element:
		return STRONG_MULT
	if STRONG_AGAINST.get(defend_element, "") == attack_element:
		return WEAK_MULT
	return 1.0


func element_name(el: String) -> String:
	return str(ELEMENT_NAMES.get(el, el))


func element_color(el: String) -> Color:
	return ELEMENT_COLORS.get(el, Color.GRAY)


## 야생에서 등장하는 (진화 전) 정령 목록
## 단일 정령(진화 없음)은 1단계 정령보다 강해서 정령사가 이 레벨 이상일 때부터 야생에 나온다
const SINGLE_WILD_LEVEL := 8


func is_single(sid: String) -> bool:
	return str(species[sid].get("evolves_to", "")) == "" and stage_of(sid) == 0


## 야생에서 나오는 정령 (1단계 + 레벨이 되면 단일, 희귀 제외). rare_too면 희귀 포함
func wild_pool(rare_too: bool = false, level: int = 99) -> Array:
	var result := []
	for sid in species:
		if not bool(species[sid].get("wild", false)):
			continue
		if bool(species[sid].get("rare", false)) and not rare_too:
			continue
		if level < SINGLE_WILD_LEVEL and is_single(sid) and not bool(species[sid].get("rare", false)):
			continue
		result.append(sid)
	return result


func rare_pool(el: String = "") -> Array:
	var result := []
	for sid in species:
		if bool(species[sid].get("rare", false)) and (el == "" or str(species[sid]["element"]) == el):
			result.append(sid)
	return result


## 야생 출현 한 마리 고르기: 지역 속성 60% · 그 밖 40%, 희귀는 6% (지역 속성 우선)
func roll_wild(region_el: String, rng: RandomNumberGenerator = null, level: int = 99) -> String:
	var r := rng.randf() if rng != null else randf()
	if r < 0.06 and level >= SINGLE_WILD_LEVEL:
		var rp := rare_pool(region_el)
		if rp.is_empty():
			rp = rare_pool()
		if not rp.is_empty():
			return str(rp[randi() % rp.size()])
	var pool := wild_pool(false, level)
	var local: Array = pool.filter(func(sid): return str(species[sid]["element"]) == region_el)
	if not local.is_empty() and (rng.randf() if rng != null else randf()) < 0.6:
		return str(local[randi() % local.size()])
	return str(pool[randi() % pool.size()])


## 진화 단계 0/1/2 (이 종으로 진화하는 종이 몇 단계 위에 있는가)
func stage_of(sid: String) -> int:
	var n := 0
	var cur := sid
	for i in 3:
		var found := ""
		for k in species:
			if str(species[k].get("evolves_to", "")) == cur:
				found = k
				break
		if found == "":
			break
		n += 1
		cur = found
	return n


## 도감 순서: 속성별, 계열 1→2→3 순 (수호·동반자 제외)
var _dex_cache: Array = []


func dex_order() -> Array:
	if not _dex_cache.is_empty():
		return _dex_cache
	for el in ["fire", "water", "grass", "wind"]:
		for sid in species:
			var e: Dictionary = species[sid]
			if str(e["element"]) != el or e.get("guardian", false) or e.get("companion", false):
				continue
			if stage_of(sid) != 0:
				continue
			var cur: String = sid
			while cur != "" and not _dex_cache.has(cur):
				_dex_cache.append(cur)
				cur = str(species[cur].get("evolves_to", ""))
	return _dex_cache


func random_equipment(rng: RandomNumberGenerator) -> String:
	var keys := []
	for k in equipment:
		if not equipment[k].has("special"):
			keys.append(k)
	return str(keys[rng.randi() % keys.size()])


func bonus_text(bonus: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in Spirit.STAT_KEYS:
		if bonus.has(key):
			parts.append("%s%s%d" % [Spirit.STAT_NAMES[key], "+" if int(bonus[key]) >= 0 else "-", absi(int(bonus[key]))])
	for key in EXTRA_BONUS:
		if bonus.has(key):
			parts.append("%s%s%d" % [EXTRA_BONUS[key], "+" if int(bonus[key]) >= 0 else "-", absi(int(bonus[key]))])
	return " ".join(parts)


## 칸에 쓰는 아주 짧은 요약: "힘+5" / "HP+25" / "MP+20" / "정화" / "불 18" / "재료"
func item_short(iid: String) -> String:
	if not items.has(iid):
		return ""
	var e: Dictionary = items[iid]
	match str(e.get("kind", "")):
		"equip":
			var b: Dictionary = e.get("bonus", {})
			var short := {"hp": "HP", "mp": "MP", "str": "힘", "agi": "민", "def": "방", "int": "지", "mov": "이동"}
			var parts := PackedStringArray()
			for k in b:
				var nm: String = short.get(k, EXTRA_BONUS.get(k, k))
				parts.append("%s%s%d" % [nm, "+" if int(b[k]) >= 0 else "-", absi(int(b[k]))])
			if e.has("special"):
				parts.append(special_name(str(e["special"])))
			return " ".join(parts) if not parts.is_empty() else "장비"
		"tool":
			var eff: Dictionary = e.get("effect", {})
			match str(eff.get("type", "")):
				"heal":
					return "HP+%d%s" % [int(eff["amount"]), " 범위" if int(e.get("area", 0)) > 0 else ""]
				"mp":
					return "MP+%d" % int(eff["amount"])
				"cure":
					return "정화"
				"damage":
					return "%s %d" % [element_name(str(eff.get("element", ""))), int(eff["amount"])]
				"status":
					return "%s %d%%" % [{"sleep": "잠", "poison": "독", "confusion": "혼란"}.get(str(eff["status"]), ""), int(eff["chance"])]
				"bind":
					return "디스펠+%d%%" % int(eff["amount"])
	return "이야기" if str(e.get("tab", "")) == "event" else "재료"


# ---------------------------------------------------------------- 지형

func terrain_info(tid: String) -> Dictionary:
	if terrains.has(tid):
		return terrains[tid]
	return terrains.get("plain", {})


func terrain_name(tid: String) -> String:
	return str(terrain_info(tid).get("name", tid))


func terrain_passable(tid: String) -> bool:
	return bool(terrain_info(tid).get("passable", true))


func terrain_color(tid: String) -> Color:
	var c = terrain_info(tid).get("color", [0.17, 0.2, 0.26])
	return Color(float(c[0]), float(c[1]), float(c[2]))


## 지형 5단계 (원작과 같음): 지형마다 속성별 유불리 등급 ◎+20 / ○+10 / =0 / △−10 / ×−20 (terrain.json "grade").
## 등급만큼 공격 피해 증가·받는 피해 감소·명중 보정. 불리(△·×)한 지형은 이동 비용 2 (이동력이 반으로 줄어드는 느낌).
const GRADE_MARKS := {20: "◎", 10: "○", 0: "=", -10: "△", -20: "×"}


func terrain_grade(tid: String, el: String) -> int:
	return int((terrain_info(tid).get("grade", {}) as Dictionary).get(el, 0))


func grade_mark(g: int) -> String:
	return str(GRADE_MARKS.get(g, "="))


## 예전 코드 호환: 유리(1)/보통(0)/불리(-1)
func terrain_affinity(tid: String, el: String) -> int:
	return signi(terrain_grade(tid, el))


## 이 지형 칸에 들어갈 때 드는 이동력
func terrain_move_cost(tid: String, el: String) -> int:
	if not terrain_passable(tid):
		return 99
	return 2 if terrain_grade(tid, el) < 0 else int(terrain_info(tid).get("move", 1))


## 이 지형 위에서 공격할 때 피해 배율 (공격자 속성 기준)
func terrain_attack_mult(tid: String, el: String) -> float:
	return 1.0 + float(terrain_grade(tid, el)) / 100.0


## 이 지형 위에서 공격받을 때 피해 배율 (방어자 속성 기준)
func terrain_defense_mult(tid: String, el: String) -> float:
	return 1.0 - float(terrain_grade(tid, el)) / 100.0


## 칸 정보에 쓰는 설명: "불 ×  바람 ○  풀 △  물 ◎"
func terrain_effect_text(tid: String) -> String:
	if not terrain_passable(tid):
		return str(terrain_info(tid).get("desc", ""))
	var parts := PackedStringArray()
	for el in ["fire", "wind", "grass", "water"]:
		var g := terrain_grade(tid, el)
		parts.append("%s %s%s" % [element_name(el), grade_mark(g), ("" if g == 0 else ("+" if g > 0 else "") + "%d%%" % g)])
	var extra := str(terrain_info(tid).get("desc", "")) if tid == "circle" else ""
	return "  ".join(parts) + ("\n" + extra if extra != "" else "")


## 원거리 사거리 보너스 (속성 지형 규칙으로 바뀌면서 없음)
func terrain_range_bonus(_tid: String) -> int:
	return 0


## 라운드 시작 시 최대 HP 대비 회복(+) 비율 — 마법진만
func terrain_round_hp(tid: String, _el: String) -> float:
	return float(terrain_info(tid).get("regen_all", 0.0))


## 라운드 시작 시 최대 MP 대비 회복 비율 (마법진)
func terrain_round_mp(tid: String) -> float:
	return float(terrain_info(tid).get("mp_regen_all", 0.0))


## "바람 ▶ 불 ▶ 풀 ▶ 물 ▶ 바람" (속성 색 BBCode)
func element_chart_bbcode() -> String:
	var parts := PackedStringArray()
	for el in ["wind", "fire", "grass", "water", "wind"]:
		parts.append("[color=#%s]%s[/color]" % [element_color(el).lightened(0.3).to_html(false), element_name(el)])
	return " ▶ ".join(parts)


func element_chart_text() -> String:
	return "바람 ▶ 불 ▶ 풀 ▶ 물 ▶ 바람 (▶ 방향으로 공격하면 1.5배, 반대는 0.75배)"


func equipment_desc(eid: String) -> String:
	if not items.has(eid):
		return "없음"
	var e: Dictionary = items[eid]
	match str(e.get("kind", "")):
		"equip":
			var b := bonus_text(e.get("bonus", {}))
			if e.has("special"):
				b += (", " if b != "" else "") + special_name(str(e["special"]))
			return "%s (%s)" % [e["name"], b]
		"tool":
			return "%s (도구)" % e["name"]
	return "%s (재료)" % e["name"]


func special_name(sp: String) -> String:
	return {"revive": "부활 1회", "bind": "디스펠+10%"}.get(sp, sp)


## 아이템 한 줄 설명 (종류·효과·범위)
func item_info(iid: String) -> String:
	if not items.has(iid):
		return ""
	var e: Dictionary = items[iid]
	var head := "%s [%s]" % [e["name"], TAB_NAMES.get(str(e.get("tab", "")), KIND_NAMES.get(str(e.get("kind", "")), ""))]
	if str(e.get("kind", "")) == "tool":
		var r: Array = e.get("range", [0, 1])
		head += " 사거리 %d~%d%s" % [int(r[0]), int(r[1]), (" 범위 %d" % int(e.get("area", 0))) if int(e.get("area", 0)) > 0 else ""]
	elif str(e.get("kind", "")) == "equip":
		head += " " + equipment_desc(iid).trim_prefix(str(e["name"]) + " ")
	return "%s\n%s" % [head, str(e.get("desc", ""))]


## 재료 중 그 속성 것 (쓰러뜨린 정령이 떨어뜨림)
func element_material(el: String) -> String:
	for iid in items:
		if item_kind(iid) == "material" and str(items[iid].get("element", "")) == el:
			return iid
	return "herb"


func random_tool(rng: RandomNumberGenerator, cheap := true) -> String:
	var pool := []
	for iid in items:
		if item_kind(iid) == "tool" and (not cheap or int(items[iid].get("price", 0)) <= 80):
			pool.append(iid)
	return str(pool[rng.randi() % pool.size()])


func random_material(rng: RandomNumberGenerator) -> String:
	var pool := []
	for iid in items:
		if item_kind(iid) == "material":
			pool.append(iid)
			if iid != "spirit_stone":
				pool.append(iid)  # 정령석은 드물게
	return str(pool[rng.randi() % pool.size()])
