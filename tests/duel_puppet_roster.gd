extends Control
## Roster regression: each basic attack and real skill on both sides, at every battle speed.

const Profiles = preload("res://scripts/battle/duel_profiles.gd")
const Sequence = preload("res://scripts/battle/duel_sequence.gd")
const BACKGROUND = preload("res://assets/battle/bg_grass.png")
const SPECIES := ["crimsonfox", "moonmermaid", "flamemage", "earthgiant", "stormhawk", "jellyking"]
const SAMPLE_SKILLS := ["inferno", "moon_song", "fire_ring", "earth_rumble", "air_blade", "jelly_storm"]
const E1_SKILLS := {
	"ashfox": "spark",
	"cindernewt": "ember_spit",
	"glowfairy": "glow_dust",
	"emberbear": "magma_maul",
	"firesnake": "fang_strike",
	"goldlion": "golden_roar",
	"abysswhale": "tidal_crash",
	"tadpole": "tail_flick",
	"froggeneral": "lance_charge",
	"gatoregg": "shell_bump",
}
const E2_SKILLS := {
	"swampgator": "swamp_crush",
	"minnow": "bubble_shot",
	"pearlclam": "pearl_shot",
	"frostwolf": "blizzard_howl",
	"flowerfairy": "petal_blade",
	"mudball": "mud_splash",
	"leafkid": "leaf_cut",
	"thornknight": "thorn_lance",
	"stonegate": "ancient_seal",
	"whirlmouse": "gust",
}
const E3_SKILLS := {
	"galemouse": "air_blade",
	"thundereagle": "thunder_dive",
	"fluffball": "fluff_puff",
	"cloudfluff": "cloud_bounce",
	"skyfluff": "sky_fluff_wind",
	"batling": "bat_bite",
	"nightbat": "night_wing",
	"shadowbat": "shadow_dive",
	"babygriffin": "griffin_scratch", "galegriffin": "griffin_swoop", "stormgriffin": "griffin_talon",
	"kingdragonfly": "wing_buzz",
}
# An empty skill is a basic-only species at this evolution stage.
const E4_SKILLS := {
	"emberbean": "", "blazebean": "inferno", "sunbean": "solar_flare",
	"wispimp": "ghost_fire", "dewdrop": "", "tidesprite": "tidal_crash",
	"jellykid": "jelly_bump", "pebble": "", "budling": "seed_missile",
	"mudlump": "mud_hug", "toadstool": "spore_puff", "thundercloud": "zap_kick", "flamemoth": "wing_flare",
}
const E5_SKILLS := {
	"skyfiremoth": "sky_flare", "icefairy": "frost_lullaby", "dragonfly": "wing_buzz",
	"stormdragonfly": "storm_wings", "lavanewt": "lava_breath", "boulder": "quake",
	"mossturtle": "pebble_shot", "oaktortoise": "rock_slam", "rockling": "pebble_toss",
	"rockshell": "shell_slam", "torchimp": "wisp_light", "soulking": "soul_blaze", "matchkid": "match_flick",
}
const E6_SKILLS := {
	"infernomage": "hellfire", "gardenqueen": "garden_bloom", "ginsengsage": "elixir_mist",
	"stormdjinn": "storm_lamp", "windflower": "dancing_gale", "frogknight": "frog_slash",
	"leafwarrior": "leaf_cut", "mantisblade": "mantis_rush", "mistwhale": "splash",
	"streamserpent": "stream_whip", "cloudegg": "egg_roll", "typhoonmouse": "typhoon_tail",
}
const E7_SKILLS := {
	"guardian_fire": "inferno", "guardian_water": "tidal_crash",
	"guardian_grass": "quake", "guardian_wind": "tempest",
	"companion_grass": "thorn_bind", "companion_wind": "gale_volley",
	"heavenfox": "heaven_descent", "volcadrake": "lava_breath",
	"oceanwhale": "ocean_song", "worldtortoise": "worldtree_shell",
}
const E8_SKILLS := {
	"rockfort": "fortress_quake", "lanternfairy": "lantern_blaze", "tsunamisprite": "great_tsunami",
	"venomjelly": "venom_sting", "mudgiant": "mudslide", "babygator": "jaw_bite",
	"lightdragon": "aqua_beam", "breezebird": "", "whitecrane": "white_feather",
	"cloudpegasus": "sky_charge", "galeblade": "gale_slash",
}
const ROLLOUT_SKILLS := {
	"e1": E1_SKILLS, "e2": E2_SKILLS, "e3": E3_SKILLS, "e4": E4_SKILLS,
	"e5": E5_SKILLS, "e6": E6_SKILLS, "e7": E7_SKILLS, "e8": E8_SKILLS,
}
const LEVEL := 25
const Pose = DuelPuppet.PoseState

const LegacySpirit = preload("res://tests/duel_legacy_spirit_fixture.gd")

