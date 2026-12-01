extends Node
## 진행 상태(정령사, 계약 정령, 보관함, 인벤토리)와 저장/불러오기.

## 저장: 0번 = 자동 저장 칸 (전투 후·지도 이동 때 자동), 1~99번 = 직접 저장하는 슬롯
const OLD_SAVE_PATH := "user://save.json"   # 슬롯 도입 전 저장 → 자동 저장 칸으로 옮김
const SAVE_SLOTS := 99
const SAVE_VERSION := 2
## 정령사 속성 -> 첫 계약 정령
const STARTERS := {"wind": "breezebird", "fire": "emberbean", "grass": "pebble", "water": "dewdrop"}
const STARTER_LEVEL := 3
const DEFAULT_NAME := "리안"
## 속성별 주인공 정령사 (새 게임에서 고름). 이름은 원작처럼 영어풍, 바꿀 수 있음
const HEROES := {
	"fire": {"name": "카일", "en": "Kyle", "weapon": "화염 망치", "desc": "망치를 휘두르는 씩씩한 소년. 힘이 세고 앞장서서 싸운다."},
	"water": {"name": "마리엘", "en": "Mariel", "weapon": "물의 삼지창", "desc": "삼지창을 든 차분한 소녀. 마력이 높고 정령을 잘 달랜다."},
	"grass": {"name": "피오", "en": "Fio", "weapon": "잎맥 도끼", "desc": "잎맥 도끼를 든 밝은 소년. 튼튼하고 약초와 채집에 밝다."},
	"wind": {"name": "실피", "en": "Sylphie", "weapon": "바람 활", "desc": "활을 쏘는 날쌘 소녀. 빠르고 멀리서 노린다."},
}
## 속성별 진화 전 정령 계열 [첫 정령 계열, 두 번째 계열]
const FAMILIES := {
	"wind": ["breezebird", "whirlmouse"], "fire": ["emberbean", "ashfox"],
	"grass": ["pebble", "mossturtle"], "water": ["dewdrop", "mistwhale"],
}
## 상성 중립 속성 (라이벌 속성)
const NEUTRAL_OF := {"wind": "grass", "grass": "wind", "fire": "water", "water": "fire"}
const GUARDIANS := {"wind": "guardian_wind", "fire": "guardian_fire", "grass": "guardian_grass", "water": "guardian_water"}
const RIVAL_NAMES := ["카렌", "도윤", "세라", "모로", "이안", "루카", "하린", "벨"]

var summoner: Summoner = null
var party: Array = []      # 계약한 정령 전부 = 보관함 (Spirit). 첫 번째가 선봉 (전투 시작 때 자동 소환)
var storage: Array = []    # 예전 저장 데이터 호환용. 불러올 때 party로 합치므로 늘 비어 있음
var inventory: Array = []  # 공용 가방: 소지창에 넣지 않은 아이템 id (장비·도구·재료)
var companion: Spirit = null   # 풀·바람 정령사의 동반자 (정령이 아닌 동료)
var known_recipes: Array = []
var dex_seen: Dictionary = {}     # 도감: 만난 정령 id → true
var dex_caught: Dictionary = {}   # 도감: 계약한 정령 id → true  # 합성에 성공해 알게 된 레시피 번호
var battles_won: int = 0
var gold: int = 0
## 마을 의뢰: 의뢰 id -> {"state": "active"|"claimed", "progress": int, "el": 속성(계약·퇴치 의뢰)}
var quests: Dictionary = {}
## 지금 모험 중인 챕터 번호 (GameData.chapters 기준). 지역 표식(@reg_a 등)과 전투 배경이 이 챕터 지역을 따른다.
var active_chapter: int = 0
var current_encounter: Array = []  # 다음 전투에 나올 야생 정령 (Spirit)
var current_rival: Dictionary = {}
var hub_message := ""  # 거점 화면에 한 번 보여줄 알림 (후퇴 결과 등)
## 스토리 진행
var cleared_stages: Array = []      # 클리어한 스테이지 id
var flags: Dictionary = {}          # 프롤로그 봤음 등
var current_stage: Dictionary = {}  # 다음 전투가 스토리 스테이지면 그 정보
var pending_dialogue := ""          # 월드맵으로 돌아왔을 때 보여줄 대화 키  # 다음 전투의 적 정령사 {"summoner": Summoner, "party": [Spirit]}


func new_game(p_name: String, element: String) -> void:
	var nm := p_name.strip_edges()
	if nm == "":
		nm = str((HEROES.get(element, {}) as Dictionary).get("name", DEFAULT_NAME))
	summoner = Summoner.create_summoner(nm.left(8), element, STARTER_LEVEL)
	party = [Spirit.create(str(STARTERS[element]), STARTER_LEVEL)]
	storage = []
	inventory = ["wood_wand", "leaf_charm", "conductor_staff", "sage_robe", "herb_potion", "herb", "herb"]
	summoner.items = ["herb_potion", "", ""]
	dex_seen = {}
	dex_caught = {}
	for o in party:
		see_spirit((o as Spirit).species_id, true)
	companion = make_companion(element, STARTER_LEVEL)
	known_recipes = []
	battles_won = 0
	gold = 50
	quests = {}
	active_chapter = 0
	current_encounter = []
	cleared_stages = []
	flags = {}
	current_stage = {}
	pending_dialogue = ""
	save_game()


