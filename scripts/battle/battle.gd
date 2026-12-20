extends Node2D
## 헥스 턴제 전투 씬. 맵/유닛은 _draw()로 그리고, UI는 코드로 생성한다.
##
## 아군은 정령사 한 명으로 시작하고, 선봉 정령 1마리가 자동 소환된다.
## 라운드 = 아군 턴 → 적 턴. 아군 턴에는 행동할 유닛을 원하는 순서로 골라 움직인다.
##  - 정령사: (이동) → 소환 / 귀환 / 디스펠 / 스킬 / 공격 / 대기
##  - 정령:   (이동) → 공격 / 스킬 / 귀환 / 대기   ※ 소환된 다음 라운드부터 행동
##  - 이동 후 행동 전이면 이동 취소 가능. '턴 종료'(확인 창)를 눌러야 적 턴 — 모두 행동해도 자동으로 넘어가지 않음.
## 상대는 야생 정령 무리, 또는 정령을 소환하는 적 정령사.
## 정령사가 쓰러지면 패배. 적을 모두 쓰러뜨리거나 계약하면, 또는 적 정령사를 쓰러뜨리면 승리.

var cols := 8     # 맵 크기 (스테이지마다 다름: 1-1 = 8×12, 그 외 기본 12×18)
const CMD_MIN_WIDTH := 132.0   # 명령 메뉴 버튼 최소 너비
var rows := 12
const HEX_SIZE := 46.0
const MAP_TOP := 84.0          # 위쪽 HUD(라운드·배속) 높이
const ENEMY_DELAY := 0.25
const ACTION_DELAY := 0.3
const FieldMotion = preload("res://scripts/battle/field_motion.gd")
const ENEMY_SPAWN_COLS := [3, 4, 2, 5, 1, 6]   # 8칸 맵 기준 (넓은 맵은 가운데로 옮김)
const WILD_SPAWN_ROW := 2
const BOTTOM_PANEL_H := 230.0   # 아래 안내·기록 패널 높이 (맵은 그 위까지 보임)
var cam: Camera2D
## 적 정령사가 아군과 유지하려는 거리
const ENEMY_SUMMONER_KEEP_DISTANCE := 3.0
## 소환되지 않은 계약 정령이 받는 경험치 비율
## [지형 id, 덩어리 개수, 덩어리 크기] — 출발 행(0~2, 9~11)을 피해 3~8행에 배치
const TERRAIN_PLAN := [["circle", 2, 1], ["forest", 3, 4], ["water", 2, 3], ["hill", 2, 3], ["lava", 1, 3], ["rock", 5, 1]]
const TERRAIN_ROW_MIN := 3

const COLOR_BG := Color(0.07, 0.08, 0.11)
const COLOR_MOVE := Color(0.25, 0.5, 0.9)
const COLOR_TARGET := Color(0.85, 0.2, 0.22)
const COLOR_ALLY_TARGET := Color(0.3, 0.85, 0.75)
const COLOR_PLACE := Color(0.55, 0.85, 1.0)
const COLOR_ACTIVE_CELL := Color(0.9, 0.8, 0.3)
const COLOR_OUTLINE := Color(0.06, 0.06, 0.1, 0.32)
const COLOR_OWNED_RING := Color(0.75, 0.4, 0.95)
const COLOR_INSPECT_MOVE := Color(0.95, 0.65, 0.2)
const COLOR_ADV_GOOD := Color(0.3, 0.72, 1.0)   # 상성 유리 = 파랑(하늘색)  (사용자 확정: 초록 보통 · 빨강 불리)
const COLOR_ADV_EVEN := Color(0.35, 0.9, 0.4)   # 보통 = 초록
const COLOR_ADV_BAD := Color(1.0, 0.32, 0.3)    # 불리 = 빨강
const COLOR_INSPECT_THREAT := Color(0.9, 0.25, 0.3)
const COLOR_TOOL := Color(0.75, 0.5, 1.0)       # 도구 범위
const COLOR_MOVE_LINE := Color(1.0, 1.0, 1.0, 0.85)  # 이동 범위 = 흰 테두리 (원작처럼)
## 아이템: 전투 맵 보물 칸 {칸: 아이템 id}, 이번 전투에서 얻은 것
var treasure: Dictionary = {}
var battle_loot: Array = []
var picked_this_move := false
var popup_queue: Array = []   # 보여 줄 아이템 획득 팝업 [{"ids", "title"}]
var attack_confirm: Control = null   # '공격 선택' 확인창 (원작처럼 기술·명중·피해 비교 후 확인)
var confirm_pick := 0
var status_holder: VBoxContainer     # 유닛정보 창 내용 (오른쪽 위, '유닛정보' 버튼으로 열고 닫음)
var info_panel: PanelContainer
var info_toggle: Button
var map_toggle: Button
var hud_col: VBoxContainer
var minimap: MiniMap
var cancel_button: Button   # 대상 고르기·소환 칸 고르기의 '취소' (맵을 가리지 않게 아래 패널에)
var range_preview: Dictionary = {}   # 유닛정보에서 누른 공격 {"unit", "action"} → 맵에 사거리(노란 칸)
var preview_range_cells: Dictionary = {}
var preview_range_color := Color(1.0, 0.85, 0.3)
var target_range_cells: Dictionary = {}   # 대상 고르기 중인 기술의 사거리 (노란 테두리)
var item_preview: Dictionary = {}         # 유닛정보에서 누른 소지품 {"unit", "idx"}
var _blink: Array = []                    # 깜빡이는 표시 (예상 피해 막대)

var grid: HexGrid
var units: Array = []        # 전장에 있는 BattleUnit (귀환하면 빠진다)
var round_num := 0
var summoner_unit: BattleUnit = null
var enemy_summoner_unit: BattleUnit = null  # 정령사 대결일 때만
var enemy_bench: Array = []                 # 적 정령사가 아직 소환하지 않은 정령
var stage: Dictionary = {}                  # 스토리 스테이지 전투일 때 {"id", "name", "guardian"}
var guardian_unit: BattleUnit = null        # 수호 정령 보스
## 자리 (맵 크기에 맞춰 가운데): 정령사 = 맨 아래 줄, 적 정령사·수호 정령 = 위에서 둘째 줄
func _mid() -> int:
	return cols / 2


func _summoner_cell() -> Vector2i:
	return Vector2i(_mid() - 1, rows - 1)


func _vanguard_cell() -> Vector2i:
	return Vector2i(_mid() - 1, rows - 2)


func _enemy_summoner_cell() -> Vector2i:
	return Vector2i(_mid(), 1)


func _enemy_vanguard_cell() -> Vector2i:
	return Vector2i(_mid(), 2)
const GUARDIAN_REVEAL_RATIO := 0.4
const GUARDIAN_DISPEL_BONUS := 0.3
var active: BattleUnit = null
var inspected: BattleUnit = null
var inspected_cell := Vector2i(-1, -1)  # 유닛 없는 칸을 눌렀을 때 지형 정보 표시용
## select(아군 고르는 중) / player(선택한 유닛 조작) / targeting / placing / busy / enemy / over
var phase := "idle"
var has_moved := false
var menu_open := false   # 이동 전에는 메뉴를 숨긴다. 유닛을 한 번 더 누르면 '제자리에서 행동'으로 열림
var move_origin := Vector2i(-1, -1)  # 이동 취소용
var submenu := ""               # "", "attacks"(공격 탭), "sskills"(정령사 스킬), "summon"
var pending: Dictionary = {}
var reachable: Dictionary = {}  # Vector2i -> 비용
var targets: Dictionary = {}    # Vector2i -> BattleUnit
var place_cells: Dictionary = {}  # 소환할 수 있는 칸 Vector2i -> true
## 누른 유닛의 이동 범위 / 공격 가능 범위 (표시용 캐시)
var inspect_move: Dictionary = {}
var inspect_threat: Dictionary = {}
var _inspect_key := ""
## 선택한 아군 기준 표시용 캐시
var preview_cell := Vector2i(-1, -1)  # 이동 미리보기 칸 (한 번 더 누르면 이동)
var range_cells: Dictionary = {}      # 현재(또는 미리보기) 위치에서 공격이 닿는 칸 → 빨간 테두리
var hit_now: Dictionary = {}          # 그 위치에서 바로 공격 가능한 적의 칸 → 빨간 조준
var reach_targets: Dictionary = {}    # 이동하면 공격 가능한 적의 칸 → 주황 링
var _active_key := ""
var choose_target: BattleUnit = null   # 눌러서 행동 메뉴를 연 대상
var summoning := false                 # 이번 정령사 행동에서 소환을 시작함 (연속 소환 중)
var participated: Array = []    # 이번 전투에 소환된 계약 Spirit
var defeated: Array = []        # 쓰러뜨린 야생 Spirit
var captured: Array = []        # 계약한 야생 Spirit
var effects: Array = []         # 떠오르는 텍스트
var xp_gained: Dictionary = {}  # Spirit -> 이번 전투에서 얻은 경험치 (행동할 때마다 바로 받음)
var xp_msgs: Array[String] = [] # 전투 중 레벨업·스킬 습득 메시지 (결과 화면에 다시 보여 줌)
var xp_start_level: Dictionary = {}  # Spirit -> 이번 전투 시작 때 레벨 (결과에 "Lv.4 → Lv.6 (+2)")
var script_sub := ""            # 튜토리얼 소환 단계의 세부 상태: menu / sheet / place
var fx: Array = []              # 공격·소환·퇴장 시각 효과 {"kind", "pos", "color", "t", "dur", ...}
var battle_speed := 1
var rng := RandomNumberGenerator.new()
var font: Font
var time := 0.0

var map_bottom := 0.0          # 맵 아래 끝 (그 아래는 명령 패널)
var bg_tex: Texture2D = null    # 지역 배경 (도트)
var tile_tex: Dictionary = {}   # 지형 id -> 헥스 타일 텍스처
## 마법진 색: 칸 -> {"from": Color, "to": Color, "t": 경과 초}. 우리 편 파랑 / 적 정령사 쪽 빨강 / 야생 정령은 원래 보라
var circle_state: Dictionary = {}
const CIRCLE_BASE := Color(0.78, 0.62, 1.0)
const CIRCLE_ALLY := Color(0.35, 0.7, 1.0)
const CIRCLE_ENEMY := Color(1.0, 0.32, 0.3)
const CIRCLE_SHIFT_TIME := 0.6
var ui_root: Control
var speed_button: Button
var unit_icon: TextureRect
var tut_bubble: PanelContainer
var tut_icon: TextureRect
var tut_label: Label
var tut_queue: Array = []       # 보여 줄 튜토리얼 단계
var tut_focus: Array = []       # 튜토리얼이 가리키는 칸 (Vector2i)
var tut_tap_label: Label
var tut_skip_btn: Button
## 고정 튜토리얼 스테이지(1-1) 진행: chapter1.json stages[].script
var script_steps: Array = []
var script_i := -1
var vanguard_unit: BattleUnit = null
var companion_unit: BattleUnit = null
var stage_enemy_units: Array = []   # 스테이지 enemies 순서대로 (스크립트의 target 번호)
var turn_label: Label
var info_label: Label
var hint_label: Label
var cmd_panel: PanelContainer   # 유닛 옆에 뜨는 명령 메뉴 (원작처럼)
var cmd_box: VBoxContainer
var detail_label: Label         # 아래 패널: 행동 설명
var unit_card: HBoxContainer
var bottom_panel: PanelContainer
var summon_box: VBoxContainer   # 큰 소환 창: 목록(속성 탭·정렬) + 고른 정령 상세·장비 + 버튼
var summon_list: SpiritList
var summon_info: Label
var summon_equip: EquipEditor
var summon_buttons: HBoxContainer
var summon_pick: Spirit = null  # 소환 창에서 고른 정령
var end_button: Button
var retreat_button: Button
var log_label: Label
var log_lines: Array = []
var full_log: Array[String] = []
var _ui_dirty := true


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 도트가 흐려지지 않게
	battle_speed = clampi(int(GameState.flags.get("battle_speed", 1)), 1, 3)
	Engine.time_scale = float(battle_speed)
	rng.randomize()
	font = GameData.ui_font
	_decide_map_size()
	var vp_w := get_viewport_rect().size.x
	var hex_w := HexGrid.SQRT3 * HEX_SIZE
	var total_w := hex_w * cols + hex_w * 0.5
	var origin := Vector2(maxf(16.0, (vp_w - total_w) * 0.5) + hex_w * 0.5, MAP_TOP + HEX_SIZE)
	grid = HexGrid.new(cols, rows, HEX_SIZE, origin)
	map_bottom = get_viewport_rect().size.y - BOTTOM_PANEL_H
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	cam.make_current()
	_build_ui()
	_setup_units()
	# 원작풍 이어진 지형 그림 (맨 아래에 깐다)
	_painter = TerrainPainter.new()
	_painter.show_behind_parent = true
	add_child(_painter)
	_painter.build(grid, map_theme, rng.randi() if bool(stage.get("hunt", false)) else hash("map_" + str(stage.get("id", map_theme))))
	_load_battle_art()
	_cam_focus(summoner_unit.draw_pos, true)
	minimap.setup(self)
	script_steps = stage.get("script", [])
	_start_round()
	if not script_steps.is_empty():
		script_i = 0
		_show_script_step()
	_tutorial("start")


## 맵 크기: 스테이지 "size" [가로, 세로] > 고정 지형(튜토리얼) = 8×12 > 기본 12×18 (정령사 대결·야생 = 12×16)
## 스테이지마다 맵 컨셉 (원작처럼 장소가 드러나는 맵). chapter json의 "map"이 있으면 그것을 쓴다
const STAGE_THEMES := {"1-1": "village", "1-2": "meadow", "1-3": "bridge", "1-4": "forest", "1-5": "ruins", "1-6": "altar",
	"2-1": "forest_road", "2-2": "swamp", "2-3": "training", "2-4": "fortress", "2-5": "altar"}
## 야생·라이벌 전투는 지역 속성으로
const ELEMENT_THEMES := {"fire": "volcano", "water": "lakes", "wind": "canyon", "grass": "forest"}
## 테마별 맵 크기 (가로도 넓게 — 사용자 요청)
const THEME_SIZE := {"meadow": Vector2i(18, 14), "bridge": Vector2i(18, 16), "forest": Vector2i(18, 16), "forest_road": Vector2i(18, 16),
	"ruins": Vector2i(18, 14), "fortress": Vector2i(18, 16), "altar": Vector2i(20, 18), "swamp": Vector2i(18, 16),
	"training": Vector2i(16, 14), "volcano": Vector2i(18, 14), "lakes": Vector2i(18, 14), "canyon": Vector2i(18, 14), "village": Vector2i(16, 14)}
var map_theme := "meadow"
var _painter: TerrainPainter = null


func _decide_map_size() -> void:
	var st: Dictionary = GameState.current_stage
	var sid := str(st.get("id", ""))
	if st.has("map"):
		map_theme = str(st["map"])
	elif STAGE_THEMES.has(sid):
		map_theme = str(STAGE_THEMES[sid])
	else:
		map_theme = str(ELEMENT_THEMES.get(GameState.chapter_element(GameState.active_chapter), "meadow"))
	var sz = st.get("size", null)
	if typeof(sz) == TYPE_ARRAY and (sz as Array).size() == 2:
		cols = clampi(int(sz[0]), 8, 26)
		rows = clampi(int(sz[1]), 12, 36)
	elif not (st.get("terrain", {}) as Dictionary).is_empty():
		cols = 8   # 튜토리얼 고정 맵은 작게
		rows = 12
	else:
		var ts: Vector2i = THEME_SIZE.get(map_theme, Vector2i(18, 14))
		cols = ts.x
		rows = ts.y


# ---------------------------------------------------------------- 카메라 (큰 맵: 끌어서 이동, 두 손가락·휠로 확대)

const ZOOM_MIN := 0.6
const ZOOM_MAX := 1.4
var _drag_from := Vector2.ZERO
var _press_at := Vector2.ZERO
var _pressing := false
var _dragged := false
var _touches: Dictionary = {}   # 손가락 번호 → 위치 (두 손가락 확대)
var _pinch_dist := 0.0


func _view_size() -> Vector2:
	return Vector2(get_viewport_rect().size.x, map_bottom - MAP_TOP) / cam.zoom.x


## 화면 → 맵 좌표
func _to_world(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


## 맵 → 화면 좌표
func _to_screen(p: Vector2) -> Vector2:
	return get_canvas_transform() * p


func _map_rect() -> Rect2:
	var a := grid.to_pixel(Vector2i(0, 0)) - Vector2(HexGrid.SQRT3 * HEX_SIZE * 0.5 + 16.0, HEX_SIZE + 16.0)
	var b := grid.to_pixel(Vector2i(cols - 1, rows - 1)) + Vector2(HexGrid.SQRT3 * HEX_SIZE + 16.0, HEX_SIZE + 16.0)
	return Rect2(a, b - a)


## 카메라 위치(화면 왼쪽 위 = 맵 좌표 cam.position, 맵 영역은 MAP_TOP부터)를 맵 밖으로 나가지 않게
func _clamp_cam() -> void:
	var r := _map_rect()
	var view := _view_size()
	var top := MAP_TOP / cam.zoom.x
	var p := cam.position
	if r.size.x <= view.x:
		p.x = r.position.x + (r.size.x - view.x) * 0.5
	else:
		p.x = clampf(p.x, r.position.x, r.end.x - view.x)
	if r.size.y <= view.y:
		p.y = r.position.y + (r.size.y - view.y) * 0.5 - top
	else:
		p.y = clampf(p.y, r.position.y - top, r.end.y - view.y - top)
	cam.position = p


## 이 맵 좌표가 맵 영역 가운데 오게 카메라 이동 (only_if_hidden: 이미 보이면 그대로)
func _cam_focus(world: Vector2, instant: bool = false, only_if_hidden: bool = false) -> void:
	if cam == null:
		return
	var view := _view_size()
	if only_if_hidden:
		var sp := _to_screen(world)
		if sp.x > 60.0 and sp.x < get_viewport_rect().size.x - 60.0 and sp.y > MAP_TOP + 60.0 and sp.y < map_bottom - 60.0:
			return
	var target := world - Vector2(view.x * 0.5, view.y * 0.5 + MAP_TOP / cam.zoom.x)
	var old := cam.position
	cam.position = target
	_clamp_cam()
	var goal := cam.position
	if instant:
		return
	cam.position = old
	var tw := create_tween()
	tw.tween_property(cam, "position", goal, 0.25).set_trans(Tween.TRANS_SINE)


func _zoom_by(f: float, screen_at: Vector2) -> void:
	var before := _to_world(screen_at)
	cam.zoom = Vector2.ONE * clampf(cam.zoom.x * f, ZOOM_MIN, ZOOM_MAX)
	var after := _to_world(screen_at)
	cam.position += before - after
	_clamp_cam()


func _exit_tree() -> void:
	Engine.time_scale = 1.0  # 배속은 전투에서만


func _toggle_speed() -> void:
	battle_speed = battle_speed % 3 + 1   # 1 → 2 → 3 → 1
	Engine.time_scale = float(battle_speed)
	GameState.flags["battle_speed"] = battle_speed
	_update_speed_button()


func _process(delta: float) -> void:
	time += delta
	for e in effects:
		e["t"] += delta
	effects = effects.filter(func(e): return e["t"] < 1.0)
	for f in fx:
		f["t"] += delta
	fx = fx.filter(func(f): return f["t"] < f["dur"])
	_update_circles(delta)
	if not _blink.is_empty():
		_blink = _blink.filter(func(n): return is_instance_valid(n))
		for n in _blink:
			(n as CanvasItem).modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(time * 5.0))
	queue_redraw()
	if _ui_dirty:
		_ui_dirty = false
		_rebuild_ui()


# ================================================================ 준비

func _setup_units() -> void:
	# 에디터에서 이 씬만 단독 실행(F6)했을 때를 위한 기본값
	if GameState.summoner == null:
		GameState.summoner = Summoner.create_summoner(GameState.DEFAULT_NAME, "fire", 5)
	if GameState.party.is_empty():
		GameState.party = [Spirit.create("emberbean", 5), Spirit.create("dewdrop", 4)]
	stage = GameState.current_stage
	GameState.current_stage = {}
	if stage.is_empty() and GameState.current_encounter.is_empty() and GameState.current_rival.is_empty():
		GameState.current_encounter = GameState.make_encounter()

	if not stage.is_empty() and not bool(stage.get("hunt", false)):
		rng.seed = hash("stage_" + str(stage["id"]))  # 스테이지마다 같은 맵 (사냥터는 매번 새 맵)
	var fixed: Dictionary = stage.get("terrain", {})
	if fixed.is_empty():
		_generate_terrain()
	else:
		for tid in fixed:
			for p in fixed[tid]:
				_set_terrain(Vector2i(int(p[0]), int(p[1])), str(tid))
	rng.randomize()
	_place_treasure()
	summoner_unit = _add_unit(GameState.summoner, 0, _summoner_cell())
	summoner_unit.is_summoner = true
	# 풀·바람 정령사의 동반자: 정령사 옆에서 함께 싸운다 (레벨은 정령사를 따라감)
	var comp: Spirit = GameState.companion
	if comp != null:
		comp.level = GameState.summoner.level
		comp.clamp_vitals()
		var cc := Vector2i(_mid(), rows - 1)
		if grid.blocked.has(cc):
			cc = Vector2i(_mid() - 2, rows - 1)
		companion_unit = _add_unit(comp, 0, cc)
		companion_unit.is_companion = true
	var bench := _summonable()
	if not bench.is_empty():
		vanguard_unit = _summon(bench[0], _vanguard_cell(), false, 0)

	if not GameState.current_rival.is_empty():
		_setup_rival(GameState.current_rival)
	else:
		var cells: Array = stage.get("enemy_cells", [])
		for i in GameState.current_encounter.size():
			# 큰 맵에서는 야생 정령이 맵 위쪽 1/3쯤에 있어 너무 오래 걸어가지 않게
			var spawn_row := maxi(WILD_SPAWN_ROW, rows / 3 - 1) if rows > 12 else WILD_SPAWN_ROW
			var cell := Vector2i(ENEMY_SPAWN_COLS[i % ENEMY_SPAWN_COLS.size()] + _mid() - 4, spawn_row + (i / ENEMY_SPAWN_COLS.size()))
			if i < cells.size() and grid.in_bounds(cells[i]):
				cell = cells[i]
			stage_enemy_units.append(_add_unit(GameState.current_encounter[i], 1, cell))
		if not GameState.current_encounter.is_empty():
			_log("야생 정령 %d마리가 나타났다!" % GameState.current_encounter.size())
	if not stage.is_empty() and stage.get("guardian") != null:
		guardian_unit = _add_unit(stage["guardian"], 1, _enemy_summoner_cell())
		guardian_unit.is_guardian = true
		_log("수호 정령 %s이(가) 폭주하고 있다! HP를 %d%% 이하로 줄여 실을 드러내자." % [
			guardian_unit.spirit.display_name(), int(GUARDIAN_REVEAL_RATIO * 100)])
	if not stage.is_empty():
		_log("[%s] %s" % [stage["id"], stage["name"]])
	GameState.current_encounter = []
	GameState.current_rival = {}


## 채집 지점 2~4곳: 아이템이 나올 만한 곳(숲·물가·바위 옆·길가)에 반짝임. 그 칸에서 '대기'하면 얻는다 (원작처럼)
const GATHER_POOLS := {
	"forest": ["herb", "red_berry", "oak_twig", "bitter_herb", "sweet_leaf", "grass_flower"],
	"water": ["clear_water", "water_flower", "empty_bottle", "clear_water"],
	"rock": ["rough_ore", "iron_ore", "white_ore", "sharp_stone"],
	"hill": ["rope", "cloth", "leather", "twig", "wind_flower"],
	"lava": ["fire_flower", "iron_ore", "sharp_stone"],
	"plain": ["herb", "twig", "pine_twig", "fire_flower", "wind_flower"],
}


func _place_treasure() -> void:
	if str(stage.get("id", "")) == "1-1":
		return
	var cands := []   # [칸, 지점 종류]
	for row in range(3, rows - 3):
		for col in cols:
			var c := Vector2i(col, row)
			if grid.blocked.has(c) or grid.terrain_at(c) == "circle":
				continue
			var tid := grid.terrain_at(c)
			var kind := ""
			if tid in ["forest", "water", "hill", "lava"]:
				kind = tid
			else:
				for nb in grid.neighbors(c):
					if grid.terrain_at(nb) == "rock":
						kind = "rock"
						break
			if kind != "":
				cands.append([c, kind])
	var n := clampi(2 + int(float(cols * rows) / 140.0), 2, 4)
	var elem := GameState.chapter_element(GameState.active_chapter)
	for i in n:
		if cands.is_empty():
			break
		var pick: Array = cands.pop_at(rng.randi() % cands.size())
		var pool: Array = GATHER_POOLS.get(str(pick[1]), GATHER_POOLS["plain"])
		var iid := str(pool[rng.randi() % pool.size()])
		if rng.randf() < 0.15 and GameData.items.has(elem + "_crystal"):
			iid = elem + "_crystal"   # 가끔 지역 속성 결정
		if not GameData.items.has(iid):
			iid = GameData.random_material(rng)
		treasure[pick[0]] = iid


func _setup_rival(rival: Dictionary) -> void:
	var m: Summoner = rival["summoner"]
	enemy_summoner_unit = _add_unit(m, 1, _enemy_summoner_cell())
	enemy_summoner_unit.is_summoner = true
	enemy_bench = (rival["party"] as Array).duplicate()
	for o in enemy_bench:
		(o as Spirit).affinity = 50   # 적 정령사의 정령은 어느 정도 길들어 있다
	_log("%s의 정령사 %s이(가) 승부를 걸어왔다!" % [GameData.element_name(m.element()), m.display_name()])
	if not enemy_bench.is_empty():
		_summon(enemy_bench[0], _enemy_vanguard_cell(), false, 1)


func _generate_terrain() -> void:
	_generate_theme(map_theme)
	_clear_spawn_zones()
	_ensure_circles(2 if cols * rows < 260 else 3)


## ---- 테마 지형 만들기 (선·덩어리·흩뿌리기를 조합)
func _generate_theme(th: String) -> void:
	var mid_r := rows / 2
	var elem_t: String = {"fire": "lava", "water": "water", "wind": "hill", "grass": "forest"}.get(GameState.chapter_element(GameState.active_chapter), "forest")
	match th:
		"meadow":   # 들꽃 언덕길: 넓은 풀밭, 모래 언덕, 흙길, 나무 몇 그루
			_tline("hill", Vector2i(cols / 3, rows - 1), Vector2i(cols * 2 / 3, 0), 0, 3.0)
			for i in 3:
				_tblob("hill", _rand_cell(3, rows - 4), 1)
			for i in 4:
				_tblob("forest", _rand_cell(2, rows - 3), 1)
			_tscatter("rock", 5, 3, rows - 4)
		"bridge":   # 낡은 돌다리: 가로지르는 강 + 돌다리 두 곳
			_tline("water", Vector2i(0, mid_r), Vector2i(cols - 1, mid_r - 1), 1, 1.5, true)
			for bx in [cols / 4, cols * 3 / 4]:
				for y in range(mid_r - 3, mid_r + 3):
					var c := Vector2i(bx, y)
					if grid.terrain_at(c) == "water":
						_set_terrain(c, "hill")
			for i in 4:
				_tblob("forest", _rand_cell(1, mid_r - 3), 1)
				_tblob("forest", _rand_cell(mid_r + 3, rows - 2), 1)
			_tscatter("rock", 4, 2, rows - 3)
		"forest":   # 실이 끊긴 숲: 빽빽한 숲 사이 빈터
			for i in int(cols * rows / 22):
				_tblob("forest", _rand_cell(1, rows - 2), 1 + rng.randi() % 2)
			_tline("plain", Vector2i(cols / 2, rows - 1), Vector2i(cols / 2 + rng.randi_range(-3, 3), 0), 0, 2.5, true)
			_tscatter("rock", 3, 3, rows - 4)
			_tblob("water", _rand_cell(3, rows - 4), 1)
		"forest_road":   # 경계의 숲길: 양옆 숲 + 가운데 흙길
			for i in int(cols * rows / 20):
				_tblob("forest", _rand_cell(1, rows - 2), 1 + rng.randi() % 2)
			_tline("hill", Vector2i(cols / 2, rows - 1), Vector2i(cols / 2, 0), 1, 2.0, true)
			_tscatter("rock", 3, 2, rows - 3)
		"ruins":   # 결사의 그림자: 돌바닥 위 무너진 기둥 줄
			for y in range(3, rows - 3, 3):
				for x in range(1, cols - 1, 3):
					if rng.randf() < 0.65:
						_set_terrain(Vector2i(x, y), "rock")
			for i in 3:
				_tblob("hill", _rand_cell(2, rows - 3), 1)
			_tblob("forest", _rand_cell(2, rows - 3), 1)
		"fortress":   # 결사 간부: 성벽 한 줄과 성문, 안뜰
			var wall_r := rows / 2 - 1   # 적 출발 줄과 겹치지 않게
			var gate := cols / 2
			for x in cols:
				if absi(x - gate) > 1:
					_set_terrain(Vector2i(x, wall_r), "rock")
			for i in 4:
				_set_terrain(_rand_cell(wall_r + 3, rows - 4), "rock")
			_tblob("hill", Vector2i(gate, wall_r - 2), 1)
			for i in 3:
				_tblob("forest", _rand_cell(wall_r + 2, rows - 2), 1)
		"swamp":   # 안개 늪: 물웅덩이가 여기저기, 덤불
			for i in int(cols * rows / 26):
				_tblob("water", _rand_cell(2, rows - 3), rng.randi() % 2)
			for i in 5:
				_tblob("forest", _rand_cell(2, rows - 3), 1)
		"training":   # 수련장 언덕: 가운데 넓은 모래 고원 + 절벽 바위
			_tblob("hill", Vector2i(cols / 2, mid_r), 3)
			_tscatter("rock", 7, 3, rows - 4)
			for i in 2:
				_tblob("forest", _rand_cell(2, rows - 3), 1)
		"altar":   # 수호 정령의 제단: 가운데 광장(돌길 고리 + 기둥) + 지역 속성 지형
			var cc := Vector2i(cols / 2, mid_r)
			for o in [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3)]:
				_tblob(elem_t, cc + o * Vector2i(2, 1), 2)
			for x in range(cc.x - 3, cc.x + 4):
				for y in range(cc.y - 2, cc.y + 3):
					var c := Vector2i(x, y)
					if grid.in_bounds(c) and grid.distance(c, cc) == 2:
						_set_terrain(c, "hill")
			for o in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(-1, -3), Vector2i(1, 3)]:
				_set_terrain(cc + o, "rock")
		"volcano":   # 불의 지역 야생: 용암 줄기와 화산석
			_tline("lava", Vector2i(0, rng.randi_range(3, rows - 4)), Vector2i(cols - 1, rng.randi_range(3, rows - 4)), 0, 2.0)
			for i in 4:
				_tblob("lava", _rand_cell(2, rows - 3), 1)
			_tscatter("rock", 6, 2, rows - 3)
		"lakes":   # 물의 지역 야생: 큰 호수 두어 개
			for i in 2:
				_tblob("water", _rand_cell(3, rows - 4), 2)
			for i in 3:
				_tblob("forest", _rand_cell(2, rows - 3), 1)
		"canyon":   # 바람의 지역 야생: 모래 협곡, 절벽 줄
			for i in 4:
				_tblob("hill", _rand_cell(2, rows - 3), 2)
			for y in [int(rows * 0.42), int(rows * 0.7)]:
				var gap := rng.randi_range(2, cols - 3)
				for x in cols:
					if absi(x - gap) > 1 and rng.randf() < 0.7:
						_set_terrain(Vector2i(x, y), "rock")
		_:
			var k := float(cols * rows) / 96.0
			for plan in TERRAIN_PLAN:
				for i in maxi(1, int(round(float(plan[1]) * k))):
					_grow_cluster(str(plan[0]), int(plan[2]))


func _rand_cell(r0: int, r1: int) -> Vector2i:
	return Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(r0, maxi(r0, r1)))


## a에서 b까지 구불구불한 줄 (강·길). width = 양옆으로 몇 칸 더. horizontal이면 열을 따라간다
func _tline(tid: String, a: Vector2i, b: Vector2i, width: int, wiggle: float, horizontal := false) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2 + 2
	var ph := rng.randf() * TAU
	for i in steps + 1:
		var k := float(i) / float(steps)
		var p := Vector2(a).lerp(Vector2(b), k)
		if horizontal:
			p.y += sin(k * PI * 2.0 + ph) * wiggle
		else:
			p.x += sin(k * PI * 2.0 + ph) * wiggle
		var c := Vector2i(int(round(p.x)), int(round(p.y)))
		for y in range(c.y - width, c.y + width + 1):
			for x in range(c.x - width, c.x + width + 1):
				var q := Vector2i(x, y)
				if grid.in_bounds(q) and grid.distance(q, c) <= width:
					_set_terrain(q, tid)