var _cases := 0
var _mixed_cases := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var active := Profiles.V4_RIGS.keys()
	var samples := {}
	for i in SPECIES.size():
		samples[SPECIES[i]] = SAMPLE_SKILLS[i]
	for batch in ROLLOUT_SKILLS.values():
		samples.merge(batch)
	assert(active.size() == samples.size() and active.all(func(id): return samples.has(id)))
	var options := OS.get_cmdline_user_args()
	if "--mixed-only" in options:
		await _verify_mixed()
		get_tree().quit()
		return
	var render_batch := {}
	for batch in ROLLOUT_SKILLS:
		if "--render-" + batch in options:
			render_batch = ROLLOUT_SKILLS[batch]
			break
	var render_wings := "--render-wings" in options
	var render_smoke := not render_batch.is_empty() or render_wings or "--render-smoke" in options
	for speed in ([1] if render_smoke else [1, 2, 3]):
		Engine.time_scale = speed
		for id in samples:
			if render_wings and not Profiles.V4_RIGS[id].has("wing_amplitude"):
				continue
			if not render_batch.is_empty() and not render_batch.has(id):
				continue
			var sample: String = samples[id]
			var known: Array = GameData.species[id]["skills"].map(func(entry): return entry["id"])
			assert(sample.is_empty() or sample in known)
			var skills: Array = [""]
			if not render_smoke:
				skills.append_array(known)
			elif not sample.is_empty():
				skills.append(sample)
			for skill in skills:
				for side in 2:
					await _verify_cast(id, skill, side, true)
					await _verify_cast(id, skill, side, false)
			await _verify_skip(id, sample, speed % 2)
			if speed == 1:
				await _verify_removal(id, sample)
			print("T5_SPIRIT_PASS ", id, " speed=", speed)
	Engine.time_scale = 1.0
	await _verify_fallback()
	await _verify_mixed()
	var expected_casts := 3048
	if not render_batch.is_empty():
		expected_casts = 8 * render_batch.size() - 4 * render_batch.values().count("")
	elif render_smoke:
		expected_casts = 72 if render_wings else 736
	assert(_cases == expected_casts)
	print("T5_ROSTER_PASS ", _cases, " casts")
	get_tree().quit()


static func review_spirit(id: String) -> Spirit:
	var evolve_at := int(GameData.species[id].get("evolve_level", 0))
	var spirit := Spirit.create(id, mini(LEVEL, evolve_at - 1) if evolve_at > 0 else LEVEL)
	assert(spirit.species_id == id)
	return spirit


func _verify_cast(id: String, skill_id: String, side: int, hit: bool) -> void:
	var left := review_spirit(id)
	var right := review_spirit(id)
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
	var faces_left := bool(Profiles.puppet_for(attacker).get("portrait_faces_left", false))
	assert(duel._sprites[side].flip_h == ((side == 1) != faces_left))
	# Both sprites hold their resting pose until the first action.
	await get_tree().create_timer(0.13).timeout
	assert(actor.elapsed == 0.0 and target.elapsed == 0.0)
	for puppet in duel._puppets:
		assert(puppet.mat.get_shader_parameter("travel_px") == Vector2.ZERO)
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
	var vfx := Profiles.resolve(attacker, action)
	assert(bool(evidence.get("frozen", false)) == (hit and float(vfx["hitstop"]) > 0.0))
	if id.begins_with("guardian_"):
		assert(float(evidence["windup_seconds"]) >= (0.38 if skill_id.is_empty() else 0.46))
		_verify_guardian_launch(id, evidence["launch"])
	if id == "stormhawk":
		assert(bool(evidence.get("swoop", false)) == (skill_id != "tempest"))
	assert(defender.hp == before and label.text == hp_text)
	assert(duel._reacted[1 - side] == ("hit" if hit else "miss"))
	assert(target.state == (Pose.HIT if hit else Pose.DODGE))
	assert(target.flash > 0.0 if hit else target.flash == 0.0)
	assert(evidence.has("impact") and evidence.has("ghost") == (int(vfx["afterimage"]) > 0))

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


func _verify_guardian_launch(id: String, launch: Vector2) -> void:
	match id:
		"guardian_fire":
			assert(launch.x > 18.0 and launch.y > -5.0)
		"guardian_water":
			assert(launch.x > 12.0 and launch.y < -7.0 and launch.y > -18.0)
		"guardian_grass":
			assert(launch.x > 26.0 and launch.y > -6.0)
		"guardian_wind":
			assert(launch.y < -19.0)


