extends Control
## 모험 지도.
##  - 대륙 지도: 네 속성 지역 + 가운데 무색의 도시. 챕터마다 한 지역을 여행한다. (1장 = 고향, 2장 = 다음 지역 …)
##  - 지역 지도: 지점(전투·보스·이벤트·상점·마을)을 길로 이은 지도. 지나온 지점과 이어진 곳이 열린다.
##    상점·마을은 몇 번이고 다시 들를 수 있고, 이벤트는 한 번만.
## 대화(프롤로그 / 스테이지 전후 / 챕터 시작·끝)도 여기서 띄운다.

const MAP_TOP := 120.0
const PANEL_HEIGHT := 470.0
const NODE_RADIUS := 34.0   # 누르는 범위
const DOT_RADIUS := 14.0    # 지점 빛 점 크기
const ICON_SIZE := 72.0
## 대륙 지도에서 각 속성 지역의 위치 (지도 영역 비율)
const REGION_POS := {"wind": Vector2(0.27, 0.2), "fire": Vector2(0.75, 0.27), "water": Vector2(0.72, 0.76), "grass": Vector2(0.26, 0.72)}
const CITY_POS := Vector2(0.5, 0.48)
## 세계 지도 지점 (docs/world_design.md). 비율 위치 = 세계 지도 그림(WORLD_IMAGE) 기준
## 1·2장에 쓰는 곳(네 속성 지역 + 무색의 도시)만 위치를 정했고, 나머지는 "hidden" = 구름으로 가림 (위치는 나중에 정함)
const WORLD_IMAGE := "res://assets/ui/world_map.jpg"
const WORLD_SPOTS := {
	"wind": {"p": Vector2(0.5, 0.23), "biome": "wind"},
	"fire": {"p": Vector2(0.72, 0.73), "biome": "fire"},
	"grass": {"p": Vector2(0.2, 0.7), "biome": "grass"},
	"water": {"p": Vector2(0.285, 0.215), "biome": "water"},
	"city": {"p": Vector2(0.33, 0.36), "biome": "city", "name": "무색의 도시", "ch": 2, "desc": "네 지역이 만나는 루미나 대륙 한가운데 도시. 정령사 협회가 있다. (2장 끝)"},
	"port": {"p": Vector2(0.12, 0.45), "hidden": true, "biome": "city", "name": "물보라 항구", "ch": 3, "desc": "대륙 동쪽 끝 항구. 바다 건너 세렌 대륙으로 가는 배가 뜬다."},
	"waste": {"p": Vector2(0.82, 0.43), "hidden": true, "biome": "ash", "name": "잿빛 황야", "ch": 3, "desc": "실이 말라 버린 세렌 대륙의 메마른 땅. 정령이 거의 없다."},
	"fort": {"p": Vector2(0.565, 0.57), "hidden": true, "biome": "ash", "name": "회색 결사의 성채", "ch": 3, "desc": "끊어진 실을 모으는 회색 결사의 본거지."},
	"maze": {"p": Vector2(0.745, 0.17), "hidden": true, "biome": "dungeon", "name": "실타래 미궁", "ch": 4, "desc": "끊어진 실이 모두 흘러드는 지하 미궁. 층마다 다른 속성이 엉켜 있다."},
	"temple": {"p": Vector2(0.595, 0.37), "hidden": true, "biome": "temple", "name": "원초의 신전", "ch": 5, "desc": "하늘에 떠 있는 섬. 여신이 처음 실을 짠 곳."},
}
const WORLD_ROUTES := [["city", "wind"], ["city", "fire"], ["city", "grass"], ["city", "water"], ["wind", "fire"], ["fire", "water"],
	["water", "grass"], ["grass", "wind"], ["city", "port"], ["port", "waste"], ["waste", "fort"], ["fort", "maze"], ["maze", "temple"]]
## 아직 정하지 않은 곳을 가리는 구름 [중심(비율), 반지름(지도 높이 비율)]
const WORLD_CLOUDS := [[Vector2(0.84, 0.36), 0.2], [Vector2(0.92, 0.55), 0.13], [Vector2(0.6, 0.44), 0.15], [Vector2(0.74, 0.13), 0.12],
	[Vector2(0.62, 0.08), 0.08], [Vector2(0.1, 0.46), 0.09], [Vector2(0.95, 0.15), 0.08]]
var _world_tex: Texture2D = null
var world_off := Vector2.ZERO
var _press_pos := Vector2.ZERO
var _dragging := false
var _pressing := false
const TYPE_LABEL := {"battle": "전투", "boss": "수호", "event": "?", "shop": "상점", "town": "마을", "gather": "채집", "hunt": "사냥", "quest": "의뢰"}
const TYPE_COLOR := {
	"battle": Color(0.72, 0.32, 0.3), "boss": Color(0.85, 0.2, 0.35), "event": Color(0.55, 0.4, 0.8),
	"shop": Color(0.85, 0.65, 0.25), "town": Color(0.3, 0.65, 0.45), "gather": Color(0.45, 0.7, 0.3), "hunt": Color(0.78, 0.5, 0.28),
	"quest": Color(0.9, 0.72, 0.3),
}

var mode := "region"          # "continent" | "region"
var chapter := 0              # 보고 있는 챕터 (지역)
var selected := 0             # 지역 지도에서 고른 지점 번호
var selected_region := ""     # 대륙 지도에서 고른 속성
var time := 0.0
var font: Font
var _busy := false
var token_pos := Vector2.ZERO  # 지도 위 정령사 말 (그리기 좌표)
var _walking := false          # 말이 걸어가는 중 (통통 걷기)

var panel_box: VBoxContainer
var panel_foot: VBoxContainer
var info_panel: PanelContainer
var title_label: Label
var overlay: Control = null
var gold_holder: Control       # 오른쪽 위 골드 표시 자리


func _ready() -> void:
	theme = GameData.theme
	font = GameData.ui_font
	chapter = clampi(GameState.active_chapter, 0, maxi(0, GameData.chapters.size() - 1))
	mode = str(GameState.flags.get("map_mode", "region"))
	selected_region = GameState.chapter_element(chapter)
	_build_ui()
	_enter_mode(mode)
	_run_entry_dialogues()


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


# ---------------------------------------------------------------- 진행·대화

func _nodes() -> Array:
	return GameState.chapter_nodes(chapter)


func _node_id(i: int) -> String:
	return str(_nodes()[i]["id"])


## 처음 들어왔을 때 프롤로그, 돌아왔을 때 클리어 대화, 챕터 시작/끝 대화
func _run_entry_dialogues() -> void:
	_busy = true
	if not bool(GameState.flags.get("prologue_seen", false)):
		GameState.flags["prologue_seen"] = true
		GameState.save_game()
		await _play("prologue")
	if GameState.pending_dialogue != "":
		var key := GameState.pending_dialogue
		GameState.pending_dialogue = ""
		await _play(key)
	# 1장을 다 깼으면: 대륙 지도가 열린다
	if GameState.chapter_complete(0) and not bool(GameState.flags.get("demo_end_seen", false)):
		GameState.flags["demo_end_seen"] = true
		GameState.save_game()
		await _play("demo_end")
		if GameData.chapters.size() > 1:
			selected_region = GameState.chapter_element(1)
			_enter_mode("continent")
	# 그 밖의 챕터 끝
	for ci in range(1, GameData.chapters.size()):
		var end_key := str(GameState.chapter_data(ci).get("end", ""))
		if end_key != "" and GameState.chapter_complete(ci) and not bool(GameState.flags.get("end_seen_%d" % ci, false)):
			GameState.flags["end_seen_%d" % ci] = true
			GameState.save_game()
			await _play(end_key)
	await _play_chapter_intro()
	_busy = false
	_rebuild_panel()


