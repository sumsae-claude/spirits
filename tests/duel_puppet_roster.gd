extends Control
## T5: each basic attack and real skill on both sides, at every battle speed.

const Profiles = preload("res://scripts/battle/duel_profiles.gd")
const Sequence = preload("res://scripts/battle/duel_sequence.gd")
const BACKGROUND = preload("res://assets/battle/bg_grass.png")
const SPECIES := ["crimsonfox", "moonmermaid", "flamemage", "earthgiant", "stormhawk", "jellyking"]
const SAMPLE_SKILLS := ["inferno", "moon_song", "fire_ring", "earth_rumble", "air_blade", "jelly_storm"]
const LEVEL := 25
const Pose = DuelPuppet.PoseState

var _cases := 0
var _mixed_cases := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var active := Profiles.V4_RIGS.keys()
	assert(active.size() == SPECIES.size() and active.all(func(id): return id in SPECIES))
	var options := OS.get_cmdline_user_args()
	if "--mixed-only" in options:
		await _verify_mixed()
		get_tree().quit()
		return
	var render_smoke := "--render-smoke" in options
	for speed in ([1] if render_smoke else [1, 2, 3]):
		Engine.time_scale = speed
		for i in SPECIES.size():
			var id: String = SPECIES[i]
			var skills: Array = [SAMPLE_SKILLS[i]] if render_smoke else (
				[""] + GameData.species[id]["skills"].map(func(entry): return entry["id"]))
			for skill in skills:
				for side in 2:
					await _verify_cast(id, skill, side, true)
					await _verify_cast(id, skill, side, false)
			await _verify_skip(id, SAMPLE_SKILLS[i], speed % 2)
			if speed == 1:
				await _verify_removal(id, SAMPLE_SKILLS[i])
			print("T5_SPIRIT_PASS ", id, " speed=", speed)
	Engine.time_scale = 1.0
	await _verify_fallback()
	await _verify_mixed()
	assert(_cases == (24 if render_smoke else 216))
	print("T5_ROSTER_PASS ", _cases, " casts")
	get_tree().quit()


func _verify_cast(id: String, skill_id: String, side: int, hit: bool) -> void:
	var evolve_at := int(GameData.species[id].get("evolve_level", 0))
	var test_level := mini(LEVEL, evolve_at - 1) if evolve_at > 0 else LEVEL
	var left := Spirit.create(id, test_level)
	var right := Spirit.create(id, test_level)
	assert(left.species_id == id)
	var defender := right if side == 0 else left
	var attacker := left if side == 0 else right
	var skill: Dictionary = GameData.skills.get(skill_id, {})
	var action := {"type": "attack"} if skill_id.is_empty() else {"type": "skill", "skill_id": skill_id}
	var duel := DuelView.open(self, left, right, BACKGROUND, Color.WHITE, Color.WHITE)
	duel.set_header(left.display_name(), right.display_name())
	var actor := duel._puppets[side]
	var target := duel._puppets[1 - side]
	assert(actor != null and target != null)
	assert(actor.mat != target.mat)
	assert(actor.facing == (1.0 if side == 0 else -1.0))
	assert(duel._sprites[side].flip_h == ((side == 1) != (id == "stormhawk")))
	# Floating spirits visibly move before they take an action.
	await get_tree().create_timer(0.13).timeout
	if id in ["moonmermaid", "flamemage", "stormhawk", "jellyking"]:
		assert(absf(actor.mat.get_shader_parameter("travel_px").y) > 0.5)
	var before := defender.hp
	var label: Label = duel._hp_labels[1 - side]
	var hp_text := label.text
	var evidence := {}
	_watch_impact(duel, side, hit, label, hp_text, evidence)
	var element := str(skill.get("element", attacker.element()))
	await duel.attack(side, action, GameData.element_color(element), str(skill.get("fx", "")),
		str(skill.get("name", "")), hit)
	await get_tree().process_frame
	assert(evidence.has(Pose.WINDUP) and evidence.has(Pose.ATTACK) and evidence.has(Pose.RECOIL))
	assert(bool(evidence.get("frozen", false)) == (id == "crimsonfox" and hit))
	if id == "stormhawk":
		assert(bool(evidence.get("swoop", false)) == (skill_id != "tempest"))
	assert(defender.hp == before and label.text == hp_text)
	assert(duel._reacted[1 - side] == ("hit" if hit else "miss"))
	assert(target.state == (Pose.HIT if hit else Pose.DODGE))
	assert(target.flash > 0.0 if hit else target.flash == 0.0)
	assert(evidence.has("impact") and evidence.has("ghost") == (id == "crimsonfox"))

	if hit:
		var power := int(skill.get("power", BattleLogic.BASIC_ATTACK_POWER))
		var damage := BattleLogic.calc_damage(attacker, defender, power, element)
		defender.hp = maxi(0, before - damage)
		await duel.show_hit(1 - side, damage, defender.hp)
		assert(defender.hp < before and label.text.begins_with("HP %d/" % defender.hp))
	else:
		await duel.show_miss(1 - side)
		assert(target.flash == 0.0 and defender.hp == before and label.text == hp_text)
	assert(actor.state == Pose.IDLE and target.state == Pose.IDLE)
	assert(duel._reacted[1 - side] == "")
	assert(duel._sprites[side].position == duel._home[side])
	assert(duel._sprites[1 - side].position == duel._home[1 - side])
	await duel.finish()
	await get_tree().process_frame
	assert(not is_instance_valid(duel))
	_cases += 1