func slot_path(slot: int) -> String:
	return "user://save_auto.json" if slot == 0 else "user://save_%02d.json" % slot


func _migrate_old_save() -> void:
	if FileAccess.file_exists(OLD_SAVE_PATH) and not FileAccess.file_exists(slot_path(0)):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(OLD_SAVE_PATH), ProjectSettings.globalize_path(slot_path(0)))


func has_save() -> bool:
	return latest_slot() >= 0


## 가장 최근에 저장된 칸 번호 (없으면 -1)
func latest_slot() -> int:
	_migrate_old_save()
	var best := -1
	var best_time := -1
	for i in range(0, SAVE_SLOTS + 1):
		var path := slot_path(i)
		if FileAccess.file_exists(path):
			var t := int(FileAccess.get_modified_time(path))
			if t > best_time:
				best_time = t
				best = i
	return best


## 슬롯 목록에 보여 줄 요약. 빈 칸이면 빈 딕셔너리.
func slot_info(slot: int) -> Dictionary:
	if slot == 0:
		_migrate_old_save()
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {"broken": true}
	var meta: Dictionary = data.get("meta", {})
	meta["time"] = Time.get_datetime_string_from_unix_time(int(FileAccess.get_modified_time(path)) + _tz_offset_sec(), true)
	return meta


func _tz_offset_sec() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## 슬롯에 저장 (자동 저장 칸에도 같이 남긴다)
func save_to_slot(slot: int) -> void:
	save_game()
	if slot > 0:
		_write_save(slot_path(slot))


func load_slot(slot: int) -> bool:
	return _read_save(slot_path(slot))


func save_game() -> void:
	_write_save(slot_path(0))


