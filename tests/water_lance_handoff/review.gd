extends Control
## Runs seeded casts in the same 1-3 stage UI and real combat flow as the capture.

const TARGETS := ["torchimp", "glowfairy"]
const ACTOR := "tidesprite"
const SKILL := "water_lance"


func _ready() -> void:
	call_deferred("_record")


func _record() -> void:
	assert("--water-lance-review" in OS.get_cmdline_user_args(), "Pass -- --water-lance-review")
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
	_place_target(board, actor, target)
	for id in TARGETS:
		for should_hit in [true, false]:
			await _review_attack(board, actor, target, id, should_hit)
	print("WATER_LANCE_REVIEW_PASS 4")
	get_tree().quit()


func _place_target(board: Node, actor: BattleUnit, target: BattleUnit) -> void:
	for y in range(board.grid.rows):
		for x in range(board.grid.cols):
			var cell := Vector2i(x, y)
			if board.grid.distance(actor.cell, cell) == 2 and board.grid.is_walkable(cell) and not board._occupied(actor).has(cell):
				target.cell = cell
				target.draw_pos = board.grid.to_pixel(cell)
				return
	assert(false, "Missing empty tile at distance two")


func _review_attack(board: Node, actor: BattleUnit, target: BattleUnit, id: String, should_hit: bool) -> void:
	actor.spirit = Spirit.create(ACTOR, 17)
	target.spirit = Spirit.create(id, 1)
	target.spirit.level = 47
	target.spirit.full_heal()
	target.spirit.mp = 0
	for unit in [actor, target]:
		unit.alive = true
		unit.status = ""
		unit.status_turns = 0
	board._select_unit(actor)
	assert(SKILL in actor.spirit.known_skills())
	var action := {"type": "skill", "skill_id": SKILL}
	var response: String = await board._choose_response(actor, target, action)
	var chance: float = board._hit_chance(actor, target, action, response == "defend")
	var probe := RandomNumberGenerator.new()
	var seed_value := 0
	for candidate in range(1, 256):
		probe.seed = candidate
		if (probe.randf() * 100.0 < chance) == should_hit:
			seed_value = candidate
			break
	assert(seed_value > 0)
	board.rng.seed = seed_value
	print("WATER_LANCE_REVIEW_CHAPTER ", id, " hit=", should_hit, " frame=", Engine.get_process_frames())
	await get_tree().create_timer(0.28).timeout
	var before := target.spirit.hp
	var mp_before := actor.spirit.mp
	await board._perform(actor, action, target)
	assert((target.spirit.hp < before) == should_hit)
	assert(actor.spirit.mp == mp_before - int(GameData.skills[SKILL]["mp"]))
	print("WATER_LANCE_REVIEW_CASE ", id, " hit=", should_hit,
		" hp=", before, "→", target.spirit.hp, " mp=", mp_before, "→", actor.spirit.mp)
	await get_tree().create_timer(0.18).timeout