func _play_chapter_intro() -> void:
	if mode != "region":
		return
	var key := str(GameState.chapter_data(chapter).get("intro", ""))
	if key != "" and not bool(GameState.flags.get("intro_seen_%d" % chapter, false)):
		GameState.flags["intro_seen_%d" % chapter] = true
		GameState.save_game()
		await _play(key)


func _play(key: String) -> void:
	var box := DialogueBox.play(self, key)
	if box != null:
		await box.finished


func _enter_mode(m: String) -> void:
	mode = m
	GameState.flags["map_mode"] = m
	if m == "continent":
		_center_world_on(GameState.chapter_element(GameState.active_chapter))
	if m == "region":
		GameState.active_chapter = chapter
		selected = _default_node()
		token_pos = _node_pos(_token_node())
	_update_title()
	_rebuild_panel()


## 처음 고를 지점: 아직 안 지나간 열린 지점, 없으면 말이 있는 곳
func _default_node() -> int:
	var nodes := _nodes()
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		var t := str(n.get("type", "battle"))
		if GameState.node_unlocked(chapter, n) and not GameState.is_cleared(str(n["id"])) and t != "shop" and t != "town" and t != "gather" \
				and GameState.nodes_adjacent(chapter, _token_id(), str(n["id"])):
			return i
	return _token_node()


## 지점 종류에 맞는 작은 그림 표식 (원작 지도처럼 신전·마을·집·숲·산·이정표 등)
func _draw_landmark(t: String, p: Vector2, i: int) -> void:
	var c := p + Vector2(0, -8)
	match t:
		"quest":
			_draw_house(c, Color8(176, 74, 58))
		"town":
			_draw_house(c + Vector2(-16, 4), Color8(120, 80, 150))
			_draw_house(c + Vector2(14, 6), Color8(176, 74, 58))
			draw_rect(Rect2(c + Vector2(-3, -26), Vector2(10, 34)), Color8(180, 80, 70))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -26), c + Vector2(2, -38), c + Vector2(9, -26)]), Color8(120, 60, 60))
		"boss":
			draw_rect(Rect2(c + Vector2(-26, 2), Vector2(52, 6)), Color8(150, 140, 170))
			for k in 6:
				draw_rect(Rect2(c + Vector2(-22 + k * 8, -14), Vector2(4, 16)), Color8(190, 180, 210))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-28, -14), c + Vector2(0, -30), c + Vector2(28, -14)]), Color8(130, 110, 170))
		"shop":
			draw_rect(Rect2(c + Vector2(-12, -6), Vector2(24, 12)), Color8(150, 100, 60))
			draw_circle(c + Vector2(-7, 8), 4.0, Color8(80, 60, 40))
			draw_circle(c + Vector2(7, 8), 4.0, Color8(80, 60, 40))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -6), c + Vector2(0, -18), c + Vector2(14, -6)]), Color8(224, 204, 156))
		"event":
			draw_line(c + Vector2(0, 12), c + Vector2(0, -22), Color8(110, 76, 44), 3.0)
			draw_rect(Rect2(c + Vector2(-2, -20), Vector2(18, 6)), Color8(170, 124, 76))
			draw_rect(Rect2(c + Vector2(-16, -12), Vector2(16, 6)), Color8(170, 124, 76))
		"gather":
			draw_circle(c + Vector2(0, 4), 16.0, Color8(80, 100, 150))
			draw_circle(c + Vector2(0, 4), 14.0, Color8(120, 150, 200))
			for k in 5:
				draw_line(c + Vector2(-12 + k * 6, 4), c + Vector2(-12 + k * 6, -10), Color8(70, 120, 60), 2.0)
		_:
			var el := GameState.chapter_element(chapter)
			var k := "tree"
			match el:
				"fire":
					k = "volcano" if i % 2 == 0 else "mountain"
				"wind":
					k = "mesa"
				_:
					k = "tree" if (i % 3 != 0 or t == "hunt") else "mountain"
			for o in [Vector2(-12, 2), Vector2(10, -2), Vector2(0, 6)]:
				WorldArt.draw_deco(self, {"k": k, "p": c + o, "s": 1.0}, time)


func _draw_house(hp: Vector2, roof: Color) -> void:
	draw_rect(Rect2(hp + Vector2(-9, -4), Vector2(18, 13)), Color8(232, 214, 176))
	draw_rect(Rect2(hp + Vector2(-2, 2), Vector2(4, 7)), Color8(90, 60, 40))
	draw_colored_polygon(PackedVector2Array([hp + Vector2(-12, -3), hp + Vector2(0, -14), hp + Vector2(12, -3)]), roof)


## 정령사 말이 서 있는 지점 id
func _token_id() -> String:
	var nodes := _nodes()
	return str(nodes[_token_node()]["id"]) if not nodes.is_empty() else ""


## 정령사 말이 서 있는 지점 번호
func _token_node() -> int:
	var nid := str(GameState.flags.get("pos_%d" % chapter, ""))
	var nodes := _nodes()
	for i in nodes.size():
		if str(nodes[i]["id"]) == nid:
			return i
	return 0


func _update_title() -> void:
	if mode == "continent":
		title_label.text = "대륙 지도"
	else:
		title_label.text = "%s\n%s" % [str(GameState.chapter_data(chapter).get("title", "")), GameState.chapter_region_name(chapter)]
	if gold_holder != null:
		UIKit.clear(gold_holder)
		gold_holder.add_child(UIKit.gold_badge(GameState.gold, 22))


# ---------------------------------------------------------------- 그리기

## 가로 화면이면 정보 패널을 오른쪽 세로 칸으로
func _landscape() -> bool:
	var vp := get_viewport_rect().size
	return vp.x > vp.y


func _panel_w() -> float:
	return clampf(get_viewport_rect().size.x * 0.42, 560.0, 760.0)


## 지도가 그려지는 영역 (패널을 뺀 곳)
func _area_rect() -> Rect2:
	var vp := get_viewport_rect().size
	if _landscape():
		return Rect2(Vector2(40, MAP_TOP + 40), Vector2(vp.x - _panel_w() - 80, vp.y - MAP_TOP - 80))
	return Rect2(Vector2(40, MAP_TOP + 40), Vector2(vp.x - 80, vp.y - PANEL_HEIGHT - MAP_TOP - 90))


## 지점 배치 영역: 지도 영역 안에서 세로 화면과 같은 비율(가로:세로 ≈ 0.95)로 맞춰 지점이 겹치지 않게
func _map_rect() -> Rect2:
	var a := _area_rect()
	var ratio := 0.95
	var w := minf(a.size.x, a.size.y * ratio)
	var h := minf(a.size.y, w / ratio)
	return Rect2(a.position + (a.size - Vector2(w, h)) * 0.5, Vector2(w, h))


func _node_pos(i: int) -> Vector2:
	var nodes := _nodes()
	if nodes.is_empty():
		return Vector2.ZERO
	var r := _map_rect()
	var mp: Array = nodes[clampi(i, 0, nodes.size() - 1)].get("pos", [0.5, 0.5])
	return r.position + Vector2(float(mp[0]) * r.size.x, float(mp[1]) * r.size.y)