## center 둘레 반지름 r 안을 채운 덩어리 (가장자리는 조금씩 비워 자연스럽게)
func _tblob(tid: String, center: Vector2i, r: int) -> void:
	for y in range(center.y - r - 1, center.y + r + 2):
		for x in range(center.x - r - 1, center.x + r + 2):
			var c := Vector2i(x, y)
			if not grid.in_bounds(c):
				continue
			var d := grid.distance(c, center)
			if d < r or (d == r and rng.randf() < 0.7) or (d == r + 1 and rng.randf() < 0.15):
				_set_terrain(c, tid)


func _tscatter(tid: String, n: int, r0: int, r1: int) -> void:
	for i in n:
		var c := _rand_cell(r0, r1)
		if grid.terrain_at(c) == "plain":
			_set_terrain(c, tid)


## 아군·적이 나오는 줄은 막힌 칸(바위)이 없게
func _clear_spawn_zones() -> void:
	var spawn_row := maxi(WILD_SPAWN_ROW, rows / 3 - 1) if rows > 12 else WILD_SPAWN_ROW
	for c in grid.terrain.keys():
		var cell: Vector2i = c
		var near_spawn := cell.y <= 2 or cell.y >= rows - 3 or (absi(cell.y - spawn_row) <= 1 and absi(cell.x - _mid()) <= 5)
		if near_spawn and grid.blocked.has(cell):
			grid.terrain.erase(cell)
			grid.blocked.erase(cell)


func _ensure_circles(n: int) -> void:
	var have := 0
	for c in grid.terrain:
		if str(grid.terrain[c]) == "circle":
			have += 1
	var tries := 0
	while have < n and tries < 60:
		tries += 1
		var c := _rand_cell(3, rows - 4)
		if grid.terrain_at(c) in ["plain", "hill"] and not grid.blocked.has(c):
			_set_terrain(c, "circle")
			have += 1


## 빈 칸 하나에서 시작해 이웃으로 번지며 같은 지형 덩어리를 만든다.
func _grow_cluster(tid: String, cluster_size: int) -> void:
	var start := Vector2i(-1, -1)
	for attempt in 30:
		var c := Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(TERRAIN_ROW_MIN, (rows - 4)))
		if not grid.terrain.has(c):
			start = c
			break
	if start.x < 0:
		return
	var cells: Array[Vector2i] = [start]
	_set_terrain(start, tid)
	var tries := 0
	while cells.size() < cluster_size and tries < 20:
		tries += 1
		var from: Vector2i = cells[rng.randi() % cells.size()]
		var options: Array = []
		for n in grid.neighbors(from):
			if not grid.terrain.has(n) and n.y >= TERRAIN_ROW_MIN and n.y <= (rows - 4):
				options.append(n)
		if options.is_empty():
			continue
		var pick: Vector2i = options[rng.randi() % options.size()]
		cells.append(pick)
		_set_terrain(pick, tid)


func _set_terrain(c: Vector2i, tid: String) -> void:
	if not grid.in_bounds(c):
		return
	grid.terrain[c] = tid
	if not GameData.terrain_passable(tid):
		grid.blocked[c] = true
	else:
		grid.blocked.erase(c)


func _add_unit(s: Spirit, team: int, cell: Vector2i) -> BattleUnit:
	if team == 1:
		GameState.see_spirit(s.species_id)   # 도감: 만난 정령
	var u := BattleUnit.new(s, team, cell)
	u.draw_pos = grid.to_pixel(cell)
	u.joined_round = round_num
	units.append(u)
	return u


# ================================================================ 소환 / 귀환

## 지금 소환할 수 있는 계약 정령 (전장에 없고, 이번 전투에서 쓰러지지 않은)
## 계약한 정령 전체: 파티 + 보관함 + 이번 전투에서 막 계약한 정령
func _all_contracted() -> Array:
	return GameState.party + captured


## 소환할 수 있는 정령 (쓰러지지 않았고 전장에 없는 계약 정령 전부, 보관함 포함)
func _summonable() -> Array:
	var result := []
	for o in _all_contracted():
		var s: Spirit = o
		if s.hp > 0 and _field_unit_of(s) == null:
			result.append(s)
	return result


func _field_unit_of(s: Spirit) -> BattleUnit:
	for o in units:
		var u: BattleUnit = o
		if u.spirit == s and u.is_active():
			return u
	return null


func _summoned_count(team: int = 0) -> int:
	var n := 0
	for o in units:
		var u: BattleUnit = o
		if u.team == team and not u.is_summoner and not u.is_companion and u.is_active():
			n += 1
	return n


func _can_summon_more() -> bool:
	return _summoned_count() < GameState.summoner.summon_limit() and not _summonable().is_empty()


func _summoner_of(team: int) -> BattleUnit:
	return summoner_unit if team == 0 else enemy_summoner_unit


## 정령사 주변의 빈 칸
## 소환할 수 있는 칸: 정령사 바로 옆 빈 칸 + 그 진영이 차지한 마법진(우리 편 파랑 / 적 빨강) 중 빈 칸
func _summon_cells(m: BattleUnit) -> Dictionary:
	var result := _free_cells_around(m.cell)
	var occ := _occupied(null)
	var mine := CIRCLE_ALLY if m.team == 0 else CIRCLE_ENEMY
	for c in circle_state:
		var st: Dictionary = circle_state[c]
		if st["to"] == mine and not occ.has(c):
			result[c] = true
	return result


func _free_cells_around(c: Vector2i) -> Dictionary:
	var occ := _occupied(null)
	var result := {}
	for n in grid.neighbors(c):
		if grid.is_walkable(n) and not occ.has(n):
			result[n] = true
	return result


func _summon(s: Spirit, cell: Vector2i, pay: bool, team: int) -> BattleUnit:
	var m: Summoner = _summoner_of(team).spirit
	if pay:
		m.mp = maxi(0, m.mp - m.summon_cost(s))
	var u := _add_unit(s, team, cell)
	if team == 0:
		s.add_affinity(4)  # 자주 소환할수록 친밀도 상승
		if not participated.has(s):
			participated.append(s)
		_log("%s을(를) 소환했다! (다음 라운드부터 행동)" % s.display_name())
	else:
		u.owned = true
		enemy_bench.erase(s)
		_log("적 정령사 %s이(가) %s을(를) 소환했다!" % [m.display_name(), s.display_name()])
	_effect("소환!", u.draw_pos, COLOR_PLACE)
	# 등장 연출: 마법진 + 빛기둥 → 통! 하고 나타남
	u.pop = 0.0
	u.fade = 0.0
	_add_fx("summon", u.draw_pos, GameData.element_color(s.element()).lightened(0.25), 0.8)
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(u, "pop", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(u, "fade", 1.0, 0.2)
	return u


## 소환 유지비: 라운드마다 소환해 둔 정령의 코스트만큼 정령사 MP가 빠진다.
## MP가 모자라면 그 정령은 제어를 벗어나 야생으로 돌아간다 (원작과 같음). 다시 디스펠하면 돌아온다.
func _pay_upkeep(team: int) -> void:
	var master := _summoner_of(team)
	if master == null or not master.is_active():
		return
	for o in units.duplicate():
		var u: BattleUnit = o
		if u.team != team or u.is_summoner or u.is_companion or not u.is_active() or u.is_guardian:
			continue
		var cost := u.spirit.upkeep()
		if master.spirit.mp >= cost:
			master.spirit.mp -= cost
			continue
		_go_wild(u)


func _go_wild(u: BattleUnit) -> void:
	var was_ally := u.team == 0
	u.team = 1
	u.owned = false
	u.done = true
	u.joined_round = round_num
	u.buffs = []
	if was_ally:
		u.spirit.add_affinity(-15)
	_effect("폭주!", u.draw_pos + Vector2(0, -20), Color(1.0, 0.45, 0.35))
	_add_fx("rise", u.draw_pos, Color(1.0, 0.35, 0.3), 0.9)
	_log("MP가 모자라 %s이(가) 제어를 벗어나 야생으로 돌아갔다!%s" % [u.spirit.display_name(), " 디스펠하면 되찾을 수 있다." if was_ally else ""])


## 다음 라운드 유지비 합계 (정보 표시·경고용)
func _upkeep_total(team: int) -> int:
	var total := 0
	for o in units:
		var u: BattleUnit = o
		if u.team == team and not u.is_summoner and u.is_active() and not u.is_guardian:
			total += u.spirit.upkeep()
	return total


func _recall(u: BattleUnit) -> void:
	u.recalled = true
	u.spirit.add_affinity(-5)
	_vanish(u, "capture", COLOR_ALLY_TARGET)
	_log("%s이(가) 정령사 곁으로 돌아왔다." % u.spirit.display_name())
	_effect("귀환", u.draw_pos, COLOR_ALLY_TARGET)


# ================================================================ 턴 진행

func _start_round() -> void:
	round_num += 1
	for o in units:
		var u: BattleUnit = o
		u.done = false
		if round_num > 1 and u.is_active():
			u.tick_buffs()
			var regen := u.spirit.mp_regen()
			u.spirit.mp = mini(u.spirit.max_mp(), u.spirit.mp + regen)
			if u.team == 0 and not u.is_summoner:
				u.spirit.add_affinity(1)  # 전장에 함께 있는 동안 친밀도 상승
	if round_num > 1:
		_pay_upkeep(0)
		_pay_upkeep(1)
		_tick_status()
		_apply_round_terrain()
	if _check_end():
		return
	_start_player_phase()
	if round_num == 2:
		_tutorial("round2")
	_script_event("round%d" % round_num)


# ---------------------------------------------------------------- 아군 턴

## 쌓인 아이템 획득 팝업을 차례로 보여 준다
func _flush_popups() -> void:
	while not popup_queue.is_empty():
		var p: Dictionary = popup_queue.pop_front()
		await ItemPopup.show_items(ui_root, p["ids"], str(p["title"]), "전투가 끝나면 가방에 들어간다")


func _start_player_phase() -> void:
	_flush_popups()   # 적 턴(반격 등)에 떨어진 아이템 — 팝업이 떠 있는 동안은 맵을 누를 수 없다
	_clear_selection()
	phase = "select"
	_mark_ui()


## 이번 아군 턴에 아직 행동할 수 있는 유닛 (방금 소환된 정령 제외)
func _ready_allies() -> Array:
	var result := []
	for o in units:
		var u: BattleUnit = o
		if _is_ready(u):
			result.append(u)
	return result


func _is_ready(u: BattleUnit) -> bool:
	return u != null and u.team == 0 and u.is_active() and not u.done and u.joined_round < round_num \
		and u.status != "sleep" and u.status != "petrify" and u.status != "confusion"


func _clear_selection() -> void:
	active = null
	menu_open = false
	preview_cell = Vector2i(-1, -1)
	choose_target = null
	summoning = false
	has_moved = false
	move_origin = Vector2i(-1, -1)
	submenu = ""
	pending = {}
	reachable = {}
	targets = {}
	place_cells = {}


func _select_unit(u: BattleUnit) -> void:
	_cam_focus(u.draw_pos, false, true)
	_clear_selection()
	active = u
	inspected = null
	inspected_cell = Vector2i(-1, -1)
	reachable = _reachable_for(u)
	phase = "player"
	_mark_ui()
	_tutorial("select_summoner" if u.is_summoner else "select")
	_script_event("select")


func _deselect() -> void:
	_clear_selection()
	phase = "select"
	_mark_ui()


## 선택한 유닛의 행동이 끝났을 때
func _finish_unit() -> void:
	if active != null:
		active.done = true
	_clear_selection()
	if _check_end():
		return
	# 모두 행동해도 자동으로 넘어가지 않는다 — '턴 종료'를 눌러야 적 턴 (사용자 요청)
	phase = "select"
	_mark_ui()


func _can_end_phase() -> bool:
	return phase == "select" or (phase == "player" and not has_moved)


## '턴 종료' 버튼: 확인 창을 띄운다
func _confirm_end_phase() -> void:
	if not _can_end_phase():
		if phase == "player" and has_moved:
			_log("먼저 행동하거나 이동을 취소하세요.")
		return
	var left := _ready_allies().size()
	var body := "모든 아군이 행동했습니다." if left == 0 else "아직 행동하지 않은 아군이 %d명 있습니다.\n턴을 종료하면 모두 대기합니다." % left
	_confirm_popup("턴을 종료할까요?", body, "턴 종료", _on_end_phase, "취소")


func _on_end_phase() -> void:
	if not _can_end_phase():
		if phase == "player" and has_moved:
			_log("먼저 행동하거나 이동을 취소하세요.")
		return
	for o in _ready_allies():
		var bu: BattleUnit = o
		bu.done = true
	_script_event("end_turn")
	_start_enemy_phase()


# ---------------------------------------------------------------- 적 턴

func _start_enemy_phase() -> void:
	_clear_selection()
	phase = "enemy"
	_mark_ui()
	_tutorial("enemy_phase")
	var order := []
	for o in units:
		var u: BattleUnit = o
		if u.is_active() and u.joined_round < round_num and (u.team == 1 or u.status == "confusion"):
			order.append(u)
	order.sort_custom(_compare_speed)
	for o in order:
		var u: BattleUnit = o
		if not u.is_active():
			continue
		if u.cannot_act():
			_log("%s은(는) %s 상태라 움직이지 못한다." % [u.spirit.display_name(), BattleUnit.STATUS_NAMES[u.status]])
			continue
		active = u
		_mark_ui()
		if u.status == "confusion":
			await _run_confused_turn(u)
		elif u.is_summoner:
			await _run_enemy_summoner_turn(u)
		else:
			await _run_enemy_turn(u)
		active = null
		if _check_end():
			return
	_start_round()


## 라운드 시작 시 지형 효과: 물가/용암/마법진의 회복, 용암 화상
func _apply_round_terrain() -> void:
	for o in units.duplicate():
		var u: BattleUnit = o
		if not u.is_active() or u.is_guardian:
			continue  # 실이 엉킨 수호 정령은 지형(마법진·물가 등)의 힘을 받지 못한다
		# 장비의 라운드 회복 (생명의 씨앗·마력의 샘물병 등)
		var hr := u.spirit.extra_bonus("hp_regen")
		if hr > 0 and u.spirit.hp < u.spirit.max_hp():
			u.spirit.hp = mini(u.spirit.max_hp(), u.spirit.hp + hr)
			_effect("+%d" % hr, u.draw_pos + Vector2(0, -6), Color(0.5, 1.0, 0.6))
		var mr := u.spirit.extra_bonus("mp_regen")
		if mr > 0 and u.spirit.mp < u.spirit.max_mp():
			u.spirit.mp = mini(u.spirit.max_mp(), u.spirit.mp + mr)
		var tid := grid.terrain_at(u.cell)
		var mp_ratio := GameData.terrain_round_mp(tid)
		if mp_ratio > 0.0 and u.spirit.mp < u.spirit.max_mp():
			var mp_gain := mini(u.spirit.max_mp() - u.spirit.mp, maxi(1, int(round(u.spirit.max_mp() * mp_ratio))))
			u.spirit.mp += mp_gain
			_effect("MP+%d" % mp_gain, u.draw_pos + Vector2(0, 18), Color(0.55, 0.75, 1.0))
		var ratio := GameData.terrain_round_hp(tid, u.spirit.element())
		if ratio == 0.0:
			continue
		var amount := maxi(1, int(round(u.spirit.max_hp() * absf(ratio))))
		if ratio > 0.0:
			if u.spirit.hp >= u.spirit.max_hp():
				continue
			u.spirit.hp = mini(u.spirit.max_hp(), u.spirit.hp + amount)
			_wake_if_healed(u)
			_effect("+%d" % amount, u.draw_pos, Color(0.5, 1.0, 0.6))
			_log("%s이(가) %s에서 기운을 회복했다. (+%d)" % [u.spirit.display_name(), GameData.terrain_name(tid), amount])
		else:
			u.spirit.hp = maxi(0, u.spirit.hp - amount)
			_effect("-%d" % amount, u.draw_pos, Color(1.0, 0.55, 0.25))
			_log("%s이(가) %s의 열기에 %d 피해를 입었다." % [u.spirit.display_name(), GameData.terrain_name(tid), amount])
			if u.spirit.hp <= 0:
				_knock_out(u)


func _compare_speed(a: BattleUnit, b: BattleUnit) -> bool:
	var sa := a.agility()
	var sb := b.agility()
	if sa == sb:
		return a.team < b.team
	return sa > sb


func _check_end() -> bool:
	if phase == "over":
		return true
	if not summoner_unit.is_active():
		_finish(false)
		return true
	if enemy_summoner_unit != null and not enemy_summoner_unit.is_active():
		_finish(true)
		return true
	for o in units:
		var u: BattleUnit = o
		if u.team == 1 and u.is_active():
			return false
	_finish(true)
	return true


func _finish(victory: bool) -> void:
	phase = "over"
	active = null
	tut_queue.clear()
	tut_focus = []
	tut_bubble.visible = false
	var lines: Array[String] = []
	if victory:
		var beat_rival := enemy_summoner_unit != null and not enemy_summoner_unit.is_active()
		if beat_rival:
			lines.append("적 정령사 %s을(를) 쓰러뜨렸다!" % enemy_summoner_unit.spirit.display_name())
		var lv_total := 0
		for o in defeated + captured:
			lv_total += (o as Spirit).level
		if beat_rival:
			lv_total += enemy_summoner_unit.spirit.level * 2
		var won_gold := GameState.battle_gold(lv_total)
		GameState.gold += won_gold
		lines.append("@gold:%d:보유 %d" % [won_gold, GameState.gold])
		if beat_rival or rng.randf() < 0.4:
			var eid := GameData.random_equipment(rng)
			GameState.inventory.append(eid)
			lines.append("장비 획득: %s" % GameData.equipment_desc(eid))
		if rng.randf() < 0.5:
			battle_loot.append(GameData.random_material(rng))
		GameState.battles_won += 1
		if not stage.is_empty():
			lines.append_array(GameState.complete_stage(str(stage["id"])))
	else:
		lines.append("%s이(가) 쓰러졌다..." % GameState.summoner.display_name())
		lines.append("정령들과 함께 돌아가 회복합니다." + (" 월드맵에서 다시 도전할 수 있어요." if not stage.is_empty() else ""))
	lines.append_array(_xp_summary())
	if not battle_loot.is_empty():
		var names := PackedStringArray()
		for iid in battle_loot:
			GameState.add_item(str(iid))
			names.append(GameData.item_name(str(iid)))
		lines.append("주운 것: " + ", ".join(names))
		battle_loot = []
	lines.append_array(_keep_captured())
	GameState.heal_all()
	GameState.save_game()
	_mark_ui()
	_show_result(victory, lines)


## 디스펠로 계약한 정령은 승패·후퇴와 관계없이 내 정령이 된다.
func _keep_captured() -> Array[String]:
	var lines: Array[String] = []
	for o in captured:
		var s: Spirit = o
		var where := GameState.add_captured(s)
		lines.append("%s 계약 완료 → %s" % [s.display_name(), where])
	captured = []
	return lines


# ================================================================ 이동/피해 공용

func _move_cost_fn(u: BattleUnit) -> Callable:
	var el := u.spirit.element()
	return func(c: Vector2i) -> int: return GameData.terrain_move_cost(grid.terrain_at(c), el)


func _reachable_for(u: BattleUnit) -> Dictionary:
	var mv := 1 if u.status == "slow" else u.spirit.stat("mov") + u.stat_add("mov")   # 지체: 이동력 1
	return grid.reachable(u.cell, mv, _occupied(u), _move_cost_fn(u))


func _attack_power(u: BattleUnit) -> int:
	if u.is_summoner:
		return (u.spirit as Summoner).attack_power()
	return BattleLogic.BASIC_ATTACK_POWER


## 지형까지 반영한 피해 계산. use_rng=false면 기대값.
func _damage(attacker: BattleUnit, from_cell: Vector2i, target: BattleUnit, power: int, element: String, use_rng: bool) -> int:
	return BattleLogic.calc_damage(attacker.spirit, target.spirit, power, element,
		rng if use_rng else null, grid.terrain_at(from_cell), grid.terrain_at(target.cell),
		attacker.stat_mult("str"), target.stat_mult("def"))


func _unit_at(c: Vector2i) -> BattleUnit:
	for o in units:
		var u: BattleUnit = o
		if u.is_active() and u.cell == c:
			return u
	return null


func _occupied(exclude: BattleUnit) -> Dictionary:
	var result := {}
	for o in units:
		var u: BattleUnit = o
		if u != exclude and u.is_active():
			result[u.cell] = u
	return result


# ================================================================ 입력

func _unhandled_input(event: InputEvent) -> void:
	# 두 손가락: 확대·축소
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch_dist = 0.0
		if _touches.size() >= 2:
			_dragged = true
		return
	if event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		_touches[dr.index] = dr.position
		if _touches.size() >= 2:
			var ps: Array = _touches.values()
			var d := (ps[0] as Vector2).distance_to(ps[1])
			if _pinch_dist > 0.0:
				_zoom_by(d / _pinch_dist, ((ps[0] as Vector2) + (ps[1] as Vector2)) * 0.5)
			_pinch_dist = d
			_dragged = true
		return
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		_zoom_by(mg.factor, mg.position)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.1, mb.position)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.1, mb.position)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if mb.position.y > map_bottom + 4.0 or mb.position.y < MAP_TOP:
				return
			_pressing = true
			_dragged = false
			_press_at = mb.position
			_drag_from = mb.position
		elif _pressing:
			_pressing = false
			if not _dragged:
				_on_tap(_to_world(mb.position))
		return
	if event is InputEventMouseMotion and _pressing:
		var mm := event as InputEventMouseMotion
		if not _dragged and mm.position.distance_to(_press_at) > 14.0:
			_dragged = true
		if _dragged and _touches.size() < 2:
			cam.position -= (mm.position - _drag_from) / cam.zoom.x
			_clamp_cam()
		_drag_from = mm.position


func _on_tap(pos: Vector2) -> void:
	var c := grid.from_pixel(pos)
	if not grid.in_bounds(c):
		return
	var u := _unit_at(c)
	if _script_active():
		_script_tap(c, u)
		return
	match phase:
		"select":
			if _is_ready(u):
				_select_unit(u)
			else:
				_inspect(u, c)
		"player":
			if summoning:
				_inspect(u if u != active else null, c)
			elif not has_moved and reachable.has(c):
				menu_open = false
				submenu = ""
				if c == preview_cell:
					_move_player(c)
				else:
					preview_cell = c
					_mark_ui()
			elif u == active and not has_moved:
				# 미리보기 중이면 미리보기 취소, 아니면 '제자리에서 행동' 메뉴 열기/닫기
				if grid.in_bounds(preview_cell):
					preview_cell = Vector2i(-1, -1)
				else:
					menu_open = not menu_open
				_mark_ui()
			elif u != null and u.team != 0 and grid.in_bounds(preview_cell) and not has_moved:
				# 미리보기 칸으로 이동한 뒤 그 적에 대한 행동 메뉴
				_move_then_menu(preview_cell, u)
			elif _is_ready(u) and u != active:
				if has_moved:
					_log("먼저 행동하거나 이동을 취소하세요.")
				else:
					_select_unit(u)
			elif u != null and u != active and _has_usable_option(active, u):
				_open_target_menu(u)
			elif u == null and not has_moved and submenu == "":
				_deselect()  # 빈 곳을 누르면 선택 취소
			else:
				_inspect(u if u != active else null, c)
		"choose":
			if u != null and u != active and _has_usable_option(active, u):
				_open_target_menu(u)
			else:
				_cancel_choose()
		"targeting":
			if targets.has(c) and not _script_active() and (_is_tab_attack(pending) or str(pending.get("type", "")) == "dispel") \
					and (targets[c] as BattleUnit).team != active.team:
				var pre := pending
				var tu: BattleUnit = targets[c]
				pending = {}
				targets = {}
				_open_target_menu(tu, pre)
			elif targets.has(c):
				_execute_player_action(targets[c])
			elif u != null and u.team != active.team:
				_log("사거리 밖이라 고를 수 없습니다.")   # 공격할 수 없는 적은 누를 수 없음
			else:
				_cancel_targeting()
		"placing":
			if place_cells.has(c):
				_execute_summon(pending["spirit"], c)
			else:
				_cancel_targeting()


## 이 유닛이 쓸 수 있는 가장 긴 공격 사거리 (일반 공격 / 정령 스킬 / 정령사 공격 스킬)
func _max_attack_range(u: BattleUnit) -> int:
	var r := BattleLogic.BASIC_ATTACK_RANGE
	if u.is_summoner:
		for o in (u.spirit as Summoner).skill_ids:
			var sk: Dictionary = GameData.summoner_skills[str(o)]
			if str(sk.get("type", "")) in ["attack", "debuff"]:
				r = maxi(r, int(sk.get("range_max", 1)))
	else:
		for sid in u.spirit.known_skills():
			r = maxi(r, int(GameData.skills[sid]["range_max"]))
	return r


## 전장에 서 있는 유닛과 위치의 요약값. 쓰러짐·계약·귀환한 유닛은 units에 남아 있으므로
## units.size() 대신 이것으로 범위 표시를 다시 계산할지 판단한다.
func _board_sig() -> int:
	var parts := []
	for o in units:
		var u: BattleUnit = o
		if u.is_active():
			parts.append([u.get_instance_id(), u.cell])
	return hash(parts)


## 누른 유닛이 다음 차례에 갈 수 있는 칸과, 거기서 공격이 닿는 칸을 계산해 둔다.
func _update_inspect_overlay() -> void:
	var key := ""
	if inspected != null and inspected.is_active():
		key = "%d:%s:%d:%d" % [inspected.get_instance_id(), str(inspected.cell), round_num, _board_sig()]
	if key == _inspect_key:
		return
	_inspect_key = key
	inspect_move = {}
	inspect_threat = {}
	if key == "":
		return
	inspect_move = _reachable_for(inspected)
	inspect_move[inspected.cell] = 0
	var rmax := _max_attack_range(inspected)
	for row in rows:
		for col in cols:
			var c := Vector2i(col, row)
			if inspect_move.has(c) or grid.blocked.has(c):
				continue
			for m in inspect_move:
				var d := grid.distance(m, c)
				if d >= 1 and d <= rmax:
					inspect_threat[c] = true
					break


## from_cells(칸 -> any) 중 하나에서 거리 1~rmax 안에 드는 칸 (from_cells와 바위 제외)
func _threat_from(from_cells: Dictionary, rmax: int) -> Dictionary:
	var result := {}
	for row in rows:
		for col in cols:
			var c := Vector2i(col, row)
			if from_cells.has(c) or grid.blocked.has(c):
				continue
			for f in from_cells:
				var d := grid.distance(f, c)
				if d >= 1 and d <= rmax:
					result[c] = true
					break
	return result


func _update_active_overlay() -> void:
	var key := ""
	if active != null and active.team == 0 and phase in ["player", "choose"]:
		key = "%d:%s:%s:%s:%d" % [active.get_instance_id(), str(active.cell), str(has_moved), str(preview_cell), _board_sig()]
	if key == _active_key:
		return
	_active_key = key
	range_cells = {}
	hit_now = {}
	reach_targets = {}
	if key == "":
		return
	var rmax := _max_attack_range(active)
	var origin_cell := preview_cell if grid.in_bounds(preview_cell) else active.cell
	for row in rows:
		for col in cols:
			var c := Vector2i(col, row)
			var d := grid.distance(origin_cell, c)
			if not grid.blocked.has(c) and d >= 1 and d <= rmax:
				range_cells[c] = true
	var from := {active.cell: 0}
	if not has_moved:
		for c in reachable:
			from[c] = 0
	for o in units:
		var e: BattleUnit = o
		if e.team == 0 or not e.is_active():
			continue
		if range_cells.has(e.cell):
			hit_now[e.cell] = true
		for f in from:
			var d2 := grid.distance(f, e.cell)
			if d2 >= 1 and d2 <= rmax:
				reach_targets[e.cell] = true
				break


func _inspect(u: BattleUnit, c: Vector2i) -> void:
	inspected = u
	inspected_cell = c if u == null else Vector2i(-1, -1)
	_mark_ui()


# ================================================================ 아군 행동

func _move_player(c: Vector2i) -> void:
	phase = "busy"
	submenu = ""
	inspected = null
	inspected_cell = Vector2i(-1, -1)
	move_origin = active.cell
	preview_cell = Vector2i(-1, -1)
	_mark_ui()
	await _animate_move(active, c)
	has_moved = true
	reachable = {}
	picked_this_move = false
	phase = "player"
	_mark_ui()
	_tutorial("moved")
	_script_event("moved")


func _move_then_menu(c: Vector2i, t: BattleUnit) -> void:
	await _move_player(c)
	if phase == "player" and t.is_active():
		_open_target_menu(t)


func _confirm_preview_move() -> void:
	if grid.in_bounds(preview_cell) and not has_moved:
		_move_player(preview_cell)


func _undo_move() -> void:
	if phase != "player" or not has_moved or summoning:
		return
	if picked_this_move:
		_log("보물을 주워서 이동을 되돌릴 수 없습니다.")
		return
	phase = "busy"
	submenu = ""
	_mark_ui()
	await _animate_move(active, move_origin)
	has_moved = false
	move_origin = Vector2i(-1, -1)
	reachable = _reachable_for(active)
	phase = "player"
	_mark_ui()


func _on_attack() -> void:
	_begin_targeting({"type": "attack"})


func _open_submenu(which: String) -> void:
	submenu = which
	_mark_ui()


func _close_submenu() -> void:
	submenu = ""
	_mark_ui()


func _choose_skill(sid: String) -> void:
	submenu = ""
	_begin_targeting({"type": "skill", "skill_id": sid})


func _choose_summoner_skill(sid: String) -> void:
	var action := {"type": "sskill", "skill_id": sid}
	if _script_active():
		submenu = ""
		_begin_targeting(action)
		return
	_show_action_info(action)


## 스킬·도구를 고르면 먼저 설명 창 → [사용하기]를 누르면 대상 고르기 (사용자 요청)
var action_info: Control = null


