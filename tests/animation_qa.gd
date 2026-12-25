extends "res://tests/water_spirit_animation/review.gd"
## Run after tools/animation_inventory.py. -- --focus, --walk, or full popup matrix.
const Preview = preload("res://scripts/ui/field_motion_preview.gd")
const Opponents = ["dewdrop", "swampgator", "glowfairy", "torchimp", "lightdragon", "guardian_fire", "summoner_water"]
var failures := 0
var running := 0
var caption := Label.new()

func unit(id: String) -> Spirit:
	if id.begins_with("summoner_"):
		return Summoner.create_summoner("하린", id.trim_prefix("summoner_"), 30)
	return Spirit.create(id, 1)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open("res://docs/animation_inventory.csv", FileAccess.READ)
	file.get_csv_line()
	var actions := []
	var roster := []
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 14 or row[11] in ["", "지원", "계약"]:
			continue
		if row[12] == "basic":
			roster.append(row)
		actions.append(row)
	assert(roster.size() == 101 and actions.size() == 295)
	add_child(caption)
	caption.position = Vector2(24, 190)
	caption.add_theme_font_size_override("font_size", 26)
	if "--field" in args or "--play" in args:
		await field(roster, "--play" in args)
	elif "--walk" in args:
		await walks(roster)
	elif "--grid" in args:
		for first in range(0, actions.size(), 4):
			print("GRID ", first, " frame=", Engine.get_process_frames())
			for i in mini(4, actions.size()-first):
				var row: PackedStringArray = actions[first+i]
				for side in 2:
					var holder := Control.new()
					holder.size = Vector2(720,1280)
					holder.scale = Vector2(0.5,0.5)
					holder.position = Vector2(side*360, i*312-65)
					add_child(holder)
					running += 1
					popup(row, Opponents[(first+i)%7], side==0, holder)
			while running:
				await get_tree().process_frame
		print("GRID_DONE errors=", failures)
	else:
		if "--focus" in args:
			actions = [actions[0]]
		var n := 0
		for row in actions:
			if "--matrix" in args: print("MATRIX ", n)
			var ids := Opponents if "--matrix" in args else [Opponents[n % Opponents.size()]]
			if "--focus" in args:
				ids = ["dewdrop","swampgator"]
			for id in ids:
				for hit in [true,false]:
					await popup(row, id, hit)
					n += 1
		print("QA_POPUPS ", n, " errors=", failures)
	get_tree().quit(1 if failures else 0)

func popup(row: PackedStringArray, id: String, hit: bool, holder: Control = null) -> void:
	var actor := unit(row[0])
	var defender := unit(id)
	var action := {"type":"attack"} if row[12] == "basic" else {"type":"sskill" if actor is Summoner else "skill", "skill_id":row[12]}
	var title := caption
	if holder != null:
		title = Label.new()
		holder.add_child(title)
		title.position = Vector2(22,176)
		title.add_theme_font_size_override("font_size", 37)
	title.text = "%s · %s\n%s · %s" % [row[1],row[13],defender.display_name(),"명중" if hit else "회피"]
	var duel := DuelView.open(self if holder == null else holder, actor, defender, Arena, Color.WHITE, Color.WHITE)
	await get_tree().process_frame
	inspect.call_deferred(duel, hit)
	await duel.attack(0, action, GameData.element_color(actor.element()), "", row[13], hit)
	await duel.finish()
	if holder != null:
		holder.queue_free()
		running -= 1
	await get_tree().process_frame

func inspect(duel: DuelView, hit: bool) -> void:
	for layer in duel._field.get_children():
		if layer.get_child_count() and layer.get_child(0) is DuelView.Sequence:
			var fx = layer.get_child(0)
			var anchor: Vector2 = duel._home[1] + duel._sprites[1].pivot_offset
			if hit and not fx.target.is_equal_approx(anchor):
				print("QA_OFFSET ", caption.text.replace("\n"," "), " ",fx.target-anchor)
				failures += 1
			return
	failures += 1
	print("QA_NO_SEQUENCE ", caption.text)

func walks(roster: Array) -> void:
	caption.position = Vector2(18, 10)
	for start in range(0, roster.size(), 20):
		var page := Control.new()
		add_child(page)
		var previews := []
		for i in mini(20,roster.size()-start):
			var row: PackedStringArray = roster[start+i]
			var p := Preview.new()
			p.setup(unit(row[0]))
			p.size = Vector2(430,318)
			p.scale = Vector2(0.41,0.41)
			p.position = Vector2(4+179*(i%4),100+236*(i/4))
			p.set_moving(false)
			page.add_child(p)
			previews.append(p)
			var label := Label.new()
			label.text = row[1]+" "+row[3] if row[0].begins_with("summoner_") else row[1]
			label.position = p.position + Vector2(4,134)
			label.add_theme_font_size_override("font_size", 21)
			page.add_child(label)
		caption.text = "제자리 · 5 FPS · %d / 5" % (1+start/20)
		await get_tree().create_timer(16.0).timeout
		for p in previews:
			p.set_moving(true)
		caption.text = "왕복 이동 · %d / 5" % (1+start/20)
		await get_tree().create_timer(5.3).timeout
		page.queue_free()
	print("QA_WALK ",roster.size())

func field(roster: Array, play: bool) -> void:
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	GameState.new_game("하린", "fire")
	GameState.flags["battle_anim"] = true
	GameState.cleared_stages = ["1-1", "1-2"]
	GameState.start_stage(GameData.find_node("1-3")["node"])
	for frame in 24:
		await get_tree().process_frame

	var board := get_tree().current_scene
	board.tut_queue.clear()
	board._show_next_tutorial()
	assert(board._duel_enabled())
	var actor: BattleUnit = board.vanguard_unit
	var target: BattleUnit = board.stage_enemy_units[0]
	assert(actor != null and target != null and target != board.enemy_summoner_unit)


	var origin := actor.cell
	var dest := origin
	for y in board.grid.rows:
		for x in board.grid.cols:
			var cell := Vector2i(x,y)
			if board.grid.distance(origin,cell) != 2 or not board.grid.is_walkable(cell):
				continue
			var path: Array = board.grid.path(origin,cell,board._occupied(actor),board._move_cost_fn(actor))
			if path.size() == 2 and board.grid.to_pixel(cell).x != actor.draw_pos.x:
				dest = cell
				break
	assert(dest != origin)
	board._cam_focus(actor.draw_pos,true)
	var checked := 0
	for row in roster:
		if play and row[0] != "dewdrop":
			continue
		actor.spirit = unit(row[0])
		actor.is_summoner = actor.spirit is Summoner
		if play:
			await get_tree().create_timer(1.7).timeout
		for cycle in (2 if play else 10):
			for cell in [dest,origin]:
				var phase: float = board._map_walk_phase(actor)
				await board._animate_move(actor,cell)
				var change: float = board._map_walk_phase(actor) - phase
				if change < 3.99 or not actor.draw_pos.is_equal_approx(board.grid.to_pixel(cell)):
					print("FIELD_FAIL ",row[0]," ",change)
					failures += 1
		checked += 1
	print("FIELD_CHECK ",checked," errors=",failures)
	if play:
		await get_tree().create_timer(0.6).timeout
		_place_target(board,actor,target,1)
		await _review_attack(board,actor,target,["dewdrop","basic",15],true)
		await get_tree().create_timer(1.0).timeout