func _region_pos(el: String) -> Vector2:
	return _world_pos(el)


## 세계 지도 크기 (화면보다 크게 — 끌어서 본다)
func _world_size() -> Vector2:
	var a := _area_rect()
	var h := maxf(a.size.y * 1.15, 760.0)
	return Vector2(h * 1998.0 / 1116.0, h)     # 세계 지도 그림 비율 그대로


func _world_pos(id: String) -> Vector2:
	var f: Vector2 = (WORLD_SPOTS.get(id, {"p": Vector2(0.25, 0.5)}) as Dictionary)["p"]
	return _area_rect().position + f * _world_size() - world_off


func _clamp_world() -> void:
	var a := _area_rect()
	var ws := _world_size()
	world_off.x = clampf(world_off.x, -40.0, maxf(-40.0, ws.x - a.size.x + 40.0))
	world_off.y = clampf(world_off.y, -40.0, maxf(-40.0, ws.y - a.size.y + 40.0))


func _center_world_on(id: String) -> void:
	var a := _area_rect()
	var f: Vector2 = (WORLD_SPOTS.get(id, {"p": Vector2(0.25, 0.5)}) as Dictionary)["p"]
	world_off = f * _world_size() - a.size * 0.5
	_clamp_world()


## 이 속성 지역을 여행하는 챕터 번호 (없으면 -1)
func _chapter_of_region(el: String) -> int:
	for ci in GameData.chapters.size():
		if GameState.chapter_element(ci) == el:
			return ci
	return -1


func _draw() -> void:
	var vp := get_viewport_rect().size
	if mode == "continent":
		_draw_continent(vp)
	else:
		_draw_region(vp)


## 원작풍 세계 지도 그림 (지도 화면 크기·챕터가 바뀔 때만 새로 만든다)
var _bg_tex: ImageTexture = null
var _bg_key := ""
var _decos: Array = []


func _ensure_bg(key: String, vp: Vector2, make: Callable) -> void:
	if key == _bg_key and _bg_tex != null:
		return
	_bg_key = key
	make.call(vp)