func _write_save(path: String) -> void:
	var data := {
		"meta": {
			"name": summoner.display_name() if summoner != null else DEFAULT_NAME,
			"element": home_element(),
			"level": summoner.level if summoner != null else 1,
			"chapter": str(chapter_data(active_chapter).get("title", "")),
			"region": chapter_region_name(active_chapter),
			"gold": gold,
			"spirits": party.size(),
		},
		"version": SAVE_VERSION,
		"summoner": summoner.to_dict() if summoner != null else {},
		"party": party.map(func(s): return s.to_dict()),
		"storage": storage.map(func(s): return s.to_dict()),
		"inventory": inventory,
		"dex_seen": dex_seen.keys(),
		"dex_caught": dex_caught.keys(),
		"companion": companion.to_dict() if companion != null else {},
		"known_recipes": known_recipes,
		"battles_won": battles_won,
		"gold": gold,
		"quests": quests,
		"active_chapter": active_chapter,
		"cleared_stages": cleared_stages,
		"flags": flags,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("저장 실패: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))


## 가장 최근 저장 불러오기 (타이틀의 '이어하기')
func load_game() -> bool:
	var slot := latest_slot()
	return slot >= 0 and _read_save(slot_path(slot))


func _read_save(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var sd = data.get("summoner", {})
	if typeof(sd) == TYPE_DICTIONARY and not sd.is_empty():
		summoner = Summoner.from_summoner_dict(sd)
	else:
		# 정령사가 없던 v1 저장 데이터
		summoner = Summoner.create_summoner(DEFAULT_NAME, "fire", STARTER_LEVEL)
	party = _load_spirits(data.get("party", []))
	party.append_array(_load_spirits(data.get("storage", [])))  # 파티·보관함 구분 없앰 → 하나로
	storage = []
	inventory = []
	var inv = data.get("inventory", [])
	if typeof(inv) == TYPE_ARRAY:
		for e in inv:
			if GameData.items.has(str(e)):
				inventory.append(str(e))
	companion = null
	var cd = data.get("companion", {})
	if typeof(cd) == TYPE_DICTIONARY and not cd.is_empty() and GameData.species.has(str(cd.get("species", ""))):
		companion = Spirit.from_dict(cd)
	elif summoner != null:
		companion = make_companion(summoner.element(), summoner.level)   # 동반자가 생기기 전 저장
	dex_seen = {}
	dex_caught = {}
	for k in data.get("dex_seen", []):
		dex_seen[str(k)] = true
	for k in data.get("dex_caught", []):
		dex_caught[str(k)] = true
	for o in party:
		see_spirit((o as Spirit).species_id, true)
	known_recipes = []
	var kr = data.get("known_recipes", [])
	if typeof(kr) == TYPE_ARRAY:
		for r in kr:
			known_recipes.append(int(r))
	battles_won = int(data.get("battles_won", 0))
	gold = maxi(0, int(data.get("gold", 0)))
	var qd = data.get("quests", {})
	quests = qd if typeof(qd) == TYPE_DICTIONARY else {}
	active_chapter = clampi(int(data.get("active_chapter", 0)), 0, maxi(0, GameData.chapters.size() - 1))
	cleared_stages = []
	var cs = data.get("cleared_stages", [])
	if typeof(cs) == TYPE_ARRAY:
		for sid in cs:
			cleared_stages.append(str(sid))
	var fl = data.get("flags", {})
	flags = fl if typeof(fl) == TYPE_DICTIONARY else {}
	current_stage = {}
	pending_dialogue = ""
	current_encounter = []
	if party.is_empty():
		if storage.is_empty():
			return false
		party.append(storage.pop_front())
	return true


func _load_spirits(arr) -> Array:
	var result := []
	if typeof(arr) != TYPE_ARRAY:
		return result
	for d in arr:
		if typeof(d) == TYPE_DICTIONARY and GameData.species.has(str(d.get("species", ""))):
			result.append(Spirit.from_dict(d))
	return result


func heal_all() -> void:
	if summoner != null:
		summoner.full_heal()
	if companion != null:
		if summoner != null:
			companion.level = summoner.level
		companion.full_heal()
	for s in party:
		s.full_heal()
	for s in storage:
		s.full_heal()


## 정령사와 계약 정령의 평균 레벨 (야생 정령 레벨 기준)
func average_party_level() -> int:
	var total := 0
	var count := 0
	if summoner != null:
		total += summoner.level
		count += 1
	for s in party:
		total += int(s.level)
		count += 1
	if count == 0:
		return 1
	return maxi(1, int(round(float(total) / count)))


## 선봉(전투 시작 시 자동 소환)으로 지정
func set_vanguard(s: Spirit) -> void:
	if party.has(s):
		party.erase(s)
		party.push_front(s)


## 도감 기록 (만남 / 계약). 진화로 얻은 모습도 계약으로 친다
func see_spirit(sid: String, caught: bool = false) -> void:
	if not GameData.species.has(sid) or GameData.species[sid].get("guardian", false):
		return
	dex_seen[sid] = true
	if caught:
		dex_caught[sid] = true


## 계약한 정령을 보관함에 넣는다.
func add_captured(s: Spirit) -> String:
	see_spirit(s.species_id, true)
	quest_event("capture", s.element())
	s.full_heal()
	party.append(s)
	return "보관함에 들어감"


## 가방의 아이템을 소지창 idx 칸에 넣는다 (그 칸에 있던 것은 가방으로)
## 풀·바람 정령사만 동반자가 있다 (물 = 디스펠 특화, 불 = 공격 특화)
func make_companion(element: String, level: int) -> Spirit:
	var sid := "companion_" + element
	if not GameData.species.has(sid):
		return null
	var c := Spirit.create(sid, level)
	if element == "grass":
		c.items = ["herb_potion", "herb_potion", ""]   # 약초꾼: 회복약을 들고 시작
	else:
		c.items = ["", "", ""]
	return c


func equip(s: Spirit, eid: String, idx: int = -1) -> void:
	if not inventory.has(eid) or not GameData.holdable(eid):
		return
	if idx < 0:
		idx = s.free_slot()
	if idx < 0 or idx >= s.items.size():
		return
	unequip(s, idx)
	inventory.erase(eid)
	s.items[idx] = eid
	s.clamp_vitals()


func unequip(s: Spirit, idx: int) -> void:
	if idx < 0 or idx >= s.items.size():
		return
	var current := str(s.items[idx])
	if current != "":
		inventory.append(current)
	s.items[idx] = ""
	s.clamp_vitals()


func item_count(iid: String) -> int:
	return inventory.count(iid)


## 전체 보유 수 = 가방 + 모든 유닛(정령사·동반자·계약 정령) 소지창
func item_total(iid: String) -> int:
	var n := inventory.count(iid)
	var holders: Array = party.duplicate()
	if summoner != null:
		holders.append(summoner)
	if companion != null:
		holders.append(companion)
	for o in holders:
		n += (o as Spirit).items.count(iid)
	return n


func add_item(iid: String, n: int = 1) -> void:
	if GameData.items.has(iid):
		for i in n:
			inventory.append(iid)


# ---------------------------------------------------------------- 합성 (레시피 비공개)

## 재료 A + B에 맞는 레시피 번호 (순서 무관, 없으면 -1)
func find_recipe(a: String, b: String) -> int:
	for i in GameData.recipes.size():
		var need: Array = GameData.recipes[i]["in"]
		if (str(need[0]) == a and str(need[1]) == b) or (str(need[0]) == b and str(need[1]) == a):
			return i
	return -1


## 재료 iid와 함께 이미 성공해 본 조합의 짝들 (합성창 짝 표시용 — 안 해 본 조합은 알려 주지 않음)
func known_partners(iid: String) -> Array:
	var out := []
	for ri in known_recipes:
		if int(ri) >= GameData.recipes.size():
			continue
		var need: Array = GameData.recipes[int(ri)]["in"]
		if str(need[0]) == iid:
			out.append(str(need[1]))
		elif str(need[1]) == iid:
			out.append(str(need[0]))
	return out


## 레시피 결과를 이미 알고 있나
func recipe_known(a: String, b: String) -> bool:
	var ri := find_recipe(a, b)
	return ri >= 0 and known_recipes.has(ri)


## 합성 시도 (A + B): 맞는 레시피면 결과 아이템, 아니면 거절(재료 그대로). {"ok", "out", "new"} / {"ok": false, "refused": true}
func craft(a: String, b: String) -> Dictionary:
	var need_a := 2 if a == b else 1
	if item_count(a) < need_a or item_count(b) < 1:
		return {"ok": false, "error": "재료가 모자랍니다."}
	var ri := find_recipe(a, b)
	if ri < 0:
		return {"ok": false, "refused": true}   # 섞이지 않는 조합: 재료는 그대로 (사용자 요청)
	inventory.erase(a)
	inventory.erase(b)
	var out := str(GameData.recipes[ri]["out"])
	inventory.append(out)
	var fresh := not known_recipes.has(ri)
	if fresh:
		known_recipes.append(ri)
	save_game()
	return {"ok": true, "out": out, "new": fresh, "recipe": ri}


func make_encounter() -> Array:
	var avg := summoner.level if summoner != null else average_party_level()  # 적은 정령사 레벨을 따라간다
	var count := 2 + randi() % 2
	if battles_won >= 3:
		count += 1
	count = mini(count, 4)
	var enemies := []
	for i in count:
		var lv := maxi(1, avg + randi_range(-1, 1))
		enemies.append(Spirit.create(GameData.roll_wild(region_element(), null, avg), lv))
	return enemies


## 적 정령사: 평균 레벨 +1, 계약 정령 2~4마리 (첫 정령은 같은 속성 = 선봉)
func make_rival() -> Dictionary:
	var avg := summoner.level if summoner != null else average_party_level()
	var elements: Array = GameData.ELEMENT_NAMES.keys()
	var el := str(elements.pick_random())
	var m := Summoner.create_summoner(str(RIVAL_NAMES.pick_random()), el, avg + 1)
	var pool := GameData.wild_pool(false, avg)
	var same: Array = pool.filter(func(sid): return GameData.species[sid]["element"] == el)
	# 원작처럼 적 정령사는 자기 속성에 강한 속성(바람 > 불 > 풀 > 물 > 바람 에서 자기를 이기는 쪽)의 정령을 많이 데려온다
	var counter_el := ""
	for k in GameData.STRONG_AGAINST:
		if str(GameData.STRONG_AGAINST[k]) == el:
			counter_el = str(k)
	var counter: Array = pool.filter(func(sid): return GameData.species[sid]["element"] == counter_el)
	var spirits := [Spirit.create(str(same.pick_random()), avg)]
	var count := mini(4, 2 + floori(battles_won / 3.0))
	for i in count - 1:
		var src: Array = counter if (randf() < 0.55 and not counter.is_empty()) else pool
		spirits.append(Spirit.create(str(src.pick_random()), maxi(1, avg + randi_range(-1, 1))))
	return {"summoner": m, "party": spirits}


## kind: "wild" = 야생 정령 무리, "rival" = 적 정령사와 대결
func start_battle(kind: String = "wild") -> void:
	current_stage = {}
	current_encounter = []
	current_rival = {}
	if kind == "rival":
		current_rival = make_rival()
	else:
		current_encounter = make_encounter()
	_arm_enemies()
	heal_all()
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


# ================================================================ 스토리 (챕터 1)

func home_element() -> String:
	return summoner.element_id if summoner != null else "fire"


func rival_element() -> String:
	return str(NEUTRAL_OF.get(home_element(), "water"))


## 시작 속성이 강한 속성 (첫 스테이지에서 '상성 유리'를 보여 주는 상대)
func prey_element() -> String:
	return str(GameData.STRONG_AGAINST.get(home_element(), "grass"))


## 시작 속성에 강한 속성 (회색 결사가 쓰는 속성)
func strong_element() -> String:
	for el in GameData.STRONG_AGAINST:
		if GameData.STRONG_AGAINST[el] == home_element():
			return str(el)
	return "wind"


# ---------------------------------------------------------------- 챕터·지도 지점

func chapter_data(ci: int) -> Dictionary:
	if ci < 0 or ci >= GameData.chapters.size():
		return {}
	return GameData.chapters[ci]


func chapter_nodes(ci: int) -> Array:
	return chapter_data(ci).get("nodes", [])


## 챕터 지역의 속성: 1장 = 고향, 2장 = 다음 지역(라이벌 속성), 그 뒤는 데이터의 "region"
func chapter_element(ci: int) -> String:
	match str(chapter_data(ci).get("region", "home" if ci == 0 else "next")):
		"home":
			return home_element()
		"next":
			return rival_element()
		"strong":
			return strong_element()
		"prey":
			return prey_element()
	return home_element()


func region_element() -> String:
	return chapter_element(active_chapter)


func chapter_region_name(ci: int) -> String:
	return str(GameData.chapter1.get("regions", {}).get(chapter_element(ci), "???"))


func is_cleared(stage_id: String) -> bool:
	return cleared_stages.has(stage_id)


## 지점이 열렸는가: 챕터 첫 지점이거나, 이 지점으로 이어진 지점 중 하나를 지나왔으면 열림
func node_unlocked(ci: int, node: Dictionary) -> bool:
	if not chapter_unlocked(ci):
		return false
	if str(node.get("need_key", "")) != "" and not has_key(str(node["need_key"])):
		return false   # 소중한 물건이 있어야 갈 수 있는 곳
	var nodes := chapter_nodes(ci)
	if nodes.is_empty() or str(nodes[0]["id"]) == str(node["id"]):
		return true
	for o in nodes:
		var n: Dictionary = o
		if is_cleared(str(n["id"])) and (n.get("links", []) as Array).has(str(node["id"])):
			return true
	return false


func chapter_complete(ci: int) -> bool:
	for o in chapter_nodes(ci):
		var n: Dictionary = o
		if bool(n.get("goal", false)):
			return is_cleared(str(n["id"]))
	return false


func chapter_unlocked(ci: int) -> bool:
	return ci == 0 or (ci < GameData.chapters.size() and chapter_complete(ci - 1))


# ---------------------------------------------------------------- 채집 지점

const GATHER_COOLDOWN := 2   # 승리 이만큼 하고 오면 다시 채집

func gather_ready(n: Dictionary) -> bool:
	var key := "gather_" + str(n["id"])
	return not flags.has(key) or battles_won - int(flags[key]) >= GATHER_COOLDOWN


## 채집: drops에서 2~3개 ("@reg_mat" = 이 지역 속성 재료). 얻은 아이템 id 목록
func gather(n: Dictionary) -> Array:
	var got := []
	if not gather_ready(n):
		return got
	var drops: Array = n.get("drops", ["herb"])
	var count := 2 + randi() % 2
	for i in count:
		var iid := str(drops[randi() % drops.size()])
		if iid == "@reg_mat":
			iid = GameData.element_material(region_element())
		if GameData.items.has(iid):
			inventory.append(iid)
			got.append(iid)
	flags["gather_" + str(n["id"])] = battles_won
	mark_visited(str(n["id"]))
	return got


## 이벤트·상점·마을 지점을 지나간 것으로 기록
## 소중한 물건 (이야기 열쇠): 챕터 데이터 "key_items"에 정의, 가진 것은 flags["key_items"]
func has_key(kid: String) -> bool:
	return (flags.get("key_items", []) as Array).has(kid)


func give_key(kid: String) -> String:
	if not flags.has("key_items"):
		flags["key_items"] = []
	if not (flags["key_items"] as Array).has(kid):
		(flags["key_items"] as Array).append(kid)
	return "소중한 물건: %s" % GameData.key_item_name(kid)


## 이야기 지점(마을 등)의 한 번뿐인 보상: {"gold", "items", "key", "spirit": {species, level}}. 받은 줄 목록
func give_rewards(rw: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if int(rw.get("gold", 0)) > 0:
		gold += int(rw["gold"])
		lines.append("@gold:%d:보유 %d" % [int(rw["gold"]), gold])
	for item in rw.get("items", []):
		if GameData.items.has(str(item)):
			inventory.append(str(item))
	if str(rw.get("key", "")) != "":
		lines.append(give_key(str(rw["key"])))
	if rw.has("spirit"):
		var sd: Dictionary = rw["spirit"]
		var sp := Spirit.create(resolve_species(str(sd["species"])), int(sd.get("level", 1)))
		lines.append("%s 계약 완료 → %s" % [sp.display_name(), add_captured(sp)])
	save_game()
	return lines


## 두 지점이 길로 바로 이어져 있는가 (앞뒤 어느 쪽이든). 지도에서는 이어진 지점으로만 한 칸씩 이동한다.
func nodes_adjacent(ci: int, a_id: String, b_id: String) -> bool:
	if a_id == b_id:
		return true
	for o in chapter_nodes(ci):
		var n: Dictionary = o
		var id := str(n["id"])
		var links: Array = n.get("links", [])
		if (id == a_id and links.has(b_id)) or (id == b_id and links.has(a_id)):
			return true
	return false


## 의뢰 지점: 의뢰인의 부탁을 들으면(의뢰를 받으면) 지나간 곳이 되어 다음 지점이 열린다
func visit_quest(node: Dictionary) -> void:
	for o in quest_defs(node):
		accept_quest(o)
	mark_visited(str(node["id"]))


## 의뢰 지점의 상태: "" (아직 안 들음) / "active" / "ready" (보고할 수 있음) / "claimed"
func quest_node_state(node: Dictionary) -> String:
	var defs := quest_defs(node)
	if defs.is_empty():
		return "claimed"
	var q: Dictionary = defs[0]
	var st := quest_state(str(q["id"]))
	if st == "active" and quest_ready(q):
		return "ready"
	return st


func mark_visited(node_id: String) -> void:
	if not cleared_stages.has(node_id):
		cleared_stages.append(node_id)
	save_game()


# ---------------------------------------------------------------- 마을 의뢰

## 데이터의 의뢰 목록 (마을 지점의 "quests")
func quest_defs(node: Dictionary) -> Array:
	return node.get("quests", [])


func quest_state(qid: String) -> String:
	if not quests.has(qid):
		return ""
	return str((quests[qid] as Dictionary).get("state", ""))


func accept_quest(q: Dictionary) -> void:
	var qid := str(q["id"])
	if quests.has(qid):
		return
	quests[qid] = {"state": "active", "progress": 0, "el": resolve_element(str(q.get("element", "")))}
	save_game()


## 진행도 (0 ~ 목표). 지점 의뢰는 그 지점을 지나왔는지로 판단
func quest_progress(q: Dictionary) -> int:
	var qid := str(q["id"])
	if str(q.get("type", "")) == "clear":
		return 1 if is_cleared(str(q.get("target", ""))) else 0
	if not quests.has(qid):
		return 0
	return int((quests[qid] as Dictionary).get("progress", 0))


func quest_goal(q: Dictionary) -> int:
	return 1 if str(q.get("type", "")) == "clear" else int(q.get("count", 1))


func quest_ready(q: Dictionary) -> bool:
	return quest_state(str(q["id"])) == "active" and quest_progress(q) >= quest_goal(q)


## 계약(capture)·퇴치(defeat) 이벤트로 진행 중인 의뢰를 채운다
func quest_event(kind: String, el: String) -> void:
	for ci in GameData.chapters.size():
		for o in chapter_nodes(ci):
			for qo in quest_defs(o):
				var q: Dictionary = qo
				var qid := str(q["id"])
				if quest_state(qid) != "active" or str(q.get("type", "")) != kind:
					continue
				var st: Dictionary = quests[qid]
				var want := str(st.get("el", ""))
				if want == "" or want == el:
					st["progress"] = mini(quest_goal(q), int(st.get("progress", 0)) + 1)


## 보상 받기. 받은 보상 줄 목록을 반환 (골드는 "@gold:" 줄)
func claim_quest(q: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not quest_ready(q):
		return lines
	(quests[str(q["id"])] as Dictionary)["state"] = "claimed"
	var rw: Dictionary = q.get("reward", {})
	if int(rw.get("gold", 0)) > 0:
		gold += int(rw["gold"])
		lines.append("@gold:%d:의뢰 보상" % int(rw["gold"]))
	if str(rw.get("key", "")) != "":
		lines.append(give_key(str(rw["key"])))
	for item in rw.get("items", []):
		if GameData.items.has(str(item)):
			inventory.append(str(item))
			lines.append("의뢰 보상: %s" % GameData.equipment_desc(str(item)))
	save_game()
	return lines


## 의뢰 글의 {el}(속성 이름) 치환
func quest_text(q: Dictionary, key: String) -> String:
	var qid := str(q["id"])
	var el := str((quests[qid] as Dictionary).get("el", "")) if quests.has(qid) else resolve_element(str(q.get("element", "")))
	return fill_text(str(q.get(key, ""))).replace("{el}", GameData.element_name(el) if el != "" else "")


## 진행 중인 의뢰 요약 (지도 패널용)
func active_quest_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for ci in GameData.chapters.size():
		for o in chapter_nodes(ci):
			for qo in quest_defs(o):
				var q: Dictionary = qo
				if quest_state(str(q["id"])) == "active":
					var mark := " (보고 가능!)" if quest_ready(q) else ""
					out.append("%s %d/%d%s" % [quest_text(q, "title"), quest_progress(q), quest_goal(q), mark])
	return out


## 전투 승리 골드: 기본 + 쓰러뜨리거나 계약한 정령 레벨 합 × 3
func battle_gold(levels_total: int) -> int:
	return 10 + levels_total * 3


## 대화·이름 속 {player} {rival} {home} {guardian} {next} 치환
func fill_text(text: String) -> String:
	var ch: Dictionary = GameData.chapter1
	var guardian_id := str(GUARDIANS.get(home_element(), ""))
	var guardian_name := str(GameData.species[guardian_id]["name"]) if GameData.species.has(guardian_id) else "수호 정령"
	return text.replace("{player}", summoner.display_name() if summoner != null else DEFAULT_NAME) \
		.replace("{rival}", str(ch.get("rival_name", "세라"))) \
		.replace("{home}", str(ch.get("regions", {}).get(home_element(), "고향"))) \
		.replace("{next}", str(ch.get("next_regions", {}).get(home_element(), "새로운"))) \
		.replace("{guardian}", guardian_name) \
		.replace("{region}", chapter_region_name(active_chapter)) \
		.replace("{reg_guardian}", _species_name(str(GUARDIANS.get(region_element(), ""))))


func _species_name(sid: String) -> String:
	return str(GameData.species[sid]["name"]) if GameData.species.has(sid) else "수호 정령"


## 대화 화자(치환 전 원문: "{player}", "{rival}", "{guardian}", "촌장" …)의 초상화 키.
## 초상화가 없으면 "" → 대화창은 이름만 표시한다.
func speaker_portrait_key(raw_speaker: String) -> String:
	match raw_speaker:
		"":
			return ""
		"{player}":
			return "summoner_%s" % home_element()
		"{rival}":
			return "summoner_%s" % rival_element()
		"{guardian}":
			return str(GUARDIANS.get(home_element(), ""))
		"{reg_guardian}":
			return str(GUARDIANS.get(region_element(), ""))
	var table: Dictionary = GameData.speaker_portrait_table()
	return resolve_portrait(str(table.get(raw_speaker, "")))


## 초상화 표식: "@summoner_reg" = 그 지역 속성 정령사, "@harin_reg" = 그 지역 속성 하린
func resolve_portrait(key: String) -> String:
	match key:
		"@summoner_reg":
			return "summoner_%s" % region_element()
		"@harin_reg":
			return "npc_harin_%s" % region_element()
	return key


func home_region_name() -> String:
	return fill_text("{home}")


## "@home_a" 같은 표식을 실제 정령 id로 바꾼다.
func resolve_species(token: String) -> String:
	match token:
		"@home_a":
			return str(FAMILIES[home_element()][0])
		"@home_b":
			return str(FAMILIES[home_element()][1])
		"@rival_a":
			return str(FAMILIES[rival_element()][0])
		"@rival_b":
			return str(FAMILIES[rival_element()][1])
		"@reg_a":
			return str(FAMILIES[region_element()][0])
		"@reg_b":
			return str(FAMILIES[region_element()][1])
		"@reg_guardian":
			return str(GUARDIANS[region_element()])
		"@prey_a":
			return str(FAMILIES[prey_element()][0])
		"@prey_b":
			return str(FAMILIES[prey_element()][1])
		"@strong_a":
			return str(FAMILIES[strong_element()][0])
		"@strong_b":
			return str(FAMILIES[strong_element()][1])
		"@guardian":
			return str(GUARDIANS[home_element()])
		"@any":
			var pool := GameData.wild_pool(false, summoner.level if summoner != null else 1)
			return str(pool[randi() % pool.size()])
	return token


func resolve_element(token: String) -> String:
	match token:
		"@home":
			return home_element()
		"@rival":
			return rival_element()
		"@strong":
			return strong_element()
		"@prey":
			return prey_element()
		"@reg":
			return region_element()
	return token


## 월드맵 미리보기용 적 구성 설명
func describe_stage_enemies(stage: Dictionary) -> String:
	var parts := PackedStringArray()
	if stage.has("guardian"):
		var gid := resolve_species(str(stage["guardian"]["species"]))
		parts.append("수호 정령 %s Lv.%d" % [GameData.species[gid]["name"], int(stage["guardian"]["level"])])
	var sm = stage.get("summoner", null)
	if typeof(sm) == TYPE_DICTIONARY:
		var nm := str(sm["name"])
		nm = fill_text("{rival}") if nm == "@rival" else nm
		parts.append("정령사 %s (%s) + 정령 %d" % [nm, GameData.element_name(resolve_element(str(sm["element"]))), (sm["party"] as Array).size()])
	var wild := 0
	for e in stage.get("enemies", []):
		wild += 1
	if wild > 0:
		parts.append("야생 정령 %d" % wild)
	return " · ".join(parts)


## 월드맵 미리보기용 적 초상화 목록: [{"key": 초상화 키 ("" = 무작위 정령), "boss": bool}]
## 수호 정령 → 적 정령사 → 정령사의 정령 → 야생 정령 순. 무작위(@any)는 key ""로 둔다.
func stage_preview(stage: Dictionary) -> Array:
	var out := []
	if stage.has("guardian"):
		out.append({"key": resolve_species(str(stage["guardian"]["species"])), "boss": true})
	var sm = stage.get("summoner", null)
	if typeof(sm) == TYPE_DICTIONARY:
		var pkey := resolve_portrait(str(sm.get("portrait", "")))
		out.append({"key": pkey if pkey != "" else "summoner_%s" % resolve_element(str(sm["element"])), "boss": true})
		for e in sm["party"]:
			out.append({"key": _preview_species(str(e["species"])), "boss": false})
	for e in stage.get("enemies", []):
		out.append({"key": _preview_species(str(e["species"])), "boss": false})
	return out


func _preview_species(token: String) -> String:
	return "" if token == "@any" else resolve_species(token)


## 적 레벨 보정: 정령사 레벨 − 스테이지 권장 레벨 (원작처럼 적이 정령사 레벨을 따라간다).
## 정령사를 키우면 적도 강해지고, 정령사가 낮으면 적도 약해진다. 1-1 고정 튜토리얼(처음)은 보정 없음.
func stage_level_offset(stage: Dictionary) -> int:
	if summoner == null or not stage.has("rec_level"):
		return 0
	if not (stage.get("script", []) as Array).is_empty() and not is_cleared(str(stage.get("id", ""))):
		return 0
	# 차이의 절반만큼, 최대 ±3 (모바일 호흡에 맞춰 원작보다 완만하게)
	return clampi(int(round(float(summoner.level - int(stage["rec_level"])) * 0.5)), -3, 3)


## 스테이지가 정한 모습 그대로 레벨만 보정한 정령 (레벨 보정으로 진화형이 되지 않게)
func _scaled_spirit(sid: String, base_lv: int, off: int) -> Spirit:
	var s := Spirit.create(sid, base_lv)
	if off != 0:
		s.level = maxi(1, base_lv + off)
		s.full_heal()
	return s


## 적도 도구를 쓴다: 정령은 30%, 적 정령사는 늘 회복약 하나 (원작처럼 적도 아이템 사용)
func _arm_enemies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var list: Array = current_encounter.duplicate()
	if not current_rival.is_empty():
		list.append_array(current_rival["party"])
		var m: Spirit = current_rival["summoner"]
		if m.free_slot() >= 0:
			m.items[m.free_slot()] = "herb_potion" if m.level < 12 else "herb_potion2"
	for o in list:
		var sp: Spirit = o
		if sp.free_slot() >= 0 and rng.randf() < 0.3:
			sp.items[sp.free_slot()] = "herb_potion" if rng.randf() < 0.6 else GameData.random_tool(rng)


## 사냥터: 몇 번이든 다시 할 수 있는 야생 전투 (성장용). 적은 정령사 레벨을 따라가고, 이길 때마다 골드.
## 맵은 매번 새로 (같은 사냥터라도 지형이 바뀜)
func start_hunt(node: Dictionary) -> void:
	current_rival = {}
	current_encounter = []
	var base := summoner.level if summoner != null else average_party_level()
	var count := 3 + (1 if randf() < 0.5 else 0)
	for i in count:
		var lv := maxi(1, base + int(node.get("level_bonus", 0)) + randi_range(-1, 1))
		current_encounter.append(Spirit.create(GameData.roll_wild(region_element(), null, base), lv))
	current_stage = {"id": str(node["id"]), "name": fill_text(str(node["name"])), "guardian": null, "terrain": {},
		"enemy_cells": [], "script": [], "map": str(node.get("map", "")), "hunt": true}
	if str(current_stage["map"]) == "":
		current_stage.erase("map")
	_arm_enemies()
	heal_all()
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


## 스테이지 전투 시작: 적 구성을 만들어 전투 씬으로
func start_stage(stage: Dictionary) -> void:
	current_encounter = []
	current_rival = {}
	var off := stage_level_offset(stage)
	for e in stage.get("enemies", []):
		current_encounter.append(_scaled_spirit(resolve_species(str(e["species"])), int(e["level"]), off))
	var sm = stage.get("summoner", null)
	if typeof(sm) == TYPE_DICTIONARY:
		var nm := str(sm["name"])
		if nm == "@rival":
			nm = fill_text("{rival}")
		var m := Summoner.create_summoner(nm, resolve_element(str(sm["element"])), maxi(1, int(sm["level"]) + off))
		var party_list := []
		for e in sm["party"]:
			party_list.append(_scaled_spirit(resolve_species(str(e["species"])), int(e["level"]), off))
		current_rival = {"summoner": m, "party": party_list}
	var guardian = null
	if stage.has("guardian"):
		guardian = _scaled_spirit(resolve_species(str(stage["guardian"]["species"])), int(stage["guardian"]["level"]), off)
	current_stage = {"id": str(stage["id"]), "name": str(stage["name"]), "guardian": guardian,
		"terrain": stage.get("terrain", {}), "enemy_cells": [], "script": []}
	for e in stage.get("enemies", []):
		var cell = e.get("cell", null)
		current_stage["enemy_cells"].append(Vector2i(int(cell[0]), int(cell[1])) if typeof(cell) == TYPE_ARRAY else Vector2i(-1, -1))
	# 고정 튜토리얼 스크립트는 처음 깰 때만
	if not is_cleared(str(stage["id"])):
		current_stage["script"] = stage.get("script", [])
	if (current_stage["script"] as Array).is_empty():
		_arm_enemies()
	heal_all()
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


## 스테이지 클리어 처리. 첫 클리어면 보상. 보상 메시지 반환.
func complete_stage(stage_id: String) -> Array[String]:
	var lines: Array[String] = []
	var found := GameData.find_node(stage_id)
	if found.is_empty():
		# 이벤트 속 전투 등: 지점으로만 기록
		if not is_cleared(stage_id):
			cleared_stages.append(stage_id)
		save_game()
		return lines
	var stage: Dictionary = found["node"]
	if str(stage.get("type", "")) == "hunt":
		# 사냥터: 이길 때마다 골드 (첫 클리어 표시는 지점 열기용)
		if not is_cleared(stage_id):
			cleared_stages.append(stage_id)
		var g := int(stage.get("gold", 30)) + summoner.level * 2
		gold += g
		lines.append("@gold:%d:사냥 보상" % g)
		save_game()
		return lines
	if not is_cleared(stage_id):
		cleared_stages.append(stage_id)
		lines.append("스테이지 %s 첫 클리어!" % stage_id)
		var rw: Dictionary = stage.get("rewards", {})
		for item in rw.get("items", []):
			if GameData.items.has(str(item)):
				inventory.append(str(item))
				lines.append("클리어 보상: %s" % GameData.equipment_desc(str(item)))
		if int(rw.get("gold", 0)) > 0:
			gold += int(rw["gold"])
			lines.append("@gold:%d:첫 클리어 보상" % int(rw["gold"]))
		pending_dialogue = str(stage.get("dialogue_post", ""))
	save_game()
	return lines
