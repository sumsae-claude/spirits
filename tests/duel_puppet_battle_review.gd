extends Node
## The actual 1-3 battle exercises the same actions and seeds as the T4 baseline.

const LegacySpirit = preload("res://tests/duel_legacy_spirit_fixture.gd")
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
	if "--guardian-lifecycle" in OS.get_cmdline_user_args():
		await _verify_guardian_lifecycle()
		get_tree().quit()
		return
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
	if "--idle-only" in OS.get_cmdline_user_args():
		await _verify_walk(board)
		get_tree().quit()
		return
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
		for basic in ([true] if skill.is_empty() else [true, false]):
			var action := {"type": "attack"} if basic else {"type": "skill", "skill_id": skill}
			for hit in [true, false]:
				actor.spirit = Roster.review_spirit(id)
				target.spirit = Roster.review_spirit(id)
				actor.status = ""
				target.status = ""
				actor.status_turns = 0
				target.status_turns = 0
				assert(basic or skill in actor.spirit.known_skills())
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
	assert(cases == 4 * samples.size() - 2 * samples.values().count(""))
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
		var sheet := GameData.battle_sprite_for(mover.spirit) as AnimatedTexture
		assert(sheet != null and sheet.frames == 8)
		var frame := GameData.summoner_map_frame(sheet, 0) as CanvasTexture
		assert(frame.get_size() == Vector2(128, 128) and frame.diffuse_texture == GameData.summoner_still(sheet, 0))
		assert(frame.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		if DisplayServer.get_name() != "headless":
			assert(frame.diffuse_texture.get_image().has_mipmaps())
		await _verify_attack_pause(board, mover)
		await _verify_idle(board, mover, sheet.frames)
		for cell in [destination, origin]:
			var route: Array[Vector2i] = board.grid.path(mover.cell, cell, board._occupied(mover), board._move_cost_fn(mover))
			var before: float = board._map_walk_phase(mover)
			await board._animate_move(mover, cell)
			assert(mover.cell == cell and mover.walk < 0.0)
			assert(is_equal_approx(board._map_walk_phase(mover), before + 2.0 * route.size()))
		await _verify_idle(board, mover, sheet.frames)
	await _verify_spirit_walk(board)
	print("T5_MAP_WALK_PASS 4 summoners")


func _verify_spirit_walk(board: Node) -> void:
	var unit: BattleUnit = board.vanguard_unit
	var origin := unit.cell
	for id in ["ashfox", "babygator"]:
		unit.spirit = Spirit.create(id, 5)
		assert(GameData.has_spirit_preview(unit.spirit) == (id == "ashfox"))
		var start: float = board.time
		var initial: float = board._map_walk_phase(unit)
		await _verify_idle(board, unit, 8)
		assert(is_equal_approx(board._map_walk_phase(unit) - initial, (board.time - start) * 5.0))
		var destination := origin
		for cell in board._reachable_for(unit):
			if board.grid.distance(origin, cell) == 1:
				destination = cell
				break
		assert(destination != origin)
		for cell in [destination, origin]:
			var before: float = board._map_walk_phase(unit)
			await board._animate_move(unit, cell)
			assert(is_equal_approx(board._map_walk_phase(unit), before + 2.0))
	print("MAP_SPIRIT_WALK_PASS sheet and single sprite")


func _verify_idle(board: Node, mover: BattleUnit, frame_count: int) -> void:
	var start: float = board.time
	var position := mover.draw_pos
	var frames := {}
	while board.time < start + 1.65:
		assert(mover.walk < 0.0 and mover.draw_pos.is_equal_approx(position))
		frames[posmod(floori(board._map_walk_phase(mover)), frame_count)] = true
		await get_tree().process_frame
	assert(frames.size() == frame_count)

func _verify_attack_pause(board: Node, mover: BattleUnit) -> void:
	var target: BattleUnit = board.vanguard_unit
	target.spirit = Roster.review_spirit("batling")
	var phases := {}
	for entry in board.units:
		var u: BattleUnit = entry
		phases[u] = u.idle_time(board.time)
	var phase: float = board._map_walk_phase(mover)
	var duel: DuelView = board._open_duel(mover, target, Color.WHITE, Color.WHITE)
	await get_tree().create_timer(0.25).timeout
	_assert_map_idle_held(board, phases)
	var initial: Texture2D = duel._sprites[0].texture
	var other_phase := duel._puppets[1].elapsed
	_check_popup_windup(duel, board, mover, initial, phase, other_phase, phases)
	await duel.attack(0, {"type": "attack"}, Color.WHITE)
	# 첫 공격의 여운이 끝나도 반격 전 대기 모션이 다시 시작되지 않는다.
	while duel._tails > 0 or duel._puppets[1].state != DuelPuppet.PoseState.IDLE:
		await get_tree().process_frame
	assert(duel._idle_paused[0] and duel._idle_paused[1])
	assert(duel._sprites[0].texture == initial and board._map_walk_phase(mover) == phase)
	_assert_map_idle_held(board, phases)
	await duel.attack(1, {"type": "attack"}, Color.WHITE)
	assert(duel._idle_paused[0] and duel._idle_paused[1])
	assert(duel._sprites[0].texture == initial and duel._puppets[1].elapsed == other_phase)
	_assert_map_idle_held(board, phases)
	await duel.finish()
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	for entry in phases:
		var u: BattleUnit = entry
		assert(u.idle_time(board.time) > phases[u])
	assert(board._map_walk_phase(mover) > phase)
	await _verify_popup_skip(board, mover, target)
	for melee in [true, false]:
		var start: float = board._map_walk_phase(mover)
		if melee:
			board._anim_melee(mover, target, "fire")
		else:
			board._anim_cast(mover, target, "fire")
		await get_tree().create_timer(0.10).timeout
		assert(board._map_walk_phase(mover) == start and mover.anim_offset != Vector2.ZERO)
		await get_tree().create_timer(0.60).timeout
		assert(board._map_walk_phase(mover) > start and mover.anim_offset == Vector2.ZERO)
	for spirit in [mover.spirit, target.spirit, LegacySpirit.new()]:
		var slot: Control = board._battle_info_icon(spirit, 60)
		add_child(slot)
		var icon := slot.get_child(0) as TextureRect
		await get_tree().create_timer(0.25).timeout
		if spirit is Summoner:
			assert(icon.texture is AnimatedTexture and icon.texture.get_width() == 128)
		elif spirit == target.spirit:
			assert(icon.get_child(0).elapsed > 0.0)
		else:
			assert(icon.position.y < 0.0)
		slot.queue_free()

## 배경 맵 전체의 시계(참전자·비참전자, 양 진영)를 검사한다.
func _assert_map_idle_held(board: Node, phases: Dictionary) -> void:
	for entry in phases:
		var u: BattleUnit = entry
		assert(is_equal_approx(u.idle_time(board.time), phases[u]))


func _verify_popup_skip(board: Node, mover: BattleUnit, target: BattleUnit) -> void:
	var previous_speed := Engine.time_scale
	for speed in [1.0, 2.0, 3.0]:
		Engine.time_scale = speed
		var phases := {}
		for entry in board.units:
			var u: BattleUnit = entry
			phases[u] = u.idle_time(board.time)
		# 기존 맵 공격 정지와 팝업 정지의 중첩도 검증한다.
		mover.hold_idle(true, board.time)
		var duel: DuelView = board._open_duel(target, mover, Color.WHITE, Color.WHITE)
		mover.hold_idle(false, board.time)
		await get_tree().create_timer(0.1).timeout
		_assert_map_idle_held(board, phases)
		var tap := InputEventScreenTouch.new()
		tap.pressed = true
		duel._input(tap)
		_assert_map_idle_held(board, phases)
		await duel.finish()
		await get_tree().process_frame
		await get_tree().create_timer(0.1).timeout
		for entry in phases:
			var u: BattleUnit = entry
			assert(u.idle_time(board.time) > phases[u])
	Engine.time_scale = previous_speed
	print("MAP_POPUP_IDLE_PASS all units, normal/counter/skip")

func _check_popup_windup(duel: DuelView, board: Node, mover: BattleUnit, initial: Texture2D,
		phase: float, other_phase: float, phases: Dictionary) -> void:
	await get_tree().create_timer(0.3).timeout
	assert(duel._sprites[0].texture == initial and duel._idle_paused[0])
	assert(board._map_walk_phase(mover) == phase)
	_assert_map_idle_held(board, phases)
	assert(duel._idle_paused[1] and duel._puppets[1].elapsed == other_phase)

## 1-6은 실제 수호 정령으로 생성한다. 풀·바람의 동반자도 정규 진입 경로를 쓴다.
func _verify_guardian_lifecycle() -> void:
	var stage: Dictionary = GameData.find_node("1-6")["node"]
	var basic := {"type": "attack"}
	var companion_count := 0
	for element in ["fire", "water", "grass", "wind"]:
		GameState.new_game("하린", element)
		GameState.flags["battle_anim"] = true
		GameState.flags["response_mode"] = "defend"
		GameState.cleared_stages = ["1-6"]
		GameState.start_stage(stage)
		for frame in 24:
			await get_tree().process_frame
		var board := get_tree().current_scene
		board.tut_queue.clear()
		board._show_next_tutorial()
		assert(board._duel_enabled())
		var guardian: BattleUnit = board.guardian_unit
		var player: BattleUnit = board.summoner_unit
		assert(guardian.is_guardian and guardian.spirit.species_id == GameState.GUARDIANS[element])
		assert(guardian.is_active() and not guardian.revealed)
		var before := player.spirit.hp
		board.rng.seed = _seed_below(board._hit_chance(guardian, player, basic, true) / 100.0)
		await board._perform(guardian, basic, player)
		assert(player.spirit.hp < before)

		var companion: BattleUnit = board.companion_unit
		var attacker := player
		if element in ["grass", "wind"]:
			assert(companion.is_companion and companion.spirit.species_id == "companion_" + element)
			assert(companion.is_active())
			attacker = companion
		else:
			assert(companion == null)

		guardian.spirit.hp = 1
		var response: String = await board._choose_response(attacker, guardian, basic)
		board.rng.seed = _seed_below(board._hit_chance(attacker, guardian, basic, response == "defend") / 100.0)
		await board._perform(attacker, basic, guardian)
		assert(guardian.spirit.hp == 1 and guardian.revealed and guardian.is_active())

		if companion != null:
			companion.spirit.hp = 1
			board.rng.seed = _seed_below(board._hit_chance(guardian, companion, basic, true) / 100.0)
			await board._perform(guardian, basic, companion)
			assert(not companion.is_active() and companion.vanishing)
			companion_count += 1

		board.rng.seed = _seed_below(board._dispel_chance(player, guardian))
		await board._perform(player, {"type": "dispel", "skill_id": "dispel"}, guardian)
		assert(guardian.captured and guardian.vanishing and not guardian.is_active())
		await get_tree().create_timer(0.75).timeout
		assert(is_zero_approx(guardian.fade))
		if companion != null:
			assert(is_zero_approx(companion.fade))
		print("E7_GUARDIAN_LIFECYCLE ", element)
	assert(companion_count == 2)
	print("E7_LIFECYCLE_PASS 4 guardians, 2 companions")


func _seed_below(probability: float) -> int:
	var probe := RandomNumberGenerator.new()
	for candidate in range(1, 256):
		probe.seed = candidate
		if probe.randf() < probability:
			return candidate
	assert(false, "No seed produced the requested result.")
	return 0