func _draw_region(vp: Vector2) -> void:
	var el := GameState.chapter_element(chapter)
	var nodes := _nodes()
	_ensure_bg("r%d_%d_%d" % [chapter, int(vp.x), int(vp.y)], vp, func(v: Vector2):
		_bg_tex = WorldArt.region_texture(v, el, 1000 + chapter * 17)
		var avoid := []
		for i in nodes.size():
			avoid.append(_node_pos(i))
		_decos = WorldArt.region_decos(v, el, avoid, 2000 + chapter))
	draw_texture_rect(_bg_tex, Rect2(Vector2.ZERO, vp), false)
	for d in _decos:
		WorldArt.draw_deco(self, d, time)
	WorldArt.draw_frame(self, _area_rect().grow(26.0))
	# 지역 이름 (지도 위 왼쪽 위 띠)
	var rname := str(GameData.chapter1.get("regions", {}).get(el, el))
	var ar := _area_rect()
	draw_rect(Rect2(ar.position + Vector2(-10, -14), Vector2(font.get_string_size(rname, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 30, 40)), Color(0.32, 0.2, 0.1, 0.85))
	draw_string(font, ar.position + Vector2(4, 16), rname, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.92, 0.72))
	# 길: 구불구불한 흙길 점선
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		for l in n.get("links", []):
			var j := _index_of(str(l))
			if j < 0 or j < i:
				continue
			var open := GameState.node_unlocked(chapter, nodes[j]) and GameState.node_unlocked(chapter, n)
			_draw_trail(_node_pos(i), _node_pos(j), Color(0.42, 0.28, 0.14, 0.95) if open else Color(0.3, 0.3, 0.32, 0.5))
	# 지점
	var pulse := 0.5 + 0.5 * sin(time * 4.0)
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		var p := _node_pos(i)
		var t := str(n.get("type", "battle"))
		var unlocked := GameState.node_unlocked(chapter, n)
		var done := GameState.is_cleared(str(n["id"]))
		var here := i == _token_node()
		# 원작풍: 지점 그림 표식 + 이름판
		#  보석: 초록 = 갈 수 있는 곳, 빨강 = 못 가는 곳 (지금 서 있는 곳은 보석 없음)
		#  글자: 빨강 = 아직 할 일이 있는 곳, 검정 = 지금 있는 곳·끝낸 곳
		_draw_landmark(t, p, i)
		var label := GameState.fill_text(str(n.get("name", "")))
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var pw := tw + 44.0
		var pr := Rect2(p + Vector2(-pw * 0.5, 12), Vector2(pw, 26))
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color8(214, 214, 222)
		plate.border_color = Color8(132, 124, 178) if i != selected else Color(1.0, 0.8, 0.25).lerp(Color8(132, 124, 178), 0.4 * pulse)
		plate.set_border_width_all(3)
		plate.set_corner_radius_all(13)
		plate.shadow_color = Color(0.3, 0.22, 0.16, 0.8)
		plate.shadow_size = 1
		plate.shadow_offset = Vector2(2, 3)
		draw_style_box(plate, pr)
		if not here:
			var gem := pr.position + Vector2(14, 13)
			draw_circle(gem, 8.0, Color8(60, 56, 80))
			draw_circle(gem, 6.0, Color8(70, 190, 80) if unlocked else Color8(214, 52, 62))
			draw_circle(gem + Vector2(-2.5, -2.5), 1.8, Color(1, 1, 1, 0.85))
		# 말이 바로 갈 수 있는 곳 = 이름판 아래 작은 화살표가 깜빡임
		if unlocked and not here and GameState.nodes_adjacent(chapter, _token_id(), str(n["id"])):
			var ax := pr.end.x - 10.0
			var ay := pr.position.y + 13.0
			draw_colored_polygon(PackedVector2Array([Vector2(ax - 5, ay - 5), Vector2(ax + 1, ay), Vector2(ax - 5, ay + 5)]), Color(0.45, 0.4, 0.65, 0.5 + 0.5 * pulse))
		var tc := Color8(30, 26, 34) if (here or done) else Color8(200, 36, 40)
		draw_string(font, pr.position + Vector2(28, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, tc)
	# 정령사 말
	var tex := GameData.sprite_for(GameState.summoner)
	var bob := sin(time * 3.0) * 3.0
	if tex != null:
		if _walking:
			# 걷기: 통통 뛰며 좌우로 기울기
			var st := fposmod(time * 6.0, 1.0)
			var foot := token_pos + Vector2(-34, 4)
			draw_set_transform(foot, (0.1 if int(time * 6.0) % 2 == 0 else -0.1) * sin(st * PI), Vector2.ONE)
			draw_texture_rect(tex, Rect2(Vector2(-26, -52 - absf(sin(st * PI)) * 9.0), Vector2(52, 52)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(tex, Rect2(token_pos + Vector2(-60, -48 + bob), Vector2(52, 52)), false)
	else:
		draw_circle(token_pos + Vector2(-34, -20 + bob), 12.0, UIKit.GOLD)


func _draw_continent(vp: Vector2) -> void:
	var ws := _world_size()
	var origin := _area_rect().position - world_off
	if _world_tex == null:
		_world_tex = load(WORLD_IMAGE)
	draw_rect(Rect2(Vector2.ZERO, vp), Color8(22, 60, 130))
	draw_texture_rect(_world_tex, Rect2(origin, ws), false)
	# 길 (정한 곳끼리만)
	for rt in WORLD_ROUTES:
		var a := str(rt[0])
		var b := str(rt[1])
		if _spot_hidden(a) or _spot_hidden(b):
			continue
		var open := _spot_open(a) and _spot_open(b)
		_draw_world_trail(_world_pos(a), _world_pos(b), open)
	# 아직 정하지 않은 곳 = 구름
	for c in WORLD_CLOUDS:
		_draw_cloud(origin + (c[0] as Vector2) * ws, float(c[1]) * ws.y, (c[0] as Vector2).x * 10.0)
	# 지점: 지역 지도와 같은 이름판 (보석 초록 = 갈 수 있음 / 빨강 = 못 감, 글자 검정 = 지금 있는 곳·끝낸 곳 / 빨강 = 아직)
	var pulse := 0.5 + 0.5 * sin(time * 4.0)
	var here_id := GameState.chapter_element(GameState.active_chapter)
	for id in WORLD_SPOTS:
		if _spot_hidden(id):
			continue
		var p := _world_pos(id)
		var open := _spot_open(id)
		var done := _spot_done(id)
		var here: bool = id == here_id
		draw_circle(p, 7.0, Color8(255, 240, 160))
		draw_arc(p, 7.0, 0.0, TAU, 16, Color8(120, 80, 20), 2.0)
		var label := _spot_name(id)
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var pr := Rect2(p + Vector2(-(tw + 46.0) * 0.5, 10), Vector2(tw + 46.0, 30))
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color8(214, 214, 222)
		plate.border_color = Color8(132, 124, 178) if id != selected_region else Color(1.0, 0.8, 0.25).lerp(Color8(132, 124, 178), 0.4 * pulse)
		plate.set_border_width_all(3)
		plate.set_corner_radius_all(15)
		plate.shadow_color = Color(0.1, 0.08, 0.06, 0.8)
		plate.shadow_size = 1
		plate.shadow_offset = Vector2(2, 3)
		draw_style_box(plate, pr)
		if not here:
			var gem := pr.position + Vector2(15, 15)
			draw_circle(gem, 8.5, Color8(60, 56, 80))
			draw_circle(gem, 6.5, Color8(70, 190, 80) if open or done else Color8(214, 52, 62))
			draw_circle(gem + Vector2(-2.5, -2.5), 2.0, Color(1, 1, 1, 0.85))
		var tc := Color8(30, 26, 34) if (here or done) else Color8(200, 36, 40)
		draw_string(font, pr.position + Vector2(30, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, tc)
	# 지금 여행 중인 지역에 정령사 말
	var tex := GameData.sprite_for(GameState.summoner)
	var hp := _world_pos(here_id)
	var bob := sin(time * 3.0) * 3.0
	if tex != null:
		draw_texture_rect(tex, Rect2(hp + Vector2(-64, -50 + bob), Vector2(52, 52)), false)
	WorldArt.draw_frame(self, _area_rect().grow(26.0))
	_draw_text("끌어서 지도 보기", _area_rect().position + Vector2(_area_rect().size.x * 0.5, _area_rect().size.y + 18), 16, Color(1, 1, 1, 0.6))


## 세계 지도의 길: 밝은 점선 (갈 수 없으면 흐리게)
func _draw_world_trail(a: Vector2, b: Vector2, open: bool) -> void:
	var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * a.distance_to(b) * 0.08
	var n := int(a.distance_to(b) / 16.0) + 2
	for i in n:
		var k := float(i) / float(n - 1)
		var p := a.lerp(mid, k).lerp(mid.lerp(b, k), k)
		draw_circle(p, 4.0, Color8(90, 60, 30, 230 if open else 110))
		draw_circle(p, 2.6, Color8(250, 235, 190, 255 if open else 120))


## 뭉게구름: 흰 원 여러 개 + 아래 그림자, 천천히 일렁임
func _draw_cloud(c: Vector2, r: float, salt: float) -> void:
	var puffs := [Vector2(0, 0), Vector2(-0.55, 0.12), Vector2(0.55, 0.1), Vector2(-0.25, -0.3), Vector2(0.3, -0.28), Vector2(-0.85, 0.3), Vector2(0.85, 0.28), Vector2(0, 0.32)]
	var drift := Vector2(sin(time * 0.3 + salt) * 6.0, cos(time * 0.25 + salt) * 3.0)
	for k in puffs.size():
		var pp: Vector2 = c + drift + (puffs[k] as Vector2) * r
		draw_circle(pp + Vector2(0, r * 0.12), r * 0.46, Color(0.55, 0.6, 0.75, 0.55))
	for k in puffs.size():
		var pp: Vector2 = c + drift + (puffs[k] as Vector2) * r
		var rr := r * (0.46 + 0.04 * sin(time * 0.6 + k + salt))
		draw_circle(pp, rr, Color(0.93, 0.95, 1.0, 0.97))
		draw_circle(pp + Vector2(-rr * 0.2, -rr * 0.25), rr * 0.6, Color(1, 1, 1, 0.9))


func _spot_hidden(id: String) -> bool:
	return bool((WORLD_SPOTS.get(id, {}) as Dictionary).get("hidden", false))


func _spot_name(id: String) -> String:
	if REGION_POS.has(id):
		return str(GameData.chapter1.get("regions", {}).get(id, id))
	return str((WORLD_SPOTS[id] as Dictionary).get("name", id))


## 속성 지역은 실제 장 번호, 그 밖의 지점은 계획된 장(아직 없으면 준비 중)
func _spot_chapter(id: String) -> int:
	if REGION_POS.has(id):
		return _chapter_of_region(id)
	var ch := int((WORLD_SPOTS[id] as Dictionary).get("ch", 0)) - 1
	return ch if ch < GameData.chapters.size() else -1


func _spot_open(id: String) -> bool:
	if id == "city":
		return GameState.chapter_unlocked(0)
	var ci := _spot_chapter(id)
	return ci >= 0 and GameState.chapter_unlocked(ci)


func _spot_done(id: String) -> bool:
	var ci := _spot_chapter(id)
	return ci >= 0 and REGION_POS.has(id) and GameState.chapter_complete(ci)


func _spot_tag(id: String) -> String:
	var planned := int((WORLD_SPOTS[id] as Dictionary).get("ch", 0))
	var ci := _spot_chapter(id)
	if _spot_done(id):
		return "✓"
	if ci >= 0:
		return "%d장" % (ci + 1)
	if planned > 0:
		return "%d장 · 준비 중" % planned
	return "준비 중"


func _index_of(node_id: String) -> int:
	var nodes := _nodes()
	for i in nodes.size():
		if str(nodes[i]["id"]) == node_id:
			return i
	return -1


## 구불구불한 흙길 점선 (두 지점 사이를 살짝 휜 곡선으로)
func _draw_trail(a: Vector2, b: Vector2, col: Color) -> void:
	var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * a.distance_to(b) * 0.12 * (1.0 if int(a.x + b.y) % 2 == 0 else -1.0)
	var n := int(a.distance_to(b) / 16.0) + 2
	for i in n:
		var k := float(i) / float(n - 1)
		var p := a.lerp(mid, k).lerp(mid.lerp(b, k), k)
		draw_circle(p, 3.5, col)


func _draw_dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / maxf(1.0, length)
	var t := 0.0
	while t < length:
		var seg_end := minf(t + 14.0, length)
		draw_line(a + dir * t, a + dir * seg_end, col, 4.0)
		t += 24.0


func _draw_text(text: String, pos: Vector2, size: int, color: Color) -> void:
	var width := 260.0
	var at := Vector2(pos.x - width * 0.5, pos.y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 4, Color(0, 0, 0, 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _gui_input(event: InputEvent) -> void:
	if _busy or overlay != null:
		return
	if mode == "continent":
		# 세계 지도: 끌면 이동, 끌지 않고 떼면 지점 고르기
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				_pressing = true
				_dragging = false
				_press_pos = mb.position
			elif _pressing:
				_pressing = false
				if not _dragging:
					for id in WORLD_SPOTS:
						if not _spot_hidden(id) and mb.position.distance_to(_world_pos(id) + Vector2(0, 16)) <= 56.0:
							selected_region = id
							_rebuild_panel()
							return
		elif event is InputEventMouseMotion and _pressing:
			var mm := event as InputEventMouseMotion
			if not _dragging and mm.position.distance_to(_press_pos) > 12.0:
				_dragging = true
			if _dragging:
				world_off -= mm.relative
				_clamp_world()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos := (event as InputEventMouseButton).position
	if mode == "continent":
		pass
	else:
		for i in _nodes().size():
			if pos.distance_to(_node_pos(i)) <= NODE_RADIUS + 14.0:
				selected = i
				_rebuild_panel()
				return


# ---------------------------------------------------------------- 아래 패널

func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 도트 말이 또렷하게
	title_label = Label.new()
	title_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_label.offset_top = 24
	title_label.offset_bottom = 116
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", UIKit.GOLD)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_label)
	gold_holder = HBoxContainer.new()
	gold_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gold_holder.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	gold_holder.offset_top = 16
	gold_holder.offset_right = -16
	gold_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gold_holder)

	var panel := PanelContainer.new()
	info_panel = panel
	_layout_panel()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.15, 0.97)
	style.border_width_top = 3
	style.border_color = UIKit.GOLD.darkened(0.3)
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	# 내용은 끌어서 스크롤, 버튼(출발·대륙 지도·거점으로)은 맨 아래 고정
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	margin.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	scroll.get_v_scroll_bar().custom_minimum_size = Vector2(12, 0)
	outer.add_child(scroll)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 10)
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel_box)
	panel_foot = VBoxContainer.new()
	panel_foot.add_theme_constant_override("separation", 10)
	outer.add_child(panel_foot)
	get_viewport().size_changed.connect(_on_resized)


func _layout_panel() -> void:
	if info_panel == null:
		return
	if _landscape():
		info_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		info_panel.offset_left = -_panel_w()
		info_panel.offset_right = 0
		info_panel.offset_top = MAP_TOP + 40.0
		info_panel.offset_bottom = 0
	else:
		info_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		info_panel.offset_top = -PANEL_HEIGHT
		info_panel.offset_bottom = 0


func _on_resized() -> void:
	_layout_panel()
	queue_redraw()


func _rebuild_panel() -> void:
	if panel_box == null:
		return
	UIKit.clear(panel_box)
	UIKit.clear(panel_foot)
	_update_title()
	if mode == "continent":
		_build_continent_panel()
	else:
		_build_region_panel()


func _build_continent_panel() -> void:
	if not REGION_POS.has(selected_region) and WORLD_SPOTS.has(selected_region):
		var sp: Dictionary = WORLD_SPOTS[selected_region]
		panel_box.add_child(UIKit.label(str(sp.get("name", "")), 32, UIKit.GOLD))
		panel_box.add_child(UIKit.label(_spot_tag(selected_region), 23, UIKit.MUTED))
		panel_box.add_child(UIKit.label(str(sp.get("desc", "")), 22, Color(0.9, 0.88, 0.8)))
		var row0 := HBoxContainer.new()
		row0.add_theme_constant_override("separation", 12)
		row0.add_child(UIKit.button("이 지역으로", _on_enter_region, true))
		row0.add_child(UIKit.button("거점으로", _on_hub, _busy))
		panel_foot.add_child(row0)
		return
	var ci := _chapter_of_region(selected_region)
	var region_name := str(GameData.chapter1.get("regions", {}).get(selected_region, selected_region))
	panel_box.add_child(UIKit.label(region_name, 32, GameData.element_color(selected_region).lightened(0.35)))
	if ci < 0:
		panel_box.add_child(UIKit.label("정식판에서 여행할 수 있는 지역입니다. (준비 중)", 23, UIKit.MUTED))
	else:
		var ch := GameState.chapter_data(ci)
		var open := GameState.chapter_unlocked(ci)
		var status := "클리어" if GameState.chapter_complete(ci) else ("여행 가능" if open else "이전 장을 마치면 열립니다")
		panel_box.add_child(UIKit.label("%s · %s" % [str(ch.get("title", "")), status], 23, UIKit.MUTED))
		var nodes: Array = ch.get("nodes", [])
		var done := 0
		for o in nodes:
			if GameState.is_cleared(str((o as Dictionary)["id"])):
				done += 1
		panel_box.add_child(UIKit.label("지나온 지점 %d / %d" % [done, nodes.size()], 21, UIKit.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UIKit.button("이 지역으로", _on_enter_region, ci < 0 or not GameState.chapter_unlocked(ci) or _busy))
	row.add_child(UIKit.button("거점으로", _on_hub, _busy))
	panel_foot.add_child(row)


func _build_region_panel() -> void:
	var nodes := _nodes()
	if nodes.is_empty():
		return
	var n: Dictionary = nodes[selected]
	var t := str(n.get("type", "battle"))
	var nid := str(n["id"])
	var unlocked := GameState.node_unlocked(chapter, n)
	var done := GameState.is_cleared(nid)
	var head := GameState.fill_text(str(n.get("name", "")))
	if t == "battle" or t == "boss":
		head = "%s  %s" % [nid, head]
	panel_box.add_child(UIKit.label(head, 32, TYPE_COLOR.get(t, UIKit.GOLD).lightened(0.35)))
	var status := ""
	match t:
		"battle", "boss":
			status = "클리어" if done else ("도전 가능" if unlocked else "이어진 지점을 지나면 열립니다")
			status += " · 권장 Lv.%d · 파티 평균 Lv.%d" % [int(n.get("rec_level", 1)), GameState.average_party_level()]
		"event":
			status = "지나온 곳" if done else ("무슨 일이 일어날까?" if unlocked else "아직 갈 수 없습니다")
		"shop":
			status = "언제든 들를 수 있는 상점" if unlocked else "아직 갈 수 없습니다"
		"town":
			status = ("다시 들러 이야기를 나눌 수 있다" if done else "무슨 이야기가 기다리고 있을까?") if unlocked else "아직 갈 수 없습니다"
		"quest":
			if not unlocked:
				status = "아직 갈 수 없습니다"
			else:
				var qd: Dictionary = GameState.quest_defs(n)[0] if not GameState.quest_defs(n).is_empty() else {}
				match GameState.quest_node_state(n):
					"":
						status = "%s의 이야기를 들어 보자" % str(qd.get("giver", "의뢰인"))
					"active":
						status = "의뢰 중: %s (%d / %d)" % [GameState.quest_text(qd, "title"), GameState.quest_progress(qd), GameState.quest_goal(qd)]
					"ready":
						status = "의뢰 완료! %s에게 보고하자" % str(qd.get("giver", "의뢰인"))
					_:
						status = "끝낸 의뢰: " + GameState.quest_text(qd, "title")
		"hunt":
			status = "몇 번이든 싸울 수 있는 사냥터 · 적은 정령사 Lv.%d 근처 · 이길 때마다 골드" % (GameState.summoner.level if GameState.summoner != null else 1) if unlocked else "아직 갈 수 없습니다"
		"gather":
			if not unlocked:
				status = "아직 갈 수 없습니다"
			elif GameState.gather_ready(n):
				status = "재료를 채집할 수 있다"
			else:
				status = "다 캤다. 전투를 몇 번 하고 오면 다시 자란다"
	if not unlocked and str(n.get("need_key", "")) != "" and not GameState.has_key(str(n["need_key"])):
		status = "'%s'이(가) 있어야 갈 수 있다" % GameData.key_item_name(str(n["need_key"]))
	panel_box.add_child(UIKit.label(status, 21, UIKit.MUTED))
	panel_box.add_child(UIKit.label(GameState.fill_text(str(n.get("desc", ""))), 23))
	if t == "battle" or t == "boss":
		panel_box.add_child(_enemy_icons(n))
		var rewards := PackedStringArray()
		var rw: Dictionary = n.get("rewards", {})
		for item in rw.get("items", []):
			if GameData.items.has(str(item)):
				rewards.append(GameData.item_name(str(item)))
		if not rewards.is_empty() or int(rw.get("gold", 0)) > 0:
			var rrow := HBoxContainer.new()
			rrow.add_theme_constant_override("separation", 10)
			rrow.add_child(UIKit.label("첫 클리어 보상%s" % (" (받음)" if done else ""), 20, UIKit.GOOD))
			if int(rw.get("gold", 0)) > 0:
				rrow.add_child(UIKit.gold_badge(int(rw["gold"]), 18))
			if not rewards.is_empty():
				rrow.add_child(UIKit.label(", ".join(rewards), 20, UIKit.GOOD))
			panel_box.add_child(rrow)
	if t == "quest" and unlocked and GameState.quest_node_state(n) != "claimed" and not GameState.quest_defs(n).is_empty():
		var qrw: Dictionary = (GameState.quest_defs(n)[0] as Dictionary).get("reward", {})
		var qrow := HBoxContainer.new()
		qrow.add_theme_constant_override("separation", 10)
		qrow.add_child(UIKit.label("의뢰 보상", 20, UIKit.GOOD))
		if int(qrw.get("gold", 0)) > 0:
			qrow.add_child(UIKit.gold_badge(int(qrw["gold"]), 18))
		var qitems := PackedStringArray()
		for item in qrw.get("items", []):
			if GameData.items.has(str(item)):
				qitems.append(GameData.item_name(str(item)))
		if not qitems.is_empty():
			qrow.add_child(UIKit.label(", ".join(qitems), 20, UIKit.GOOD))
		panel_box.add_child(qrow)
	var qlines := GameState.active_quest_lines()
	if not qlines.is_empty():
		panel_box.add_child(UIKit.label("의뢰: " + " · ".join(qlines), 19, Color(1.0, 0.85, 0.55)))
	var action := "출발"
	var blocked := not unlocked
	match t:
		"battle", "boss":
			action = "다시 도전" if done else "출발"
		"event":
			action = "지나온 곳" if done else "살펴보기"
			blocked = blocked or done
		"shop":
			action = "상점 들어가기"
		"town":
			action = "다시 들르기" if done else "마을 들르기"
		"hunt":
			action = "사냥하기"
		"gather":
			action = "채집하기"
			blocked = blocked or not GameState.gather_ready(n)
		"quest":
			match GameState.quest_node_state(n):
				"":
					action = "이야기 듣기"
				"ready":
					action = "보고하기"
				_:
					action = "들르기"
	# 이동은 말이 서 있는 지점과 길로 바로 이어진 곳(앞·뒤 지점)으로만
	if unlocked and not GameState.nodes_adjacent(chapter, _token_id(), nid):
		blocked = true
		action = "이어진 지점으로 한 칸씩 이동하세요"
	panel_foot.add_child(UIKit.button(action, _on_node_action, blocked or _busy, 68))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UIKit.button("대륙 지도", _on_continent, _busy or GameData.chapters.size() < 2 or not GameState.chapter_complete(0), 60))
	row.add_child(UIKit.button("거점으로", _on_hub, _busy, 60))
	panel_foot.add_child(row)


## 등장하는 적의 초상화를 작은 카드로 나열 (보스·정령사는 금테, 무작위 정령은 "?")
func _enemy_icons(st: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var seen := {}
	for info in GameState.stage_preview(st):
		var key := str(info["key"])
		var boss := bool(info["boss"])
		if seen.has(key) and not boss:
			continue  # 같은 정령은 한 번만
		seen[key] = true
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.17, 0.19, 0.27)
		style.border_color = UIKit.GOLD if boss else Color(0.38, 0.42, 0.55)
		style.set_border_width_all(3 if boss else 2)
		style.set_corner_radius_all(10)
		card.add_theme_stylebox_override("panel", style)
		var tex := GameData.portrait_by_key(key)
		if tex != null:
			var pic := TextureRect.new()
			pic.texture = tex
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.flip_h = true  # 적은 왼쪽(주인공 쪽)을 바라보게
			card.add_child(pic)
		else:
			var q := UIKit.label("?", 34, UIKit.MUTED, true)
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card.add_child(q)
		row.add_child(card)
		if row.get_child_count() >= 7:
			break
	return row


func _on_enter_region() -> void:
	var ci := _chapter_of_region(selected_region)
	if ci < 0 or not GameState.chapter_unlocked(ci):
		return
	chapter = ci
	_enter_mode("region")
	GameState.save_game()
	_busy = true
	await _play_chapter_intro()
	_busy = false
	_rebuild_panel()


func _on_continent() -> void:
	selected_region = GameState.chapter_element(chapter)
	_enter_mode("continent")
	GameState.save_game()


func _on_hub() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


## 고른 지점으로 정령사 말을 옮긴 뒤 그 지점의 일을 한다
func _on_node_action() -> void:
	if _busy:
		return
	var n: Dictionary = _nodes()[selected]
	_busy = true
	_rebuild_panel()
	var dist := token_pos.distance_to(_node_pos(selected))
	var tw := create_tween()
	_walking = dist > 4.0
	tw.tween_property(self, "token_pos", _node_pos(selected), clampf(dist / 260.0, 0.3, 1.1))
	await tw.finished
	_walking = false
	GameState.flags["pos_%d" % chapter] = str(n["id"])
	GameState.active_chapter = chapter
	match str(n.get("type", "battle")):
		"battle", "boss":
			await _play(str(n.get("dialogue_pre", "")))
			GameState.save_game()
			GameState.start_stage(n)
			return
		"hunt":
			GameState.save_game()
			GameState.start_hunt(n)
			return
		"event":
			await _open_event(n)
		"shop":
			GameState.mark_visited(str(n["id"]))
			_open_shop(n)
		"town":
			await _do_town_story(n)
		"gather":
			await _do_gather(n)
		"quest":
			await _do_quest(n)
	_busy = false
	_rebuild_panel()


# ---------------------------------------------------------------- 겹쳐 뜨는 창 (상점·마을·이벤트)

func _open_overlay(title: String) -> VBoxContainer:
	_close_overlay()
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0.03, 0.035, 0.06, 0.94)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var vb := UIKit.screen(overlay, 90, 50, false)
	vb.add_child(UIKit.label(title, 36, UIKit.GOLD, true))
	return vb


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	_rebuild_panel()


# ---- 상점: 몇 번 싸우고 오면 물건이 바뀐다. 사기 / 팔기(반값)

var shop_node: Dictionary = {}
var shop_tab := "buy"        # buy = 상점 물건 / sell = 내 물건
var shop_msg := ""
var shop_pick := ""          # 고른 아이템 (아래 상세·수량)
var shop_qty := 1

## 어느 상점에나 있는 기본 물건 (원작처럼 무기·장비·약품·재료를 섞어 판다)
const SHOP_BASE := ["wood_wand", "stone_blade", "brass_ring", "leaf_charm", "straw_sandals", "twig", "oak_twig", "pine_twig", "rough_ore", "iron_ore",
	"rope", "clear_water", "empty_bottle", "leather", "cloth", "sharp_stone", "red_berry",
	"herb", "bitter_herb", "sweet_leaf", "herb_potion", "mana_water", "clean_herb", "fire_flower", "water_flower", "wind_flower", "grass_flower"]


func _open_shop(n: Dictionary) -> void:
	shop_node = n
	shop_tab = "buy"
	shop_msg = ""
	shop_pick = ""
	shop_qty = 1
	_rebuild_shop()


## 상점 물건: 기본 물건 + 이 상점만의 물건(pool 중 일부, 승리 3회마다 바뀜)
func _shop_stock() -> Array:
	var pool: Array = (shop_node.get("pool", []) as Array).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [str(shop_node["id"]), GameState.battles_won / 3])
	var stock: Array = []
	var count := mini(int(shop_node.get("count", 6)) + 2, pool.size())
	while stock.size() < count and not pool.is_empty():
		var i := rng.randi() % pool.size()
		var eid := str(pool[i])
		pool.remove_at(i)
		if GameData.items.has(eid):
			stock.append(eid)
	for eid in SHOP_BASE:
		if not stock.has(eid) and GameData.items.has(eid):
			stock.append(eid)
	return stock


