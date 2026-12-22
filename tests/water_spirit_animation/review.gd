extends Control
## Runs seeded casts in the same 1-3 stage UI and real combat flow as the capture.

const Arena = preload("res://assets/battle/bg_water.png")

const CASES := [
	["gatoregg", "basic", 15],
	["gatoregg", "shell_bump", 15],
	["gatoregg", "death_roll", 15],
	["babygator", "basic", 17],
	["babygator", "current_slash", 17],
	["babygator", "jaw_bite", 17],
	["swampgator", "basic", 27],
	["swampgator", "jaw_bite", 27],
	["swampgator", "swamp_crush", 27],
	["minnow", "basic", 15],
	["minnow", "bubble_shot", 15],
	["minnow", "scale_flash", 15],
	["streamserpent", "basic", 17],
	["streamserpent", "bubble_shot", 17],
	["streamserpent", "stream_whip", 17],
	["lightdragon", "basic", 27],
	["lightdragon", "stream_whip", 27],
	["lightdragon", "aqua_beam", 27],
	["tadpole", "basic", 15],
	["tadpole", "tail_flick", 15],
	["tadpole", "headbutt", 15],
	["frogknight", "basic", 17],
	["frogknight", "tongue_lash", 17],
	["frogknight", "frog_slash", 17],
	["froggeneral", "basic", 27],
	["froggeneral", "frog_slash", 27],
	["froggeneral", "lance_charge", 27],
	["jellykid", "basic", 15],
	["jellykid", "jelly_bump", 15],
	["jellykid", "jelly_glow", 15],
	["venomjelly", "basic", 17],
	["venomjelly", "jelly_bump", 17],
	["venomjelly", "venom_sting", 17],
	["jellyking", "basic", 27],
	["jellyking", "venom_sting", 27],
	["jellyking", "jelly_storm", 27],
	["tidesprite", "basic", 17],
	["tsunamisprite", "basic", 27],
	["mistwhale", "mist_breath", 15],
	["abysswhale", "water_lance", 17],
	["oceanwhale", "ocean_song", 27],
	["dewdrop", "basic", 15],
	["mistwhale", "basic", 8],
	["abysswhale", "basic", 17],
	["oceanwhale", "basic", 27],
	["dewdrop", "drop_fall", 15],
	["tidesprite", "water_lance", 17],
	["tidesprite", "tidal_crash", 17],
	["tsunamisprite", "tidal_crash", 27],
	["tsunamisprite", "great_tsunami", 27],
	["mistwhale", "splash", 8],
	["abysswhale", "tidal_crash", 17],
	["oceanwhale", "tidal_crash", 27],
]


func _ready() -> void:
	call_deferred("_record")


func _record() -> void:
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

	var run_misses := "--check-miss" in OS.get_cmdline_user_args()
	var runs := 0
	for data in CASES:
		if "--frog-only" in OS.get_cmdline_user_args() and data[0] not in ["tadpole", "frogknight", "froggeneral"]:
			continue
		if "--gator-only" in OS.get_cmdline_user_args() and data[0] not in ["gatoregg", "babygator", "swampgator"]:
			continue
		if "--fish-only" in OS.get_cmdline_user_args() and data[0] not in ["minnow", "streamserpent", "lightdragon"]:
			continue
		if "--jelly-only" in OS.get_cmdline_user_args() and data[0] not in ["jellykid", "venomjelly", "jellyking"]:
			continue
		if "--whale-skills" in OS.get_cmdline_user_args() and (not data[0].ends_with("whale") or data[1] not in ["mist_breath", "water_lance", "ocean_song"]):
			continue
		if "--wave-basics" in OS.get_cmdline_user_args() and (data[0] not in ["tidesprite", "tsunamisprite"] or data[1] != "basic"):
			continue
		if "--basic-only" in OS.get_cmdline_user_args() and data[1] != "basic":
			continue
		_place_target(board, actor, target, 1 if data[1] in ["basic", "tail_flick", "tongue_lash", "shell_bump", "death_roll", "current_slash", "jaw_bite"] else 2)
		for should_hit in ([true, false] if run_misses else [true]):
			runs += 1
			await _review_attack(board, actor, target, data, should_hit)
	print("WATER_ANIMATION_PASS ", runs)
	if "--check-popups" in OS.get_cmdline_user_args():
		await _check_popups()
	get_tree().quit()


