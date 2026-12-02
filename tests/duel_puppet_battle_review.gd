extends Node
## The actual 1-3 battle exercises the same actions and seeds as the T4 baseline.

const Roster = preload("res://tests/duel_puppet_roster.gd")
# Before, basic hit, skill hit, basic miss seed, basic MP, skill MP.
const EXPECTED := [
	[73, 65, 55, 4, 46, 36], [89, 81, 73, 4, 99, 93], [71, 63, 57, 4, 62, 56],
	[99, 93, 82, 4, 62, 52], [71, 64, 57, 2, 64, 58], [92, 84, 71, 4, 99, 89],
]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	# Let the game change scenes without removing the review runner.
	var placeholder := Node.new()
	get_tree().root.add_child(placeholder)
	get_tree().current_scene = placeholder
	GameState.new_game("하린", "fire")
	GameState.flags["battle_anim"] = true
	GameState.cleared_stages = ["1-1", "1-2"]
	GameState.start_stage(GameData.find_node("1-3")["node"])
	for frame in 90:
		await get_tree().process_frame
	var board := get_tree().current_scene
	assert(board._duel_enabled())
	board.tut_queue.clear()
	board._show_next_tutorial()
	await _verify_actions(board)
	for batch in Roster.ROLLOUT_SKILLS:
		await _verify_rollout_actions(board, batch)
	await _verify_walk(board)
	get_tree().quit()


func _verify_actions(board: Node) -> void:
	var actor: BattleUnit = board.vanguard_unit
	var target: BattleUnit = board.stage_enemy_units[0] if not board.stage_enemy_units.is_empty() else board.enemy_summoner_unit
	assert(target != null)
	for i in Roster.SPECIES.size():
		var id: String = Roster.SPECIES[i]
		var skill: String = Roster.SAMPLE_SKILLS[i]
		var expected: Array = EXPECTED[i]
		var evolves := int(GameData.species[id].get("evolve_level", 0))
		var test_level := mini(25, evolves - 1) if evolves > 0 else 25
		for basic in [true, false]:
			var action := {"type": "attack"} if basic else {"type": "skill", "skill_id": skill}
			for hit in [true, false]:
				actor.spirit = Spirit.create(id, test_level)
				target.spirit = Spirit.create(id, test_level)
				actor.status = ""
				target.status = ""
				assert(target.spirit.hp == expected[0])
				var seed_value: int = 1 if hit else (expected[3] if basic else 2)
				board.rng.seed = seed_value
				await board._perform(actor, action, target)
				assert(target.spirit.hp == (expected[1 if basic else 2] if hit else expected[0]))
				assert(actor.spirit.mp == expected[4 if basic else 5] and target.status.is_empty())
	print("T5_BOARD_PASS 24 seeded actions")


func _verify_rollout_actions(board: Node, batch: String) -> void:
	var actor: BattleUnit = board.vanguard_unit
	var target: BattleUnit = board.stage_enemy_units[0] if not board.stage_enemy_units.is_empty() else board.enemy_summoner_unit
	assert(target != null)
	var probe := RandomNumberGenerator.new()
	var cases := 0
	var samples: Dictionary = Roster.ROLLOUT_SKILLS[batch]
	for id in samples:
		var skill: String = samples[id]
		for basic in [true, false]:
			var action := {"type": "attack"} if basic else {"type": "skill", "skill_id": skill}
			for hit in [true, false]:
				actor.spirit = Roster.review_spirit(id)
				target.spirit = Roster.review_spirit(id)
				actor.status = ""
				target.status = ""
				actor.status_turns = 0
				target.status_turns = 0
				assert(skill in actor.spirit.known_skills())
				var response: String = await board._choose_response(actor, target, action)
				var chance: float = board._hit_chance(actor, target, action, response == "defend")
				var seed_value := 0
				for candidate in range(1, 256):
					probe.seed = candidate
					if (probe.randf() * 100.0 < chance) == hit:
						seed_value = candidate
						break
				assert(seed_value > 0)
				var before_hp := target.spirit.hp
				var before_mp := actor.spirit.mp
				board.rng.seed = seed_value
				await board._perform(actor, action, target)
				assert((target.spirit.hp < before_hp) if hit else target.spirit.hp == before_hp)
				assert(actor.spirit.mp == before_mp - (0 if basic else int(GameData.skills[skill]["mp"])))
				print(batch.to_upper(), "_BOARD_STATE ", [id, action, hit, chance, seed_value, before_hp, target.spirit.hp,
					before_mp, actor.spirit.mp, target.status, target.status_turns, actor.spirit.xp])
				cases += 1
	assert(cases == 4 * samples.size())
	print(batch.to_upper(), "_BOARD_PASS ", cases, " seeded actions")


func _verify_walk(board: Node) -> void:
	var mover: BattleUnit = board.summoner_unit
	var origin := mover.cell
	var destination := origin
	var furthest := 0
	for cell in board._reachable_for(mover):
		var distance: int = board.grid.distance(origin, cell)
		if distance >= furthest and distance <= 4 and absf(board.grid.to_pixel(cell).x - board.grid.to_pixel(origin).x) > 70:
			destination = cell
			furthest = distance
	assert(destination != origin)
	for element in GameState.HEROES:
		mover.spirit = Summoner.create_summoner(GameState.HEROES[element]["name"], element, 5)
		var sheet := GameData.summoner_walk(element, true) as AnimatedTexture
		assert(sheet != null and sheet.frames == 8)
		await _verify_idle(board, mover, sheet.frames)
		for cell in [destination, origin]:
			var route: Array[Vector2i] = board.grid.path(mover.cell, cell, board._occupied(mover), board._move_cost_fn(mover))
			var before: float = board._summoner_walk_phase(mover)
			await board._animate_move(mover, cell)
			assert(mover.cell == cell and mover.walk < 0.0)
			assert(is_equal_approx(board._summoner_walk_phase(mover), before + 2.0 * route.size()))
		await _verify_idle(board, mover, sheet.frames)
	print("T5_MAP_WALK_PASS 4 summoners")


func _verify_idle(board: Node, mover: BattleUnit, frame_count: int) -> void:
	var start: float = board.time
	var position := mover.draw_pos
	var frames := {}
	while board.time < start + 1.65:
		assert(mover.walk < 0.0 and mover.draw_pos.is_equal_approx(position))
		frames[posmod(floori(board._summoner_walk_phase(mover)), frame_count)] = true
		await get_tree().process_frame
	assert(frames.size() == frame_count)
