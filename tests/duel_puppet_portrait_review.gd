extends Control
## Check the real portrait regions that must stay intact through poses and both facings.

const Profiles = preload("res://scripts/battle/duel_profiles.gd")
# A 112 px game portrait appears 56 px wide on a 360 px viewport.
const PHONE_PORTRAIT_WIDTH := 56
const WIDTH := 144
const PADDING := 26
const BG := Color("#171a25")
const SAMPLE_UV := {
	"moonmermaid": {
		"face": Rect2(0.49, 0.15, 0.12, 0.12), "staff": Rect2(0.74, 0.07, 0.16, 0.24)},
	"flamemage": {
		"face": Rect2(0.45, 0.31, 0.16, 0.16), "staff": Rect2(0.65, 0.32, 0.10, 0.24)},
	"earthgiant": {"body": Rect2(0.0, 0.0, 1.0, 1.0)},
	"stormhawk": {
		"face": Rect2(0.22, 0.38, 0.17, 0.18), "talons": Rect2(0.22, 0.63, 0.27, 0.15)},
	"jellyking": {
		"eyes": Rect2(0.41, 0.28, 0.23, 0.09), "crown": Rect2(0.24, 0.06, 0.48, 0.19)},
	"ashfox": {"face": Rect2(0.08, 0.50, 0.23, 0.19)},
	"cindernewt": {"face": Rect2(0.08, 0.42, 0.27, 0.18)},
	"glowfairy": {"face": Rect2(0.15, 0.29, 0.30, 0.24)},
	"emberbear": {"face": Rect2(0.63, 0.24, 0.31, 0.24)},
	"firesnake": {"body": Rect2(0.0, 0.0, 1.0, 1.0)},
	"goldlion": {"face": Rect2(0.08, 0.30, 0.27, 0.26)},
	"abysswhale": {"face": Rect2(0.62, 0.17, 0.33, 0.34)},
	"tadpole": {"face": Rect2(0.06, 0.55, 0.46, 0.25)},
	"froggeneral": {
		"face": Rect2(0.38, 0.26, 0.31, 0.23), "lance": Rect2(0.04, 0.05, 0.25, 0.91)},
	"gatoregg": {"body": Rect2(0.0, 0.0, 1.0, 1.0)},
	"swampgator": {
		"head": Rect2(0.10, 0.06, 0.53, 0.47), "armor": Rect2(0.10, 0.48, 0.62, 0.36)},
	"minnow": {"face": Rect2(0.04, 0.32, 0.44, 0.32)},
	"pearlclam": {"body": Rect2(0.0, 0.0, 1.0, 1.0)},
	"frostwolf": {
		"head": Rect2(0.04, 0.37, 0.49, 0.39), "paws": Rect2(0.07, 0.77, 0.86, 0.19)},
	"flowerfairy": {"face_and_crown": Rect2(0.48, 0.02, 0.36, 0.51)},
	"mudball": {"face": Rect2(0.19, 0.49, 0.45, 0.27)},
	"leafkid": {"face": Rect2(0.15, 0.38, 0.41, 0.34),
		"head_leaf": Rect2(0.20, 0.07, 0.45, 0.34), "hands_and_feet": Rect2(0.27, 0.65, 0.37, 0.29)},
	"thornknight": {"armor_and_weapon": Rect2(0.03, 0.11, 0.69, 0.78)},
	"stonegate": {"body": Rect2(0.0, 0.0, 1.0, 1.0)},
	"whirlmouse": {"face_and_ears": Rect2(0.04, 0.29, 0.65, 0.53)},
}
const E3_SAMPLES := {
	"galemouse": {
		"face_and_ear": Rect2(0.035, 0.42, 0.49, 0.39), "paws": Rect2(0.12, 0.63, 0.63, 0.27)},
	"thundereagle": {
		"face": Rect2(0.13, 0.29, 0.31, 0.25), "claws": Rect2(0.15, 0.65, 0.32, 0.23),
		"medallion": Rect2(0.28, 0.52, 0.14, 0.13)},
	"fluffball": {"face": Rect2(0.21, 0.34, 0.33, 0.24), "leaf_root": Rect2(0.46, 0.18, 0.14, 0.14)},
	"cloudfluff": {
		"face": Rect2(0.46, 0.29, 0.31, 0.23), "forehead": Rect2(0.51, 0.06, 0.21, 0.23),
		"brooch": Rect2(0.57, 0.50, 0.14, 0.19)},
	"skyfluff": {
		"face": Rect2(0.44, 0.28, 0.26, 0.21), "diadem": Rect2(0.29, 0.06, 0.38, 0.22),
		"brooch": Rect2(0.38, 0.46, 0.17, 0.18)},
	"batling": {"face": Rect2(0.31, 0.42, 0.30, 0.26), "ear_roots": Rect2(0.22, 0.35, 0.46, 0.17)},
	"nightbat": {"face": Rect2(0.19, 0.38, 0.27, 0.25), "wing_root": Rect2(0.48, 0.38, 0.17, 0.25)},
	"shadowbat": {
		"face": Rect2(0.31, 0.34, 0.26, 0.26), "horns": Rect2(0.32, 0.20, 0.34, 0.22),
		"brooch": Rect2(0.38, 0.48, 0.19, 0.18)},
	"kingdragonfly": {
		"eyes": Rect2(0.22, 0.53, 0.26, 0.21),
		"wing_roots": Rect2(0.41, 0.42, 0.19, 0.24)},
}