func _watch_impact(duel: DuelView, side: int, hit: bool, label: Label,
		hp_before: String, evidence: Dictionary) -> void:
	var actor := duel._puppets[side]
	var target := duel._puppets[1 - side]
	var center: Vector2 = duel._home[1 - side] + duel._sprites[1 - side].pivot_offset
	var risen := false
	# Covers the full windup and travel, then stops when the effect begins its finale.
	for frame in 240:
		await get_tree().process_frame
		evidence[actor.state] = true
		assert(actor.travel.is_finite() and actor.pose.is_finite() and target.travel.is_finite())
		if actor.state == Pose.ATTACK:
			risen = risen or actor.travel.y < -5.0
			if risen and actor.travel_goal.y > 0.0 and actor.velocity.y > 0.0:
				evidence["swoop"] = true
		for layer in duel._field.get_children():
			if layer is TextureRect and layer not in duel._sprites and layer.texture == duel._sprites[side].texture:
				assert(layer.material != actor.mat and layer.modulate.a > 0.0 and layer.modulate.a < 1.0)
				evidence["ghost"] = true
			if layer.get_child_count() == 0:
				continue
			var effect := layer.get_child(0) as Sequence
			if effect == null or effect.progress < effect.impact_time:
				continue
			var start: Vector2 = duel._home[side] + duel._sprites[side].pivot_offset
			assert(effect.origin == start)
			assert(effect.sheet == (preload("res://assets/battle/vfx/fire_v3_sheet.png") if duel._fighters[side].species_id == "crimsonfox" else null))
			if effect.puppet_impact:
				assert(effect.target == (center if hit else center + Vector2(effect.facing * 62.0, 40.0)))
			else:
				assert(effect.target == center and effect.hit == hit)
			assert(target.state == (Pose.HIT if hit else Pose.DODGE))
			assert(label.text == hp_before)
			evidence["frozen"] = actor.frozen
			evidence["impact"] = true
			return


func _verify_skip(id: String, skill_id: String, side: int) -> void:
	var left := Spirit.create(id, 16)
	var right := Spirit.create(id, 16)
	var duel := DuelView.open(self, left, right, BACKGROUND, Color.WHITE, Color.WHITE)
	_skip_during_release(duel, side)
	await duel.attack(side, {"type": "skill", "skill_id": skill_id}, Color.WHITE)
	assert(duel.skip)
	for puppet in duel._puppets:
		assert(puppet.travel == Vector2.ZERO and puppet.pose == Vector3.ZERO and puppet.flash == 0.0)
		assert(puppet.mat.get_shader_parameter("travel_px") == Vector2.ZERO and not puppet.is_processing())
	await duel.finish()
	await get_tree().process_frame
	assert(not is_instance_valid(duel))


func _skip_during_release(duel: DuelView, side: int) -> void:
	for frame in 120:
		await get_tree().process_frame
		if duel._puppets[side].state == Pose.ATTACK:
			var tap := InputEventScreenTouch.new()
			tap.pressed = true
			duel._input(tap)
			return