func _show_action_info(action: Dictionary) -> void:
	_close_action_info()
	var u := active
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.4)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)
	action_info = overlay
	var title := ""
	var lines := PackedStringArray()
	var reason := ""
	if str(action["type"]) == "sskill":
		var sk: Dictionary = GameData.summoner_skills[action["skill_id"]]
		title = str(sk["name"])
		var side: String = str({"enemy": "적", "ally": "아군 (자신 포함)", "self": "자신"}.get(str(sk.get("target", "enemy")), ""))
		var rr := "%d~%d칸" % [int(sk.get("range_min", 0)), int(sk.get("range_max", 0))] if str(sk.get("target", "")) != "self" else "자신"
		lines.append("MP %d (지금 %d) · 대상 %s · 사거리 %s%s" % [int(sk["mp"]), u.spirit.mp, side, rr,
			(" · 범위 %d칸" % int(sk["area"])) if int(sk.get("area", 0)) > 0 else ""])
		match str(sk.get("type", "")):
			"heal":
				lines.append("회복: 최대 HP의 %d%% + %d" % [int(round(float(sk.get("heal_ratio", 0.3)) * 100)), int(sk.get("heal_flat", 0)) + u.spirit.level])
			"buff", "debuff":
				lines.append("%s %s · %d라운드" % ["올림" if str(sk["type"]) == "buff" else "내림", Spirit.STAT_NAMES.get(str(sk.get("stat", "")), str(sk.get("stat", ""))), int(sk.get("rounds", 2))])
			"cure":
				lines.append("상태이상(독·잠·혼란·지체·석화)을 푼다")
		lines.append(str(sk.get("desc", "")))
		lines.append("반격을 받지 않는다")
		reason = _block_reason(u, action, int(sk["mp"]))
	else:
		var iid := str(action["item_id"])
		title = GameData.item_name(iid)
		lines.append(GameData.item_info(iid).replace("\n", "\n"))
		lines.append("쓰면 사라지고 이 유닛의 행동이 끝난다")
		reason = "" if not _item_targets(u, u.cell, iid).is_empty() else "대상 없음"
	var panel := _window_panel(title)
	panel.position = Vector2(40, 330)
	panel.custom_minimum_size = Vector2(640, 0)
	overlay.add_child(panel)
	var vb: VBoxContainer = panel.get_child(0)
	for ln in lines:
		if ln != "":
			vb.add_child(UIKit.label(ln, 20, Color(0.9, 0.92, 1.0)))
	if reason != "":
		vb.add_child(UIKit.label("지금은 쓸 수 없음: " + reason, 19, UIKit.BAD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var ok := UIKit.button("사용하기", _use_from_info.bind(action), reason != "", 60)
	ok.add_theme_color_override("font_color", UIKit.GOLD)
	row.add_child(ok)
	row.add_child(UIKit.button("닫기", _close_action_info, false, 60))


func _close_action_info() -> void:
	if action_info != null:
		action_info.queue_free()
		action_info = null


func _use_from_info(action: Dictionary) -> void:
	_close_action_info()
	submenu = ""
	_begin_targeting(action)


func _on_dispel() -> void:
	_begin_targeting({"type": "dispel"})


func _on_recall() -> void:
	if active.is_summoner:
		_begin_targeting({"type": "recall"})
	else:
		# 정령 스스로 귀환
		phase = "busy"
		_recall(active)
		_mark_ui()
		await get_tree().create_timer(ACTION_DELAY).timeout
		_finish_unit()


## 정령은 정령사 바로 옆 칸이나 마법진 위에 있을 때만 귀환할 수 있다 (이동 후 위치 기준)
func _can_recall(u: BattleUnit) -> bool:
	if u == null or u.is_summoner or u.is_companion or not u.is_active():
		return false
	if grid.terrain_at(u.cell) == "circle":
		return true
	var m := _summoner_of(u.team)
	return m != null and m.is_active() and grid.distance(u.cell, m.cell) <= 1


func _choose_summon(s: Spirit) -> void:
	submenu = ""
	var cells := _summon_cells(active)
	if cells.is_empty():
		_log("정령사 주변에 소환할 빈 칸이 없습니다.")
		_mark_ui()
		return
	pending = {"type": "summon", "spirit": s}
	place_cells = cells
	inspected = null
	inspected_cell = Vector2i(-1, -1)
	phase = "placing"
	_mark_ui()


## 소환 후에도 MP·한도·빈 칸이 남으면 계속 소환할 수 있다. '소환 완료'로 정령사 행동 종료.
func _execute_summon(s: Spirit, cell: Vector2i) -> void:
	phase = "busy"
	pending = {}
	place_cells = {}
	_summon(s, cell, true, 0)
	_script_event("summoned")
	summoning = true
	has_moved = true          # 소환을 시작하면 더 이상 이동/이동 취소 불가
	move_origin = Vector2i(-1, -1)
	reachable = {}
	_mark_ui()
	await get_tree().create_timer(0.3).timeout
	var stop := _summon_stop_reason()
	if stop == "":
		phase = "player"
		submenu = "summon"
		_mark_ui()
	else:
		_log("더 소환할 수 없어 정령사의 행동을 마쳤다. (%s)" % stop)
		_finish_unit()


## 계속 소환할 수 없는 이유. 가능하면 "".
func _summon_stop_reason() -> String:
	var m := GameState.summoner
	if _summoned_count() >= m.summon_limit():
		return "소환 한도 %d/%d" % [_summoned_count(), m.summon_limit()]
	if _summonable().is_empty():
		return "남은 계약 정령 없음"
	if _summon_cells(active).is_empty():
		return "주변에 빈 칸 없음"
	for o in _summonable():
		if m.mp >= m.summon_cost(o):
			return ""
	return "MP 부족"


func _on_summon_done() -> void:
	_log("%s이(가) 소환을 마쳤다." % active.spirit.display_name())
	_finish_unit()


func _on_wait() -> void:
	if phase != "player":
		return
	_log("%s은(는) 대기했다." % active.spirit.display_name())
	# 채집 지점에서 대기하면 아이템을 얻는다 (원작처럼 따로 '조사' 없이)
	if treasure.has(active.cell):
		var iid := str(treasure[active.cell])
		treasure.erase(active.cell)
		battle_loot.append(iid)
		_effect("획득: " + GameData.item_name(iid), active.draw_pos + Vector2(0, -24), UIKit.GOLD)
		_log("%s이(가) %s을(를) 찾았다! (전투가 끝나면 가방으로)" % [active.spirit.display_name(), GameData.item_name(iid)])
		phase = "busy"
		await ItemPopup.show_items(ui_root, [iid], "무언가 찾았다!", "전투가 끝나면 가방에 들어간다")
		phase = "player"
	_finish_unit()


func _can_retreat() -> bool:
	return phase == "select" or (phase == "player" and not has_moved)


## 후퇴 확인 창 (턴 종료 옆이라 잘못 누르지 않게)
func _confirm_retreat() -> void:
	if not _can_retreat():
		return
	_confirm_popup("후퇴할까요?", "이번 전투에서 계약한 정령은 데려갑니다.\n경험치와 보상은 받지 못합니다.", "후퇴", _on_retreat, "계속 싸우기")


## 가운데 확인 창 (제목·설명·[확인][취소])
func _confirm_popup(title: String, body: String, ok_text: String, on_ok: Callable, cancel_text: String) -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.65)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(overlay)
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_stylebox_override("panel", _pill_style(Color(0.08, 0.09, 0.14, 0.98), UIKit.GOLD.darkened(0.2), 16))
	overlay.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	box.add_child(vb)
	vb.add_child(UIKit.label(title, 32, UIKit.GOLD, true))
	vb.add_child(UIKit.label(body, 22, Color.WHITE, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	# 취소는 왼쪽, 확인(예)은 오른쪽
	var no := UIKit.button(cancel_text, overlay.queue_free)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(no)
	var ok := UIKit.button(ok_text, func():
		overlay.queue_free()
		on_ok.call())
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.add_theme_color_override("font_color", UIKit.GOLD)
	row.add_child(ok)


## 후퇴해도 디스펠로 계약한 정령은 데려간다. (경험치·장비 보상은 없음)
func _on_retreat() -> void:
	if not _can_retreat():
		return
	phase = "over"
	var lines := _keep_captured()
	GameState.heal_all()
	GameState.save_game()
	if lines.is_empty():
		GameState.hub_message = "전투에서 후퇴했습니다."
	else:
		GameState.hub_message = "후퇴했습니다. " + " / ".join(PackedStringArray(lines))
	get_tree().change_scene_to_file(_exit_scene())


# ---------------------------------------------------------------- 대상을 눌러 행동 고르기

## 이 대상에게 지금 쓸 수 있는 행동이 하나라도 있나 (없으면 공격 선택 창을 열지 않고 정보만)
func _has_usable_option(u: BattleUnit, t: BattleUnit) -> bool:
	for o in _target_options(u, t):
		if bool(o["ok"]):
			return true
	return false


func _open_target_menu(t: BattleUnit, preselect: Dictionary = {}) -> void:
	if not _script_active() and not _has_usable_option(active, t):
		inspected = t
		inspected_cell = Vector2i(-1, -1)
		_log("%s에게는 지금 할 수 있는 행동이 없습니다. (사거리 밖 / MP 부족)" % t.spirit.display_name())
		_mark_ui()
		return
	choose_target = t
	inspected = t
	inspected_cell = Vector2i(-1, -1)
	targets = {t.cell: t}
	submenu = ""
	phase = "choose"
	if t.team != active.team:
		# 원작처럼 '공격 선택' 창: 쓸 기술을 고르고 명중·피해·반격을 비교한 뒤 확인
		var opts := _target_options(active, t)
		confirm_pick = 0
		for i in opts.size():
			if bool(opts[i]["ok"]):
				confirm_pick = i
				break
		for i in opts.size():
			if not preselect.is_empty() and str(opts[i]["action"].get("type", "")) == str(preselect.get("type", "")) \
					and str(opts[i]["action"].get("skill_id", "")) == str(preselect.get("skill_id", "")) and bool(opts[i]["ok"]):
				confirm_pick = i
		_show_attack_confirm()
	_mark_ui()
	_tutorial("choose")


func _stop_count() -> void:
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	_count_tween = null
	_count_fns.clear()


func _close_attack_confirm() -> void:
	_stop_count()
	if attack_confirm != null:
		attack_confirm.queue_free()
		attack_confirm = null


func _show_attack_confirm() -> void:
	_close_attack_confirm()
	var u := active
	var t := choose_target
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.4)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)
	attack_confirm = overlay
	var panel := _window_panel("공격 선택")
	panel.position = Vector2(16, 200)
	panel.custom_minimum_size = Vector2(688, 0)
	overlay.add_child(panel)
	var vb: VBoxContainer = panel.get_child(0)
	var opts := _target_options(u, t)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	vb.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0   # 상대 쪽과 같은 폭 (방어 선택 창과 같게)
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(UIKit.label("공격 · MP", 18, Color(0.6, 0.85, 1.0)))
	for i in opts.size():
		var opt: Dictionary = opts[i]
		var act: Dictionary = opt["action"]
		var mp := _action_mp(u, act)
		var title := _action_name(u, act) + ("  MP%d" % mp if mp > 0 else "")
		var info := _attack_info(u, act, t)
		if not bool(opt["ok"]):
			info["note"] = str(opt["label"]).get_slice("\n", 1)
		var b := AttackCard.row(info, i == confirm_pick, not bool(opt["ok"]), _confirm_select.bind(i))
		left.add_child(b)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	cols.add_child(right)
	right.add_child(UIKit.label("대응 (상대)", 18, Color(1.0, 0.6, 0.55)))
	var action: Dictionary = opts[confirm_pick]["action"] if confirm_pick < opts.size() else {"type": "attack"}
	if _is_tab_attack(action):
		# 상대가 가진 공격을 모두 보여 준다: 반격에 쓸 것은 금테, 닿지 않는 것은 연하게, 맨 아래 방어
		var resp := _predict_response(u, t, action)
		var bc := _best_counter(t, u)
		var dies := _expected_damage(u, u.cell, t, action) >= t.spirit.hp
		for o in _counter_options(t, u):
			var a: Dictionary = o["action"]
			var sel: bool = resp == "counter" and not dies and _same_action(a, bc)
			var info := _counter_info(t, u, o)
			if sel:
				info["name"] = "반격 · " + str(info["name"])
			var wb := AttackCard.row(info, sel, not bool(o["ok"]), Callable())
			if not bool(o["ok"]):
				wb.modulate = Color(1, 1, 1, 0.4)
			right.add_child(wb)
		var dtext := "방어\n피해 절반 · 회피↑"
		if resp == "counter" and dies:
			dtext = "반격 못 함\n(이 공격에 쓰러짐)"
		var dwb := _window_button(dtext, Callable(), true, resp == "defend" or dies)
		if not (resp == "defend" or dies):
			dwb.modulate = Color(1, 1, 1, 0.55)
		right.add_child(dwb)
	elif str(action.get("type", "")) == "dispel":
		right.add_child(_window_button("저항\n친밀도·레벨에 따라", Callable(), true, true))
	else:
		right.add_child(_window_button("—", Callable(), true, true))
	vb.add_child(_compare_card(u, t, action, _predict_response(u, t, action) if _is_tab_attack(action) else ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var ok_disabled := opts.is_empty() or not bool(opts[confirm_pick]["ok"])
	var ok := UIKit.button("확인", _confirm_attack, ok_disabled, 62)
	ok.add_theme_color_override("font_color", UIKit.GOLD)
	row.add_child(ok)
	row.add_child(UIKit.button("취소", _cancel_choose, false, 62))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_count_tap)
	_start_count(overlay)


func _confirm_select(i: int) -> void:
	confirm_pick = i
	_show_attack_confirm.call_deferred()


func _confirm_attack() -> void:
	var opts := _target_options(active, choose_target)
	if confirm_pick >= opts.size() or not bool(opts[confirm_pick]["ok"]):
		return
	var act: Dictionary = opts[confirm_pick]["action"]
	_close_attack_confirm()
	_choose_option(act)


## 기술 버튼 둘째 줄: 명중·피해 (디스펠은 성공률)
func _action_detail(u: BattleUnit, t: BattleUnit, action: Dictionary) -> String:
	match str(action.get("type", "")):
		"dispel":
			return "GET 성공 %d%%" % int(round(_dispel_chance(u, t) * 100.0))
	if _is_tab_attack(action):
		# 상대가 방어할 것 같으면 방어 기준 (가운데 화살표와 같은 숫자)
		var def := _predict_response(u, t, action) == "defend"
		var d := _expected_damage(u, u.cell, t, action)
		if def and str(action.get("type", "")) != "sskill":
			d = maxi(1, int(round(d * BattleLogic.DEFEND_MULT)))
		var txt := "명중 %d%% · 피해 %d" % [int(_hit_chance(u, t, action, def)), d]
		var el := _action_element(u, action)
		var mult := GameData.element_multiplier(el, t.spirit.element())
		if mult > 1.0:
			txt += " ▲"
		elif mult < 1.0:
			txt += " ▼"
		return txt
	return _preview_for(u, action, t)


## 가운데 비교 카드: [공격 측] 사거리 · 명중/피해 ↔ 반격 [방어 측], HP 막대 (지금 → 예상)
func _compare_card(u: BattleUnit, t: BattleUnit, action: Dictionary, resp: String, defending: bool = false, c_action: Dictionary = {}) -> Control:
	var card := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.07)
	st.border_color = UIKit.GOLD.darkened(0.5)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var dmg := 0
	var hit := 0
	var c_dmg := 0
	var c_hit := 0
	var c_name := ""
	var kind := str(action.get("type", ""))
	if _is_tab_attack(action):
		dmg = _expected_damage(u, u.cell, t, action)
		if resp == "defend" and kind != "sskill":
			dmg = maxi(1, int(round(dmg * BattleLogic.DEFEND_MULT)))
		hit = int(_hit_chance(u, t, action, resp == "defend"))
		var cact := c_action if not c_action.is_empty() else _best_counter(t, u)
		if resp == "counter" and dmg < t.spirit.hp and not cact.is_empty():
			c_dmg = _counter_damage(t, u, false, cact)
			c_hit = int(_hit_chance(t, u, cact, false))
			c_name = _action_name(t, cact)
	row.add_child(_compare_side(u, c_dmg, _action_mp(u, action)))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(mid)
	mid.add_child(UIKit.label("사거리 %d" % grid.distance(u.cell, t.cell), 17, UIKit.MUTED, true))
	var me_col := Color(1.0, 0.45, 0.4)
	var foe_col := Color(0.4, 0.65, 1.0)
	if kind == "dispel":
		var dc := int(round(_dispel_chance(u, t) * 100.0))
		mid.add_child(UIKit.label("디스펠 (내 공격) →", 16, me_col.lightened(0.3), true))
		mid.add_child(_count_arrow(HitArrow.make(dc, true, UIKit.GOLD.darkened(0.2), "성공 %d%%" % dc), [dc]))
	elif _is_tab_attack(action):
		# 방어 선택 창에서는 왼쪽(공격자)이 적이다
		mid.add_child(UIKit.label("상대 공격 →" if defending else "내 공격 →", 16, me_col.lightened(0.3), true))
		# 화살표 길이 = 피해 ÷ 99 (원작 최대 피해 99 기준, 디스펠만 성공률)
		var dpct := 100.0 * float(dmg) / 99.0
		mid.add_child(_count_arrow(HitArrow.make(dpct, true, me_col, "명중 %d%% · 피해 %d" % [hit, dmg]), [hit, dmg]))
		var ctag := ("← 내 반격" if defending else "← 상대 반격") + ((" · " + c_name) if c_name != "" else "")
		mid.add_child(UIKit.label(ctag, 16, foe_col.lightened(0.3), true))
		if c_dmg > 0:
			var cpct := 100.0 * float(c_dmg) / 99.0
			mid.add_child(_count_arrow(HitArrow.make(cpct, false, foe_col, "명중 %d%% · 피해 %d" % [c_hit, c_dmg]), [c_hit, c_dmg]))
		elif resp == "defend":
			mid.add_child(HitArrow.make(0, false, foe_col, "방어 (반격 없음)"))
		else:
			mid.add_child(HitArrow.make(0, false, foe_col, "반격 없음"))
		var gu := _terrain_grade(u)
		var gt := _terrain_grade(t)
		mid.add_child(UIKit.label("지형 %s / %s" % [GameData.grade_mark(gu), GameData.grade_mark(gt)], 16, UIKit.MUTED, true))
	else:
		mid.add_child(UIKit.label(_preview_for(u, action, t), 26, UIKit.GOOD, true))
	row.add_child(_compare_side(t, dmg, 0))
	return card


## 공격·방어 선택 창이 열릴 때의 카운트업 연출 (원작처럼). 창을 한 번 더 누르면 끝 상태로.
var _count_fns: Array = []
var _count_tween: Tween = null


func _count_arrow(a: HitArrow, nums: Array) -> HitArrow:
	var fmt := a.text
	_count_fns.append(func(p: float):
		if not is_instance_valid(a):
			return
		a.prog = p
		var vals := []
		for n in nums:
			vals.append(int(round(float(n) * p)))
		a.text = _fill_nums(fmt, vals)
		a.queue_redraw())
	return a


## "명중 89% · 피해 9" 같은 글의 숫자를 차례로 바꿔 끼운다
func _fill_nums(fmt: String, vals: Array) -> String:
	var re := RegEx.new()
	re.compile("\\d+")
	var out := ""
	var last := 0
	var i := 0
	for m in re.search_all(fmt):
		out += fmt.substr(last, m.get_start() - last)
		out += str(vals[i]) if i < vals.size() else m.get_string()
		last = m.get_end()
		i += 1
	return out + fmt.substr(last)


func _apply_count(p: float) -> void:
	for f in _count_fns:
		(f as Callable).call(p)


## 창을 다 만든 뒤 호출: 0 → 1로 채움. 연출 끄기면 바로 끝 상태
func _start_count(win: Control) -> void:
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	if _count_fns.is_empty():
		return
	if not bool(GameState.flags.get("battle_anim", true)):
		_apply_count(1.0)
		return
	_apply_count(0.0)
	_count_tween = create_tween()
	_count_tween.tween_method(_apply_count, 0.0, 1.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if not win.gui_input.is_connected(_on_count_tap):
		win.gui_input.connect(_on_count_tap)


func _on_count_tap(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and _count_tween != null and _count_tween.is_running():
		_count_tween.kill()
		_apply_count(1.0)
		get_viewport().set_input_as_handled()


## 비교 카드 한쪽: 도트 + 이름·Lv·속성 + HP 막대(예상 피해만큼 붉게) + MP
func _compare_side(x: BattleUnit, incoming: int, mp_cost: int) -> Control:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(200, 0)
	vb.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vb.add_child(top)
	top.add_child(_battle_info_icon(x.spirit, 56, false))   # 공격 선택·방어 선택 창: 양쪽 대기 모션 정지
	var nm := UIKit.label("%s\nLv%d %s" % [x.spirit.display_name(), x.spirit.level, GameData.element_name(x.spirit.element())], 17,
		GameData.element_color(x.spirit.element()).lightened(0.4))
	top.add_child(nm)
	vb.add_child(_vital_bar("HP", x.spirit.hp, x.spirit.max_hp(), incoming, Color(0.4, 0.9, 0.45)))
	vb.add_child(_vital_bar("MP", x.spirit.mp, x.spirit.max_mp(), mp_cost, Color(0.45, 0.65, 1.0)))
	var master := "마스터: " + (GameState.summoner.display_name() if x.team == 0 else (enemy_summoner_unit.spirit.display_name() if x.owned and enemy_summoner_unit != null else "없음"))
	if x.is_summoner:
		master = "정령사"
	vb.add_child(UIKit.label(master, 14, UIKit.MUTED))
	return vb


## 능력치 막대: [이름 ███▒▒  현재/최대] — loss만큼 끝을 붉게
func _vital_bar(label: String, cur: int, mx: int, loss: int, col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var tag := UIKit.label(label, 14, UIKit.MUTED)
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.custom_minimum_size = Vector2(26, 0)
	row.add_child(tag)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(92, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w := 92.0
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(w, 12)
	bar.add_child(bg)
	var after := maxi(0, cur - loss)
	var cap := float(Spirit.VITAL_CAP)   # 막대 전체 = 99 (원작 최대치), 최대치까지는 옅게
	var maxr := ColorRect.new()
	maxr.color = Color(col, 0.28)
	maxr.size = Vector2(w * minf(1.0, float(mx) / cap), 12)
	bar.add_child(maxr)
	var keep := ColorRect.new()
	keep.color = col
	keep.size = Vector2(w * float(after) / cap, 12)
	bar.add_child(keep)
	var lost: ColorRect = null
	if loss > 0 and cur > after:
		lost = ColorRect.new()
		lost.color = Color(1.0, 0.3, 0.3)
		_blink.append(lost)   # _process에서 부드럽게 깜빡임
		lost.position = Vector2(keep.size.x, 0)
		lost.size = Vector2(w * float(cur - after) / cap, 12)
		bar.add_child(lost)
	row.add_child(bar)
	var num := UIKit.label("%d→%d/%d" % [cur, maxi(0, cur - loss), mx] if loss > 0 else "%d/%d" % [cur, mx], 14,
		Color(1.0, 0.6, 0.55) if loss > 0 else Color.WHITE)
	if lost != null:
		# 창이 열릴 때 막대가 cur → after로 줄어들고 숫자도 따라 내려감 (탭하면 끝 상태)
		var fmx := cap
		_count_fns.append(func(p: float):
			if not is_instance_valid(keep):
				return
			var v := lerpf(float(cur), float(after), p)
			keep.size.x = w * v / fmx
			lost.position.x = keep.size.x
			lost.size.x = w * (float(cur) - v) / fmx
			num.text = "%d→%d/%d" % [cur, int(round(v)), mx])
	num.autowrap_mode = TextServer.AUTOWRAP_OFF
	num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(num)
	return row


## 원작풍 창 (제목 줄 + 내용 VBox = get_child(0))
func _window_panel(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.11, 0.16, 0.98)
	st.border_color = UIKit.GOLD.darkened(0.2)
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 10
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 10
	panel.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	vb.add_child(UIKit.label(title, 22, UIKit.GOLD))
	return panel


func _window_button(text: String, cb: Callable, disabled: bool, selected: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", UIKit.GOLD if selected else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.85, 0.85, 0.9) if selected else Color(0.55, 0.55, 0.6))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.25, 0.2, 0.08) if selected else Color(0.13, 0.14, 0.2)
	st.border_color = UIKit.GOLD if selected else Color(0.3, 0.32, 0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_stylebox_override("disabled", st)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _cancel_choose() -> void:
	_close_attack_confirm()
	choose_target = null
	inspected = null
	targets = {}
	phase = "player"
	_mark_ui()


func _choose_option(action: Dictionary) -> void:
	var t := choose_target
	choose_target = null
	inspected = null
	pending = action
	_execute_player_action(t)


## u가 t에게 할 수 있는 행동 목록: [{"label", "action", "ok"}]. 못 쓰는 것도 이유와 함께 포함.
func _target_options(u: BattleUnit, t: BattleUnit) -> Array:
	var opts := []
	if u == null or t == null:
		return opts
	if t.team != u.team:
		# 공격 탭 먼저 (기본 공격 · 스킬 / 정령사: 기본 공격 · 공격 스킬 · 디스펠)
		for o in _attack_tab(u):
			var action: Dictionary = o
			if str(action["type"]) == "dispel" and t.is_summoner:
				continue
			opts.append(_make_option(u, t, action, _action_name(u, action), _action_mp(u, action)))
		# 정령사의 '스킬'(지원·약화, 반격 없음)은 여기 넣지 않는다 — 스킬 메뉴에서만 (사용자 요청)
	elif u.is_summoner:
		var m: Summoner = u.spirit
		for o in m.skill_ids:
			var sk: Dictionary = GameData.summoner_skills[str(o)]
			if str(sk.get("target", "")) == "ally":
				opts.append(_make_option(u, t, {"type": "sskill", "skill_id": str(o)}, str(sk["name"]), int(sk["mp"])))
	return opts


func _make_option(u: BattleUnit, t: BattleUnit, action: Dictionary, name_text: String, mp_cost: int) -> Dictionary:
	var reason := ""
	var atype := str(action.get("type", ""))
	if _script_active() and _script_step_is("attack") and atype != "attack":
		reason = "지금은 '기본 공격'"
	elif _script_active() and _script_step_is("dispel") and atype != "dispel":
		reason = "지금은 '디스펠'"
	elif atype == "dispel" and t.is_guardian and not t.revealed:
		reason = "HP %d%% 이하에서 가능" % int(GUARDIAN_REVEAL_RATIO * 100)
	elif u.spirit.mp < mp_cost:
		reason = "MP 부족"
	elif not _targets_for(u, u.cell, action).has(t.cell):
		reason = "사거리 밖"
	var title := name_text if mp_cost == 0 else "%s (MP %d)" % [name_text, mp_cost]
	var detail := reason if reason != "" else _preview_for(u, action, t)
	if reason == "" and _is_tab_attack(action) and t.team != u.team:
		detail += " 명중%d%%" % int(_hit_chance(u, t, action, false))
		var est := _expected_damage(u, u.cell, t, action)
		if est < t.spirit.hp and _can_counter(t, u):
			detail += " 반격-%d" % _counter_damage(t, u, false)
	var el := _action_element(u, action)
	if reason == "" and el != "" and t.team != u.team:
		var mult := GameData.element_multiplier(el, t.spirit.element())
		if mult > 1.0:
			detail += " 유리×1.5"
		elif mult < 1.0:
			detail += " 불리×0.75"
	return {"label": "%s\n%s" % [title, detail], "action": action, "ok": reason == ""}


## 반격을 부르는 공격인가 (공격 탭의 피해 행동)
## 정령사 공격 마법 위력 (속성별 배율: 불 셈, 물 약함)
func _ssk_power(u: BattleUnit, ssk: Dictionary) -> int:
	var p := float(ssk.get("power", 0))
	if u.spirit is Summoner:
		p *= (u.spirit as Summoner).power_mult()
	return int(round(p))


func _is_tab_attack(action: Dictionary) -> bool:
	match str(action.get("type", "")):
		"attack", "skill":
			return true
		"sskill":
			return str(GameData.summoner_skills[action["skill_id"]].get("type", "")) == "attack"
	return false


## 난수 없는 예상 피해 (미리보기·AI)
func _expected_damage(u: BattleUnit, from_cell: Vector2i, t: BattleUnit, action: Dictionary) -> int:
	match str(action.get("type", "")):
		"attack":
			return _damage(u, from_cell, t, _attack_power(u), u.spirit.element(), false)
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			return _damage(u, from_cell, t, int(sk["power"]), str(sk["element"]), false)
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			if str(ssk.get("type", "")) == "attack":
				return _damage(u, from_cell, t, _ssk_power(u, ssk), str(ssk["element"]), false)
	return 0


## 피해를 주는 행동의 속성 (피해가 없으면 "")
func _action_element(u: BattleUnit, action: Dictionary) -> String:
	match str(action.get("type", "")):
		"attack":
			return u.spirit.element()
		"skill":
			return str(GameData.skills[action["skill_id"]]["element"])
		"sskill":
			var sk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			if str(sk["type"]) == "attack":
				return str(sk["element"])
	return ""


## 대상 없이 고르는 버튼(스킬 목록 등)이 지금 쓸 수 없는 이유. 쓸 수 있으면 "".
func _block_reason(u: BattleUnit, action: Dictionary, mp_cost: int) -> String:
	if u.spirit.mp < mp_cost:
		return "MP 부족"
	if _targets_for(u, u.cell, action).is_empty():
		return "대상 없음"
	return ""


func _labeled(title: String, mp_cost: int, reason: String) -> String:
	if reason != "":
		return "%s · %s" % [title, reason]
	if mp_cost > 0:
		return "%s  MP%d" % [title, mp_cost]
	return title


func _begin_targeting(action: Dictionary) -> void:
	var t := _targets_for(active, active.cell, action)
	if t.is_empty():
		_log("사거리 안에 대상이 없습니다.")
		_mark_ui()
		return
	pending = action
	targets = t
	target_range_cells = _action_range_cells(active, action) if str(action.get("type", "")) != "item" else {}
	inspected = null
	inspected_cell = Vector2i(-1, -1)
	phase = "targeting"
	_mark_ui()


func _on_cancel_button() -> void:
	if phase in ["targeting", "placing"]:
		_cancel_targeting()


func _cancel_targeting() -> void:
	target_range_cells = {}
	phase = "player"
	submenu = "summon" if summoning else ""
	pending = {}
	targets = {}
	place_cells = {}
	_mark_ui()


func _execute_player_action(target: BattleUnit) -> void:
	target_range_cells = {}
	var action := pending
	phase = "busy"
	pending = {}
	targets = {}
	_mark_ui()
	var actor := active
	await _perform(actor, action, target)
	await _flush_popups()
	_script_event("acted", {"type": str(action.get("type", "")), "target": target})
	_finish_unit()


## from_cell에서 action을 쓸 때 고를 수 있는 대상: 칸 -> BattleUnit
func _targets_for(u: BattleUnit, from_cell: Vector2i, action: Dictionary) -> Dictionary:
	var result := {}
	var kind := str(action["type"])
	if kind == "sskill":
		return _summoner_skill_targets(u, from_cell, GameData.summoner_skills[action["skill_id"]])
	if kind == "item":
		return _item_targets(u, from_cell, str(action["item_id"]))
	if kind == "recall":
		for o in units:
			var ally: BattleUnit = o
			if ally.is_active() and ally.team == u.team and not ally.is_summoner:
				result[ally.cell] = ally
		return result

	var rmin := 1
	var rmax := BattleLogic.BASIC_ATTACK_RANGE
	match kind:
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			rmin = int(sk["range_min"])
			rmax = int(sk["range_max"])
			if rmax >= 2:
				rmax += GameData.terrain_range_bonus(grid.terrain_at(from_cell)) + u.spirit.extra_bonus("range")
		"dispel":
			rmax = GameState.summoner.dispel_range()
	for o in units:
		var other: BattleUnit = o
		if not other.is_active() or other.team == u.team:
			continue
		if kind == "dispel" and other.is_summoner:
			continue  # 정령사는 디스펠할 수 없다
		if kind == "dispel" and other.is_guardian and not other.revealed:
			continue  # 수호 정령은 실이 드러나야 디스펠 가능
		var d := grid.distance(from_cell, other.cell)
		if d >= rmin and d <= rmax:
			result[other.cell] = other
	return result


## 정령사 스킬 대상. target: enemy / ally(정령사 자신 포함) / self
func _summoner_skill_targets(u: BattleUnit, from_cell: Vector2i, sk: Dictionary) -> Dictionary:
	var result := {}
	var side := str(sk.get("target", "enemy"))
	if side == "self":
		result[u.cell] = u
		return result
	var rmin := int(sk.get("range_min", 1))
	var rmax := int(sk.get("range_max", 1))
	for o in units:
		var other: BattleUnit = o
		if not other.is_active():
			continue
		if (side == "enemy") == (other.team == u.team):
			continue
		var d := grid.distance(from_cell, other.cell)
		if d >= rmin and d <= rmax:
			result[other.cell] = other
	return result


## 범위(area)가 있으면 대상 칸 주변의 같은 편 모두, 없으면 대상 하나
func _skill_area_units(u: BattleUnit, target: BattleUnit, sk: Dictionary) -> Array:
	var area := int(sk.get("area", 0))
	if area <= 0:
		return [target]
	var allies_side := str(sk.get("target", "enemy")) != "enemy"
	var result := []
	for o in units:
		var other: BattleUnit = o
		if not other.is_active() or ((other.team == u.team) != allies_side):
			continue
		if grid.distance(target.cell, other.cell) <= area:
			result.append(other)
	return result


func _pending_targets_allies() -> bool:
	match str(pending.get("type", "")):
		"recall":
			return true
		"item":
			return not (str(GameData.items[pending["item_id"]]["effect"]["type"]) in ["damage", "status"])
		"sskill":
			return str(GameData.summoner_skills[pending["skill_id"]].get("target", "enemy")) != "enemy"
	return false


# ================================================================ 행동 처리 (공용)

func _perform(u: BattleUnit, action: Dictionary, target: BattleUnit) -> void:
	var s := u.spirit
	match str(action["type"]):
		"attack", "skill":
			await _tab_attack(u, target, action)
		"dispel":
			var mp0 := s.mp
			s.mp = maxi(0, s.mp - GameState.summoner.dispel_cost())
			var duel := await _dispel_duel_open(u, target, _dispel_chance(u, target), mp0)
			if duel == null:
				await _anim_thread(u, target)
			_try_dispel(u, target)
			if duel != null:
				if target.captured:
					await duel.seal(1)
				else:
					await duel.resist(1)
				await duel.finish()
		"recall":
			_recall(target)
		"item":
			await _use_item(u, action, target)
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			if str(ssk["type"]) == "attack":
				await _tab_attack(u, target, action)
			else:
				if _duel_enabled():
					var col := GameData.element_color(u.spirit.element())
					var duel := _open_duel(u, target, col, GameData.element_color(target.spirit.element()))
					duel.set_header(s.display_name(), target.spirit.display_name())
					await duel.intro()
					await duel.attack(0, action, col, "", str(ssk["name"]))
					await duel.finish()
				else:
					await _anim_hop(u, GameData.element_color(u.spirit.element()))
				_cast_summoner_skill(u, target, ssk)
				_award_xp(u, BattleLogic.SUPPORT_XP, false)
	await get_tree().create_timer(ACTION_DELAY).timeout


# ---------------------------------------------------------------- 도구 (소지창의 소모품)

## 도구를 쓸 수 있는 대상. 회복·마력·정화 = 아군(자신 포함), 피해 = 적, 매듭 향 = 자신(정령사)
func _item_targets(u: BattleUnit, from_cell: Vector2i, iid: String) -> Dictionary:
	var result := {}
	var e: Dictionary = GameData.items[iid]
	var eff: Dictionary = e["effect"]
	var r: Array = e.get("range", [0, 1])
	var etype := str(eff["type"])
	if etype == "bind":
		if u.is_summoner:
			result[u.cell] = u
		return result
	for o in units:
		var other: BattleUnit = o
		if not other.is_active():
			continue
		if (etype == "damage" or etype == "status") == (other.team == u.team):
			continue
		var d := grid.distance(from_cell, other.cell)
		if d >= int(r[0]) and d <= int(r[1]):
			result[other.cell] = other
	return result


## 도구 효과가 미치는 유닛 (범위 area: 고른 칸 둘레의 같은 편)
func _item_area_units(u: BattleUnit, target: BattleUnit, iid: String) -> Array:
	var e: Dictionary = GameData.items[iid]
	var area := int(e.get("area", 0))
	if area <= 0:
		return [target]
	var result := []
	for o in units:
		var other: BattleUnit = o
		if other.is_active() and other.team == target.team and grid.distance(target.cell, other.cell) <= area:
			result.append(other)
	return result


func _use_item(u: BattleUnit, action: Dictionary, target: BattleUnit) -> void:
	var iid := str(action["item_id"])
	var slot := int(action.get("slot", -1))
	if slot < 0 or slot >= u.spirit.items.size() or str(u.spirit.items[slot]) != iid:
		slot = u.spirit.items.find(iid)
	if slot >= 0:
		u.spirit.items[slot] = ""   # 쓰면 사라진다
	var e: Dictionary = GameData.items[iid]
	var eff: Dictionary = e["effect"]
	await _anim_hop(u, COLOR_TOOL)
	_log("%s이(가) %s을(를) 사용했다!" % [u.spirit.display_name(), e["name"]])
	match str(eff["type"]):
		"heal":
			for o in _item_area_units(u, target, iid):
				var t: BattleUnit = o
				var before := t.spirit.hp
				t.spirit.hp = mini(t.spirit.max_hp(), t.spirit.hp + int(eff["amount"]))
				_effect("+%d" % (t.spirit.hp - before), t.draw_pos, Color(0.5, 1.0, 0.6))
				_add_fx("charge", t.draw_pos, Color(0.5, 1.0, 0.6), 0.35)
				_wake_if_healed(t)
		"mp":
			for o in _item_area_units(u, target, iid):
				var t: BattleUnit = o
				var before := t.spirit.mp
				t.spirit.mp = mini(t.spirit.max_mp(), t.spirit.mp + int(eff["amount"]))
				_effect("MP+%d" % (t.spirit.mp - before), t.draw_pos, Color(0.55, 0.75, 1.0))
		"cure":
			for o in _item_area_units(u, target, iid):
				var t: BattleUnit = o
				if t.status != "":
					_log("%s의 %s 상태가 풀렸다." % [t.spirit.display_name(), BattleUnit.STATUS_NAMES[t.status]])
					t.status = ""
					t.status_turns = 0
					_effect("정화", t.draw_pos, Color(0.9, 1.0, 0.8))
		"damage":
			var el := str(eff.get("element", ""))
			_add_fx("burst", target.draw_pos, GameData.element_color(el), 0.4, {"el": el})
			for o in _item_area_units(u, target, iid):
				var t: BattleUnit = o
				if not t.is_active():
					continue
				var dmg := maxi(1, int(round(float(eff["amount"]) * GameData.element_multiplier(el, t.spirit.element()))))
				_hit(u, t, dmg, str(e["name"]), el)
		"status":
			var stt := str(eff["status"])
			if target.is_summoner and stt in ["confusion", "petrify"]:
				_effect("면역", target.draw_pos, Color(0.8, 0.8, 0.9))
			elif rng.randf() * 100.0 < float(eff.get("chance", 50)):
				target.status = stt
				target.status_turns = 3
				_effect(str(BattleUnit.STATUS_NAMES[stt]), target.draw_pos, BattleUnit.STATUS_COLORS[stt])
				_log("%s은(는) %s 상태가 되었다!" % [target.spirit.display_name(), BattleUnit.STATUS_NAMES[stt]])
			else:
				_effect("빗나감", target.draw_pos, Color(0.8, 0.8, 0.9))
		"bind":
			u.bind_bonus += float(eff["amount"]) / 100.0
			_effect("디스펠+%d%%" % int(eff["amount"]), u.draw_pos, UIKit.GOLD)
	if u.team == 0 and not (str(eff["type"]) in ["damage"]):
		_award_xp(u, BattleLogic.SUPPORT_XP, false)


func _item_preview(u: BattleUnit, iid: String, t: BattleUnit) -> String:
	var eff: Dictionary = GameData.items[iid]["effect"]
	match str(eff["type"]):
		"heal":
			return "+%d" % int(eff["amount"])
		"mp":
			return "MP+%d" % int(eff["amount"])
		"cure":
			return "정화" if t.status != "" else "-"
		"damage":
			return "-%d" % maxi(1, int(round(float(eff["amount"]) * GameData.element_multiplier(str(eff.get("element", "")), t.spirit.element()))))
		"bind":
			return "+%d%%" % int(eff["amount"])
		"status":
			return "%s %d%%" % [BattleUnit.STATUS_NAMES.get(str(eff["status"]), ""), int(eff["chance"])]
	return ""


func _build_tool_list() -> void:
	var lines := PackedStringArray()
	for i in active.spirit.tool_slots():
		var iid := str(active.spirit.items[i])
		var action := {"type": "item", "item_id": iid, "slot": int(i)}
		var reason := "" if not _item_targets(active, active.cell, iid).is_empty() else "대상 없음"
		_add_action(_labeled(GameData.item_name(iid), 0, reason), _show_action_info.bind(action), false, "tool")
		lines.append("· " + GameData.item_info(iid).replace("\n", " — "))
	_add_action("뒤로", _close_submenu, false, "back")
	hint_label.text = "도구를 고르고 보라색 칸의 대상을 누르세요. 쓰면 사라지고 행동이 끝납니다."
	detail_label.text = "\n".join(lines)


## 적의 도구 사용: 다친 아군 회복, 잠·석화 풀기, 마무리 공격. 썼으면 true
func _enemy_try_item(u: BattleUnit) -> bool:
	for i in u.spirit.tool_slots():
		var iid := str(u.spirit.items[i])
		var eff: Dictionary = GameData.items[iid]["effect"]
		var cands := _item_targets(u, u.cell, iid)
		var pick: BattleUnit = null
		match str(eff["type"]):
			"heal":
				var worst := 0.45
				for c in cands:
					var t: BattleUnit = cands[c]
					var ratio := float(t.spirit.hp) / float(maxi(1, t.spirit.max_hp()))
					if ratio < worst and t.spirit.max_hp() - t.spirit.hp >= 10:
						worst = ratio
						pick = t
			"cure":
				for c in cands:
					var t: BattleUnit = cands[c]
					if t.status in ["sleep", "petrify", "poison"]:
						pick = t
			"damage":
				for c in cands:
					var t: BattleUnit = cands[c]
					if t.spirit.hp <= int(_item_preview(u, iid, t).trim_prefix("-")) or rng.randf() < 0.15:
						pick = t
						break
			"mp":
				if u.spirit.mp * 3 < u.spirit.max_mp() and cands.has(u.cell):
					pick = u
			"status":
				for c in cands:
					var t: BattleUnit = cands[c]
					if t.status == "" and not t.is_summoner and rng.randf() < 0.35:
						pick = t
						break
		if pick != null:
			await _use_item(u, {"type": "item", "item_id": iid, "slot": int(i)}, pick)
			await get_tree().create_timer(ACTION_DELAY).timeout
			return true
	return false


# ---------------------------------------------------------------- 공격 탭 공격: 대응(반격/방어) → 명중 → 피해 → 반격

## 공격 탭의 공격 하나를 처리한다. 맞는 쪽은 먼저 '반격' 또는 '방어'로 대응한다 (원작과 같음).
##  - 방어: 받는 피해 절반 + 회피 보너스, 반격 없음. 정령사의 공격 마법은 방어로 줄지 않는다.
##  - 반격: 피해는 그대로, 살아남으면 가진 공격(기본 공격·스킬) 중 상대에게 닿는 것으로 되받아친다 (MP 소비, 위력 60%). 닿는 게 없으면 방어.
func _tab_attack(u: BattleUnit, target: BattleUnit, action: Dictionary) -> void:
	var kind := str(action.get("type", ""))
	var mp_before := u.spirit.mp
	var element := _action_element(u, action)
	var power := _attack_power(u)
	var name_text := "공격"
	if kind == "skill":
		var sk: Dictionary = GameData.skills[action["skill_id"]]
		u.spirit.mp = maxi(0, u.spirit.mp - _action_mp(u, action))
		power = int(sk["power"])
		name_text = str(sk["name"])
	elif kind == "sskill":
		var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
		u.spirit.mp = maxi(0, u.spirit.mp - _action_mp(u, action))
		power = _ssk_power(u, ssk)
		name_text = str(ssk["name"])
	var response: String = await _choose_response(u, target, action)
	var chance := _hit_chance(u, target, action, response == "defend")
	var duel: DuelView = null
	if _duel_enabled():
		duel = _open_duel(u, target,
			GameData.element_color(u.spirit.element()).lightened(0.4), GameData.element_color(target.spirit.element()).lightened(0.4))
		var est := _expected_damage(u, u.cell, target, action)
		if response == "defend" and kind != "sskill":
			est = maxi(1, int(round(est * BattleLogic.DEFEND_MULT)))
		var cpick := _pick_counter(target, u)
		var right := "방어 (피해 절반)" if response == "defend" else "반격 (%s)" % (_action_name(target, cpick) if not cpick.is_empty() else "기본 공격")
		if response == "counter" and not cpick.is_empty():
			right += "\n명중 %d%% · 피해 %d" % [int(_hit_chance(target, u, cpick, false)), _counter_damage(target, u, false, cpick)]
		elif response == "counter":
			right = "반격 불가 (거리)"
		duel.set_header("%s · %s\n명중 %d%% · 피해 %d" % [u.spirit.display_name(), name_text, int(chance), est],
			"%s · %s" % [target.spirit.display_name(), right])
		if u.spirit.mp < mp_before:
			await duel.spend_mp(0, mp_before, u.spirit.mp)
	if response == "defend":
		_effect("방어", target.draw_pos + Vector2(0, -34), Color(0.7, 0.85, 1.0))
		if duel != null:
			await duel.show_text(1, "방어", Color(0.7, 0.85, 1.0))
	# 명중 판정은 연출 전에 (연출이 명중/빗나감을 다르게 보여 주도록). 연출에는 난수가 없어 판정 순서·결과는 예전과 같다.
	var lands := rng.randf() * 100.0 < chance
	if duel != null:
		await duel.intro()
		await duel.attack(0, action, GameData.element_color(element), _action_fx(action), name_text if kind != "attack" else "", lands)
	elif kind == "attack":
		await _anim_melee(u, target, element)
	else:
		await _anim_cast(u, target, element)
	if not target.is_active():
		if duel != null:
			await duel.finish()
		return
	if not lands:
		_log("%s의 %s! 하지만 %s이(가) 피했다. (명중 %d%%)" % [u.spirit.display_name(), name_text, target.spirit.display_name(), int(chance)])
		_effect("빗나감", target.draw_pos, Color(0.8, 0.8, 0.9))
		if duel != null:
			await duel.show_miss(1)
	else:
		var dmg := _damage(u, u.cell, target, power, element, true)
		if response == "defend" and kind != "sskill":
			dmg = maxi(1, int(round(dmg * BattleLogic.DEFEND_MULT)))
		var before := target.spirit.hp
		_hit(u, target, dmg, name_text, element)
		if duel != null:
			await duel.show_hit(1, maxi(dmg, before - target.spirit.hp), target.spirit.hp if target.alive else 0)
		_apply_skill_status(u, target, action)
		if duel != null and target.status != "" and target.alive:
			await duel.show_text(1, str(BattleUnit.STATUS_NAMES[target.status]), BattleUnit.STATUS_COLORS[target.status])
	if response == "counter":
		await _try_counter(u, target, duel)
	if duel != null:
		await duel.finish()


## 대응 예상 (확인창 표시용, 매번 묻기는 반격으로 가정)
func _predict_response(attacker: BattleUnit, target: BattleUnit, action: Dictionary) -> String:
	if not _status_can_counter(target):
		return "defend"
	var can_counter := _can_counter(target, attacker)
	if target.team == 1:
		if not can_counter:
			return "defend"
		return "defend" if _expected_damage(attacker, attacker.cell, target, action) >= target.spirit.hp else "counter"
	if response_mode() == "defend" or not can_counter:
		return "defend"
	return "counter"


## 맞는 쪽의 대응. 적은 AI가, 아군은 설정(자동 반격 / 자동 방어 / 매번 묻기)대로.
func _choose_response(attacker: BattleUnit, target: BattleUnit, action: Dictionary) -> String:
	if not _status_can_counter(target):
		return "defend"   # 잠·석화 상태에선 방어만 (원작과 같음)
	var can_counter := _can_counter(target, attacker)
	counter_action = {}
	if target.team == 1:
		if not can_counter:
			return "defend"
		var expected := _expected_damage(attacker, attacker.cell, target, action)
		return "defend" if expected >= target.spirit.hp else "counter"   # 맞으면 쓰러질 때만 방어 (반격은 가장 센 기술)
	match response_mode():
		"defend":
			return "defend"
		"ask":
			return await _ask_response(attacker, target, action, can_counter)
	return "counter" if can_counter else "defend"


func _set_response_mode(key: String, overlay: Control) -> void:
	GameState.flags["response_mode"] = key
	overlay.queue_free()
	_show_help()


func response_mode() -> String:
	return str(GameState.flags.get("response_mode", "ask"))   # 기본 = 매번 묻기 (사용자 결정)


## 명중률: 기본(기본 공격 90, 스킬은 데이터의 hit) ± 상성 20 ± 지형, 방어 중이면 민첩만큼 회피
func _hit_chance(u: BattleUnit, target: BattleUnit, action: Dictionary, defending: bool) -> float:
	var base := 90.0
	match str(action.get("type", "")):
		"skill":
			base = float(GameData.skills[action["skill_id"]].get("hit", 80))
		"sskill":
			base = float(GameData.summoner_skills[action["skill_id"]].get("hit", 85))
	var target_agi := target.agility()
	base = BattleLogic.base_hit(u.spirit, base, u.agility() - target_agi)
	var mult := GameData.element_multiplier(_action_element(u, action), target.spirit.element())
	if mult > 1.0:
		base += 20.0
	elif mult < 1.0:
		base -= 20.0
	base += float(_terrain_grade(u)) * 0.5 - float(_terrain_grade(target)) * 0.5
	if defending:
		base -= minf(30.0, target_agi * 0.6)
	return clampf(base, 5.0, 99.0)


## '매번 묻기': 적이 공격해 올 때 '공격 선택'과 같은 창에서 반격/방어를 직접 고른다
func _ask_response(attacker: BattleUnit, target: BattleUnit, action: Dictionary, can_counter: bool) -> String:
	var first := "defend"
	var copts := _counter_options(target, attacker)
	var bc := _best_counter(target, attacker)
	for i in copts.size():
		if not bc.is_empty() and _same_action(copts[i]["action"], bc):
			first = "c%d" % i
	var choice := {"v": "", "pick": first}
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.45)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)
	var holder := VBoxContainer.new()
	holder.position = Vector2(16, 250)
	holder.custom_minimum_size = Vector2(688, 0)
	overlay.add_child(holder)
	_fill_defence_window(holder, attacker, target, action, can_counter, choice)
	var old_scale := Engine.time_scale
	Engine.time_scale = 1.0
	while str(choice["v"]) == "":
		await get_tree().process_frame
		if bool(choice.get("dirty", false)):
			choice["dirty"] = false
			UIKit.clear(holder)
			_fill_defence_window(holder, attacker, target, action, can_counter, choice)
	Engine.time_scale = old_scale
	_stop_count()
	overlay.queue_free()
	var v := str(choice["v"])
	if v.begins_with("c"):
		counter_action = copts[int(v.substr(1))]["action"]
		return "counter"
	return "defend"


func _fill_defence_window(holder: VBoxContainer, attacker: BattleUnit, target: BattleUnit, action: Dictionary, can_counter: bool, choice: Dictionary) -> void:
	_stop_count()
	var panel := _window_panel("방어 선택 — %s이(가) %s을(를) 노린다!" % [attacker.spirit.display_name(), target.spirit.display_name()])
	holder.add_child(panel)
	var vb: VBoxContainer = panel.get_child(0)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	vb.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UIKit.label("공격 (적)", 18, Color(1.0, 0.6, 0.55)))
	# 적이 가진 공격을 모두: 지금 쓰는 기술은 금테, 나머지는 연하게
	for o in _attack_tab(attacker):
		var a: Dictionary = o
		if str(a.get("type", "")) == "dispel":
			continue
		var used := _same_action(a, action)
		var info := _attack_info(attacker, a, target) if used else _attack_info(attacker, a)
		var ab := AttackCard.row(info, used, false, Callable())
		if not used:
			ab.modulate = Color(1, 1, 1, 0.45)
		left.add_child(ab)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UIKit.label("대응 (아군)", 18, Color(0.6, 0.85, 1.0)))
	var set_pick := func(v: String):
		choice["pick"] = v
		choice["dirty"] = true
	# 반격: 이 유닛이 가진 공격을 모두 보여 주고, 닿는 것만 고를 수 있다 (하나도 안 닿으면 방어만)
	var copts := _counter_options(target, attacker)
	var picked: Dictionary = {}
	for i in copts.size():
		var o: Dictionary = copts[i]
		var a: Dictionary = o["action"]
		var key := "c%d" % i
		var cinfo := _counter_info(target, attacker, o)
		cinfo["name"] = "반격 · " + str(cinfo["name"])
		var cbtn := AttackCard.row(cinfo, str(choice["pick"]) == key, not bool(o["ok"]), set_pick.bind(key))
		if not bool(o["ok"]):
			cbtn.modulate = Color(1, 1, 1, 0.4)   # 닿지 않는 기술은 연하게
		right.add_child(cbtn)
		if str(choice["pick"]) == key:
			picked = a
	var db := _window_button("방어\n받는 피해 절반 · 회피↑", set_pick.bind("defend"), false, str(choice["pick"]) == "defend")
	right.add_child(db)
	var resp := "defend" if str(choice["pick"]) == "defend" else "counter"
	vb.add_child(_compare_card(attacker, target, action, resp, true, picked))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var ok := UIKit.button("확인", func(): choice["v"] = choice["pick"], false, 60)
	row.add_child(ok)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_start_count(panel)


# ---------------------------------------------------------------- 상태이상 (원작 5종)

## 라운드 시작: 남은 턴 감소, 독 피해
func _tick_status() -> void:
	for o in units.duplicate():
		var u: BattleUnit = o
		if not u.is_active() or u.status == "":
			continue
		if u.status == "poison":
			var dmg := maxi(1, int(round(u.spirit.max_hp() * 0.1)))
			u.spirit.hp = maxi(0, u.spirit.hp - dmg)
			_effect("독 -%d" % dmg, u.draw_pos, BattleUnit.STATUS_COLORS["poison"])
			_log("%s이(가) 독으로 %d 피해를 입었다." % [u.spirit.display_name(), dmg])
			if u.spirit.hp <= 0:
				_knock_out(u)
				continue
		u.status_turns -= 1
		if u.status_turns <= 0:
			_log("%s의 %s 상태가 풀렸다." % [u.spirit.display_name(), BattleUnit.STATUS_NAMES[u.status]])
			u.status = ""


## 잠은 HP·MP가 회복되면 깬다 (원작과 같음: 마법진 위에선 라운드 시작에 풀림)
func _wake_if_healed(u: BattleUnit) -> void:
	if u.status == "sleep":
		u.status = ""
		u.status_turns = 0
		_effect("깨어남", u.draw_pos + Vector2(0, -20), BattleUnit.STATUS_COLORS["sleep"])


## 잠·석화 중엔 반격할 수 없다 (방어만)
func _status_can_counter(u: BattleUnit) -> bool:
	return not u.cannot_act()


## 공격 스킬에 붙은 상태이상을 확률로 건다. 정령사는 혼란·석화에 걸리지 않는다.
func _apply_skill_status(u: BattleUnit, target: BattleUnit, action: Dictionary) -> void:
	if not target.is_active():
		return
	var st: Dictionary = {}
	match str(action.get("type", "")):
		"skill":
			st = GameData.skills[action["skill_id"]].get("status", {})
		"sskill":
			st = GameData.summoner_skills[action["skill_id"]].get("status", {})
	if st.is_empty():
		return
	var kind := str(st.get("type", ""))
	if target.is_summoner and (kind == "confusion" or kind == "petrify"):
		return
	if rng.randf() * 100.0 >= float(st.get("chance", 30)):
		return
	target.status = kind
	target.status_turns = int(st.get("turns", 3))
	_effect(str(BattleUnit.STATUS_NAMES[kind]) + "!", target.draw_pos + Vector2(0, -34), BattleUnit.STATUS_COLORS[kind])
	_log("%s이(가) %s 상태가 되었다! (%d라운드)" % [target.spirit.display_name(), BattleUnit.STATUS_NAMES[kind], target.status_turns])


## 혼란: 편을 가리지 않고 가장 가까운 유닛에게 다가가 기본 공격
func _run_confused_turn(u: BattleUnit) -> void:
	await get_tree().create_timer(ENEMY_DELAY).timeout
	_effect("혼란", u.draw_pos + Vector2(0, -30), BattleUnit.STATUS_COLORS["confusion"])
	var best: BattleUnit = null
	var best_d := 9999
	for o in units:
		var e: BattleUnit = o
		if e == u or not e.is_active():
			continue
		var d := grid.distance(u.cell, e.cell)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	if best_d > 1:
		var cells := _reachable_for(u)
		var dest := u.cell
		var dd := best_d
		for c in cells:
			var d2 := grid.distance(c, best.cell)
			if d2 < dd:
				dd = d2
				dest = c
		if dest != u.cell:
			await _animate_move(u, dest)
		best_d = dd
	_log("%s은(는) 혼란에 빠져 제멋대로 움직인다!" % u.spirit.display_name())
	if best_d <= 1:
		await _perform(u, {"type": "attack"}, best)


# ---------------------------------------------------------------- 반격

## 반격으로 대응한 쪽이 살아남으면 고른 반격 기술(없으면 가장 센 것)로 되받아친다.
## 반격에도 명중 판정이 있고, 반격에는 다시 반격하지 않는다. 상대가 가진 공격의 사거리 밖에서 치면 반격을 피할 수 있다.
func _try_counter(attacker: BattleUnit, defender: BattleUnit, duel: DuelView = null) -> void:
	var ca := _pick_counter(defender, attacker)
	counter_action = {}
	if ca.is_empty():
		return
	await get_tree().create_timer(0.12).timeout
	var cname := _action_name(defender, ca)
	var el := _action_element(defender, ca)
	var mp_before := defender.spirit.mp
	var cost := _action_mp(defender, ca)
	if cost > 0:
		defender.spirit.mp = maxi(0, defender.spirit.mp - cost)
	_log("%s의 반격! (%s)" % [defender.spirit.display_name(), cname])
	_tutorial("counter")
	var lands := rng.randf() * 100.0 < _hit_chance(defender, attacker, ca, false)   # 연출 전에 판정 (위와 같은 이유)
	if duel != null:
		await duel.banner("반격! %s" % cname, Color(1.0, 0.35, 0.3))
		if cost > 0:
			await duel.spend_mp(1, mp_before, defender.spirit.mp)
		await duel.attack(1, ca, GameData.element_color(el), _action_fx(ca), "", lands)
	elif str(ca["type"]) == "attack":
		await _anim_melee(defender, attacker, el)
	else:
		await _anim_cast(defender, attacker, el)
	if not lands:
		_log("%s의 반격이 빗나갔다." % defender.spirit.display_name())
		_effect("빗나감", attacker.draw_pos, Color(0.8, 0.8, 0.9))
		if duel != null:
			await duel.show_miss(0)
		return
	var dmg := _counter_damage(defender, attacker, true, ca)
	var before := attacker.spirit.hp
	_hit(defender, attacker, dmg, "반격", el)
	if duel != null:
		await duel.show_hit(0, maxi(dmg, before - attacker.spirit.hp), attacker.spirit.hp if attacker.alive else 0)
	_apply_skill_status(defender, attacker, ca)


## 디스펠 연출 창 열기 (연출이 꺼져 있으면 null): 실이 뻗는 데까지 보여 준다
func _dispel_duel_open(u: BattleUnit, target: BattleUnit, chance: float, mp_before: int) -> DuelView:
	if not _duel_enabled():
		return null
	var duel := _open_duel(u, target,
		GameData.element_color(u.spirit.element()).lightened(0.4), GameData.element_color(target.spirit.element()).lightened(0.4))
	duel.set_header("%s · 디스펠\n성공률 %d%%" % [u.spirit.display_name(), int(round(chance * 100.0))],
		"%s · 저항\n친밀도 ♥%d" % [target.spirit.display_name(), target.spirit.affinity] if target.owned or target.team == 0 else "%s · 저항" % target.spirit.display_name())
	if u.spirit.mp < mp_before:
		await duel.spend_mp(0, mp_before, u.spirit.mp)
	await duel.intro()
	await duel.attack(0, {"type": "dispel", "skill_id": "dispel"}, UIKit.GOLD, "", "디스펠")
	await duel.thread(0)
	return duel


## 반격 기술 한 줄(AttackCard.row)용 정보: 명중·피해는 반격 기준, 못 쓰면 사유를 붙인다
func _counter_info(defender: BattleUnit, attacker: BattleUnit, o: Dictionary) -> Dictionary:
	var a: Dictionary = o["action"]
	var info := _attack_info(defender, a)
	if bool(o["ok"]):
		info["hit"] = int(_hit_chance(defender, attacker, a, false))
		info["dmg"] = str(_counter_damage(defender, attacker, false, a))
	else:
		info["note"] = str(o["reason"])
		info["dmg"] = "-"
	return info


## 데이터에 직접 지정한 효과는 기술별 발사 궤적을 대체한다.
func _action_fx(action: Dictionary) -> String:
	match str(action.get("type", "")):
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			return str(sk.get("fx", ""))
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			return str(ssk.get("fx", ""))
	return ""


func _open_duel(left: BattleUnit, right: BattleUnit, left_color: Color, right_color: Color) -> DuelView:
	var duel := DuelView.open(ui_root, left.spirit, right.spirit, bg_tex, left_color, right_color)
	# 배경 유닛의 대기 시계는 팝업 전체 수명 동안 멈춘다.
	# 팝업 내부 공격/반격의 대기 제어와는 분리한다.
	var held_units := units.duplicate()
	var source := duel.get_instance_id()
	for entry in held_units:
		var u: BattleUnit = entry
		u.hold_idle(true, time, source)
	duel.tree_exited.connect(func():
		for entry in held_units:
			var u: BattleUnit = entry
			u.hold_idle(false, time, source), CONNECT_ONE_SHOT)
	return duel


## 전투 연출 창을 띄우는가: 설정(flags.battle_anim, 기본 켬). 튜토리얼 스크립트 중에는 말풍선과 겹치지 않게 끔
func _duel_enabled() -> bool:
	return bool(GameState.flags.get("battle_anim", true)) and not _script_active()


func _toggle_battle_anim(overlay: Control) -> void:
	GameState.flags["battle_anim"] = not bool(GameState.flags.get("battle_anim", true))
	overlay.queue_free()
	_show_help()


## 반격 = 맞는 쪽이 가진 공격(기본 공격·스킬·공격 마법) 중 하나로 되받아친다 (원작처럼).
## 공격자가 그 공격의 사거리 안에 있고 MP가 되면 쓸 수 있다. 하나도 닿지 않으면 방어만.
var counter_action: Dictionary = {}   # 이번 공격에서 고른 반격 기술 (비면 가장 센 것)


## at = 공격자가 서 있는(또는 서 있을) 칸
func _counter_options(defender: BattleUnit, attacker: BattleUnit, at: Vector2i = Vector2i(-999, -999)) -> Array:
	var opts := []
	if defender == null or attacker == null or not defender.is_active() or not attacker.is_active():
		return opts
	var cell := attacker.cell if at.x == -999 else at
	var d := grid.distance(defender.cell, cell)
	for o in _attack_tab(defender):
		var a: Dictionary = o
		if str(a["type"]) == "dispel":
			continue
		var rr := _action_range(defender, a)
		var rmax := rr.y
		if str(a["type"]) == "skill" and rmax >= 2:
			rmax += GameData.terrain_range_bonus(grid.terrain_at(defender.cell)) + defender.spirit.extra_bonus("range")
		var reason := ""
		if defender.spirit.mp < _action_mp(defender, a):
			reason = "MP 부족"
		elif d < rr.x or d > rmax:
			reason = "사거리 밖"
		opts.append({"action": a, "ok": reason == "", "reason": reason})
	return opts


## 가장 큰 피해를 주는 반격 (못 하면 {})
func _best_counter(defender: BattleUnit, attacker: BattleUnit, at: Vector2i = Vector2i(-999, -999)) -> Dictionary:
	var best: Dictionary = {}
	var best_d := -1
	for o in _counter_options(defender, attacker, at):
		if not bool(o["ok"]):
			continue
		var dm := _counter_damage(defender, attacker, false, o["action"], at)
		if dm > best_d:
			best_d = dm
			best = o["action"]
	return best


func _can_counter(defender: BattleUnit, attacker: BattleUnit) -> bool:
	return not _best_counter(defender, attacker).is_empty()


## 이번에 쓸 반격 기술: 고른 것이 아직 쓸 수 있으면 그것, 아니면 가장 센 것
func _pick_counter(defender: BattleUnit, attacker: BattleUnit) -> Dictionary:
	if not counter_action.is_empty():
		for o in _counter_options(defender, attacker):
			if bool(o["ok"]) and _same_action(o["action"], counter_action):
				return counter_action
	return _best_counter(defender, attacker)


func _same_action(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("type", "")) == str(b.get("type", "")) and str(a.get("skill_id", "")) == str(b.get("skill_id", ""))


func _action_power(u: BattleUnit, action: Dictionary) -> int:
	match str(action.get("type", "")):
		"skill":
			return int(GameData.skills[action["skill_id"]]["power"])
		"sskill":
			return _ssk_power(u, GameData.summoner_skills[action["skill_id"]])
	return _attack_power(u)


## 반격 피해 (반격은 위력 COUNTER_RATIO배). action이 비면 가장 센 반격
func _counter_damage(defender: BattleUnit, attacker: BattleUnit, use_rng: bool, action: Dictionary = {}, at: Vector2i = Vector2i(-999, -999)) -> int:
	var a := action
	if a.is_empty():
		a = _best_counter(defender, attacker, at)
	if a.is_empty():
		a = {"type": "attack"}
	var target_cell := attacker.cell if at.x == -999 else at
	var saved := attacker.cell
	attacker.cell = target_cell   # 지형 보정을 예정 칸 기준으로
	var dmg := _damage(defender, defender.cell, attacker, _action_power(defender, a), _action_element(defender, a), use_rng)
	attacker.cell = saved
	return maxi(1, int(round(dmg * BattleLogic.COUNTER_RATIO)))


# ---------------------------------------------------------------- 연출 (애니메이션)

## 근접 공격: 살짝 물러났다가 돌진 → 베기 효과
func _anim_melee(u: BattleUnit, t: BattleUnit, element: String) -> void:
	u.hold_idle(true, time)
	var dir := (t.draw_pos - u.draw_pos).normalized()
	var tw := create_tween()
	tw.tween_property(u, "anim_offset", -dir * 6.0, 0.08)
	tw.tween_property(u, "anim_offset", dir * 22.0, 0.08).set_ease(Tween.EASE_IN)
	await tw.finished
	_add_fx("slash", t.draw_pos, GameData.element_color(element).lightened(0.35), 0.3, {"dir": dir})
	var back := create_tween()
	back.tween_property(u, "anim_offset", Vector2.ZERO, 0.15)
	back.tween_callback(func(): u.hold_idle(false, time))


## 스킬: 깡충 기를 모으고 → 속성 투사체 발사 → 착탄 폭발
func _anim_cast(u: BattleUnit, t: BattleUnit, element: String) -> void:
	u.hold_idle(true, time)
	var col := GameData.element_color(element).lightened(0.2)
	await _anim_hop(u, col)
	var dur := clampf(0.1 + 0.05 * grid.distance(u.cell, t.cell), 0.12, 0.3)
	_add_fx("projectile", u.draw_pos + Vector2(0, -8), col, dur, {"to": t.draw_pos, "el": element})
	await get_tree().create_timer(dur).timeout
	_add_fx("burst", t.draw_pos, col, 0.4, {"el": element})
	u.hold_idle(false, time)


## 기 모으기: 깡충 뛰며 빛이 모여든다
func _anim_hop(u: BattleUnit, col: Color) -> void:
	_add_fx("charge", u.draw_pos, col, 0.25)
	var tw := create_tween()
	tw.tween_property(u, "anim_offset", Vector2(0, -12), 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(u, "anim_offset", Vector2.ZERO, 0.1).set_ease(Tween.EASE_IN)
	await tw.finished


## 디스펠: 정령사에게서 금빛 실이 뻗어 나간다
func _anim_thread(u: BattleUnit, t: BattleUnit) -> void:
	await _anim_hop(u, Color(1.0, 0.85, 0.4))
	_add_fx("thread", u.draw_pos, Color(1.0, 0.85, 0.4), 0.4, {"to": t.draw_pos})
	await get_tree().create_timer(0.3).timeout


## 피격: 붉게 번쩍 + 좌우 흔들림
func _hit_react(t: BattleUnit) -> void:
	t.flash = 1.0
	var tw := create_tween()
	tw.tween_property(t, "flash", 0.0, 0.3)
	var sh := create_tween()
	sh.tween_property(t, "anim_offset", Vector2(5, 0), 0.04)
	sh.tween_property(t, "anim_offset", Vector2(-5, 0), 0.05)
	sh.tween_property(t, "anim_offset", Vector2(3, 0), 0.04)
	sh.tween_property(t, "anim_offset", Vector2.ZERO, 0.04)


## 사라지기: kind = "vanish"(빛이 되어 흩어짐) / "capture"(금빛 고리로 봉인·귀환)
func _vanish(u: BattleUnit, kind: String, color: Color) -> void:
	u.vanishing = true
	_add_fx(kind, u.draw_pos, color, 0.75)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(u, "fade", 0.0, 0.6).set_delay(0.1)
	if kind == "vanish":
		tw.tween_property(u, "pop", 0.6, 0.6).set_delay(0.1)
		tw.tween_property(u, "anim_offset", Vector2(0, -14), 0.6).set_delay(0.1)
	else:
		tw.tween_property(u, "pop", 0.2, 0.6).set_delay(0.1)


## 행동한 아군에게 바로 경험치. 레벨이 오르면 그 자리에서 LEVEL UP 연출.
func _award_xp(u: BattleUnit, amount: int, big: bool) -> void:
	if u == null or u.team != 0 or amount <= 0:
		return
	var s := u.spirit
	if not xp_start_level.has(s):
		xp_start_level[s] = s.level
	xp_gained[s] = int(xp_gained.get(s, 0)) + amount
	var old_level := s.level
	var msgs: Array[String] = s.gain_xp(amount)
	effects.append({"text": "+%d EXP" % amount, "pos": u.draw_pos + Vector2(0, -26), "color": Color(0.55, 0.85, 1.0) if not big else Color(0.7, 0.95, 1.0), "t": 0.15})
	if s.level > old_level:
		_effect("LEVEL UP! Lv.%d (+%d)" % [s.level, s.level - old_level], u.draw_pos + Vector2(0, -50), UIKit.GOLD)
		_add_fx("rise", u.draw_pos, UIKit.GOLD, 0.9)
	for m in msgs:
		_log(m)
		xp_msgs.append(m)
	_mark_ui()


## 결과 화면용: 정령별 획득 경험치 + 레벨업 메시지
func _xp_summary() -> Array[String]:
	var lines: Array[String] = []
	for o in xp_gained:
		var s: Spirit = o
		var start := int(xp_start_level.get(s, s.level))
		if s.level > start:
			lines.append("%s 경험치 +%d  Lv.%d → Lv.%d (+%d)" % [s.display_name(), int(xp_gained[o]), start, s.level, s.level - start])
		else:
			lines.append("%s 경험치 +%d  (Lv.%d)" % [s.display_name(), int(xp_gained[o]), s.level])
	if lines.is_empty():
		lines.append("이번 전투에서 얻은 경험치가 없습니다.")
	lines.append_array(xp_msgs)
	return lines


func _add_fx(kind: String, pos: Vector2, color: Color, dur: float, extra: Dictionary = {}) -> void:
	var f := {"kind": kind, "pos": pos, "color": color, "t": 0.0, "dur": dur}
	f.merge(extra)
	fx.append(f)


func _cast_summoner_skill(u: BattleUnit, target: BattleUnit, sk: Dictionary) -> void:
	var s := u.spirit
	s.mp = maxi(0, s.mp - maxi(0, int(sk["mp"]) + s.extra_bonus("mp_use")))
	var skill_name := str(sk["name"])
	match str(sk["type"]):
		"attack":
			var dmg := _damage(u, u.cell, target, _ssk_power(u, sk), str(sk["element"]), true)
			_hit(u, target, dmg, skill_name, str(sk["element"]))
		"heal":
			for o in _skill_area_units(u, target, sk):
				var t: BattleUnit = o
				var amount := mini(BattleLogic.heal_amount(s, t.spirit, sk), t.spirit.max_hp() - t.spirit.hp)
				t.spirit.hp += amount
				_wake_if_healed(t)
				_add_fx("heal", t.draw_pos, Color(0.5, 1.0, 0.6), 0.7)
				_effect("+%d" % amount, t.draw_pos, Color(0.5, 1.0, 0.6))
				_log("%s의 %s! %s의 HP %d 회복" % [s.display_name(), skill_name, t.spirit.display_name(), amount])
		"cure":
			for o in _skill_area_units(u, target, sk):
				var t: BattleUnit = o
				if t.status != "":
					_log("%s의 %s! %s의 %s이(가) 풀렸다." % [s.display_name(), skill_name, t.spirit.display_name(), BattleUnit.STATUS_NAMES[t.status]])
					t.status = ""
					t.status_turns = 0
				_add_fx("heal", t.draw_pos, Color(0.85, 0.95, 1.0), 0.7)
				_effect("정화", t.draw_pos, Color(0.85, 0.95, 1.0))
		"buff", "debuff":
			for o in _skill_area_units(u, target, sk):
				var t: BattleUnit = o
				var stat_key := str(sk["stat"])
				# 같은 스킬을 다시 걸면 덮어쓴다 (중첩 방지)
				t.buffs = t.buffs.filter(func(b): return b["name"] != skill_name)
				t.buffs.append({"name": skill_name, "stat": stat_key, "mult": float(sk.get("mult", 1.0)),
					"add": int(sk.get("add", 0)), "rounds": int(sk.get("rounds", 2))})
				var up := str(sk["type"]) == "buff"
				_add_fx("buff" if up else "debuff", t.draw_pos, Color(0.5, 1.0, 0.6) if up else COLOR_OWNED_RING, 0.7)
				_effect("%s%s" % [Spirit.STAT_NAMES.get(stat_key, stat_key), "▲" if up else "▼"], t.draw_pos,
					Color(0.5, 1.0, 0.6) if up else COLOR_OWNED_RING)
				_log("%s의 %s! %s — %s" % [s.display_name(), skill_name, t.spirit.display_name(), str(sk.get("desc", ""))])


func _hit(attacker: BattleUnit, target: BattleUnit, dmg: int, action_name: String, element: String) -> void:
	var hp_before := target.spirit.hp
	if target == summoner_unit:
		# 정령사 보호: 한 번에 최대 HP의 40%까지만 (한 방에 패배하지 않게)
		dmg = mini(dmg, ceili(target.spirit.max_hp() * BattleLogic.SUMMONER_HIT_CAP))
	target.spirit.hp = maxi(0, target.spirit.hp - dmg)
	var mult := GameData.element_multiplier(element, target.spirit.element())
	var msg := "%s의 %s! %s에게 %d 피해" % [
		attacker.spirit.display_name(), action_name, target.spirit.display_name(), dmg]
	var color := Color.WHITE
	if mult > 1.0:
		msg += " (효과가 굉장하다!)"
		color = Color(1.0, 0.8, 0.3)
	elif mult < 1.0:
		msg += " (효과가 별로...)"
		color = Color(0.7, 0.7, 0.8)
	var def_tid := grid.terrain_at(target.cell)
	var atk_tid := grid.terrain_at(attacker.cell)
	var ga := GameData.terrain_grade(atk_tid, attacker.spirit.element())
	var gd := GameData.terrain_grade(def_tid, target.spirit.element())
	if ga != 0 or gd != 0:
		msg += " [지형 %s/%s]" % [GameData.grade_mark(ga), GameData.grade_mark(gd)]
	_log(msg)
	_effect(str(dmg), target.draw_pos, color)
	_hit_react(target)
	if target.spirit.hp <= 0 and _script_protects(target):
		target.spirit.hp = 1  # 튜토리얼: 디스펠할 정령이 먼저 쓰러지지 않게
	if target.spirit.hp <= 0:
		_knock_out(target)
	elif target.team == 1 and not target.is_summoner and not target.is_guardian and target.spirit.hp * 2 < target.spirit.max_hp():
		_tutorial("weak")
	# 경험치: 때릴 때마다 입힌 피해만큼, 마무리하면 크게
	if attacker.team == 0 and target.team == 1:
		var xp := BattleLogic.hit_xp(target.spirit, hp_before - target.spirit.hp)
		if not target.alive:
			xp += int(round(BattleLogic.xp_reward(target.spirit) * BattleLogic.KILL_XP_MULT))
		_award_xp(attacker, xp, not target.alive)
	_check_guardian_reveal(target)


func _knock_out(target: BattleUnit) -> void:
	if target.is_guardian:
		# 수호 정령은 쓰러지지 않는다 — 디스펠로 구해야 한다
		target.spirit.hp = 1
		_check_guardian_reveal(target)
		return
	if not target.revive_used and target.spirit.has_special("revive"):
		# 부활 장비: 쓰러지면 HP 가득 찬 채 되살아난다 (몇 개를 들어도 전투마다 1회)
		target.revive_used = true
		target.spirit.hp = target.spirit.max_hp()
		target.status = ""
		_add_fx("charge", target.draw_pos, Color(1.0, 0.95, 0.6), 0.6)
		_effect("부활!", target.draw_pos + Vector2(0, -20), Color(1.0, 0.95, 0.6))
		_log("%s이(가) 부활의 깃털로 되살아났다!" % target.spirit.display_name())
		return
	target.alive = false
	if target.team == 0 and not target.is_summoner:
		target.spirit.add_affinity(-10)
	if target.team == 1 and not target.is_summoner and rng.randf() < 0.45:
		var mat := GameData.element_material(target.spirit.element())
		battle_loot.append(mat)
		_effect(GameData.item_name(mat), target.draw_pos + Vector2(0, 20), Color(0.85, 0.75, 1.0))
		popup_queue.append({"ids": [mat], "title": "%s이(가) 떨어뜨렸다!" % target.spirit.display_name()})
	_vanish(target, "vanish", Color(1.0, 1.0, 1.0))
	if target.team == 1 and not target.is_summoner:
		GameState.quest_event("defeat", target.spirit.element())  # 마을 퇴치 의뢰
	_log("%s이(가) 쓰러졌다!" % target.spirit.display_name())
	if target.team != 1:
		return
	if not target.is_summoner:
		defeated.append(target.spirit)
		return
	# 적 정령사가 쓰러지면 그 정령들은 계약이 풀려 흩어진다
	var fled := 0
	for o in units:
		var u: BattleUnit = o
		if u.owned and u.is_active():
			u.recalled = true
			_vanish(u, "vanish", COLOR_OWNED_RING)
			_effect("도주", u.draw_pos, COLOR_OWNED_RING)
			fled += 1
	if fled > 0:
		_log("주인을 잃은 정령 %d마리가 흩어졌다." % fled)


func _dispel_chance(u: BattleUnit, t: BattleUnit) -> float:
	if _script_step_is("dispel") and t == _script_target():
		return 1.0  # 튜토리얼 디스펠은 반드시 성공
	var chance := BattleLogic.dispel_chance(u.spirit, t.spirit, t.owned)
	if t.is_guardian:
		chance = minf(0.95, chance + GUARDIAN_DISPEL_BONUS)
	chance += u.bind_bonus + (0.1 if u.spirit.has_special("bind") else 0.0)
	return minf(0.98, chance)


## 수호 정령: HP가 일정 이하로 내려가면 실이 드러난다
func _check_guardian_reveal(t: BattleUnit) -> void:
	if not t.is_guardian or t.revealed:
		return
	if float(t.spirit.hp) <= float(t.spirit.max_hp()) * GUARDIAN_REVEAL_RATIO:
		t.revealed = true
		_log("%s의 엉킨 실이 드러났다! 지금 디스펠하면 구할 수 있다!" % t.spirit.display_name())
		_effect("실이 드러났다!", t.draw_pos + Vector2(0, -20), Color(1.0, 0.9, 0.5))
		_tutorial("revealed")


func _try_dispel(u: BattleUnit, target: BattleUnit) -> void:
	var chance := _dispel_chance(u, target)
	var pct := int(round(chance * 100.0))
	_log("%s이(가) 디스펠을 시도했다... (성공률 %d%%)" % [u.spirit.display_name(), pct])
	u.bind_bonus = 0.0
	if rng.randf() < chance:
		target.captured = true
		if not GameState.party.has(target.spirit):
			captured.append(target.spirit)   # 폭주했던 내 정령을 되찾은 경우엔 이미 보관함에 있음
		_award_xp(u, int(round(BattleLogic.xp_reward(target.spirit) * BattleLogic.DISPEL_XP_MULT)), true)
		# 계약한 정령은 다음 차례부터 바로 소환할 수 있다 (HP는 깎인 그대로)
		_vanish(target, "capture", Color(1.0, 0.85, 0.4))
		if target.is_guardian:
			_log("디스펠 성공! %s의 실이 풀려 정신을 되찾았다!" % target.spirit.display_name())
			for o in units:
				var other: BattleUnit = o
				if other.team == 1 and other.is_active():
					other.recalled = true
					_vanish(other, "vanish", COLOR_OWNED_RING)
					_effect("물러남", other.draw_pos, COLOR_OWNED_RING)
			_log("수호 정령이 진정되자 남은 정령들도 물러났다.")
		elif target.owned:
			_log("디스펠 성공! %s을(를) 적 정령사에게서 빼앗아 계약했다!" % target.spirit.display_name())
		else:
			_log("디스펠 성공! %s과(와) 계약했다!" % target.spirit.display_name())
			_tutorial("captured")
		_effect("계약!", target.draw_pos, Color(0.5, 1.0, 0.7))
	else:
		_log("디스펠 실패! %s이(가) 저항했다." % target.spirit.display_name())
		_effect("실패", target.draw_pos, Color(0.8, 0.8, 0.9))


## 이동: 지형 비용이 적은 길을 따라 한 칸씩 걷는다 (걸음마다 통통 뛰고 좌우로 살짝 기울어짐). 배속은 엔진 시간 배율로.
func _animate_move(u: BattleUnit, c: Vector2i) -> void:
	var from := u.cell
	var occ := _occupied(u)
	var route: Array[Vector2i] = grid.path(from, c, occ, _move_cost_fn(u)) if from != c else []
	if route.size() > 8:
		route = [c]   # 아주 먼 길(순간이동 등)은 한 번에
	u.cell = c
	if route.is_empty():
		return
	var native_walk := u.is_summoner or GameData.has_spirit_preview(u.spirit)
	if native_walk:
		u.walk_cycle_phase = _map_walk_phase(u)
	u.walk = 0.0
	var tw := create_tween()
	var prev := grid.to_pixel(from)
	for i in route.size():
		var point := grid.to_pixel(route[i])
		if native_walk and not is_equal_approx(point.x, prev.x):
			tw.tween_callback(_face_walk.bind(u, point.x < prev.x))
		tw.tween_property(u, "draw_pos", point, FieldMotion.STEP_SEC)
		tw.parallel().tween_property(u, "walk", float(i + 1), FieldMotion.STEP_SEC)
		prev = point
	await tw.finished
	if native_walk:
		u.walk_cycle_phase = _map_walk_phase(u)
		u.walk_idle_since = u.idle_time(time)
	u.walk = -1.0


func _face_walk(unit: BattleUnit, moving_left: bool) -> void:
	unit.walk_left = moving_left


func _summoner_walk_phase(unit: BattleUnit) -> float:
	# 대기와 이동은 같은 위상에서 이어진다. 맵 배속은 두 동작에 같이 적용된다.
	var advance := unit.walk * FieldMotion.SUMMONER_FRAMES_PER_TILE if unit.walk >= 0.0 else (unit.idle_time(time) - unit.walk_idle_since) * GameData.WALK_FPS
	return unit.walk_cycle_phase + advance


func _map_walk_phase(unit: BattleUnit) -> float:
	if unit.is_summoner:
		return _summoner_walk_phase(unit)
	var advance := unit.walk * FieldMotion.SPIRIT_FRAMES_PER_TILE if unit.walk >= 0.0 else (unit.idle_time(time) - unit.walk_idle_since) * GameData.SPIRIT_WALK_FPS
	return unit.walk_cycle_phase + advance


# ================================================================ 적 AI

func _run_enemy_turn(u: BattleUnit) -> void:
	_cam_focus(u.draw_pos, false, true)
	await get_tree().create_timer(ENEMY_DELAY).timeout
	if await _enemy_try_item(u):
		return
	var plan := _plan_enemy(u)
	var dest: Vector2i = plan["cell"]
	if dest != u.cell:
		await _animate_move(u, dest)
	if plan.has("action"):
		await _perform(u, plan["action"], plan["target"])


## 적 정령사의 차례: 아군과 거리를 두고 자리를 잡은 뒤
## 소환 → (회복/공격) 스킬 → 옆의 적 공격 순으로 할 수 있는 것을 한다.
func _run_enemy_summoner_turn(u: BattleUnit) -> void:
	_cam_focus(u.draw_pos, false, true)
	await get_tree().create_timer(ENEMY_DELAY).timeout
	var m: Summoner = u.spirit
	if await _enemy_try_item(u):
		return
	var want_summon := not _enemy_summon_choices(m).is_empty()

	var cells := _reachable_for(u)
	cells[u.cell] = 0
	var best_cell := u.cell
	var best_score := -INF
	# 소환할 정령도, 전장의 정령도 없으면 거리를 두지 않고 맞서 싸운다 (큰 맵에서 끝없이 도망 다니지 않게)
	var keep := ENEMY_SUMMONER_KEEP_DISTANCE
	if _summoned_count(1) == 0 and (not want_summon or _enemy_place_cell(u).x < 0):
		keep = 1.0   # 소환할 자리도 없으면 마냥 기다리지 않고 다가와 싸운다
	var field := _foe_path_field(u) if keep <= 1.0 else {}
	for cell in cells:
		var d := float(_nearest_foe_distance(u, cell))
		if keep <= 1.0:
			d = maxf(1.0, float(field.get(cell, 9999)))   # 다가갈 때는 걸어서 가는 길 기준
		# 거리를 둘 때는 6칸까지만 따진다. 맞서 싸울 때(keep 1)는 멀어도 계속 다가오게 상한 없이
		var score := -absf((minf(d, 6.0) if keep > 1.0 else d) - keep) * 2.0
		if d <= 1.0 and keep > 1.0:
			score -= 6.0
		score += _terrain_score(u, cell) * 0.5
		score -= int(cells[cell]) * 0.2
		if want_summon and _free_cells_around(cell).is_empty():
			score -= 10.0
		if score > best_score:
			best_score = score
			best_cell = cell
	if best_cell != u.cell:
		await _animate_move(u, best_cell)

	if want_summon:
		var place := _enemy_place_cell(u)
		if place.x >= 0:
			_summon(_pick_enemy_summon(m), place, true, 1)
			await get_tree().create_timer(ACTION_DELAY).timeout
			return

	# 적 정령사는 디스펠하지 않는다 (사용자 확정)

	var skill_plan := _enemy_summoner_skill_plan(u, m)
	if not skill_plan.is_empty():
		await _perform(u, skill_plan["action"], skill_plan["target"])
		return

	var t := _targets_for(u, u.cell, {"type": "attack"})
	if not t.is_empty():
		var target: BattleUnit = null
		for tcell in t:
			var cand: BattleUnit = t[tcell]
			if target == null or cand.spirit.hp < target.spirit.hp:
				target = cand
		await _perform(u, {"type": "attack"}, target)
	else:
		_log("적 정령사 %s은(는) 상황을 살피고 있다." % m.display_name())


func _enemy_summoner_skill_plan(u: BattleUnit, m: Summoner) -> Dictionary:
	var best := {}
	var best_score := 0.0
	for o in m.skill_ids:
		var sid := str(o)
		var sk: Dictionary = GameData.summoner_skills[sid]
		if m.mp < int(sk["mp"]):
			continue
		var action := {"type": "sskill", "skill_id": sid}
		var t := _summoner_skill_targets(u, u.cell, sk)
		for tcell in t:
			var target: BattleUnit = t[tcell]
			var score := 0.0
			match str(sk["type"]):
				"heal":
					for p in _skill_area_units(u, target, sk):
						var ally: BattleUnit = p
						var ratio := float(ally.spirit.hp) / float(maxi(1, ally.spirit.max_hp()))
						if ratio < 0.5:
							score += float(mini(BattleLogic.heal_amount(m, ally.spirit, sk), ally.spirit.max_hp() - ally.spirit.hp))
				"attack":
					var dmg := _damage(u, u.cell, target, _ssk_power(u, sk), str(sk["element"]), false)
					score = float(mini(dmg, target.spirit.hp)) + (30.0 if dmg >= target.spirit.hp else 0.0)
				"cure":
					if target.status != "":
						score = 12.0
				"buff":
					# 싸우고 있는 아군 정령에게, 같은 효과가 없을 때
					if not target.is_summoner and _nearest_foe_distance(target, target.cell) <= 2 \
							and not target.buffs.any(func(bf): return str(bf.get("name", "")) == str(sk["name"])):
						score = 7.0
				"debuff":
					if not target.is_summoner and not target.buffs.any(func(bf): return str(bf.get("name", "")) == str(sk["name"])):
						score = 5.0 + float(target.spirit.stat("str")) * 0.1
			if score > best_score:
				best_score = score
				best = {"action": action, "target": target}
	return best


## 적 정령사가 지금 MP로 소환할 수 있는 정령들
func _enemy_summon_choices(m: Summoner) -> Array:
	if _summoned_count(1) >= m.summon_limit():
		return []
	var result := []
	for o in enemy_bench:
		var s: Spirit = o
		if s.hp > 0 and m.mp >= m.summon_cost(s):
			result.append(s)
	return result


## 아군 전장 정령들에게 속성이 유리한 정령을 고른다.
func _pick_enemy_summon(m: Summoner) -> Spirit:
	var best: Spirit = null
	var best_score := -INF
	for o in _enemy_summon_choices(m):
		var s: Spirit = o
		var score := float(s.level) * 0.2
		for p in units:
			var ally: BattleUnit = p
			if ally.team == 0 and ally.is_active():
				score += GameData.element_multiplier(s.element(), ally.spirit.element()) - 1.0
		if score > best_score:
			best_score = score
			best = s
	return best


## 적 정령사 옆 빈 칸 중 아군에 가장 가까운 칸. 없으면 (-1, -1).
func _enemy_place_cell(u: BattleUnit) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 9999
	for c in _summon_cells(u):
		var d := _nearest_foe_distance(u, c)
		if d < best_d:
			best_d = d
			best = c
	return best


## 이동 가능한 모든 칸 × 모든 행동 × 모든 대상 중 점수가 가장 높은 조합을 고른다.
## 정령사를 쓰러뜨리면 이기므로 정령사를 우선 노린다.
## 공격할 수 없으면 가장 가까운 아군 쪽으로 다가간다.
func _plan_enemy(u: BattleUnit) -> Dictionary:
	var cells := _reachable_for(u)
	cells[u.cell] = 0
	var actions := [{"type": "attack"}]
	for sid in u.spirit.known_skills():
		if u.spirit.mp >= int(GameData.skills[sid]["mp"]):
			actions.append({"type": "skill", "skill_id": sid})

	var best := {}
	var best_score := -1.0
	for cell in cells:
		for action in actions:
			var power := _attack_power(u)
			var element := u.spirit.element()
			var mp_cost := 0
			if action["type"] == "skill":
				var sk: Dictionary = GameData.skills[action["skill_id"]]
				power = int(sk["power"])
				element = str(sk["element"])
				mp_cost = int(sk["mp"])
			var t := _targets_for(u, cell, action)
			for tcell in t:
				var target: BattleUnit = t[tcell]
				var expected := _damage(u, cell, target, power, element, false)
				var score := float(mini(expected, target.spirit.hp)) - mp_cost * 0.3
				if expected >= target.spirit.hp:
					score += 50.0
				if target.is_summoner:
					score += 12.0
				var cbest := _best_counter(target, u, cell) if expected < target.spirit.hp and target.is_active() else {}
				if not cbest.is_empty():
					# 상대 반격(가진 기술 중 닿는 것)으로 받을 피해도 고려 — 사거리 밖에서 치면 반격 없음
					var ce := _counter_damage(target, u, false, cbest, cell)
					score -= ce * 0.6
					if ce >= u.spirit.hp:
						score -= 30.0
				score += _terrain_score(u, cell)
				score -= int(cells[cell]) * 0.1  # 같은 값이면 덜 움직이는 쪽
				if score > best_score:
					best_score = score
					best = {"cell": cell, "action": action, "target": target}
	if not best.is_empty():
		return best

	var best_cell := u.cell
	var best_value := INF
	var field := _foe_path_field(u)
	for cell in cells:
		# 가까울수록(실제로 걸어서 가는 길 기준 — 강·바위에 막혀 제자리걸음하지 않게), 유리한 지형일수록 좋다
		var value := float(field.get(cell, 9999)) - _terrain_score(u, cell) * 0.08
		if value < best_value:
			best_value = value
			best_cell = cell
	return {"cell": best_cell}


## 유닛이 서 있는 칸의 지형 등급 (−20 ~ +20)
func _terrain_grade(u: BattleUnit) -> int:
	return GameData.terrain_grade(grid.terrain_at(u.cell), u.spirit.element())


## AI가 칸을 고를 때 쓰는 지형 선호도 (지형 등급 + 마법진 회복)
func _terrain_score(u: BattleUnit, cell: Vector2i) -> float:
	var tid := grid.terrain_at(cell)
	var score := float(GameData.terrain_grade(tid, u.spirit.element())) * 0.3
	score += GameData.terrain_round_hp(tid, u.spirit.element()) * 40.0
	return score


## 상대 유닛들로부터 걸어서 가는 비용 (u의 지형 이동 비용 기준, 다른 유닛은 무시). AI가 다가갈 칸을 고를 때
func _foe_path_field(u: BattleUnit) -> Dictionary:
	var cost_fn := _move_cost_fn(u)
	var costs := {}
	var open: Array[Vector2i] = []
	for o in units:
		var other: BattleUnit = o
		if other.is_active() and other.team != u.team:
			costs[other.cell] = 0
			open.append(other.cell)
	while not open.is_empty():
		var bi := 0
		for i in range(1, open.size()):
			if int(costs[open[i]]) < int(costs[open[bi]]):
				bi = i
		var cur: Vector2i = open[bi]
		open.remove_at(bi)
		var c0: int = costs[cur]
		for n in grid.neighbors(cur):
			if not grid.is_walkable(n):
				continue
			var nc: int = c0 + int(cost_fn.call(cur))
			if not costs.has(n) or nc < int(costs[n]):
				costs[n] = nc
				if not open.has(n):
					open.append(n)
	return costs


func _nearest_foe_distance(u: BattleUnit, cell: Vector2i) -> int:
	var best := 9999
	for o in units:
		var other: BattleUnit = o
		if other.is_active() and other.team != u.team:
			best = mini(best, grid.distance(cell, other.cell))
	return best


# ================================================================ 그리기

func _draw() -> void:
	_update_inspect_overlay()
	_update_active_overlay()
	if _painter == null:
		_draw_background()
	# 카메라 화면 밖의 칸은 배경 텍스처에 남고, 움직이는 표시만 그리기에서 제외한다.
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(HEX_SIZE)
	var tile_size := Vector2(HexGrid.SQRT3 * HEX_SIZE, HEX_SIZE * 2.0)
	var row_step := HEX_SIZE * 1.5
	var first_row := clampi(floori((view.position.y - grid.origin.y) / row_step), 0, rows)
	var end_row := clampi(ceili((view.end.y - grid.origin.y) / row_step) + 1, 0, rows)
	var pulse := 0.5 + 0.5 * sin(time * 6.0)
	var moving := phase == "player" and active != null and not has_moved
	var show_inspect := phase in ["select", "player"] and (inspected == null or inspected.team != 0 or inspected != active)
	for row in range(first_row, end_row):
		var row_x := grid.origin.x + tile_size.x * 0.5 * float(row & 1)
		var first_col := clampi(floori((view.position.x - row_x) / tile_size.x), 0, cols)
		var end_col := clampi(ceili((view.end.x - row_x) / tile_size.x) + 1, 0, cols)
		for col in range(first_col, end_col):
			var c := Vector2i(col, row)
			var center := grid.to_pixel(c)
			var tid := grid.terrain_at(c)
			if _painter != null:
				# 지형과 격자는 TerrainPainter가 가지고 있다.
				if tid == "circle":
					_draw_circle_mark(c, center)
			else:
				var pts := grid.corners(center, HEX_SIZE - 1.5)
				var tile: Texture2D = tile_tex.get(tid, null)
				if tile != null:
					draw_texture_rect(tile, Rect2(center - tile_size * 0.5, tile_size), false)
				elif bg_tex != null:
					draw_colored_polygon(pts, Color(1, 1, 1, 0.055))  # 평지: 배경이 비치게
				else:
					draw_colored_polygon(pts, GameData.terrain_color(tid))
				_draw_terrain_deco(tid, center)
				pts.append(pts[0])
				draw_polyline(pts, COLOR_OUTLINE, 2.0)
			var over := _cell_overlay(c, pulse)
			if over.a > 0.0:
				draw_colored_polygon(grid.corners(center, HEX_SIZE - 3.0), over)
			if moving and (reachable.has(c) or c == active.cell):
				# 이동할 칸의 지형 유불리 표시 (원작처럼 ◎ ○ = △ ×)
				var g := GameData.terrain_grade(tid, active.spirit.element())
				if g != 0:
					var mcol := Color(0.55, 1.0, 0.6) if g > 0 else Color(1.0, 0.55, 0.5)
					_draw_text(GameData.grade_mark(g), center + Vector2(HEX_SIZE * 0.42, -HEX_SIZE * 0.28), 18, mcol)
			if moving and reachable.has(c):
				var ring := grid.corners(center, HEX_SIZE - 4.0)
				ring.append(ring[0])
				draw_polyline(ring, COLOR_MOVE_LINE if c != preview_cell else UIKit.GOLD, 3.0 if c != preview_cell else 4.0)
			if treasure.has(c):
				# 채집 지점: 반짝임 (그 칸에서 '대기'하면 얻는다)
				var tp := center + Vector2(HEX_SIZE * 0.3, -HEX_SIZE * 0.3)
				var tb := 0.5 + 0.5 * sin(time * 3.0 + float(c.x * 3 + c.y))
				var sl := 6.0 + 5.0 * tb
				var scol := Color(1.0, 1.0, 0.85, 0.55 + 0.45 * tb)
				draw_line(tp - Vector2(sl, 0), tp + Vector2(sl, 0), scol, 2.5)
				draw_line(tp - Vector2(0, sl), tp + Vector2(0, sl), scol, 2.5)
				draw_line(tp - Vector2(sl, sl) * 0.5, tp + Vector2(sl, sl) * 0.5, Color(scol, scol.a * 0.6), 1.5)
				draw_line(tp - Vector2(sl, -sl) * 0.5, tp + Vector2(sl, -sl) * 0.5, Color(scol, scol.a * 0.6), 1.5)
				draw_circle(tp, 2.5, Color.WHITE)
			if phase == "placing" and place_cells.has(c) and tid == "circle":
				# 멀리 떨어진 우리 편 마법진도 소환 자리 — 따로 반짝이게
				draw_arc(center, HEX_SIZE * 0.8, 0.0, TAU, 36, Color(CIRCLE_ALLY, 0.6 + 0.4 * sin(time * 6.0)), 4.0)
			if c == inspected_cell:
				var outline := grid.corners(center, HEX_SIZE - 1.5)
				outline.append(outline[0])
				draw_polyline(outline, Color(0.6, 0.9, 1.0), 3.0)
			if preview_range_cells.has(c):
				draw_colored_polygon(grid.corners(center, HEX_SIZE - 3.0), Color(preview_range_color, 0.42 + 0.12 * sin(time * 5.0)))
			if phase == "targeting" and target_range_cells.has(c):
				# 사거리는 기술을 골랐을 때만 (사용자 요청)
				var inner := grid.corners(center, HEX_SIZE - 6.0)
				inner.append(inner[0])
				draw_polyline(inner, Color(1.0, 0.85, 0.35, 0.8), 2.5)
			if show_inspect and inspect_move.has(c):
				# 적(또는 고르지 않은 유닛)을 눌렀을 때 이동 범위: 아군보다 연한 흰 테두리
				var ring2 := grid.corners(center, HEX_SIZE - 5.0)
				ring2.append(ring2[0])
				draw_polyline(ring2, Color(1.0, 1.0, 1.0, 0.38), 2.0)

	_draw_preview_ghost()
	for o in units:
		var u: BattleUnit = o
		if u.is_active() or (u.vanishing and u.fade > 0.01):
			_draw_unit(u)
	_draw_advantage_marks()
	_draw_fx()
	_draw_tutorial_focus()

	if phase == "targeting":
		for tcell in targets:
			var t: BattleUnit = targets[tcell]
			_draw_text(_preview_text(t), t.draw_pos + Vector2(0, -44), 20, Color(1.0, 0.9, 0.4))

	for e in effects:
		var a := 1.0 - float(e["t"])
		var col: Color = e["color"]
		col.a = a
		_draw_text(str(e["text"]), e["pos"] + Vector2(0, -50.0 * float(e["t"]) - 10.0), 28, col)


## 지형 위에 덧칠할 표시 색 (이동 가능/대상/현재 차례). 알파 = 진하기, 표시 없음은 투명.
func _cell_overlay(c: Vector2i, pulse: float) -> Color:
	if grid.blocked.has(c):
		return Color(0, 0, 0, 0)
	if phase == "targeting" and targets.has(c):
		if str(pending.get("type", "")) == "item":
			return Color(COLOR_TOOL, 0.5 + 0.2 * pulse)
		if _pending_targets_allies():
			return Color(COLOR_ALLY_TARGET, 0.5 + 0.2 * pulse)
		var adv := _advantage_color(c)
		return Color(adv if adv.a > 0.0 else COLOR_TARGET, 0.5 + 0.25 * pulse)
	if phase == "choose" and choose_target != null and choose_target.cell == c:
		var tint2 := COLOR_ALLY_TARGET if choose_target.team == 0 else COLOR_TARGET
		return Color(tint2, 0.5 + 0.2 * pulse)
	if phase == "placing" and place_cells.has(c):
		return Color(COLOR_PLACE, 0.45 + 0.2 * pulse)
	if phase == "player" and not has_moved and reachable.has(c):
		# 원작처럼 지형이 비치는 옅은 빛 + 흰 테두리 (테두리는 _draw에서)
		return Color(1.0, 1.0, 0.85, 0.42) if c == preview_cell else Color(1.0, 1.0, 1.0, 0.1)
	if active != null and active.cell == c:
		return Color(COLOR_ACTIVE_CELL, 0.35)
	return Color(0, 0, 0, 0)


## 선택한 아군이 c에 있는 적을 칠 때의 상성 색: 초록 유리 / 노랑 보통 / 회색 불리. 해당 없음은 투명.
## 대상을 고르는 중이면 그 행동의 속성 기준.
func _advantage_color(c: Vector2i) -> Color:
	if active == null or active.team != 0:
		return Color(0, 0, 0, 0)
	var e := _unit_at(c)
	if e == null or e.team == 0:
		return Color(0, 0, 0, 0)
	var el := active.spirit.element()
	if phase == "targeting":
		var ael := _action_element(active, pending)
		if ael == "":
			return Color(0, 0, 0, 0)
		el = ael
	var mult := GameData.element_multiplier(el, e.spirit.element())
	if mult > 1.0:
		return COLOR_ADV_GOOD
	if mult < 1.0:
		return COLOR_ADV_BAD
	return COLOR_ADV_EVEN


## 지형 위 움직이는 효과(물결·용암 빛·마법진 빛). 타일 그림이 없으면 간단한 도형으로 대신한다.
func _draw_terrain_deco(tid: String, center: Vector2) -> void:
	if tile_tex.has(tid):
		match tid:
			"water":
				var wp := PackedVector2Array()
				for i in 7:
					wp.append(center + Vector2(-18.0 + 6.0 * i, 6.0 + sin(i * 1.6 + time * 2.0) * 2.5))
				draw_polyline(wp, Color(0.8, 0.92, 1.0, 0.45), 2.0)
			"lava":
				draw_circle(center, HEX_SIZE * 0.55, Color(1.0, 0.45, 0.1, 0.10 + 0.08 * sin(time * 3.0)))
			"circle":
				_draw_circle_mark(grid.from_pixel(center), center)
		return
	match tid:
		"forest":
			for off in [Vector2(-18, -14), Vector2(16, -16), Vector2(-2, 20)]:
				var p: Vector2 = center + off
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(8, 6), p + Vector2(-8, 6)]),
					Color(0.2, 0.5, 0.25))
		"water":
			for dy in [-18.0, 22.0]:
				var pts := PackedVector2Array()
				for i in 9:
					var x := -20.0 + 5.0 * i
					pts.append(center + Vector2(x, dy + sin(i * 1.6 + time * 2.0) * 3.0))
				draw_polyline(pts, Color(0.45, 0.7, 1.0, 0.8), 2.0)
		"hill":
			draw_arc(center + Vector2(0, 20), 24.0, PI * 1.1, PI * 1.9, 12, Color(0.6, 0.52, 0.32), 3.0)
			draw_arc(center + Vector2(-14, -12), 12.0, PI * 1.1, PI * 1.9, 8, Color(0.6, 0.52, 0.32), 2.0)
		"lava":
			var glow := 0.6 + 0.4 * sin(time * 3.0)
			for off in [Vector2(-18, -12), Vector2(17, -8), Vector2(-6, 22), Vector2(14, 18)]:
				draw_circle(center + off, 4.0, Color(1.0, 0.5, 0.15, glow))
		"circle":
			_draw_circle_mark(grid.from_pixel(center), center)
		"rock":
			draw_circle(center, HEX_SIZE * 0.45, Color(0.3, 0.28, 0.25))
			draw_circle(center + Vector2(-6, -6), HEX_SIZE * 0.18, Color(0.4, 0.37, 0.33))


## 지역 배경: 화면을 꽉 채우도록 확대 (도트라 NEAREST)
func _draw_background() -> void:
	var vp := get_viewport_rect().size
	draw_set_transform_matrix(get_canvas_transform().affine_inverse())   # 배경은 카메라와 상관없이 화면에 고정
	if bg_tex == null:
		draw_rect(Rect2(Vector2.ZERO, vp), COLOR_BG)
	else:
		var ts := bg_tex.get_size()
		var k := maxf(vp.x / ts.x, vp.y / ts.y)
		var sz := ts * k
		draw_texture_rect(bg_tex, Rect2((vp - sz) * 0.5, sz), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 전투 지역: 스토리 = 고향, 정령사 대결 = 상대 속성, 야생 = 가장 많은 적의 속성
func _battle_region() -> String:
	if not stage.is_empty():
		return GameState.region_element()
	if enemy_summoner_unit != null:
		return enemy_summoner_unit.spirit.element()
	var count := {}
	var best := GameState.home_element()
	var best_n := 0
	for o in units:
		var u: BattleUnit = o
		if u.team == 1:
			var el := u.spirit.element()
			count[el] = int(count.get(el, 0)) + 1
			if int(count[el]) > best_n:
				best_n = int(count[el])
				best = el
	return best


## 마법진 위에 선 유닛에 따라 색을 바꾼다. 비면 마지막 색 유지. 바뀔 때 번짐·회전·빛 입자 연출.
func _update_circles(delta: float) -> void:
	for c in grid.terrain:
		if str(grid.terrain[c]) != "circle":
			continue
		if not circle_state.has(c):
			circle_state[c] = {"from": CIRCLE_BASE, "to": CIRCLE_BASE, "t": CIRCLE_SHIFT_TIME}
		var st: Dictionary = circle_state[c]
		st["t"] = float(st["t"]) + delta
		var u := _unit_at(c)
		if u == null:
			continue
		var want := CIRCLE_BASE
		if u.team == 0:
			want = CIRCLE_ALLY
		elif u.is_summoner or u.owned:
			want = CIRCLE_ENEMY
		if want != st["to"]:
			st["from"] = _circle_color(c)
			st["to"] = want
			st["t"] = 0.0
			_add_fx("rise", grid.to_pixel(c), want, 0.9)


func _circle_color(c: Vector2i) -> Color:
	if not circle_state.has(c):
		return CIRCLE_BASE
	var st: Dictionary = circle_state[c]
	var k := clampf(float(st["t"]) / CIRCLE_SHIFT_TIME, 0.0, 1.0)
	return (st["from"] as Color).lerp(st["to"], k)


func _draw_circle_mark(c: Vector2i, center: Vector2) -> void:
	var col := _circle_color(c)
	var st: Dictionary = circle_state.get(c, {"t": CIRCLE_SHIFT_TIME, "to": CIRCLE_BASE})
	var k := clampf(float(st["t"]) / CIRCLE_SHIFT_TIME, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	var owned: bool = st["to"] != CIRCLE_BASE
	var glow := 0.55 + 0.35 * sin(time * 2.5)
	# 가운데 빛 (차지한 진영 색)
	if owned:
		draw_circle(center, HEX_SIZE * 0.34, Color(col, 0.35 + 0.2 * glow))
		draw_circle(center, HEX_SIZE * 0.16, Color(col.lightened(0.4), 0.6 + 0.3 * glow))
	# 바뀌는 중: 가운데에서 새 색이 번져 나감
	if k < 1.0:
		draw_circle(center, HEX_SIZE * 0.66 * ease_k, Color(st["to"], 0.45 * (1.0 - k)))
	# 바깥 고리 (바뀔 때 한 번 크게 맥박)
	var ring_r := HEX_SIZE * 0.62 + 9.0 * sin(k * PI) * (1.0 if k < 1.0 else 0.0)
	draw_arc(center, ring_r, 0.0, TAU, 36, Color(col, 0.55 + 0.4 * glow), 3.0)
	draw_arc(center, HEX_SIZE * 0.42, 0.0, TAU, 32, Color(col, 0.5 + 0.3 * glow), 1.5)
	# 별 문양 (바뀔 때 한 바퀴 회전)
	var rot := ease_k * TAU if k < 1.0 else 0.0
	var star := PackedVector2Array()
	for i in 6:
		var ang := deg_to_rad(-90.0 + 144.0 * i) + rot
		star.append(center + Vector2(cos(ang), sin(ang)) * HEX_SIZE * 0.56)
	draw_polyline(star, Color(col, 0.75 + 0.25 * glow), 2.0)


func _load_battle_art() -> void:
	bg_tex = GameData.battle_tex("bg_" + _battle_region())
	for tid in ["forest", "water", "hill", "lava", "circle", "rock"]:
		var t := GameData.battle_tex("tile_" + tid)
		if t != null:
			tile_tex[tid] = t


func _draw_unit(u: BattleUnit) -> void:
	var p := u.draw_pos + u.anim_offset
	var el_color := GameData.element_color(u.spirit.element())
	var sampled_walk := GameData.has_spirit_preview(u.spirit)
	var tex := GameData.spirit_preview_walk_frame(u.spirit, floori(_map_walk_phase(u))) if sampled_walk else GameData.battle_sprite_for(u.spirit)
	var summoner_walk := tex as AnimatedTexture if u.is_summoner else null
	var native_walk := sampled_walk or summoner_walk != null
	if summoner_walk != null:
		tex = GameData.summoner_map_frame(summoner_walk, posmod(floori(_summoner_walk_phase(u)), summoner_walk.frames))
	if u.vanishing:
		# 사라지는 중: 스프라이트만 옅어지며 그린다
		var vs := (70.0 if u.is_guardian else 60.0) * u.pop
		if tex != null:
			var fade_rect := Rect2(p + Vector2(-vs * 0.5, -vs * 0.5 - 6.0), Vector2(vs, vs))
			if native_walk and u.walk_left:
				fade_rect.size.x *= -1.0
			draw_texture_rect(tex, fade_rect, false, Color(1, 1, 1, u.fade))
		else:
			draw_circle(p, 28.0 * u.pop, Color(el_color, u.fade))
		return
	# 진영 색: 아군 흰색(정령사 금색) / 야생 빨강 / 적 정령사의 정령 보라 / 적 정령사 빨강
	var team_col := Color(0.95, 0.95, 1.0)
	if u.team == 0 and u.is_summoner:
		team_col = Color(1.0, 0.85, 0.4)
	elif u.team == 1:
		team_col = COLOR_OWNED_RING if u.owned else Color(0.95, 0.3, 0.35)
	var resting := u.team == 0 and phase in ["select", "player", "choose", "targeting", "placing", "busy"] \
		and (u.done or u.joined_round >= round_num)

	if u == active:
		var pulse := 0.5 + 0.5 * sin(time * 6.0)
		draw_arc(p, 38.0, 0.0, TAU, 40, Color(1.0, 0.9, 0.3, 0.4 + 0.6 * pulse), 4.0)
	if u == inspected:
		draw_arc(p, 38.0, 0.0, TAU, 40, Color(0.6, 0.9, 1.0), 3.0)

	# 발밑 받침 (진영 색)
	var base_col := team_col
	base_col.a = 0.35
	draw_colored_polygon(_ellipse(p + Vector2(0, 22), 27.0, 9.0), base_col)
	draw_polyline(_ellipse(p + Vector2(0, 22), 27.0, 9.0, true), team_col, 2.0)
	if u.joined_round >= round_num and (u.team == 0 or u.owned):
		# 이번 라운드에 소환되어 아직 행동하지 못하는 정령
		draw_arc(p, 34.0, 0.0, TAU, 40, Color(0.55, 0.85, 1.0, 0.5), 2.0)

	if u.is_guardian:
		var gp := 0.5 + 0.5 * sin(time * 3.0)
		draw_arc(p, 38.0, 0.0, TAU, 48, Color(1.0, 0.85, 0.35, 0.6 + 0.4 * gp), 3.0)

	if tex != null:
		var size := (70.0 if u.is_guardian else 60.0) * u.pop
		var bob := sin(u.idle_time(time) * 3.0 + float(u.get_instance_id() % 7)) * 1.5
		var tilt := 0.0
		var squash := Vector2.ONE
		if u.walk >= 0.0 and not native_walk:
			# 걷기: 걸음마다 통통 (발 디딜 때 살짝 눌림), 걸음마다 좌우로 기울기
			var pose := FieldMotion.step_pose(u.walk)
			bob = pose.x
			tilt = pose.y
			squash = Vector2(1.0 + pose.z, 1.0 - pose.z)
		if native_walk:
			bob = 0.0
		var rect := Rect2(p + Vector2(-size * 0.5, -size * 0.5 - 6.0 + bob), Vector2(size, size))
		if native_walk and u.walk_left:
			rect.size.x *= -1.0
		if tilt != 0.0 or squash != Vector2.ONE:
			var foot := p + Vector2(0, size * 0.5 - 6.0)
			draw_set_transform(foot, tilt, squash)
			rect.position -= foot
		var mod := Color(0.45, 0.45, 0.5) if resting else Color.WHITE
		if u.flash > 0.0:
			mod = mod.lerp(Color(1.0, 0.35, 0.35), u.flash)
		if u.status == "petrify":
			mod = mod.lerp(Color(0.62, 0.62, 0.64), 0.75)   # 석화: 회색
		mod.a = u.fade
		draw_texture_rect(tex, rect, false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(p, 28.0, el_color.darkened(0.2))
		draw_arc(p, 28.0, 0.0, TAU, 40, team_col, 3.0)
		_draw_text(u.spirit.display_name(), p + Vector2(0, 2), 16, Color.WHITE)

	if u.is_guardian:
		# 엉킨 회색 실 / 드러난 금빛 실
		var thread_col := Color(1.0, 0.9, 0.5, 0.9) if u.revealed else Color(0.6, 0.6, 0.65, 0.8)
		for k in 3:
			var a0 := time * 1.5 + k * TAU / 3.0
			draw_arc(p + Vector2(0, -4), 26.0 + k * 3.0, a0, a0 + 2.2, 12, thread_col, 2.0)
		_draw_text("수호", p + Vector2(0, -44), 15, Color(1.0, 0.85, 0.35))
	if u.team == 0 and not resting and u != active and phase in ["select", "player", "choose"]:
		draw_circle(p + Vector2(25, -25), 6.0, Color(0.45, 1.0, 0.55))  # 행동 가능
	_draw_buff_marks(u, p)
	_draw_status_mark(u, p)
	_draw_text("Lv%d" % u.spirit.level, p + Vector2(-24, -24), 13, Color(1, 1, 1, 0.9))
	var ratio := float(u.spirit.hp) / float(maxi(1, u.spirit.max_hp()))
	var bar := Rect2(p + Vector2(-28, 33), Vector2(56, 6))
	draw_rect(bar, Color(0, 0, 0, 0.75))
	var hp_color := Color(0.4, 0.9, 0.45) if ratio > 0.5 else (Color(0.95, 0.8, 0.3) if ratio > 0.25 else Color(0.95, 0.35, 0.3))
	draw_rect(Rect2(bar.position, Vector2(56.0 * ratio, 6)), hp_color)


## 적 칸 테두리로 상성 표시 (원작처럼): 파랑 = 유리, 초록 = 보통, 빨강 = 불리. 고른 아군(또는 고른 기술) 기준
## 지금 자리에서 공격이 닿는 적에게만 칠한다 (사거리 밖은 표시 없음)
func _draw_advantage_marks() -> void:
	if active == null or active.team != 0 or not (phase in ["player", "choose", "targeting"]):
		return
	var el := active.spirit.element()
	if phase == "targeting":
		var ael := _action_element(active, pending)
		if ael == "":
			return
		el = ael
	for o in units:
		var e: BattleUnit = o
		if e.team == 0 or not e.is_active():
			continue
		# 사거리 밖(지금 자리에서 쓸 수 있는 공격이 닿지 않는) 적은 상성 색을 칠하지 않는다
		if phase == "targeting":
			if not targets.has(e.cell):
				continue
		elif not _has_usable_option(active, e):
			continue
		var mult := GameData.element_multiplier(el, e.spirit.element())
		var col := COLOR_ADV_GOOD if mult > 1.0 else (COLOR_ADV_BAD if mult < 1.0 else COLOR_ADV_EVEN)
		var ring := grid.corners(grid.to_pixel(e.cell), HEX_SIZE - 2.5)
		ring.append(ring[0])
		draw_polyline(ring, Color(0, 0, 0, 0.55), 6.0)
		draw_polyline(ring, Color(col, 0.95), 3.5)


## 공격·소환·퇴장 시각 효과
func _draw_fx() -> void:
	for f in fx:
		var k := float(f["t"]) / float(f["dur"])   # 0 → 1
		var c: Color = f["color"]
		var p: Vector2 = f["pos"]
		match str(f["kind"]):
			"slash":
				var d: Vector2 = f.get("dir", Vector2.RIGHT)
				var base_a := d.angle() - 1.2
				for i in 3:
					var a0 := base_a + i * 0.25 + k * 1.4
					draw_arc(p, 20.0 + i * 5.0, a0, a0 + 1.3, 10, Color(c, 1.0 - k), 4.0 - i)
				draw_circle(p, 14.0 * (1.0 - k), Color(1, 1, 1, 0.5 * (1.0 - k)))
			"charge":
				draw_arc(p, 38.0 * (1.0 - k) + 6.0, 0.0, TAU, 24, Color(c, k), 3.0)
				for i in 6:
					var a := i * TAU / 6.0 + k * 2.0
					draw_circle(p + Vector2(cos(a), sin(a)) * 30.0 * (1.0 - k), 2.5, Color(c, k))
			"projectile":
				var to: Vector2 = f["to"]
				var el := str(f.get("el", ""))
				for i in 4:
					var pp := p.lerp(to, maxf(0.0, k - 0.07 * i))
					draw_circle(pp, 8.0 - i * 1.8, Color(c, 0.85 - 0.2 * i))
				var cur := p.lerp(to, k)
				match el:
					"fire":
						draw_circle(cur, 9.0, Color(1.0, 0.55, 0.15))
						draw_circle(cur, 5.0, Color(1.0, 0.95, 0.5))
					"water":
						var dir := (to - p).normalized()
						draw_colored_polygon(PackedVector2Array([cur + dir * 12.0, cur + dir.orthogonal() * 6.0, cur - dir * 6.0, cur - dir.orthogonal() * 6.0]), Color(0.6, 0.85, 1.0))
					"grass":
						var r := time * 12.0
						draw_colored_polygon(PackedVector2Array([cur + Vector2(cos(r), sin(r)) * 10.0, cur + Vector2(cos(r + 1.57), sin(r + 1.57)) * 4.0,
							cur + Vector2(cos(r + 3.14), sin(r + 3.14)) * 10.0, cur + Vector2(cos(r + 4.71), sin(r + 4.71)) * 4.0]), Color(0.5, 0.95, 0.4))
					"wind":
						var ang := (to - p).angle()
						draw_arc(cur, 11.0, ang - 1.4, ang + 1.4, 12, Color(0.95, 1.0, 1.0), 4.0)
					_:
						draw_circle(cur, 8.0, Color(1, 1, 1))
			"burst":
				draw_circle(p, 22.0 * (1.0 - k), Color(1, 1, 1, 0.6 * (1.0 - k)))
				draw_arc(p, 10.0 + 42.0 * k, 0.0, TAU, 32, Color(c, 1.0 - k), 4.0)
				for i in 8:
					var a := i * TAU / 8.0 + 0.3
					draw_circle(p + Vector2(cos(a), sin(a)) * (8.0 + 36.0 * k), 4.0 * (1.0 - k) + 1.0, Color(c, 1.0 - k))
			"heal":
				for i in 6:
					var a := i * TAU / 6.0
					var pp := p + Vector2(cos(a) * 22.0, sin(a) * 8.0 - 44.0 * k)
					draw_line(pp + Vector2(-4, 0), pp + Vector2(4, 0), Color(c, 1.0 - k), 2.5)
					draw_line(pp + Vector2(0, -4), pp + Vector2(0, 4), Color(c, 1.0 - k), 2.5)
				draw_arc(p, 30.0, 0.0, TAU, 32, Color(c, 0.6 * (1.0 - k)), 3.0)
			"buff", "debuff":
				var up := str(f["kind"]) == "buff"
				for i in 3:
					var x := -18.0 + 18.0 * i
					var y := (-10.0 - 34.0 * k) if up else (-44.0 + 34.0 * k)
					_draw_text("▲" if up else "▼", p + Vector2(x, y), 20, Color(c, 1.0 - k))
			"summon":
				var r := 38.0 * minf(1.0, k * 2.5)
				var ring := _ellipse(p + Vector2(0, 20), r, r * 0.4, true)
				draw_polyline(ring, Color(c, 1.0 - k * 0.7), 3.0)
				var star := PackedVector2Array()
				for i in 7:
					var a := (i * 2) * TAU / 6.0 + time * 2.0
					star.append(p + Vector2(0, 20) + Vector2(cos(a) * r, sin(a) * r * 0.4))
				draw_polyline(star, Color(c, 0.8 * (1.0 - k)), 2.0)
				var w := 26.0 * (1.0 - k)
				draw_rect(Rect2(p.x - w * 0.5, p.y - 70.0, w, 90.0), Color(c, 0.45 * (1.0 - k)))
				for i in 6:
					draw_circle(p + Vector2(-20.0 + 8.0 * i, 10.0 - 70.0 * fmod(k + i * 0.17, 1.0)), 2.5, Color(1, 1, 1, 1.0 - k))
			"rise":
				for i in 10:
					var rx := (i - 5) * 6.0 + sin(i * 2.3) * 5.0
					var ry := -10.0 - 70.0 * k * (0.5 + 0.08 * (i % 5))
					draw_circle(p + Vector2(rx, ry), 3.0 * (1.0 - k) + 0.8, Color(c, 1.0 - k))
			"vanish":
				for i in 12:
					var x := (i - 6) * 5.0 + sin(i * 1.7) * 4.0
					var y := -60.0 * k * (0.6 + 0.1 * (i % 4)) - 6.0
					draw_circle(p + Vector2(x, y), 3.5 * (1.0 - k) + 0.5, Color(c, 1.0 - k))
			"capture":
				draw_arc(p, 50.0 * (1.0 - k) + 8.0, 0.0, TAU, 32, Color(c, 1.0 - k * 0.5), 3.0)
				for i in 6:
					var a := i * TAU / 6.0 + k * 5.0
					draw_circle(p + Vector2(cos(a), sin(a)) * 40.0 * (1.0 - k), 3.0, Color(1, 1, 1, 1.0 - k))
			"thread":
				var to2: Vector2 = f["to"]
				var pts := PackedVector2Array()
				var n := 16
				for i in n + 1:
					var q := float(i) / n
					if q > k * 1.6:
						break
					var nrm := (to2 - p).normalized().orthogonal()
					pts.append(p.lerp(to2, q) + nrm * sin(q * 12.0 + time * 10.0) * 5.0)
				if pts.size() >= 2:
					draw_polyline(pts, Color(c, 1.0 - k * 0.6), 3.0)


func _ellipse(c: Vector2, rx: float, ry: float, closed: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 24
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	if closed:
		pts.append(pts[0])
	return pts


## 이동 미리보기: 선택한 유닛이 그 칸에 섰을 때의 모습
func _draw_preview_ghost() -> void:
	if active == null or phase != "player" or not grid.in_bounds(preview_cell):
		return
	var p := grid.to_pixel(preview_cell)
	var tex := GameData.battle_sprite_for(active.spirit)
	var rect := Rect2(p + Vector2(-30, -36), Vector2(60, 60))
	if tex is AnimatedTexture:
		tex = GameData.summoner_map_frame(tex, posmod(floori(_summoner_walk_phase(active)), tex.frames))
	elif GameData.has_spirit_preview(active.spirit):
		tex = GameData.spirit_preview_walk_frame(active.spirit, floori(_map_walk_phase(active)))
		if active.walk_left:
			rect.size.x *= -1.0
	if tex != null:
		draw_texture_rect(tex, rect, false, Color(1, 1, 1, 0.45))
	else:
		var col := GameData.element_color(active.spirit.element())
		col.a = 0.45
		draw_circle(p, 28.0, col)
	draw_arc(p, 30.0, 0.0, TAU, 40, Color(1, 1, 1, 0.7), 2.0)
	_draw_text("여기로?", p + Vector2(0, 6), 15, Color(1, 1, 1, 0.9))
	draw_line(active.draw_pos, p, Color(1, 1, 1, 0.35), 2.0)


## 선택한 유닛 기준: 공격 가능한 적(빨간 조준 ⚔), 이동하면 가능한 적(주황 링), 속성 유불리
func _draw_target_marks() -> void:
	if active == null or active.team != 0 or not phase in ["player", "choose"]:
		return
	var pulse := 0.5 + 0.5 * sin(time * 6.0)
	for o in units:
		var e: BattleUnit = o
		if e.team == 0 or not e.is_active():
			continue
		var p := e.draw_pos
		if hit_now.has(e.cell):
			var red := Color(1.0, 0.25, 0.25, 0.6 + 0.4 * pulse)
			draw_arc(p, 40.0, 0.0, TAU, 40, red, 3.0)
			for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(p + dir * 34.0, p + dir * 46.0, red, 3.0)
			_draw_text("⚔", p + Vector2(0, -44), 20, Color(1.0, 0.4, 0.4))
		elif reach_targets.has(e.cell):
			draw_arc(p, 39.0, 0.0, TAU, 40, Color(1.0, 0.65, 0.2, 0.75), 2.0)
		var mult := GameData.element_multiplier(active.spirit.element(), e.spirit.element())
		if mult > 1.0:
			_draw_text("유리", p + Vector2(30, -26), 14, Color(0.5, 1.0, 0.55))
		elif mult < 1.0:
			_draw_text("불리", p + Vector2(30, -26), 14, Color(0.75, 0.7, 0.75))


## 상태이상 배지 (유닛 왼쪽 위)
func _draw_status_mark(u: BattleUnit, p: Vector2) -> void:
	if u.status == "":
		return
	var col: Color = BattleUnit.STATUS_COLORS[u.status]
	var bp := p + Vector2(0, -52)
	draw_circle(bp, 13.0, Color(0, 0, 0, 0.6))
	draw_arc(bp, 13.0, 0.0, TAU, 20, col, 2.0)
	_draw_text(str(BattleUnit.STATUS_NAMES[u.status]).left(1), bp + Vector2(0, 6), 16, col)


func _draw_buff_marks(u: BattleUnit, p: Vector2) -> void:
	var up := false
	var down := false
	for b in u.buffs:
		if float(b.get("mult", 1.0)) > 1.0 or int(b.get("add", 0)) > 0:
			up = true
		else:
			down = true
	if up:
		_draw_text("▲", p + Vector2(-26, -20), 16, Color(0.5, 1.0, 0.6))
	if down:
		_draw_text("▼", p + Vector2(-26, -2), 16, COLOR_OWNED_RING)


## pos.y는 글자 아랫선(baseline) 기준, x는 가운데 정렬
func _draw_text(text: String, pos: Vector2, size: int, color: Color) -> void:
	var width := 160.0
	var at := Vector2(pos.x - width * 0.5, pos.y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 4, Color(0, 0, 0, color.a * 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _preview_text(t: BattleUnit) -> String:
	return _preview_for(active, pending, t)


## u가 action으로 t를 노릴 때 보여줄 예상 결과 (피해 / 회복 / 성공률)
func _preview_for(u: BattleUnit, action: Dictionary, t: BattleUnit) -> String:
	match str(action.get("type", "")):
		"dispel":
			return "%d%%" % int(round(_dispel_chance(u, t) * 100.0))
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			return "-%d" % _damage(u, u.cell, t, int(sk["power"]), str(sk["element"]), false)
		"attack":
			return "-%d" % _damage(u, u.cell, t, _attack_power(u), u.spirit.element(), false)
		"recall":
			return "귀환"
		"item":
			return _item_preview(u, str(action["item_id"]), t)
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			match str(ssk["type"]):
				"attack":
					return "-%d" % _damage(u, u.cell, t, _ssk_power(u, ssk), str(ssk["element"]), false)
				"cure":
					return "정화" if t.status != "" else "-"
				"heal":
					return "+%d" % mini(BattleLogic.heal_amount(u.spirit, t.spirit, ssk), t.spirit.max_hp() - t.spirit.hp)
				"buff":
					return "▲"
				"debuff":
					return "▼"
	return ""


func _effect(text: String, pos: Vector2, color: Color) -> void:
	effects.append({"text": text, "pos": pos, "color": color, "t": 0.0})


# ================================================================ UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.theme = GameData.theme
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui_root)

	# ---- 위쪽 HUD: 라운드 알약 / 도움말 / 배속
	var turn_pill := PanelContainer.new()
	turn_pill.position = Vector2(14, 14)
	turn_pill.custom_minimum_size = Vector2(0, 56)
	turn_pill.add_theme_stylebox_override("panel", _pill_style(Color(0.07, 0.08, 0.12, 0.82), UIKit.GOLD.darkened(0.25), 28))
	turn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(turn_pill)
	turn_label = Label.new()
	turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", 21)
	turn_pill.add_child(turn_label)

	# 오른쪽 위: [턴 종료 · 후퇴 · ? · 배속] 아래에 [유닛정보] 버튼, 그 아래에 유닛정보 창
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.offset_top = 14
	col.offset_right = -14
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(col)
	hud_col = col
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(right)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_END
	row2.add_theme_constant_override("separation", 8)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row2)
	map_toggle = _hud_button("전체지도", _toggle_minimap)
	map_toggle.custom_minimum_size = Vector2(0, 48)
	row2.add_child(map_toggle)
	info_toggle = _hud_button("유닛정보", _toggle_info_panel)
	info_toggle.custom_minimum_size = Vector2(0, 48)
	row2.add_child(info_toggle)
	minimap = MiniMap.new()
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(minimap)
	info_panel = PanelContainer.new()
	var ist := StyleBoxFlat.new()
	ist.bg_color = Color(0.055, 0.063, 0.094, 0.94)
	ist.border_color = UIKit.GOLD.darkened(0.15)
	ist.set_border_width_all(2)
	ist.set_corner_radius_all(14)
	ist.content_margin_left = 12
	ist.content_margin_right = 12
	ist.content_margin_top = 10
	ist.content_margin_bottom = 10
	ist.shadow_color = Color(0, 0, 0, 0.5)
	ist.shadow_size = 8
	info_panel.add_theme_stylebox_override("panel", ist)
	info_panel.custom_minimum_size = Vector2(430, 0)
	info_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(info_panel)
	tut_skip_btn = _hud_button("튜토리얼 건너뛰기", _skip_script)
	tut_skip_btn.custom_minimum_size = Vector2(0, 56)
	tut_skip_btn.visible = false
	right.add_child(tut_skip_btn)
	# 턴 종료: 맵 오른쪽 아래 (아래 패널 바로 위) — 위치는 _rebuild_ui에서 맞춤
	end_button = _hud_button("턴 종료", _confirm_end_phase)
	end_button.custom_minimum_size = Vector2(170, 64)
	end_button.add_theme_font_size_override("font_size", 24)
	ui_root.add_child(end_button)
	retreat_button = _hud_button("후퇴", _confirm_retreat)
	retreat_button.custom_minimum_size = Vector2(0, 56)
	right.add_child(retreat_button)
	var help := _hud_button("?", _show_help)
	help.custom_minimum_size = Vector2(52, 56)
	right.add_child(help)
	speed_button = _hud_button("", _toggle_speed)
	speed_button.custom_minimum_size = Vector2(108, 56)
	right.add_child(speed_button)
	_update_speed_button()

	# ---- 아래쪽 명령 패널 (맵 바로 아래부터 화면 끝까지)
	var panel := PanelContainer.new()
	bottom_panel = panel
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_top = map_bottom + 6.0
	panel.offset_bottom = 12.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.12, 0.95)
	style.border_width_top = 3
	style.border_color = UIKit.GOLD.darkened(0.3)
	style.corner_radius_top_left = 20
	style.corner_radius_top_right = 20
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 10
	panel.add_theme_stylebox_override("panel", style)
	ui_root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	margin.add_child(vb)

	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 12)
	vb.add_child(card)
	unit_card = card
	unit_icon = TextureRect.new()
	unit_icon.custom_minimum_size = Vector2(72, 72)
	unit_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	unit_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	unit_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_child(unit_icon)
	info_label = UIKit.label("", 22)
	card.add_child(info_label)
	status_holder = VBoxContainer.new()
	status_holder.add_theme_constant_override("separation", 4)
	info_panel.add_child(status_holder)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	vb.add_child(hrow)
	hint_label = UIKit.label("", 22, UIKit.GOLD)
	hrow.add_child(hint_label)
	cancel_button = UIKit.button("취소", _on_cancel_button, false, 56)
	cancel_button.custom_minimum_size = Vector2(120, 56)
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	cancel_button.visible = false
	hrow.add_child(cancel_button)
	detail_label = UIKit.label("", 20, Color(0.85, 0.88, 0.95))
	detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(detail_label)
	summon_box = VBoxContainer.new()
	summon_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summon_box.add_theme_constant_override("separation", 8)
	summon_box.visible = false
	vb.add_child(summon_box)
	summon_list = SpiritList.new()
	summon_list.picked.connect(_pick_summon)
	summon_box.add_child(summon_list)
	var detail := PanelContainer.new()
	var dst := StyleBoxFlat.new()
	dst.bg_color = Color(0.11, 0.12, 0.18)
	dst.border_color = UIKit.GOLD.darkened(0.35)
	dst.set_border_width_all(2)
	dst.set_corner_radius_all(10)
	dst.content_margin_left = 10
	dst.content_margin_right = 10
	dst.content_margin_top = 8
	dst.content_margin_bottom = 8
	detail.add_theme_stylebox_override("panel", dst)
	summon_box.add_child(detail)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	detail.add_child(dvb)
	summon_info = UIKit.label("", 19)
	dvb.add_child(summon_info)
	summon_equip = EquipEditor.new()
	summon_equip.compact = true
	summon_equip.changed.connect(_mark_ui)
	dvb.add_child(summon_equip)
	summon_buttons = HBoxContainer.new()
	summon_buttons.add_theme_constant_override("separation", 10)
	summon_box.add_child(summon_buttons)
	log_label = UIKit.label("", 19, UIKit.MUTED)
	log_label.clip_text = true
	log_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(log_label)

	# 명령 메뉴: 유닛 옆에 뜨는 세로 목록
	cmd_panel = PanelContainer.new()
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color(0.06, 0.07, 0.11, 0.93)
	cst.border_color = UIKit.GOLD.darkened(0.15)
	cst.set_border_width_all(2)
	cst.set_corner_radius_all(12)
	cst.content_margin_left = 6
	cst.content_margin_right = 6
	cst.content_margin_top = 6
	cst.content_margin_bottom = 6
	cst.shadow_color = Color(0, 0, 0, 0.5)
	cst.shadow_size = 8
	cmd_panel.add_theme_stylebox_override("panel", cst)
	cmd_panel.visible = false
	ui_root.add_child(cmd_panel)
	cmd_box = VBoxContainer.new()
	cmd_box.add_theme_constant_override("separation", 2)
	cmd_panel.add_child(cmd_box)

	_build_tutorial_bubble()


func _pill_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(radius)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 4
	return st


## HUD용 둥근 버튼 (어두운 바탕 + 금테, 누르면 밝아짐)
func _hud_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", UIKit.GOLD)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.75))
	b.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.05))
	var normal := _pill_style(Color(0.07, 0.08, 0.12, 0.85), UIKit.GOLD.darkened(0.25), 28)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = UIKit.GOLD
	hover.bg_color = Color(0.13, 0.13, 0.18, 0.92)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = UIKit.GOLD
	pressed.border_color = Color(1, 0.95, 0.75)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


## 배속 표시: ▶ ×1 / ▶▶ ×2 / ▶▶▶ ×3 (빠를수록 밝은 금색)
func _update_speed_button() -> void:
	if speed_button == null:
		return
	speed_button.text = "%s×%d" % ["▶".repeat(battle_speed), battle_speed]
	var col := UIKit.GOLD if battle_speed == 1 else Color(1.0, 0.95, 0.6)
	speed_button.add_theme_color_override("font_color", col)
	var st := speed_button.get_theme_stylebox("normal") as StyleBoxFlat
	if st != null:
		st.border_color = UIKit.GOLD.darkened(0.25) if battle_speed == 1 else Color(1.0, 0.8, 0.3)
		st.bg_color = Color(0.07, 0.08, 0.12, 0.85) if battle_speed == 1 else Color(0.22, 0.16, 0.06, 0.9)


## 도움말: 상성·지형·조작 요약 (예전 상단 범례를 옮김)
func _show_help() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.7)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(overlay)
	var vb := UIKit.screen(overlay, 120, 120, false)
	vb.add_child(UIKit.label("전투 도움말", 36, UIKit.GOLD, true))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.add_theme_font_size_override("normal_font_size", 22)
	rt.text = "[b]상성[/b]  %s\n[color=#9aa3b5]▶ 방향으로 공격하면 ×1.5, 반대는 ×0.75[/color]\n아군을 고르면 적 칸 테두리 색: [color=#4db8ff]파랑 = 유리[/color] · [color=#59e666]초록 = 보통[/color] · [color=#ff5250]빨강 = 불리[/color]\n사거리는 공격 탭에서 기술을 고르면 노란 테두리로 보임\n\n[b]지형[/b] (속성 지형)\n숲=풀 · 물가=물 · 용암=불 · 모래밭=바람\n자기 속성 정령: 이동↑ 공격 ×1.2 받는 피해 ×0.8\n다른 속성 정령: 이동↓ 공격 ×0.8 받는 피해 ×1.2\n마법진: 라운드마다 HP·MP 회복, 우리 편이 차지하면 소환 가능\n바위: 지나갈 수 없음\n\n[b]조작[/b]\n아군을 누름 → 파란 칸(이동) → 적을 눌러 행동\n적을 누르면 주황 = 이동 범위, 빨강 = 공격 범위\n공격받으면 반격 또는 방어로 대응 — 반격: 살아남고 상대가 바로 옆이면 되받아침 / 방어: 받는 피해 절반 + 회피↑ (정령사 공격 마법은 그대로)\n힘은 피해를, 민첩은 행동 순서·명중·방어 시 회피를 높임\n방어는 최대 HP를 높이고 피해를 줄임. 지능은 최대 MP와 라운드 MP 회복을 높임\n명중에는 두 유닛의 민첩 차이, 상성과 지형 등급이 반영됨\n소환한 정령은 매 라운드 유지 MP가 들고, MP가 모자라면 폭주해 야생이 됨\n상태이상: 독(매 라운드 피해)·잠(회복되면 깸)·혼란(제멋대로)·지체(이동 1)·석화(행동 불가)" % GameData.element_chart_bbcode()
	vb.add_child(rt)
	vb.add_child(UIKit.label("적이 공격해 올 때 대응", 24, UIKit.GOLD))
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 8)
	vb.add_child(rrow)
	for pair in [["counter", "자동 반격"], ["defend", "자동 방어"], ["ask", "매번 묻기"]]:
		var key := str(pair[0])
		var b := UIKit.button(("● " if response_mode() == key else "") + str(pair[1]), _set_response_mode.bind(key, overlay), response_mode() == key, 64)
		rrow.add_child(b)
	var anim_on := bool(GameState.flags.get("battle_anim", true))
	vb.add_child(UIKit.button("전투 연출 창: %s (눌러서 %s)" % ["켬" if anim_on else "끔", "끄기" if anim_on else "켜기"], _toggle_battle_anim.bind(overlay), false, 64))
	vb.add_child(UIKit.spacer())
	vb.add_child(UIKit.button("닫기", overlay.queue_free))