const E4_SAMPLES := {
	"emberbean": {"face_and_shell": Rect2(0.27, 0.48, 0.41, 0.34)},
	"blazebean": {"eyes_and_fists": Rect2(0.22, 0.53, 0.62, 0.29)},
	"sunbean": {"face": Rect2(0.33, 0.40, 0.40, 0.22), "beads": Rect2(0.36, 0.64, 0.34, 0.16)},
	"wispimp": {"face": Rect2(0.32, 0.55, 0.32, 0.18)},
	"dewdrop": {"eyes": Rect2(0.30, 0.48, 0.19, 0.10), "shell": Rect2(0.50, 0.49, 0.32, 0.34)},
	"tidesprite": {"face": Rect2(0.53, 0.35, 0.26, 0.23), "hands": Rect2(0.32, 0.39, 0.50, 0.15)},
	"jellykid": {"cap_and_face": Rect2(0.29, 0.09, 0.49, 0.45)},
	"pebble": {"face_and_feet": Rect2(0.32, 0.48, 0.47, 0.36)},
	"budling": {"face_and_bud": Rect2(0.36, 0.09, 0.41, 0.48)},
	"mudlump": {"face": Rect2(0.29, 0.30, 0.30, 0.32), "ground": Rect2(0.12, 0.85, 0.76, 0.08)},
	"toadstool": {"face_and_cap": Rect2(0.23, 0.13, 0.69, 0.49), "feet": Rect2(0.25, 0.85, 0.48, 0.13)},
	"thundercloud": {"face_and_bolt": Rect2(0.22, 0.21, 0.37, 0.42)},
	"flamemoth": {"face_and_chest": Rect2(0.23, 0.37, 0.24, 0.23)},
}

const E5_SAMPLES := {
	"skyfiremoth": {
		"face": Rect2(0.21, 0.32, 0.23, 0.24), "charms": Rect2(0.08, 0.67, 0.85, 0.20),
		"wing_pattern": Rect2(0.64, 0.38, 0.19, 0.14)},
	"icefairy": {"face": Rect2(0.38, 0.22, 0.23, 0.23), "crystal_wing": Rect2(0.61, 0.09, 0.27, 0.48)},
	"dragonfly": {"eye_and_root": Rect2(0.19, 0.37, 0.28, 0.27)},
	"stormdragonfly": {"eyes": Rect2(0.13, 0.48, 0.24, 0.26), "lightning_wing": Rect2(0.56, 0.13, 0.29, 0.46)},
	"lavanewt": {"face_and_plates": Rect2(0.07, 0.38, 0.43, 0.35), "claws": Rect2(0.08, 0.73, 0.82, 0.22)},
	"boulder": {"eyes_and_center": Rect2(0.44, 0.32, 0.34, 0.45), "feet": Rect2(0.24, 0.78, 0.59, 0.18)},
	"mossturtle": {"face": Rect2(0.08, 0.37, 0.26, 0.32), "shell": Rect2(0.49, 0.45, 0.39, 0.29)},
	"oaktortoise": {"face": Rect2(0.10, 0.50, 0.32, 0.30), "roots": Rect2(0.45, 0.31, 0.34, 0.41)},
	"rockling": {"face_and_stone": Rect2(0.20, 0.35, 0.56, 0.60)},
	"rockshell": {"head": Rect2(0.07, 0.45, 0.37, 0.28), "feet": Rect2(0.18, 0.77, 0.67, 0.18)},
	"torchimp": {"face": Rect2(0.22, 0.36, 0.48, 0.24), "hand_and_torch": Rect2(0.69, 0.33, 0.20, 0.21)},
	"soulking": {"face_and_crown": Rect2(0.36, 0.18, 0.29, 0.40), "hand": Rect2(0.11, 0.36, 0.25, 0.21)},
	"matchkid": {"face": Rect2(0.22, 0.30, 0.38, 0.22), "match_and_hand": Rect2(0.17, 0.22, 0.14, 0.48)},
}

