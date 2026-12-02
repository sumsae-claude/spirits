extends Control
## T4: six spirits, their basic attacks and unlocked skills, with a hit and a miss per action.

const Profiles = preload("res://scripts/battle/duel_profiles.gd")
const Sequence = preload("res://scripts/battle/duel_sequence.gd")
const BACKGROUND = preload("res://assets/battle/bg_grass.png")
const SPECIES := ["crimsonfox", "moonmermaid", "flamemage", "earthgiant", "stormhawk", "jellyking"]
const LEVEL := 25
const Pose = DuelPuppet.PoseState

var _cases := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var active := Profiles.V4_RIGS.keys()
	assert(active.size() == SPECIES.size() and active.all(func(id): return id in SPECIES))
	for id in SPECIES:
		for skill in [""] + GameData.species[id]["skills"].map(func(entry): return entry["id"]):
			await _verify_cast(id, skill, 0, true)
			await _verify_cast(id, skill, 1, false)
		print("T4_SPIRIT_PASS ", id)
	await _verify_fallback()
	print("T4_ROSTER_PASS ", _cases, " casts")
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
	var synced := id != "crimsonfox" or not skill_id.is_empty()
	_watch_impact(duel, side, hit, synced, evidence)
	var element := str(skill.get("element", attacker.element()))
	await duel.attack(side, action, GameData.element_color(element), str(skill.get("fx", "")),
		str(skill.get("name", "")), hit)
	await get_tree().process_frame
	assert(evidence.has(Pose.WINDUP) and evidence.has(Pose.ATTACK) and evidence.has(Pose.RECOIL))
	if id == "stormhawk":
		assert(bool(evidence.get("swoop", false)) == (skill_id != "tempest"))
	assert(defender.hp == before and label.text == hp_text)
	if synced:
		assert(duel._reacted[1 - side] == ("hit" if hit else "miss"))
		assert(target.state == (Pose.HIT if hit else Pose.DODGE))
		assert(target.flash > 0.0 if hit else target.flash == 0.0)
		assert(bool(evidence.get("impact", false)))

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
	await duel.finish()
	_cases += 1


func _watch_impact(duel: DuelView, side: int, hit: bool, synced: bool, evidence: Dictionary) -> void:
	var actor := duel._puppets[side]
	var target := duel._puppets[1 - side]
	var center: Vector2 = duel._home[1 - side] + duel._sprites[1 - side].pivot_offset
	var risen := false
	# Covers the full windup and travel, then stops when the effect begins its finale.
	for frame in 240:
		await get_tree().process_frame
		evidence[actor.state] = true
		if actor.state == Pose.ATTACK:
			risen = risen or actor.travel.y < -5.0
			if risen and actor.travel_goal.y > 0.0 and actor.velocity.y > 0.0:
				evidence["swoop"] = true
		for layer in duel._field.get_children():
			if layer.get_child_count() == 0:
				continue
			var effect := layer.get_child(0) as Sequence
			if effect == null or effect.progress < effect.impact_time:
				continue
			if effect.puppet_impact:
				assert(effect.target == (center if hit else center + Vector2(effect.facing * 62.0, 40.0)))
			if synced:
				assert(target.state == (Pose.HIT if hit else Pose.DODGE))
			evidence["impact"] = true
			return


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