# ---------------------------------------------------------------- 튜토리얼 (전투 중 안내)
## data/chapter1.json "tutorials": {"<스테이지 id>" 또는 "*": [{"id", "on", "s", "t", "focus"}]}
##  - on: 이 이벤트가 일어나면 표시 (start, select, select_summoner, moved, choose, weak, captured,
##        counter, enemy_phase, round2, revealed, summon)
##  - focus: 가리킬 칸 (allies, summoner, enemies, enemy_summoner, weak, circle, guardian, advantage, disadvantage) — 금빛 테두리 + 화살표
##  - 한 번 본 안내는 GameState.flags["tut_<id>"]에 기록해 다시 나오지 않는다.

func _build_tutorial_bubble() -> void:
	tut_bubble = PanelContainer.new()
	tut_bubble.anchor_left = 0.0
	tut_bubble.anchor_right = 1.0
	tut_bubble.offset_left = 16
	tut_bubble.offset_right = -16
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.95, 0.86, 0.97)
	st.border_color = Color(0.55, 0.4, 0.2)
	st.set_border_width_all(3)
	st.set_corner_radius_all(16)
	st.content_margin_left = 12
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	st.shadow_color = Color(0, 0, 0, 0.4)
	st.shadow_size = 8
	tut_bubble.add_theme_stylebox_override("panel", st)
	tut_bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	tut_bubble.gui_input.connect(_on_tut_input)
	tut_bubble.visible = false
	ui_root.add_child(tut_bubble)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_bubble.add_child(row)
	tut_icon = TextureRect.new()
	tut_icon.custom_minimum_size = Vector2(112, 112)
	tut_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tut_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tut_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tut_icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	tut_label = UIKit.label("", 26, Color(0.2, 0.15, 0.12))
	tut_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tut_label)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	tut_tap_label = UIKit.label("눌러서 닫기 ▶", 19, Color(0.5, 0.4, 0.3))
	tut_tap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tut_tap_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tut_tap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(tut_tap_label)