const E6_SAMPLES := {
	"infernomage": {"face_and_headpiece": Rect2(0.33, 0.16, 0.26, 0.30),
		"staff_and_hand": Rect2(0.63, 0.04, 0.32, 0.58)},
	"gardenqueen": {"face_and_crown": Rect2(0.47, 0.06, 0.23, 0.27),
		"staff_and_hands": Rect2(0.43, 0.23, 0.47, 0.25)},
	"ginsengsage": {"face_and_berries": Rect2(0.37, 0.04, 0.30, 0.48),
		"staff_and_hand": Rect2(0.15, 0.18, 0.18, 0.70)},
	"stormdjinn": {"face_and_cuffs": Rect2(0.28, 0.20, 0.62, 0.42),
		"gold_belt": Rect2(0.29, 0.58, 0.49, 0.13)},
	"windflower": {"face_and_stamens": Rect2(0.30, 0.05, 0.31, 0.41)},
	"frogknight": {"face": Rect2(0.25, 0.18, 0.39, 0.32), "sword_and_grip": Rect2(0.04, 0.10, 0.29, 0.46)},
	"leafwarrior": {"face": Rect2(0.30, 0.32, 0.23, 0.22),
		"sword_and_shield": Rect2(0.05, 0.31, 0.87, 0.48)},
	"mantisblade": {"eye_and_blades": Rect2(0.04, 0.34, 0.90, 0.48)},
	"mistwhale": {"eye_and_belly": Rect2(0.05, 0.37, 0.47, 0.46)},
	"streamserpent": {"face_and_horns": Rect2(0.10, 0.05, 0.46, 0.40),
		"belly_band": Rect2(0.14, 0.39, 0.43, 0.46)},
	"cloudegg": {"shell_and_crack": Rect2(0.23, 0.16, 0.56, 0.53)},
	"typhoonmouse": {"face_and_headpiece": Rect2(0.12, 0.30, 0.43, 0.42)},
}

const E7_SAMPLES := {
	"guardian_fire": {"face_and_crown": Rect2(0.29, 0.04, 0.43, 0.59),
		"necklace_and_paws": Rect2(0.33, 0.64, 0.50, 0.31)},
	"guardian_water": {"face_and_crown": Rect2(0.14, 0.03, 0.47, 0.55),
		"necklace": Rect2(0.27, 0.61, 0.25, 0.23)},
	"guardian_grass": {"antlers_and_face": Rect2(0.21, 0.07, 0.53, 0.28),
		"hooves": Rect2(0.22, 0.70, 0.66, 0.25)},
	"guardian_wind": {"face_and_crown": Rect2(0.22, 0.24, 0.34, 0.33)},
	"companion_grass": {"face": Rect2(0.25, 0.15, 0.38, 0.35),
		"basket": Rect2(0.19, 0.47, 0.28, 0.20), "hand": Rect2(0.68, 0.34, 0.18, 0.18)},
	"companion_wind": {"face": Rect2(0.34, 0.21, 0.30, 0.22),
		"bow_and_string": Rect2(0.61, 0.05, 0.32, 0.70)},
	"heavenfox": {"face_and_jewels": Rect2(0.14, 0.36, 0.35, 0.49),
		"paws": Rect2(0.16, 0.71, 0.53, 0.25)},
	"volcadrake": {"horn_and_face": Rect2(0.02, 0.22, 0.43, 0.38),
		"rock_plates": Rect2(0.46, 0.27, 0.26, 0.39), "paws": Rect2(0.07, 0.72, 0.81, 0.25)},
	"oceanwhale": {"head_and_belly": Rect2(0.07, 0.19, 0.49, 0.58)},
	"worldtortoise": {"body_and_roots": Rect2(0.07, 0.37, 0.86, 0.59)},
}