func _verify_removal(id: String, skill_id: String) -> void:
	var left := Spirit.create(id, 16)
	var right := Spirit.create(id, 16)
	var duel := DuelView.open(self, left, right, BACKGROUND, Color.WHITE, Color.WHITE)
	await duel.attack(0, {"type": "skill", "skill_id": skill_id}, Color.WHITE)
	var sprite: TextureRect = duel._sprites[1]
	await duel.show_hit(1, right.hp, 0)
	assert(sprite.modulate.a > 0.0 and sprite.modulate.a < 1.0)
	await get_tree().create_timer(0.20).timeout
	assert(sprite.modulate.a == 0.0)
	await duel.finish()
	await get_tree().process_frame
	assert(not is_instance_valid(duel) and not is_instance_valid(sprite))


func _verify_fallback() -> void:
	for left_id in ["dewdrop", "jellyking"]:
		var left := Spirit.create(left_id, 5)
		var right := Spirit.create("ashfox", 5)
		var duel := DuelView.open(self, left, right, null, Color.WHITE, Color.WHITE)
		assert((duel._puppets[0] == null) == (left_id == "dewdrop") and duel._puppets[1] == null)
		await duel.attack(0, {"type": "attack"}, Color.WHITE, "", "", false)
		assert(duel._reacted[1] == "")
		await duel.show_miss(1)
		await duel.finish()


func _verify_mixed() -> void:
	var mage := Summoner.create_summoner("카일", "fire", 16)
	var mermaid := Spirit.create("moonmermaid", 16)
	for side in 2:
		for hit in [true, false]:
			await _verify_mixed_cast(mage, mermaid, {"type": "sskill", "skill_id": "fire_bolt"}, side, hit)
	var borrower := Spirit.create("ashfox", 5)
	for hit in [true, false]:
		await _verify_mixed_cast(borrower, mermaid, {"type": "skill", "skill_id": "foxfire_dance"}, 0, hit)
	var support := DuelView.open(self, mage, mermaid, BACKGROUND, Color.WHITE, Color.WHITE)
	var hp_label := support._hp_labels[1] as Label
	var initial_hp := hp_label.text
	await support.attack(0, {"type": "sskill", "skill_id": "heal_light"}, Color.WHITE)
	assert(support._reacted[1] == "" and support._puppets[1].flash == 0.0 and hp_label.text == initial_hp)
	await support.finish()
	assert(_mixed_cases == 6)
	print("T6_MIXED_PASS summon hit/miss/support, borrowed V3 sheet")


func _verify_mixed_cast(caster: Spirit, defender: Spirit, action: Dictionary, side: int, hit: bool) -> void:
	var duel := DuelView.open(self, caster if side == 0 else defender, defender if side == 0 else caster,
		BACKGROUND, Color.WHITE, Color.WHITE)
	var receiver := 1 - side
	var puppet := duel._puppets[receiver]
	var label := duel._hp_labels[receiver] as Label
	var initial_hp := label.text
	assert(duel._puppets[side] == null and duel._sprites[side].material == null and puppet != null)
	await duel.attack(side, action, Color.WHITE, "", "", hit)
	assert(duel._reacted[receiver] == ("hit" if hit else "miss"), "Reaction must begin at impact.")
	assert(puppet.state == (Pose.HIT if hit else Pose.DODGE))
	var has_sheet: bool = action["type"] == "skill"
	assert((duel._prof[side]["name"] == "fox_flame") == has_sheet)
	var effect: Sequence
	for layer in duel._field.get_children():
		if layer.get_child_count() > 0 and layer.get_child(0) is Sequence:
			effect = layer.get_child(0) as Sequence
			break
	assert(effect != null and effect.progress >= effect.impact_time)
	assert((effect.sheet != null) == has_sheet and effect.puppet_impact != has_sheet)
	if not has_sheet and not hit:
		var center: Vector2 = duel._home[receiver] + duel._sprites[receiver].pivot_offset
		assert(effect.target == center + Vector2(effect.facing * 62.0, 40.0))
	assert(puppet.mat == duel._sprites[receiver].material and label.text == initial_hp)
	if hit:
		await duel.show_hit(receiver, 3, defender.hp - 3)
		assert(label.text.begins_with("HP %d/" % (defender.hp - 3)))
	else:
		await duel.show_miss(receiver)
		assert(label.text == initial_hp and puppet.flash == 0.0)
	await duel.finish()
	await get_tree().process_frame
	assert(not is_instance_valid(duel))
	_mixed_cases += 1