func _watch_impact(duel: DuelView, side: int, hit: bool, label: Label,
		hp_before: String, evidence: Dictionary) -> void:
	var actor := duel._puppets[side]
	var target := duel._puppets[1 - side]
	var center: Vector2 = duel._home[1 - side] + duel._sprites[1 - side].pivot_offset
	var idle_phase := actor.elapsed
	var target_idle_phase := target.elapsed
	var risen := false
	# Covers the full windup and travel, then stops when the effect begins its finale.
	for frame in 240:
		await get_tree().process_frame
		if actor.state in [Pose.WINDUP, Pose.ATTACK, Pose.RECOIL]:
			assert(actor.idle_paused and actor.elapsed == idle_phase)
		assert(target.idle_paused and target.elapsed == target_idle_phase)
		evidence[actor.state] = true
		assert(actor.travel.is_finite() and actor.pose.is_finite() and target.travel.is_finite())
		if actor.state == Pose.ATTACK:
			if not evidence.has("launch"):
				evidence["launch"] = actor.travel_goal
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
			evidence["windup_seconds"] = effect.seconds * effect.release_start
			var start: Vector2 = duel._home[side] + duel._sprites[side].pivot_offset
			assert(effect.origin == start)
			var sheet := str(duel._prof[side]["sheet"])
			assert(effect.sheet == (load(sheet) if not sheet.is_empty() else null))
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
	var left := review_spirit(id)
	var right := review_spirit(id)
	var duel := DuelView.open(self, left, right, BACKGROUND, Color.WHITE, Color.WHITE)
	_skip_during_release(duel, side)
	var action := {"type": "attack"} if skill_id.is_empty() else {"type": "skill", "skill_id": skill_id}
	await duel.attack(side, action, Color.WHITE)
	assert(duel.skip)
	for puppet in duel._puppets:
		assert(puppet.travel == Vector2.ZERO and puppet.pose == Vector3.ZERO and puppet.flash == 0.0)
		assert(puppet.mat.get_shader_parameter("travel_px") == Vector2.ZERO and not puppet.is_processing())
		if Profiles.V4_RIGS[id].has("wing_amplitude"):
			assert(is_zero_approx(float(puppet.mat.get_shader_parameter("wing_angle"))))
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
	var left := review_spirit(id)
	var right := review_spirit(id)
	var duel := DuelView.open(self, left, right, BACKGROUND, Color.WHITE, Color.WHITE)
	var action := {"type": "attack"} if skill_id.is_empty() else {"type": "skill", "skill_id": skill_id}
	await duel.attack(0, action, Color.WHITE)
	var sprite: TextureRect = duel._sprites[1]
	await duel.show_hit(1, right.hp, 0)
	assert(sprite.modulate.a > 0.0 and sprite.modulate.a < 1.0)
	await get_tree().create_timer(0.20).timeout
	assert(sprite.modulate.a == 0.0)
	await duel.finish()
	await get_tree().process_frame
	assert(not is_instance_valid(duel) and not is_instance_valid(sprite))


func _verify_fallback() -> void:
	var legacy := LegacySpirit.new()
	for left in [legacy, Spirit.create("jellyking", 5)]:
		var right := LegacySpirit.new()
		var duel := DuelView.open(self, left, right, null, Color.WHITE, Color.WHITE)
		assert((duel._puppets[0] == null) == (left == legacy) and duel._puppets[1] == null)
		assert(duel._sprites[1].texture != null and duel._sprites[1].material == null)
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
	var borrower := review_spirit("ashfox")
	var legacy_borrower := LegacySpirit.new()
	for hit in [true, false]:
		for side in 2:
			await _verify_mixed_cast(borrower, mermaid, {"type": "skill", "skill_id": "foxfire_dance"}, side, hit)
		await _verify_mixed_cast(legacy_borrower, mermaid, {"type": "skill", "skill_id": "foxfire_dance"}, 0, hit)
	var support := DuelView.open(self, mage, mermaid, BACKGROUND, Color.WHITE, Color.WHITE)
	var hp_label := support._hp_labels[1] as Label
	var initial_hp := hp_label.text
	await support.attack(0, {"type": "sskill", "skill_id": "heal_light"}, Color.WHITE)
	assert(support._reacted[1] == "" and support._puppets[1].flash == 0.0 and hp_label.text == initial_hp)
	await support.finish()
	assert(_mixed_cases == 10)
	print("T6_MIXED_PASS summon hit/miss/support, borrowed V3 sheet")


func _verify_mixed_cast(caster: Spirit, defender: Spirit, action: Dictionary, side: int, hit: bool) -> void:
	var duel := DuelView.open(self, caster if side == 0 else defender, defender if side == 0 else caster,
		BACKGROUND, Color.WHITE, Color.WHITE)
	var receiver := 1 - side
	var puppet := duel._puppets[receiver]
	var label := duel._hp_labels[receiver] as Label
	var initial_hp := label.text
	var registered := not Profiles.puppet_for(caster).is_empty()
	assert((duel._puppets[side] != null) == registered)
	assert((duel._sprites[side].material != null) == registered and puppet != null)
	var evidence := {}
	if registered:
		assert(caster.species_id == "ashfox" and not duel._puppets[side].mat.get_shader_parameter("tail_enabled"))
		_watch_impact(duel, side, hit, label, initial_hp, evidence)
	await duel.attack(side, action, Color.WHITE, "", "", hit)
	if registered:
		await get_tree().process_frame
		assert(evidence.has("impact"))
		assert(evidence.has("ghost") == (int(duel._prof[side]["afterimage"]) > 0))
		assert(bool(evidence.get("frozen", false)) == hit)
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