const E8_SAMPLES := {
	"rockfort": {"stonework_and_shield": Rect2(0.04, 0.17, 0.91, 0.75),
		"flagpole": Rect2(0.57, 0.03, 0.021, 0.17)},
	"lanternfairy": {"face_and_bloom": Rect2(0.21, 0.25, 0.54, 0.43),
		"lantern": Rect2(0.68, 0.08, 0.27, 0.30)},
	"tsunamisprite": {"face_and_hand": Rect2(0.45, 0.19, 0.51, 0.40)},
	"venomjelly": {"cap_and_eyes": Rect2(0.21, 0.05, 0.76, 0.47)},
	"mudgiant": {"face_and_fists": Rect2(0.14, 0.14, 0.82, 0.46),
		"stone": Rect2(0.26, 0.75, 0.29, 0.14)},
	"babygator": {"snout_and_teeth": Rect2(0.04, 0.24, 0.49, 0.36),
		"claws": Rect2(0.08, 0.69, 0.80, 0.23)},
	"lightdragon": {"face_and_horns": Rect2(0.10, 0.07, 0.50, 0.38),
		"wing_root": Rect2(0.38, 0.36, 0.35, 0.23), "paws": Rect2(0.15, 0.49, 0.47, 0.15)},
	"breezebird": {"face": Rect2(0.23, 0.31, 0.30, 0.37),
		"feet": Rect2(0.37, 0.80, 0.23, 0.16)},
	"whitecrane": {"head_and_necklace": Rect2(0.23, 0.14, 0.32, 0.59)},
	"cloudpegasus": {"face_and_breastplate": Rect2(0.08, 0.15, 0.43, 0.48),
		"hooves": Rect2(0.10, 0.72, 0.49, 0.23)},
	"galeblade": {"face_and_grip": Rect2(0.35, 0.20, 0.44, 0.45),
		"sword_edge": Rect2(0.19, 0.68, 0.47, 0.21)},
}

var _root: Node2D


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	assert(DisplayServer.get_name() != "headless", "Run in GL Compatibility, with a display.")
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = BG
	add_child(background)
	_root = Node2D.new()
	add_child(_root)
	var pixels := 0
	var worst := 0.0
	var species := Profiles.V4_RIGS.keys()
	var failures := 0
	var motion_pixels := {}
	var rollout_samples := {
		"E3": E3_SAMPLES, "E4": E4_SAMPLES, "E5": E5_SAMPLES,
		"E6": E6_SAMPLES, "E7": E7_SAMPLES, "E8": E8_SAMPLES,
	}
	var protected_regions := SAMPLE_UV.duplicate()
	for samples in rollout_samples.values():
		protected_regions.merge(samples)
	for first in range(0, species.size(), 6):
		var batch := species.slice(first, first + 6)
		for flip in [false, true]:
			for state in [DuelPuppet.PoseState.IDLE, DuelPuppet.PoseState.WINDUP,
					DuelPuppet.PoseState.ATTACK, DuelPuppet.PoseState.DODGE]:
				for child in _root.get_children():
					_root.remove_child(child)
					child.queue_free()
				var pairs := {}
				for i in batch.size():
					var id: String = batch[i]
					if state == DuelPuppet.PoseState.IDLE and not Profiles.V4_RIGS[id].has("wing_amplitude"):
						continue
					var y := float(32 + i * 200)
					var reference := _puppet(id, Vector2(32, y), flip, state)
					reference.mat.set_shader_parameter("deform_strength", 0.0)
					reference.mat.set_shader_parameter("wing_angle", 0.0)
					var active := _puppet(id, Vector2(274, y), flip, state)
					var erased := _puppet(id, Vector2(516, y), flip, state)
					(erased.get_parent() as TextureRect).modulate.a = 0.0
					pairs[id] = [reference, active, erased]
				if pairs.is_empty():
					continue
				await RenderingServer.frame_post_draw
				var image := get_viewport().get_texture().get_image()
				for id in pairs:
					var reference := pairs[id][0].get_parent() as TextureRect
					var active := pairs[id][1].get_parent() as TextureRect
					var erased := pairs[id][2].get_parent() as TextureRect
					var erased_rect := Rect2i(Vector2i(erased.position), Vector2i(WIDTH, WIDTH)).grow(PADDING)
					assert(_max_delta(image.get_region(erased_rect), BG) <= 1.1 / 255.0)
					var protected: Dictionary = protected_regions.get(id, {})
					var baseline := image.get_region(Rect2i(Vector2i(reference.position), Vector2i(WIDTH, WIDTH)))
					var pose := image.get_region(Rect2i(Vector2i(active.position), Vector2i(WIDTH, WIDTH)))
					for part in protected:
						var area: Rect2 = protected[part]
						if flip:
							area.position.x = 1.0 - area.end.x
						var rect := Rect2i(area.position * WIDTH, area.size * WIDTH)
						var delta := _max_difference(baseline.get_region(rect), pose.get_region(rect))
						if delta > 2.1 / 255.0:
							failures += 1
							push_error("%s %s flip=%s pose=%s max=%s/255" % [id, part, flip, state, delta * 255.0])
						pixels += rect.get_area()
						worst = maxf(worst, delta)
					if state == DuelPuppet.PoseState.IDLE:
						var changed := _count_visible_motion(baseline, pose)
						if changed < 85:
							failures += 1
							push_error("%s: only %d changed idle wing pixels at phone portrait size" % [id, changed])
						print("V4_IDLE_WING ", id, " flip=", flip, " pixels=", changed)
					else:
						var changed := _count_visible_motion(baseline, pose)
						motion_pixels[id] = maxi(changed, motion_pixels.get(id, 0))
	for batch_name in rollout_samples:
		for id in rollout_samples[batch_name]:
			var count := int(motion_pixels.get(id, 0))
			if count < (32 if batch_name == "E3" else 20):
				failures += 1
				push_error("%s: only %d changed pixels at phone portrait size" % [id, count])
			print(batch_name, "_BODY_MOTION ", id, " pixels=", count)
	if failures > 0:
		get_tree().quit(1)
		return
	print("T5_PORTRAIT_PASS ", pixels, " sampled pixels; max channel delta=", roundi(worst * 255.0))
	_root.queue_free()
	await get_tree().process_frame
	get_tree().quit.call_deferred()