func _tutorial_steps() -> Array:
	return GameData.tutorials_for(str(stage["id"]) if not stage.is_empty() else "")


## 이벤트가 일어났을 때 아직 안 본 안내가 있으면 띄운다.
func _tutorial(event: String) -> void:
	if _script_active():
		return  # 고정 튜토리얼 진행 중에는 일반 안내를 띄우지 않는다 (나중 스테이지에서 나옴)
	for o in _tutorial_steps():
		var step: Dictionary = o
		if str(step.get("on", "")) != event:
			continue
		var key := "tut_" + str(step.get("id", ""))
		if bool(GameState.flags.get(key, false)):
			continue
		GameState.flags[key] = true
		tut_queue.append(step)
		break
	if not tut_bubble.visible:
		_show_next_tutorial()


func _show_next_tutorial() -> void:
	tut_focus = []
	if tut_queue.is_empty() or phase == "over":
		tut_bubble.visible = false
		return
	var step: Dictionary = tut_queue.pop_front()
	var raw := str(step.get("s", "촌장"))
	tut_icon.texture = GameData.portrait_by_key(GameState.speaker_portrait_key(raw))
	tut_icon.visible = tut_icon.texture != null
	var who := GameState.fill_text(raw)
	tut_label.text = ("%s: " % who if who != "" else "") + GameState.fill_text(str(step.get("t", "")))
	tut_focus = step["_cells"] if step.has("_cells") else _tutorial_focus_cells(str(step.get("focus", "")))
	# 가리키는 칸이 위쪽이면 말풍선을 아래(패널 바로 위)에, 아니면 위(HUD 아래)에 둔다
	var avg_y := map_bottom
	if not tut_focus.is_empty():
		avg_y = 0.0
		for c in tut_focus:
			avg_y += _to_screen(grid.to_pixel(c)).y
		avg_y /= float(tut_focus.size())
	tut_bubble.anchor_top = 0.0
	tut_bubble.anchor_bottom = 0.0
	# 가로 화면에서는 가운데에 좁게 — 양옆 HUD 버튼·맵을 가리지 않게
	var vw := get_viewport().get_visible_rect().size.x
	var bw := minf(vw - 32.0, 980.0)
	tut_bubble.anchor_left = 0.0
	tut_bubble.anchor_right = 0.0
	tut_bubble.offset_left = (vw - bw) * 0.5
	tut_bubble.offset_right = tut_bubble.offset_left + bw
	# 고정 튜토리얼 진행 중에는 말풍선이 터치를 막지 않는다 (아래 칸·유닛을 그대로 누를 수 있게)
	var guided := _script_active()
	tut_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE if guided else Control.MOUSE_FILTER_STOP
	if guided and _script_step_is("end"):
		tut_tap_label.text = "▶ 오른쪽 아래 '턴 종료'를 눌러 진행"
	elif guided and _script_step_is("wait"):
		tut_tap_label.text = "적 턴 진행 중…"
	else:
		tut_tap_label.text = "▶ 금빛 표시를 눌러 진행" if guided else "눌러서 닫기 ▶"
	if avg_y < (MAP_TOP + map_bottom) * 0.5:
		tut_bubble.offset_top = map_bottom - 196.0
	else:
		tut_bubble.offset_top = MAP_TOP + 4.0
	tut_bubble.offset_bottom = tut_bubble.offset_top + 180.0
	tut_bubble.visible = true
	tut_tap_label.visible = true
	tut_bubble.modulate.a = 0.0
	create_tween().tween_property(tut_bubble, "modulate:a", 1.0, 0.2)