func _rebuild_shop() -> void:
	var vb := _open_overlay(GameState.fill_text(str(shop_node.get("name", "상점"))))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	who.add_child(UIKit.label("상인: " + GameState.fill_text(str(shop_node.get("merchant", "떠돌이 상인 보름"))), 20, Color(1.0, 0.85, 0.6)))
	who.add_child(UIKit.label(str(shop_node.get("greeting", "어서 오시게. 싸게 쳐 드리지!")), 17, UIKit.MUTED))
	var have := UIKit.gold_badge(GameState.gold, 26, "", "보유")
	have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(have)
	if shop_msg != "":
		vb.add_child(UIKit.label(shop_msg, 20, UIKit.GOOD, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.add_child(UIKit.button("상점 물건 (사기)", _set_shop_tab.bind("buy"), shop_tab == "buy", 56))
	tabs.add_child(UIKit.button("내 물건 (팔기)", _set_shop_tab.bind("sell"), shop_tab == "sell", 56))
	vb.add_child(tabs)
	var entries := []
	if shop_tab == "buy":
		for o in _shop_stock():
			var eid := str(o)
			var price := GameData.equipment_price(eid)
			entries.append({"id": eid, "price": price, "dim": GameState.gold < price, "note": "가방 %d" % GameState.item_count(eid)})
	else:
		var counts := {}
		for o in GameState.inventory:
			counts[str(o)] = int(counts.get(str(o), 0)) + 1
		for eid in counts:
			var sellable := GameData.item_tab(str(eid)) != "event"
			entries.append({"id": str(eid), "price": GameData.equipment_price(str(eid)) / 2, "note": "×%d" % int(counts[eid]), "dim": not sellable})
		entries.sort_custom(func(x, y): return str(x["id"]) < str(y["id"]))
	var grid := ItemGrid.new()
	grid.selected = shop_pick
	grid.setup(entries, "shop_" + shop_tab)
	grid.picked.connect(_shop_select)
	vb.add_child(grid)
	if entries.is_empty() and shop_tab == "sell":
		vb.add_child(UIKit.label("팔 수 있는 물건이 없습니다. (소지창에 든 것은 팔 수 없어요)", 19, UIKit.MUTED))
	# 아래: 상세 + 수량 + 사기/팔기/버리기
	var det := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.07, 0.96)
	st.border_color = UIKit.GOLD.darkened(0.5)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	det.add_theme_stylebox_override("panel", st)
	vb.add_child(det)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	det.add_child(dvb)
	if shop_pick == "":
		dvb.add_child(UIKit.label("물건을 누르면 자세한 설명과 수량이 나옵니다.", 18, UIKit.MUTED))
	else:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		dvb.add_child(hb)
		hb.add_child(ItemPopup.icon_for(shop_pick, 60.0))
		hb.add_child(UIKit.label(ItemGrid.detail_text(shop_pick), 17, Color(0.88, 0.9, 1.0)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		dvb.add_child(row)
		var unit := GameData.equipment_price(shop_pick) if shop_tab == "buy" else GameData.equipment_price(shop_pick) / 2
		var max_q := 99 if shop_tab == "buy" else GameState.item_count(shop_pick)
		if shop_tab == "buy" and unit > 0:
			max_q = mini(99, GameState.gold / unit)
		shop_qty = clampi(shop_qty, 1, maxi(1, max_q))
		row.add_child(_qty_btn("−", -1))
		var ql := UIKit.label("%d개" % shop_qty, 24, Color.WHITE, true)
		ql.custom_minimum_size = Vector2(70, 0)
		ql.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(ql)
		row.add_child(_qty_btn("+", 1))
		row.add_child(_qty_btn("최대", 99))
		var total := unit * shop_qty
		if shop_tab == "buy":
			row.add_child(UIKit.button("사기 %dG" % total, _buy_qty, GameState.gold < total or max_q < 1, 56))
		else:
			var sellable := GameData.item_tab(shop_pick) != "event" and GameState.item_count(shop_pick) > 0
			row.add_child(UIKit.button("팔기 +%dG" % total, _sell_qty, not sellable, 56))
			row.add_child(UIKit.button("버리기", _discard, GameState.item_count(shop_pick) < 1, 56))
	vb.add_child(UIKit.button("상점을 떠난다", _close_overlay, false, 60))


func _qty_btn(t: String, d: int) -> Button:
	var b := UIKit.button(t, func():
		shop_qty = 99 if d == 99 else shop_qty + d
		_rebuild_shop.call_deferred(), false, 56)
	b.custom_minimum_size = Vector2(64 if t != "최대" else 84, 56)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b


func _shop_select(eid: String) -> void:
	if shop_pick != eid:
		shop_qty = 1
	shop_pick = eid
	shop_msg = ""
	_rebuild_shop.call_deferred()


func _set_shop_tab(tab: String) -> void:
	shop_tab = tab
	shop_msg = ""
	shop_pick = ""
	shop_qty = 1
	_rebuild_shop.call_deferred()


func _buy_qty() -> void:
	var n := 0
	for i in shop_qty:
		if not _buy_one(shop_pick):
			break
		n += 1
	if n > 0:
		GameState.save_game()
		shop_msg = "%s %d개를 샀습니다." % [GameData.item_name(shop_pick), n]
	_rebuild_shop.call_deferred()


func _sell_qty() -> void:
	var n := 0
	var got := 0
	for i in shop_qty:
		if not GameState.inventory.has(shop_pick):
			break
		GameState.inventory.erase(shop_pick)
		got += GameData.equipment_price(shop_pick) / 2
		n += 1
	GameState.gold += got
	GameState.save_game()
	if n > 0:
		shop_msg = "%s %d개를 %d골드에 팔았습니다." % [GameData.item_name(shop_pick), n, got]
	if not GameState.inventory.has(shop_pick):
		shop_pick = ""
	_rebuild_shop.call_deferred()


func _discard() -> void:
	var n := 0
	for i in shop_qty:
		if not GameState.inventory.has(shop_pick):
			break
		GameState.inventory.erase(shop_pick)
		n += 1
	GameState.save_game()
	shop_msg = "%s %d개를 버렸습니다." % [GameData.item_name(shop_pick), n]
	if not GameState.inventory.has(shop_pick):
		shop_pick = ""
	_rebuild_shop.call_deferred()


func _buy_one(eid: String) -> bool:
	var price := GameData.equipment_price(eid)
	if GameState.gold < price:
		return false
	GameState.gold -= price
	GameState.inventory.append(eid)
	return true


func _buy(eid: String) -> void:
	if _buy_one(eid):
		GameState.save_game()
		shop_msg = "%s을(를) 샀습니다." % GameData.item_name(eid)
	_rebuild_shop.call_deferred()


func _sell(eid: String) -> void:
	if not GameState.inventory.has(eid):
		return
	GameState.inventory.erase(eid)
	var price := GameData.equipment_price(eid) / 2
	GameState.gold += price
	GameState.save_game()
	shop_msg = "%s을(를) %d골드에 팔았습니다." % [GameData.item_name(eid), price]
	_rebuild_shop.call_deferred()


# ---- 채집 · 마을(이야기) · 의뢰 지점

func _do_gather(n: Dictionary) -> void:
	var got := GameState.gather(n)
	if got.is_empty():
		return
	await ItemPopup.show_items(self, got, "%s에서 채집했다!" % GameState.fill_text(str(n.get("name", ""))),
		"가방에 들어갔다 · 거점의 '가방 · 합성'에서 섞어 보기")


## 마을 = 이야기 지점: 처음 들르면 이야기(새 인물·사건) + 한 번뿐인 보상(골드·아이템·소중한 물건·정령),
## 다시 들르면 짧은 대화("chat")만. 저장·합성은 거점에서.
func _do_town_story(n: Dictionary) -> void:
	var nid := str(n["id"])
	if GameState.is_cleared(nid):
		await _play(str(n.get("chat", "")))
		return
	await _play(str(n.get("story", "")))
	GameState.mark_visited(nid)
	var rw: Dictionary = n.get("rewards", {})
	if rw.is_empty():
		return
	var before := GameState.inventory.size()
	var lines := GameState.give_rewards(rw)
	var got := GameState.inventory.slice(before)
	if not lines.is_empty():
		_show_quest_result(GameState.fill_text(str(n.get("name", ""))), lines)
	if not got.is_empty():
		ItemPopup.show_items(self, got, "받은 물건")


## 의뢰 지점: 처음 들르면 의뢰인 이야기 → 의뢰를 받음, 다 하고 오면 보고 대화 → 보상
func _do_quest(n: Dictionary) -> void:
	var defs := GameState.quest_defs(n)
	if defs.is_empty():
		return
	var q: Dictionary = defs[0]
	match GameState.quest_node_state(n):
		"":
			await _play(str(q.get("talk", "")))
			GameState.visit_quest(n)
			_show_quest_result("의뢰를 받았다", [GameState.quest_text(q, "title"), GameState.quest_text(q, "desc")])
		"ready":
			await _play(str(q.get("done_talk", "")))
			var before := GameState.inventory.size()
			var lines := GameState.claim_quest(q)
			var got := GameState.inventory.slice(before)
			var shown: Array[String] = [GameState.quest_text(q, "title")]
			for l in lines:
				if l.begins_with("@gold:"):
					shown.append(l)
			_show_quest_result("의뢰 완료!", shown)
			if not got.is_empty():
				ItemPopup.show_items(self, got, "의뢰 보상!")
		"active":
			await _play(str(q.get("wait_talk", "")))


func _show_quest_result(title: String, lines: Array) -> void:
	var vb := _open_overlay(title)
	for l in lines:
		vb.add_child(UIKit.reward_line(str(l), 24) if str(l).begins_with("@gold:") else UIKit.label(str(l), 24, Color.WHITE, true))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)
	vb.add_child(UIKit.button("확인", _close_overlay, false, 68))


# ---- 이벤트: 대화 → 선택지 → 결과 (한 번만)

func _open_event(n: Dictionary) -> void:
	await _play(str(n.get("lines", "")))
	var vb := _open_overlay(GameState.fill_text(str(n.get("name", "이벤트"))))
	vb.add_child(UIKit.label(GameState.fill_text(str(n.get("desc", ""))), 24, Color.WHITE, true))
	vb.add_child(UIKit.spacer())
	for o in n.get("choices", []):
		var choice: Dictionary = o
		vb.add_child(UIKit.button(GameState.fill_text(str(choice.get("label", ""))), _choose_event.bind(n, choice)))


func _choose_event(n: Dictionary, choice: Dictionary) -> void:
	GameState.mark_visited(str(n["id"]))
	var lines := PackedStringArray([GameState.fill_text(str(choice.get("result", "")))])
	var battle: Dictionary = {}
	var _popup_items: Array = []
	for o in choice.get("effects", []):
		var eff: Dictionary = o
		if eff.has("gold"):
			GameState.gold += int(eff["gold"])
			lines.append("@gold:%d:" % int(eff["gold"]))
		if eff.has("item") and GameData.items.has(str(eff["item"])):
			GameState.inventory.append(str(eff["item"]))
			_popup_items.append(str(eff["item"]))
			lines.append("획득: %s" % GameData.equipment_desc(str(eff["item"])))
		if eff.has("heal"):
			GameState.heal_all()
			lines.append("모두 회복했다.")
		if eff.has("spirit"):
			var sd: Dictionary = eff["spirit"]
			var s := Spirit.create(GameState.resolve_species(str(sd["species"])), int(sd.get("level", 1)))
			lines.append("%s 계약 완료 → %s" % [s.display_name(), GameState.add_captured(s)])
		if eff.has("battle"):
			battle = eff["battle"]
	GameState.save_game()
	var vb := _open_overlay(GameState.fill_text(str(n.get("name", "이벤트"))))
	for line in lines:
		vb.add_child(UIKit.reward_line(line, 24))
	vb.add_child(UIKit.spacer())
	if battle.is_empty():
		vb.add_child(UIKit.button("확인", _close_overlay))
	else:
		var stage := {"id": str(n["id"]) + "_battle", "name": str(battle.get("name", n.get("name", ""))),
			"enemies": battle.get("enemies", [])}
		vb.add_child(UIKit.button("싸운다!", func(): GameState.start_stage(stage)))
	if not _popup_items.is_empty():
		ItemPopup.show_items(self, _popup_items, "아이템을 얻었다!")