func _place_target(board: Node, actor: BattleUnit, target: BattleUnit, distance: int) -> void:
	for y in range(board.grid.rows):
		for x in range(board.grid.cols):
			var cell := Vector2i(x, y)
			if board.grid.distance(actor.cell, cell) == distance and board.grid.is_walkable(cell) and not board._occupied(actor).has(cell):
				target.cell = cell
				target.draw_pos = board.grid.to_pixel(cell)
				return
	assert(false, "Missing empty tile at requested distance")


func _review_attack(board: Node, actor: BattleUnit, target: BattleUnit, data: Array, should_hit: bool) -> void:
	var species: String = data[0]
	var skill: String = data[1]
	actor.spirit = Spirit.create(species, 1)
	actor.spirit.level = int(data[2])
	actor.spirit.full_heal()
	var opponent := "glowfairy" if "--air-target" in OS.get_cmdline_user_args() else "torchimp"
	target.spirit = Spirit.create(opponent, 1)
	target.spirit.level = 47
	target.spirit.full_heal()
	target.spirit.mp = 0
	for unit in [actor, target]:
		unit.alive = true
		unit.status = ""
		unit.status_turns = 0
	board._select_unit(actor)
	assert(skill == "basic" or skill in actor.spirit.known_skills())
	if species == "tadpole" and skill == "headbutt":
		assert(GameData.skills[skill]["name"] == "박치기")
	if species == "frogknight" and skill == "tongue_lash":
		assert(GameData.skills[skill]["name"] == "혀 채찍")
	var action := {"type": "attack"} if data[1] == "basic" else {"type": "skill", "skill_id": skill}
	var clip := GameData.spirit_preview_cast(actor.spirit, action)
	assert(not clip.is_empty() and (not clip.has("effect") or ResourceLoader.exists(clip["effect_path"])))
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
	print("WATER_ANIMATION_CHAPTER ", species, "/", skill, " hit=", should_hit, " frame=", Engine.get_process_frames())
	await get_tree().create_timer(0.28).timeout
	var before := target.spirit.hp
	var mp_before := actor.spirit.mp
	await board._perform(actor, action, target)
	assert((target.spirit.hp < before) == should_hit)
	assert(actor.spirit.mp == mp_before - (0 if skill == "basic" else int(GameData.skills[skill]["mp"])))
	print("WATER_ANIMATION_CASE ", species, "/", skill, " hit=", should_hit,
		" hp=", before, "→", target.spirit.hp, " mp=", mp_before, "→", actor.spirit.mp)
	await get_tree().create_timer(0.18).timeout


func _check_popups() -> void:
	Engine.time_scale = 3.0
	for data in CASES:
		var caster := Spirit.create(data[0], 1)
		caster.level = int(data[2])
		caster.full_heal()
		var opponent := Spirit.create("glowfairy", 1)
		var action := {"type": "attack"} if data[1] == "basic" else {"type": "skill", "skill_id": data[1]}
		var duel := DuelView.open(self, opponent, caster, Arena, Color.WHITE, Color.WHITE)
		assert(duel._sprites[1].flip_h)
		await duel.attack(1, action, Color.WHITE, "", "", false)
		assert(duel._reacted[0] == "miss")
		await duel.show_miss(0)
		await duel.finish()
		duel = DuelView.open(self, opponent, caster, Arena, Color.WHITE, Color.WHITE)
		duel.attack(1, action, Color.WHITE)
		assert(is_instance_valid(duel._sample_layers[1]))
		var press := InputEventScreenTouch.new()
		press.pressed = true
		get_viewport().push_input(press)
		await get_tree().process_frame
		assert(duel.skip and duel._sprites[1].visible and duel._sample_layers[1] == null)
		await duel.finish()
	Engine.time_scale = 1.0
	print("WATER_ANIMATION_POPUP_PASS ", CASES.size() * 2)