func _on_tut_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		tut_bubble.accept_event()
		if script_i >= 0 and script_i < script_steps.size():
			if _script_step_is("free"):
				script_i = script_steps.size()   # 고정 튜토리얼 끝
				tut_focus = []
				_show_next_tutorial()
				_mark_ui()
			return  # 진행 중인 단계는 지시대로 해야 넘어간다
		_show_next_tutorial()
		_mark_ui()


## 고정 튜토리얼을 건너뛰고 자유 전투로
func _skip_script() -> void:
	if script_i < 0 or script_i >= script_steps.size():
		return
	script_i = script_steps.size()
	script_sub = ""
	tut_queue.clear()
	tut_focus = []
	_show_next_tutorial()
	_mark_ui()
	queue_redraw()


func _tutorial_focus_cells(spec: String) -> Array:
	var cells: Array = []
	match spec:
		"circle":
			for c in grid.terrain:
				if str(grid.terrain[c]) == "circle":
					cells.append(c)
			return cells
	for o in units:
		var u: BattleUnit = o
		if not u.is_active():
			continue
		var ok := false
		match spec:
			"allies":
				ok = u.team == 0
			"summoner":
				ok = u.team == 0 and u.is_summoner
			"enemies":
				ok = u.team == 1
			"weak":
				ok = u.team == 1 and not u.is_summoner and u.spirit.hp * 2 < u.spirit.max_hp()
			"guardian":
				ok = u.is_guardian
			"enemy_summoner":
				ok = u.team == 1 and u.is_summoner
			"advantage", "disadvantage":
				# 고른 아군(없으면 고향 속성) 기준 상성 유리/불리한 적
				var el := active.spirit.element() if active != null else GameState.home_element()
				var mult := GameData.element_multiplier(el, u.spirit.element())
				ok = u.team == 1 and (mult > 1.0 if spec == "advantage" else mult < 1.0)
		if ok:
			cells.append(u.cell)
	return cells