func _puppet(id: String, position: Vector2, flip: bool, pose: int) -> DuelPuppet:
	var sprite := TextureRect.new()
	sprite.texture = GameData.portrait_by_key(id)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.size = Vector2(WIDTH, WIDTH)
	sprite.position = position
	sprite.flip_h = flip
	_root.add_child(sprite)
	var puppet := DuelPuppet.new()
	puppet.attach(sprite, Profiles.puppet_profile(Profiles.V4_RIGS[id]))
	puppet.set_process(false)
	match pose:
		DuelPuppet.PoseState.WINDUP: puppet.play_windup()
		DuelPuppet.PoseState.ATTACK: puppet.play_attack(false)
		DuelPuppet.PoseState.DODGE: puppet.play_dodge()
	if pose == DuelPuppet.PoseState.IDLE:
		var cycle := 0.75 if flip else 0.25
		puppet._process(cycle / float(Profiles.V4_RIGS[id]["wing_frequency"]))
		puppet.mat.set_shader_parameter("deform_strength", 0.0)
	else:
		puppet._process(0.15)
	puppet.mat.set_shader_parameter("travel_px", Vector2.ZERO)
	puppet.mat.set_shader_parameter("flash_amount", 0.0)
	puppet.mat.set_shader_parameter("rim_amount", 0.0)
	return puppet


func _count_visible_motion(neutral: Image, pose: Image) -> int:
	neutral.resize(PHONE_PORTRAIT_WIDTH, PHONE_PORTRAIT_WIDTH, Image.INTERPOLATE_BILINEAR)
	pose.resize(PHONE_PORTRAIT_WIDTH, PHONE_PORTRAIT_WIDTH, Image.INTERPOLATE_BILINEAR)
	var changed := 0
	for y in PHONE_PORTRAIT_WIDTH:
		for x in PHONE_PORTRAIT_WIDTH:
			if _rgb_delta(neutral.get_pixel(x, y), pose.get_pixel(x, y)) >= 32.0 / 255.0:
				changed += 1
	return changed


func _max_difference(a: Image, b: Image) -> float:
	var delta := 0.0
	for y in a.get_height():
		for x in a.get_width():
			delta = maxf(delta, _rgb_delta(a.get_pixel(x, y), b.get_pixel(x, y)))
	return delta


func _max_delta(a: Image, color: Color) -> float:
	var delta := 0.0
	for y in a.get_height():
		for x in a.get_width():
			delta = maxf(delta, _rgb_delta(a.get_pixel(x, y), color))
	return delta


func _rgb_delta(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