## 튜토리얼이 가리키는 칸: 금빛 테두리 + 위아래로 움직이는 화살표
func _draw_tutorial_focus() -> void:
	if tut_focus.is_empty() or not tut_bubble.visible:
		return
	var bob := sin(time * 5.0) * 5.0
	var a := 0.6 + 0.4 * sin(time * 6.0)
	for o in tut_focus:
		var c: Vector2i = o
		var center := grid.to_pixel(c)
		var pts := grid.corners(center, HEX_SIZE - 2.0)
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 0.85, 0.3, a), 4.0)
		var tip := center + Vector2(0, -HEX_SIZE - 6.0 + bob)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -16), tip + Vector2(12, -16)]), Color(1.0, 0.85, 0.3))
		draw_polyline(PackedVector2Array([tip, tip + Vector2(-12, -16), tip + Vector2(12, -16), tip]), Color(0.35, 0.22, 0.05), 2.0)


# ---------------------------------------------------------------- 고정 튜토리얼 스크립트 (1-1)
## stages[].script: [{"do", "t", "s"?, "unit"?, "cell"?, "target"?, "until"?}]
##  do = select(unit 누르기) / move(unit을 cell로) / attack(target에 공격 탭 공격) / dispel(target 디스펠)
##       / wait(until 이벤트, 예: "round2") / summon(한 마리 소환) / free(설명만, 눌러서 닫으면 자유 전투)
##  unit = "vanguard" | "summoner", target = 스테이지 enemies 번호
##  진행 중에는 지시한 입력만 받는다. 디스펠은 반드시 성공, 대상은 HP 1 아래로 떨어지지 않는다.

func _script_step() -> Dictionary:
	if script_i < 0 or script_i >= script_steps.size():
		return {}
	return script_steps[script_i]


func _script_step_is(kind: String) -> bool:
	return str(_script_step().get("do", "")) == kind


## 입력을 제한하는 단계인가 (free·끝이면 false)
func _script_active() -> bool:
	var step := _script_step()
	return not step.is_empty() and str(step.get("do", "")) != "free"


func _script_unit(step: Dictionary) -> BattleUnit:
	match str(step.get("unit", "")):
		"summoner":
			return summoner_unit
		"vanguard":
			return vanguard_unit
	return null


func _script_target() -> BattleUnit:
	var i := int(_script_step().get("target", -1))
	if i >= 0 and i < stage_enemy_units.size():
		return stage_enemy_units[i]
	return null


func _script_cell(step: Dictionary) -> Vector2i:
	var c = step.get("cell", null)
	if typeof(c) == TYPE_ARRAY:
		return Vector2i(int(c[0]), int(c[1]))
	return Vector2i(-1, -1)


## 아직 남은 디스펠 단계의 대상이면 쓰러지지 않게 보호
func _script_protects(t: BattleUnit) -> bool:
	if script_i < 0:
		return false
	for i in range(script_i, script_steps.size()):
		var step: Dictionary = script_steps[i]
		if str(step.get("do", "")) == "dispel":
			var idx := int(step.get("target", -1))
			if idx >= 0 and idx < stage_enemy_units.size() and stage_enemy_units[idx] == t:
				return true
	return false


func _show_script_step() -> void:
	var step := _script_step()
	if step.is_empty():
		tut_bubble.visible = false
		tut_focus = []
		return
	var focus: Array = []
	match str(step.get("do", "")):
		"select":
			var u := _script_unit(step)
			if u != null:
				focus.append(u.cell)
		"move":
			focus.append(_script_cell(step))
		"attack", "dispel":
			var t := _script_target()
			if t != null and t.is_active():
				focus.append(t.cell)
		"summon":
			match script_sub:
				"sheet":
					pass  # 소환 창 안 — 맵 표시 없음
				"place":
					for c in place_cells:
						focus.append(c)
				_:
					focus.append(summoner_unit.cell)
	var shown := step.duplicate()
	if _script_step_is("summon") and script_sub != "" and step.has("t_" + script_sub):
		shown["t"] = step["t_" + script_sub]
	shown["_cells"] = focus
	tut_queue.clear()
	tut_queue.append(shown)
	_show_next_tutorial()
	_mark_ui()


func _script_advance() -> void:
	script_i += 1
	script_sub = ""
	if _script_step_is("summon"):
		menu_open = true  # 소환 단계: 정령사 메뉴를 바로 연다 (이동하지 않음)
	_show_script_step()


## 전투 쪽 이벤트가 지금 단계의 지시와 맞으면 다음 단계로
func _script_event(event: String, data: Dictionary = {}) -> void:
	if not _script_active():
		return
	var step := _script_step()
	var done := false
	match str(step.get("do", "")):
		"select":
			done = event == "select" and active == _script_unit(step)
		"move":
			done = event == "moved" and active != null and active.cell == _script_cell(step)
		"attack":
			done = event == "acted" and str(data.get("type", "")) in ["attack", "skill", "sskill"] and data.get("target") == _script_target()
		"dispel":
			done = event == "acted" and str(data.get("type", "")) == "dispel"
		"end":
			done = event == "end_turn"
		"wait":
			done = event == str(step.get("until", ""))
		"summon":
			done = event == "summoned"
	if done:
		_script_advance.call_deferred()


## 진행 중에는 지시한 칸·대상만 누를 수 있다
func _script_tap(c: Vector2i, u: BattleUnit) -> void:
	var step := _script_step()
	match str(step.get("do", "")):
		"select":
			if phase in ["select", "player"] and u != null and u == _script_unit(step) and not has_moved:
				_select_unit(u)
				# 다음 단계가 이동이면 표시한 칸은 속성·지형과 상관없이 갈 수 있게 (물 정령은 평지 이동 비용 2라 못 가던 문제)
				if script_i + 1 < script_steps.size():
					var nxt: Dictionary = script_steps[script_i + 1]
					if str(nxt.get("do", "")) == "move" and _script_unit(nxt) == u:
						var mc := _script_cell(nxt)
						if grid.in_bounds(mc) and _unit_at(mc) == null:
							reachable[mc] = 1
							_mark_ui()
		"move":
			if phase == "player" and active == _script_unit(step) and c == _script_cell(step) and reachable.has(c):
				_move_player(c)
		"attack", "dispel":
			var t := _script_target()
			if t == null or u != t:
				return
			if phase == "targeting" and targets.has(c):
				var pre := pending
				pending = {}
				targets = {}
				_open_target_menu(t, pre)   # 튜토리얼도 공격 선택 창(확인)을 거친다
			elif phase in ["player", "choose"]:
				_open_target_menu(t)
		"summon":
			if phase == "placing" and place_cells.has(c):
				_execute_summon(pending["spirit"], c)


## 지금 단계에서 이 메뉴 버튼을 눌러도 되는가 (kind는 _add_action에 넘긴 종류)
func _script_allows(kind: String) -> bool:
	if not _script_active():
		return true
	var allowed: Array = []
	match str(_script_step().get("do", "")):
		"attack":
			allowed = ["attacks", "tab_attack", "opt_attack", "back", "cancel"]
		"dispel":
			allowed = ["attacks", "tab_dispel", "opt_dispel", "back", "cancel"]
		"summon":
			allowed = ["summon", "summon_pick", "summon_done", "back", "cancel"]
	return kind in allowed


func _mark_ui() -> void:
	_ui_dirty = true


func _rebuild_ui() -> void:
	for c in cmd_box.get_children():
		cmd_box.remove_child(c)
		c.queue_free()
	detail_label.text = ""
	summon_box.visible = false
	bottom_panel.offset_top = map_bottom + 6.0
	detail_label.visible = true
	unit_card.visible = true
	log_label.visible = true

	if phase == "over":
		turn_label.text = "전투 종료"
		turn_label.add_theme_color_override("font_color", Color.WHITE)
	elif phase == "enemy":
		turn_label.text = "R%d  적 턴" % round_num
		turn_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	else:
		turn_label.text = "R%d 아군 턴 · 행동 %d" % [round_num, _ready_allies().size()]
		turn_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	end_button.visible = _can_end_phase() and (not _script_active() or _script_step_is("end"))
	var all_done := phase == "select" and _ready_allies().is_empty()
	end_button.add_theme_color_override("font_color", UIKit.GOLD if all_done else Color.WHITE)
	end_button.text = "턴 종료 ◀" if all_done else "턴 종료"
	tut_skip_btn.visible = _script_active()
	# 턴 종료: 맵 오른쪽 아래 (아래 패널 바로 위)
	var ebs := Vector2(maxf(end_button.size.x, end_button.custom_minimum_size.x), maxf(end_button.size.y, end_button.custom_minimum_size.y))
	end_button.position = Vector2(get_viewport().get_visible_rect().size.x - ebs.x - 16.0, map_bottom - ebs.y - 14.0)
	retreat_button.disabled = not _can_retreat()

	var shown: BattleUnit = inspected if inspected != null else (null if grid.in_bounds(inspected_cell) else active)
	if shown == null and phase == "enemy":
		shown = active
	UIKit.clear(status_holder)
	var panel_on := _info_panel_on()
	info_toggle.text = "유닛정보 ▾" if panel_on else "유닛정보 ▸"
	map_toggle.text = "전체지도 ▾" if _minimap_on() else "전체지도 ▸"
	minimap.visible = _minimap_on() and phase != "over"
	map_toggle.visible = grid != null and (cols > 8 or rows > 12)   # 작은 맵(튜토리얼)은 한 화면에 다 보임
	unit_card.visible = false   # 유닛 상태는 오른쪽 위 유닛정보 창에서
	if (not range_preview.is_empty() and range_preview.get("unit") != shown) or (not item_preview.is_empty() and item_preview.get("unit") != shown):
		_clear_range_preview()
	elif not range_preview.is_empty():
		# 유닛이 움직였으면 지금 자리 기준으로 다시 (예전 자리에 노란 칸이 남지 않게)
		preview_range_cells = _action_range_cells(range_preview["unit"], range_preview["action"])
	elif not item_preview.is_empty():
		_toggle_item_preview_refresh()
	if inspected == null and grid.in_bounds(inspected_cell):
		info_label.text = _terrain_info(inspected_cell)
		unit_icon.texture = tile_tex.get(grid.terrain_at(inspected_cell), null)
		var tid := grid.terrain_at(inspected_cell)
		status_holder.add_child(UIKit.label("%s — 속성별 유불리" % GameData.terrain_name(tid), 18, UIKit.GOLD))
		status_holder.add_child(_terrain_grade_row(tid))
	else:
		info_label.text = _unit_info(shown)
		unit_icon.texture = GameData.sprite_for(shown.spirit) if shown != null else null
		if shown != null:
			status_holder.add_child(_status_card(shown))
	info_panel.visible = panel_on and status_holder.get_child_count() > 0 and phase != "over"
	_fit_hud.call_deferred()
	unit_icon.visible = unit_icon.texture != null

	var anchor: BattleUnit = active
	match phase:
		"select":
			if _ready_allies().is_empty():
				hint_label.text = "모든 아군이 행동했습니다.\n오른쪽 아래 '턴 종료'를 누르면 적 턴으로 넘어갑니다."
			else:
				hint_label.text = "행동할 아군을 고르세요. 초록 점 = 행동 가능, 순서 자유.\n다 끝나면 오른쪽 아래 '턴 종료'를 눌러 적 턴으로."
		"player":
			if has_moved or menu_open or summoning or submenu != "":
				if active.is_summoner:
					_build_summoner_actions()
				else:
					_build_spirit_actions()
			else:
				hint_label.text = "파란 칸을 눌러 이동 (한 번 더 누르면 출발). 이동하지 않고 행동하려면 %s을(를) 한 번 더 누르세요. 빈 곳을 누르면 취소." % active.spirit.display_name()
		"choose":
			anchor = choose_target
			if attack_confirm != null:
				hint_label.text = "쓸 공격을 고르고 명중·피해를 확인한 뒤 '확인'."
				anchor = null
			for o in ([] if attack_confirm != null else _target_options(active, choose_target)):
				var opt: Dictionary = o
				var act: Dictionary = opt["action"]
				_add_action(str(opt["label"]), func(): _choose_option(act), not bool(opt["ok"]), "opt_" + str(act.get("type", "")))
			if attack_confirm == null:
				_add_action("취소", _cancel_choose, false, "cancel")
				hint_label.text = "%s에게 할 행동을 고르세요. (흐린 버튼 = MP 부족 / 사거리 밖)" % choose_target.spirit.display_name()
		"targeting":
			match str(pending.get("type", "")):
				"dispel":
					hint_label.text = "계약할 정령을 누르세요. (숫자 = 성공 확률, 적 정령사의 정령은 더 어려움)"
				"recall":
					hint_label.text = "귀환시킬 정령을 누르세요."
				"item":
					hint_label.text = "%s: 보라색 칸의 대상을 누르세요. — %s" % [GameData.item_name(str(pending["item_id"])), GameData.items[pending["item_id"]].get("desc", "")]
				"sskill":
					var ssk: Dictionary = GameData.summoner_skills[pending["skill_id"]]
					hint_label.text = "%s: 대상을 누르세요. — %s" % [ssk["name"], ssk.get("desc", "")]
				_:
					hint_label.text = "공격할 대상을 누르세요. (숫자 = 예상 피해)"
			detail_label.text = _action_desc(active, pending)
		"placing":
			hint_label.text = "%s을(를) 소환할 칸을 누르세요. (정령사 옆 또는 우리 편이 차지한 파란 마법진)" % (pending["spirit"] as Spirit).display_name()
		"enemy":
			hint_label.text = "적이 움직이고 있다..."
		_:
			hint_label.text = ""

	log_label.text = "\n".join(PackedStringArray(log_lines))
	# 튜토리얼 소환 단계: 화면(메뉴 / 소환 창 / 칸 고르기)에 맞춰 대사를 바꾼다
	if _script_step_is("summon"):
		var sub := "place" if phase == "placing" else ("sheet" if submenu == "summon" else "menu")
		if sub != script_sub:
			script_sub = sub
			_show_script_step()
	cancel_button.visible = phase in ["targeting", "placing"]
	cancel_button.disabled = not _script_allows("cancel")
	cmd_panel.visible = cmd_box.get_child_count() > 0 and anchor != null
	# 튜토리얼에서 메뉴를 쓸 수 없는 단계(고르기·이동·대기)는 메뉴를 숨겨 칸을 가리지 않게
	if _script_active() and str(_script_step().get("do", "")) in ["select", "move", "wait", "end"]:
		cmd_panel.visible = false
	if cmd_panel.visible:
		_place_cmd_menu.call_deferred(anchor)


## 명령 메뉴를 유닛 옆에 붙인다 (원작처럼). 오른쪽/왼쪽 × 가운데/위/아래 중에서
## 이동할 칸·대상·튜토리얼 표시 칸을 가장 적게 가리는 자리를 고른다.
func _place_cmd_menu(anchor: BattleUnit) -> void:
	if anchor == null or not cmd_panel.visible:
		return
	cmd_panel.reset_size()
	var sz := cmd_panel.get_combined_minimum_size()
	var vp := get_viewport_rect().size
	var p := _to_screen(anchor.draw_pos)
	var hs := HEX_SIZE * cam.zoom.x
	var top_lim := MAP_TOP + 4.0
	var bottom_lim := maxf(top_lim, map_bottom - sz.y - 4.0)
	var important := _menu_avoid_cells(anchor)
	var best := Vector2.ZERO
	var best_score := INF
	var sides: Array = [1.0, -1.0] if p.x < vp.x * 0.5 else [-1.0, 1.0]
	for side in sides:
		var x := p.x + hs + 6.0 if side > 0.0 else p.x - hs - 6.0 - sz.x
		x = clampf(x, 8.0, vp.x - sz.x - 8.0)
		for ys in [p.y - sz.y * 0.5, p.y - sz.y + hs * 0.5, p.y - hs * 0.5]:
			var y := clampf(float(ys), top_lim, bottom_lim)
			var rect := Rect2(Vector2(x, y), sz).grow(6.0)
			var score := 0.0
			for o in important:
				var item: Array = o
				if rect.has_point(_to_screen(grid.to_pixel(item[0]))):
					score += float(item[1])
			if score < best_score - 0.01:
				best_score = score
				best = Vector2(x, y)
	cmd_panel.position = best


## 메뉴가 가리면 곤란한 칸: [칸, 중요도]
func _menu_avoid_cells(anchor: BattleUnit) -> Array:
	var result: Array = [[anchor.cell, 10.0]]
	for c in tut_focus:
		result.append([c, 6.0])
	if phase == "player" and not has_moved:
		for c in reachable:
			result.append([c, 1.0])
	for c in targets:
		result.append([c, 3.0])
	for c in place_cells:
		result.append([c, 2.0])
	if phase == "player" and active != null:
		for c in hit_now:
			result.append([c, 3.0])
		for c in reach_targets:
			result.append([c, 1.5])
	return result


func _move_hint() -> String:
	if has_moved:
		return "⚔ 빨간 조준 = 지금 공격 가능. 적을 누르거나 '공격'을 고르세요."
	if grid.in_bounds(preview_cell):
		return "미리보기: 같은 칸을 다시 누르면 이동. 적을 누르면 그 자리로 가서 행동."
	return "파란 칸 = 이동 가능. ⚔ = 지금 공격 가능, 주황 링 = 이동하면 공격 가능."


func _add_common_actions() -> void:
	_add_action("대기", _on_wait, false, "wait")
	if has_moved:
		_add_action("이동 취소", _undo_move, picked_this_move, "undo")
	else:
		_add_action("닫기", _close_menu, false, "close")


## 제자리 행동 메뉴 닫기 → 다시 이동할 칸 고르기
func _close_menu() -> void:
	menu_open = false
	submenu = ""
	_mark_ui()


## 공격 탭: 정령 = 기본 공격 + 스킬(최대 2) / 정령사 = 기본 공격 + 공격 스킬 + 디스펠
func _attack_tab(u: BattleUnit) -> Array:
	var tab: Array = [{"type": "attack"}]
	if u.is_summoner:
		var m: Summoner = u.spirit
		var sid := m.attack_skill_id()
		if sid != "":
			tab.append({"type": "sskill", "skill_id": sid})
		tab.append({"type": "dispel"})
	else:
		for sid in u.spirit.known_skills():
			tab.append({"type": "skill", "skill_id": sid})
	return tab


func _action_name(u: BattleUnit, action: Dictionary) -> String:
	match str(action.get("type", "")):
		"attack":
			return "기본 공격"
		"dispel":
			return "디스펠"
		"skill":
			return str(GameData.skills[action["skill_id"]]["name"])
		"sskill":
			return str(GameData.summoner_skills[action["skill_id"]]["name"])
	return ""


func _action_mp(u: BattleUnit, action: Dictionary) -> int:
	match str(action.get("type", "")):
		"dispel":
			return GameState.summoner.dispel_cost()
		"skill":
			return maxi(0, int(GameData.skills[action["skill_id"]]["mp"]) + u.spirit.extra_bonus("mp_use"))
		"sskill":
			return maxi(0, int(GameData.summoner_skills[action["skill_id"]]["mp"]) + u.spirit.extra_bonus("mp_use"))
	return 0


## 아래 패널에 띄울 행동 설명 한 줄
func _action_desc(u: BattleUnit, action: Dictionary) -> String:
	match str(action.get("type", "")):
		"attack":
			return "· 기본 공격 [%s] 사거리 1 · MP 0 — 맞고 버틴 적은 반격한다" % GameData.element_name(u.spirit.element())
		"dispel":
			return "· 디스펠 MP %d · 사거리 %d — 약해진 정령의 실을 풀고 계약" % [GameState.summoner.dispel_cost(), GameState.summoner.dispel_range()]
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			return "· %s%s [%s] 위력 %d · 사거리 %d~%d · MP %d — %s" % [sk["name"], " ★숨은 기술" if bool(sk.get("hidden", false)) else "",
				GameData.element_name(sk["element"]), int(sk["power"]), int(sk["range_min"]), int(sk["range_max"]), int(sk["mp"]), sk.get("desc", "")]
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			return "· %s 사거리 %d~%d · MP %d — %s" % [ssk["name"], int(ssk.get("range_min", 0)), int(ssk.get("range_max", 0)), int(ssk["mp"]), ssk.get("desc", "")]
	return ""


func _build_attack_tab() -> void:
	var lines := PackedStringArray()
	for o in _attack_tab(active):
		var action: Dictionary = o
		var mp_cost := _action_mp(active, action)
		var reason := _block_reason(active, action, mp_cost)
		var info := _attack_info(active, action)
		info["note"] = reason
		var row := AttackCard.row(info, false, reason != "" or not _script_allows("tab_" + str(action.get("type", ""))), _choose_tab_action.bind(action), 300.0)
		cmd_box.add_child(row)
		lines.append(_action_desc(active, action))
	_add_action("뒤로", _close_submenu, false, "back")
	hint_label.text = "공격 탭: 쓸 공격을 고르고 대상을 누르세요. (흐린 버튼 = MP 부족 / 사거리 안에 대상 없음)"
	detail_label.text = "\n".join(lines)


## 큰 소환 창: 아래 패널을 위로 키워 목록(속성 탭·정렬) + 고른 정령 상세·장비 + 소환 버튼을 보여 준다.
func _build_summon_list() -> void:
	unit_card.visible = false
	info_panel.visible = false
	detail_label.visible = false
	log_label.visible = false
	summon_box.visible = true
	_tutorial("summon_sheet")
	# 화면의 약 70%. 튜토리얼 말풍선이 떠 있으면 가리지 않게 조금 아래부터
	bottom_panel.offset_top = MAP_TOP + (200.0 if tut_bubble.visible else 96.0)
	var cands: Array = []
	for o in _all_contracted():
		if _field_unit_of(o) == null:
			cands.append(o)
	if summon_pick != null and (not cands.has(summon_pick) or _summon_reason(summon_pick) != ""):
		summon_pick = null
	if summon_pick == null:
		# 처음엔 추천 1순위 정령을 골라 둔다
		var best_score := -999
		for o in cands:
			var sc := _summon_advantage(o) * 10 + (o as Spirit).level
			if _summon_reason(o) == "" and sc > best_score:
				best_score = sc
				summon_pick = o
	summon_list.setup("summon", cands, _summon_card_info, ["추천순", "레벨순", "이름순"])
	var m := GameState.summoner
	if summon_pick != null:
		var s := summon_pick
		var skills := PackedStringArray(["기본 공격"])
		for sid in s.known_skills():
			skills.append(str(GameData.skills[sid]["name"]))
		summon_info.text = "%s Lv%d [%s]  HP %d/%d · MP %d/%d\n힘 %d · 민첩 %d · 방어 %d · 지능 %d · 이동 %d · 공격 탭: %s" % [
			s.display_name(), s.level, GameData.element_name(s.element()), s.hp, s.max_hp(), s.mp, s.max_mp(),
			s.stat("str"), s.stat("agi"), s.stat("def"), s.stat("int"), s.stat("mov"), ", ".join(skills)]
		summon_equip.visible = true
		summon_equip.set_spirit(s)
	else:
		summon_info.text = "소환할 정령을 위 목록에서 고르세요."
		summon_equip.visible = false
	UIKit.clear(summon_buttons)
	if summoning:
		summon_buttons.add_child(_sheet_button("소환 완료", _on_summon_done, not _script_allows("summon_done")))
	else:
		summon_buttons.add_child(_sheet_button("뒤로", _close_submenu, not _script_allows("back")))
	var cost := m.summon_cost(summon_pick) if summon_pick != null else 0
	var go := _sheet_button("소환하기  MP %d" % cost if summon_pick != null else "소환하기",
		_choose_picked_summon, summon_pick == null or not _script_allows("summon_pick"))
	go.add_theme_color_override("font_color", UIKit.GOLD)
	summon_buttons.add_child(go)


func _choose_picked_summon() -> void:
	if summon_pick != null:
		_choose_summon(summon_pick)


func _sheet_button(text: String, cb: Callable, disabled: bool) -> Button:
	var b := UIKit.button(text, cb, disabled, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	return b


func _pick_summon(s: Spirit) -> void:
	summon_pick = s
	_mark_ui()


## 지금 소환할 수 없는 이유 ("" = 가능)
func _summon_reason(s: Spirit) -> String:
	var m := GameState.summoner
	if s.hp <= 0:
		return "기절"
	if _summoned_count() >= m.summon_limit():
		return "한도 초과"
	if m.mp < m.summon_cost(s):
		return "MP 부족"
	if _summon_cells(active).is_empty():
		return "빈 칸 없음"
	return ""


## 소환 창 카드 정보 (추천순 = 지금 전장의 적에게 유리한 정령이 위)
func _summon_card_info(s: Spirit) -> Dictionary:
	var reason := _summon_reason(s)
	var adv := _summon_advantage(s)
	return {
		"tag": "★유리" if adv > 0 else ("불리" if adv < 0 else ""),
		"line": "HP %d/%d · MP %d%s" % [s.hp, s.max_hp(), GameState.summoner.summon_cost(s), "" if reason == "" else " · " + reason],
		"disabled": reason != "" or not _script_allows("summon_pick"),
		"score": adv,
		"gold": adv > 0,
		"selected": s == summon_pick,
	}


## 전장의 적들에 대한 상성 점수 (유리한 적 수 - 불리한 적 수)
func _summon_advantage(s: Spirit) -> int:
	var score := 0
	for o in units:
		var u: BattleUnit = o
		if u.team != 1 or not u.is_active():
			continue
		var mult := GameData.element_multiplier(s.element(), u.spirit.element())
		if mult > 1.0:
			score += 1
		elif mult < 1.0:
			score -= 1
	return score


func _choose_tab_action(action: Dictionary) -> void:
	submenu = ""
	_begin_targeting(action)


func _build_summoner_actions() -> void:
	var m := GameState.summoner
	if summoning:
		submenu = "summon"
	if submenu == "summon":
		_build_summon_list()
		if summoning:
			hint_label.text = "계속 소환하거나 '소환 완료'를 누르세요. (전장 %d/%d, MP %d)" % [_summoned_count(), m.summon_limit(), m.mp]
		else:
			hint_label.text = "정령을 고르고 장비를 확인한 뒤 '소환하기'. 여러 마리 가능 (전장 %d/%d, MP %d)" % [_summoned_count(), m.summon_limit(), m.mp]
		return
	if submenu == "attacks":
		_build_attack_tab()
		return
	if submenu == "sskills":
		var lines := PackedStringArray()
		for o in m.support_skill_ids():
			var sid := str(o)
			var sk: Dictionary = GameData.summoner_skills[sid]
			var action := {"type": "sskill", "skill_id": sid}
			var reason := _block_reason(active, action, int(sk["mp"]))
			_add_action(_labeled(str(sk["name"]), int(sk["mp"]), reason), func(): _choose_summoner_skill(sid), reason != "", "sskill_pick")
			lines.append(_action_desc(active, action))
		_add_action("뒤로", _close_submenu, false, "back")
		hint_label.text = "정령사 스킬을 고르세요. (흐린 버튼 = MP 부족 / 대상 없음)"
		detail_label.text = "\n".join(lines)
		return
	if submenu == "tools":
		_build_tool_list()
		return
	_add_action("공격 ▸", _open_submenu.bind("attacks"), false, "attacks")
	_add_action("스킬 ▸", _open_submenu.bind("sskills"), m.support_skill_ids().is_empty(), "sskills")
	if not m.tool_slots().is_empty():
		_add_action("도구 ▸", _open_submenu.bind("tools"), false, "tools")
	_add_action("소환 ▸", _open_submenu.bind("summon"), not _can_summon_more(), "summon")
	_add_common_actions()
	hint_label.text = _move_hint()


func _build_spirit_actions() -> void:
	if submenu == "attacks":
		_build_attack_tab()
		return
	if submenu == "tools":
		_build_tool_list()
		return
	_add_action("공격 ▸", _open_submenu.bind("attacks"), false, "attacks")
	if not active.spirit.tool_slots().is_empty():
		_add_action("도구 ▸", _open_submenu.bind("tools"), false, "tools")
	if _can_recall(active):
		_add_action("귀환", _on_recall, false, "recall")
	_add_common_actions()
	hint_label.text = _move_hint()


func _add_action(text: String, cb: Callable, disabled: bool = false, kind: String = "") -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled or not _script_allows(kind)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CMD_MIN_WIDTH, 54)   # 글자에 맞춰 늘어남 (공격 탭은 스킬 이름만큼)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	b.add_theme_color_override("font_hover_color", UIKit.GOLD)
	b.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.05))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.66, 0.5))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 14
	normal.content_margin_right = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 0.85, 0.45, 0.14)
	hover.set_corner_radius_all(8)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = UIKit.GOLD
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	cmd_box.add_child(b)


func _unit_info(u: BattleUnit) -> String:
	if u == null:
		return ""
	var s := u.spirit
	var tag := _unit_tag(u)
	var extra := ""
	if u.is_summoner:
		var up := _upkeep_total(u.team)
		extra = " 소환 %d/%d 유지 MP%d/라운드%s" % [_summoned_count(u.team), (s as Summoner).summon_limit(), up,
			" ⚠MP부족" if u.team == 0 and s.mp + (s as Summoner).mp_regen() < up else ""]
	else:
		extra = " ♥%d 유지%d" % [s.affinity, s.upkeep()]
	extra += " 사거리%d" % _max_attack_range(u)
	if u.status != "":
		extra += "  [%s %d]" % [BattleUnit.STATUS_NAMES[u.status], u.status_turns]
	for b in u.buffs:
		extra += "  [%s %d]" % [b["name"], int(b["rounds"])]
	var held := PackedStringArray()
	for o in s.items:
		if str(o) != "":
			held.append(GameData.item_name(str(o)))
	if not held.is_empty():
		extra += "  소지:" + "/".join(held)
	var g := _terrain_grade(u)
	return "[%s] %s Lv.%d %s · HP %d/%d MP %d/%d\n힘%d 민첩%d 방어%d 지능%d 이동%d%s · %s%s" % [
		tag, s.display_name(), s.level, GameData.element_name(s.element()),
		s.hp, s.max_hp(), s.mp, s.max_mp(),
		s.stat("str"), s.stat("agi"), s.stat("def"), s.stat("int"), s.stat("mov"), extra,
		GameData.terrain_name(grid.terrain_at(u.cell)), GameData.grade_mark(g)]


## 정보창의 레이아웃은 고정하고 그림에만 대기 모션을 적용한다.
## idle = false: 공격 선택 창·방어 선택 창(비교 카드)용. 정령사 걷기 시트는 첫 프레임 고정(전투 연출 창과 같은 프레임),
## V4 정령은 퍼펫을 붙이되 대기 시계를 멈추고, 그 밖의 정령은 흔들기 트윈을 걸지 않는다.
## (원인 1: AnimatedTexture를 그대로 넣으면 엔진이 스스로 프레임을 넘겨 DuelView의 _hold_idle·배경 정지와 무관하게 계속 걷는다.
##  원인 2: AnimatedTexture의 프레임 텍스처를 그대로 써도 GL Compatibility에서는 그 AnimatedTexture가 다른 곳에서 재생되면 같이 바뀐다 → summoner_still)
func _battle_info_icon(spirit: Spirit, side: int, idle: bool = true) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(side, side)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = slot.custom_minimum_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	slot.add_child(icon)
	if spirit is Summoner:
		icon.texture = GameData.battle_sprite_for(spirit)
		if not idle and icon.texture is AnimatedTexture:
			icon.texture = GameData.summoner_still(icon.texture as AnimatedTexture, 0)
	else:
		icon.texture = GameData.portrait_for(spirit)
		var rig := DuelView.Profiles.puppet_for(spirit)
		if not rig.is_empty():
			var puppet := DuelPuppet.new()
			puppet.attach(icon, rig)
			puppet.idle_paused = not idle
		elif idle:
			var bob := get_tree().create_tween().bind_node(icon).set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			bob.tween_property(icon, "position:y", -2.0, 0.6)
			bob.tween_property(icon, "position:y", 0.0, 0.6)
	return slot


## 유닛정보 카드 (사용자 확정 샘플): 이름·Lv·속성 태그 / HP·MP 막대 / 능력치 4칸 / 공격 칩(이름 (MP) + 위력·명중%) / 소지품 칩 / 작은 한 줄
func _status_card(u: BattleUnit) -> Control:
	var s := u.spirit
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	top.add_child(_battle_info_icon(s, 60))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mid)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	mid.add_child(head)
	var nm := UIKit.label(s.display_name(), 20, Color.WHITE)
	nm.autowrap_mode = TextServer.AUTOWRAP_OFF
	nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(nm)
	var lv := UIKit.label("Lv.%d" % s.level, 15, UIKit.MUTED)
	lv.autowrap_mode = TextServer.AUTOWRAP_OFF
	lv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(lv)
	head.add_child(_tag(GameData.element_name(s.element()), GameData.element_color(s.element()).darkened(0.35)))
	head.add_child(_tag(_unit_tag(u).replace(" (실 드러남)", ""), Color(0.2, 0.3, 0.45) if u.team == 0 else Color(0.45, 0.18, 0.18)))
	if not u.is_summoner and not u.is_companion and (u.team == 0 or u.owned):
		var hb := UnitCard.heart_button(s.affinity, 18)   # 친밀도 하트 (누르면 숫자)
		head.add_child(hb)
		head.move_child(hb, 2)   # Lv 바로 옆
	if u.status != "":
		head.add_child(_tag("%s %d" % [BattleUnit.STATUS_NAMES[u.status], u.status_turns], Color(BattleUnit.STATUS_COLORS[u.status], 0.55)))
	var ratio := float(s.hp) / float(maxi(1, s.max_hp()))
	var hp_col := Color(0.4, 0.9, 0.45) if ratio > 0.5 else (Color(0.95, 0.75, 0.25) if ratio > 0.25 else Color(1.0, 0.35, 0.3))
	mid.add_child(_vital_bar("HP", s.hp, s.max_hp(), 0, hp_col))
	mid.add_child(_vital_bar("MP", s.mp, s.max_mp(), 0, Color(0.45, 0.62, 1.0)))
	# 능력치 4칸
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 5)
	box.add_child(stats)
	for key in Spirit.ATTRIBUTES:
		var v := s.stat(key)
		var bv := s.base_stat(key)
		stats.add_child(_stat_box(Spirit.STAT_NAMES[key], v, bv))
	# COST·MOVE (능력치와 따로)
	var cm := "이동거리 %d" % s.stat("mov")
	if not u.is_summoner and not u.is_companion:
		cm = "COST %d · " % GameState.summoner.summon_cost(s) + cm
	if u.team == 0:
		cm += " · EXP %d/%d" % [s.xp, s.xp_to_next()]
	var cml := UIKit.label(cm, 14, Color(0.66, 0.8, 1.0))
	mid.add_child(cml)
	mid.move_child(cml, 1)   # 이름 줄 바로 아래
	# 공격 칩 (누르면 사거리)
	box.add_child(UIKit.label("공격", 13, UIKit.MUTED))
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 5)
	box.add_child(arow)
	var tab := _attack_tab(u)
	for o in tab:
		var action: Dictionary = o
		arow.add_child(_attack_chip(u, action))
	for k in range(tab.size(), 3):
		arow.add_child(AttackCard.mystery())   # 못 익힌 칸: ? 카드
	if not range_preview.is_empty() and range_preview.get("unit") == u:
		box.add_child(UIKit.label(_range_detail(u, range_preview["action"]), 15, Color(1.0, 0.92, 0.6)))
	# 소지품
	box.add_child(UIKit.label("장비", 13, UIKit.MUTED))
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 5)
	box.add_child(irow)
	for k in s.items.size():
		var iid := str(s.items[k])
		if iid == "":
			irow.add_child(AttackCard.item_card("", false, Callable(), 64.0))
		else:
			irow.add_child(_item_chip(u, k, iid))
	if not item_preview.is_empty() and item_preview.get("unit") == u:
		var piid := str(s.items[int(item_preview["idx"])]) if int(item_preview["idx"]) < s.items.size() else ""
		if piid != "":
			box.add_child(UIKit.label(GameData.item_info(piid).replace("\n", " — "), 15, Color(0.85, 0.78, 1.0) if GameData.item_kind(piid) == "tool" else Color(1.0, 0.92, 0.6)))
	# 작은 한 줄
	var foot := ""
	if u.is_summoner:
		var m: Summoner = s
		var up := _upkeep_total(u.team)
		var next := clampi(s.mp + m.mp_regen() - up, 0, s.max_mp())
		foot = "소환 %d/%d · 다음 턴 MP %d (+%d −%d)%s" % [_summoned_count(u.team), m.summon_limit(), next, m.mp_regen(), up,
			" ⚠MP부족" if s.mp + m.mp_regen() < up else ""]
	else:
		foot = ""
	foot += (" · " if foot != "" else "") + "지형 %s %s" % [GameData.terrain_name(grid.terrain_at(u.cell)), GameData.grade_mark(_terrain_grade(u))]
	box.add_child(UIKit.label(foot, 14, UIKit.MUTED))
	return box


func _tag(text: String, col: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(9)
	st.content_margin_left = 7
	st.content_margin_right = 7
	p.add_theme_stylebox_override("panel", st)
	var l := UIKit.label(text, 13, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.add_child(l)
	return p


func _stat_box(name_text: String, v: int, base: int = -1) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.105, 0.12, 0.17)
	st.set_corner_radius_all(8)
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	p.add_child(vb)
	var n := UIKit.label(str(v) + ("(%d)" % base if base >= 0 and base != v else ""), 20, Color(0.55, 0.95, 0.75) if base >= 0 and base != v else Color.WHITE, true)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(n)
	var l := UIKit.label(name_text, 12, UIKit.MUTED, true)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	vb.add_child(l)
	return p


## 공격 칸 정보 (AttackCard용). t가 있으면 그 대상 기준 명중·피해(상대 대응 반영), 없으면 기본값
func _attack_info(u: BattleUnit, action: Dictionary, t: BattleUnit = null) -> Dictionary:
	var kind := str(action.get("type", ""))
	var el := _action_element(u, action)
	var icon := "dispel" if kind == "dispel" else ("basic_%s" % u.spirit.element() if kind == "attack" else "skill_%s" % el)
	var rr := _action_range(u, action)
	var info := {"icon": GameData.skill_icon(icon), "name": _action_name(u, action), "mp": _action_mp(u, action),
		"rng": str(rr.y) if rr.x == rr.y else "%d~%d" % [rr.x, rr.y], "col": GameData.element_color(el) if el != "" else UIKit.GOLD}
	if kind == "dispel":
		var m := u.spirit as Summoner
		info["hit"] = int(round((_dispel_chance(u, t) if t != null else (m.dispel_base() if m != null else 0.15)) * 100.0))
		info["dmg"] = "GET"
		info["name"] = "디스펠"
		return info
	var power := _attack_power(u)
	var base_hit := 90.0
	match kind:
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			power = int(sk["power"])
			base_hit = float(sk.get("hit", 80))
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			power = _ssk_power(u, ssk)
			base_hit = float(ssk.get("hit", 85))
	if t != null:
		var def := _predict_response(u, t, action) == "defend"
		var d := _expected_damage(u, u.cell, t, action)
		if def and kind != "sskill":
			d = maxi(1, int(round(d * BattleLogic.DEFEND_MULT)))
		info["hit"] = int(_hit_chance(u, t, action, def))
		info["dmg"] = str(d)
	else:
		info["hit"] = BattleLogic.preview_hit(u.spirit, base_hit)
		info["dmg"] = str(EquipEditor._base_dmg(float(u.spirit.stat("str")) * u.stat_mult("str"), power, u.spirit.level))
	return info


## 유닛정보 공격 칸 (카드형). 누르면 맵에 사거리
func _attack_chip(u: BattleUnit, action: Dictionary) -> Button:
	var sel: bool = not range_preview.is_empty() and range_preview.get("unit") == u and (range_preview["action"] as Dictionary).hash() == action.hash()
	var dim := u.spirit.mp < _action_mp(u, action)
	return AttackCard.card(_attack_info(u, action), sel, dim, _toggle_range_preview.bind(u, action))


## 소지품 칩: 누르면 아래에 설명, 도구면 쓸 수 있는 범위를 맵에 보라색으로
func _item_chip(u: BattleUnit, k: int, iid: String) -> Button:
	# 공격 칸과 같은 틀의 장비 카드 (누르면 설명·도구 범위)
	var sel: bool = not item_preview.is_empty() and item_preview.get("unit") == u and int(item_preview["idx"]) == k
	return AttackCard.item_card(iid, sel, _toggle_item_preview.bind(u, k), 64.0)


func _toggle_item_preview(u: BattleUnit, k: int) -> void:
	if not item_preview.is_empty() and item_preview.get("unit") == u and int(item_preview["idx"]) == k:
		_clear_range_preview()
	else:
		range_preview = {}
		item_preview = {"unit": u, "idx": k}
		_toggle_item_preview_refresh()
	_mark_ui()


func _toggle_item_preview_refresh() -> void:
	var u: BattleUnit = item_preview["unit"]
	var k := int(item_preview["idx"])
	preview_range_cells = {}
	if k < u.spirit.items.size():
		var iid := str(u.spirit.items[k])
		if GameData.item_kind(iid) == "tool":
			var r: Array = GameData.items[iid].get("range", [0, 1])
			preview_range_color = COLOR_TOOL
			for row in rows:
				for col in cols:
					var c := Vector2i(col, row)
					var d := grid.distance(u.cell, c)
					if d >= int(r[0]) and d <= int(r[1]) and not grid.blocked.has(c):
						preview_range_cells[c] = true


func _locked_text(u: BattleUnit, k: int) -> String:
	if u.is_summoner:
		return "—"
	var ups := u.spirit.upcoming_skills()
	var idx := k - 1 - u.spirit.known_skills().size()
	if idx >= 0 and idx < ups.size():
		return "🔒 Lv.%d" % int(ups[idx]["level"])
	return "🔒 진화 후" if not u.spirit.next_evolution().is_empty() else "—"


func _toggle_range_preview(u: BattleUnit, action: Dictionary) -> void:
	if not range_preview.is_empty() and range_preview.get("unit") == u and (range_preview["action"] as Dictionary).hash() == action.hash():
		_clear_range_preview()
	else:
		range_preview = {"unit": u, "action": action}
		item_preview = {}
		preview_range_color = Color(1.0, 0.85, 0.3)
		preview_range_cells = _action_range_cells(u, action)
	_mark_ui()
	queue_redraw()


func _clear_range_preview() -> void:
	range_preview = {}
	item_preview = {}
	preview_range_cells = {}


## 그 유닛 자리에서 이 공격이 닿는 칸 (적이 없어도 칸 전부)
func _action_range_cells(u: BattleUnit, action: Dictionary) -> Dictionary:
	var rr := _action_range(u, action)
	var out := {}
	for row in rows:
		for col in cols:
			var c := Vector2i(col, row)
			var d := grid.distance(u.cell, c)
			if d >= rr.x and d <= rr.y and not grid.blocked.has(c):
				out[c] = true
	return out


func _action_range(u: BattleUnit, action: Dictionary) -> Vector2i:
	match str(action.get("type", "")):
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			return Vector2i(int(sk["range_min"]), int(sk["range_max"]))
		"sskill":
			var ssk: Dictionary = GameData.summoner_skills[action["skill_id"]]
			return Vector2i(int(ssk.get("range_min", 1)), int(ssk.get("range_max", 1)))
		"dispel":
			return Vector2i(1, GameState.summoner.dispel_range())
	return Vector2i(1, BattleLogic.BASIC_ATTACK_RANGE)


func _range_detail(u: BattleUnit, action: Dictionary) -> String:
	var rr := _action_range(u, action)
	var rtxt := ("사거리 %d" % rr.y) if rr.x == rr.y else ("사거리 %d~%d" % [rr.x, rr.y])
	var extra := ""
	match str(action.get("type", "")):
		"attack":
			extra = "바로 옆 적만. 맞고 버틴 적은 반격"
		"skill":
			var sk: Dictionary = GameData.skills[action["skill_id"]]
			extra = str(sk.get("desc", ""))
			if sk.has("status"):
				extra += " · %s %d%%" % [BattleUnit.STATUS_NAMES.get(str(sk["status"]["type"]), ""), int(sk["status"]["chance"])]
		"sskill":
			extra = str(GameData.summoner_skills[action["skill_id"]].get("desc", ""))
		"dispel":
			extra = "약해진 정령일수록 잘 걸림"
	return "%s %s (맵에 노란 칸) — %s" % [_action_name(u, action), rtxt, extra]


## 오른쪽 위 묶음이 내용이 줄어도 커진 채로 남지 않게 (오른쪽 위 기준으로 다시 맞춤)
func _fit_hud() -> void:
	if hud_col == null:
		return
	hud_col.reset_size()
	hud_col.position.x = get_viewport_rect().size.x - 14.0 - hud_col.size.x
	hud_col.position.y = 14.0


func _minimap_on() -> bool:
	return bool(GameState.flags.get("minimap", false))


func _toggle_minimap() -> void:
	GameState.flags["minimap"] = not _minimap_on()
	_mark_ui()


func _info_panel_on() -> bool:
	return bool(GameState.flags.get("unit_panel", true))


func _toggle_info_panel() -> void:
	GameState.flags["unit_panel"] = not _info_panel_on()
	if not _info_panel_on():
		_clear_range_preview()
	_mark_ui()


func _slot_chip(text: String, col: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color(col, 0.18)
	st.border_color = Color(col, 0.8)
	st.border_width_left = 4
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.border_width_right = 1
	st.set_corner_radius_all(6)
	st.content_margin_left = 6
	st.content_margin_right = 4
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var l := UIKit.label(text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.custom_minimum_size = Vector2(0, 36)
	p.add_child(l)
	return p


## 지형 칸을 눌렀을 때: 속성별 등급 (원작의 지형 창처럼)
func _terrain_grade_row(tid: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for el in ["grass", "fire", "water", "wind"]:
		var g := GameData.terrain_grade(tid, el)
		row.add_child(_slot_chip("%s %s\n%s%d%%" % [GameData.element_name(el), GameData.grade_mark(g), "+" if g > 0 else "-", absi(g)] if g != 0 else "%s =\n0%%" % GameData.element_name(el), GameData.element_color(el)))
	return row


func _unit_tag(u: BattleUnit) -> String:
	if u.team == 0:
		return "정령사" if u.is_summoner else ("동반자" if u.is_companion else "아군")
	if u.is_summoner:
		return "적 정령사"
	if u.is_guardian:
		return "수호 정령 (실 드러남)" if u.revealed else "수호 정령"
	return "적 정령" if u.owned else "야생"


func _terrain_line(c: Vector2i) -> String:
	var tid := grid.terrain_at(c)
	var info := GameData.terrain_info(tid)
	return "지형: %s — %s" % [GameData.terrain_name(tid), GameData.terrain_effect_text(tid)]


func _terrain_info(c: Vector2i) -> String:
	var tid := grid.terrain_at(c)
	var text := "[지형] %s\n%s" % [GameData.terrain_name(tid), GameData.terrain_effect_text(tid)]
	if active != null and GameData.terrain_passable(tid):
		text += "\n%s의 진입 비용: %d" % [active.spirit.display_name(),
			GameData.terrain_move_cost(tid, active.spirit.element())]
	return text


func _log(text: String) -> void:
	full_log.append("R%d %s" % [round_num, text])  # 전체 기록 (테스트·디버그용)
	log_lines.append(text)
	while log_lines.size() > 1:
		log_lines.pop_front()
	_mark_ui()


func _show_result(victory: bool, lines: Array[String]) -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.82)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(overlay)
	var vb := UIKit.screen(overlay, 180, 100, false)
	vb.add_child(UIKit.label("승리!" if victory else "패배", 60, UIKit.GOLD if victory else Color(1, 0.5, 0.45), true))
	var list := UIKit.scroll_list(vb)
	for line in lines:
		list.add_child(UIKit.reward_line(line, 26))
	vb.add_child(UIKit.button("월드맵으로" if not stage.is_empty() else "거점으로", _return_to_hub))


## 스토리 전투면 월드맵, 아니면 거점으로 돌아간다.
func _exit_scene() -> String:
	return "res://scenes/world_map.tscn" if not stage.is_empty() else "res://scenes/hub.tscn"


func _return_to_hub() -> void:
	get_tree().change_scene_to_file(_exit_scene())
