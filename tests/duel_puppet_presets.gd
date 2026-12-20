extends Control
## T3 공통 프리셋 계약. 테스트에서만 인스턴스를 만들어 실제 종족 등록은 유지한다.

const Profiles = preload("res://scripts/battle/duel_profiles.gd")
const LegacySpirit = preload("res://tests/duel_legacy_spirit_fixture.gd")


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var fox := Spirit.create("crimsonfox", 15)
	var borrower := Spirit.create("ashfox", 5)
	var normal := LegacySpirit.new()
	assert(fox.species_id == "crimsonfox" and borrower.species_id == "ashfox")
	var ash_fox := Profiles.puppet_for(borrower)
	assert(ash_fox["preset"] == "beast_agile" and not ash_fox["tail_enabled"])
	assert(Profiles.puppet_for(normal).is_empty())
	var borrowed := Profiles.resolve(borrower, {"type": "skill", "skill_id": "foxfire_dance"})
	assert(borrowed["name"] == "fox_flame" and borrowed["sync_hit"])
	assert(not borrowed.has("puppet") and not borrowed.has("tail_root"))
	assert(Profiles.resolve(normal, {"type": "attack"}) == Profiles.DEFAULT)

	# A saved fox derives its skills from its species and level on load.
	var heaven := Spirit.from_dict(Spirit.create("heavenfox", 25).to_dict())
	assert(heaven.known_skills() == ["inferno", "heaven_descent"])
	assert(Spirit.create("heavenfox", 24).known_skills() == ["inferno"])
	assert(GameData.skills["heaven_descent"]["name"] == "천화강림")
	var heavenly_fire := Profiles.resolve(heaven, {"type": "skill", "skill_id": "heaven_descent"})
	assert(heavenly_fire["puppet_action"] == "heaven_descent" and heavenly_fire["tails"] == 0 and heavenly_fire["sync_hit"])
	assert(Profiles.resolve(heaven, {"type": "skill", "skill_id": "inferno"})["name"] == "fox_flame")

	# No artwork coordinates are required to get movement, recoil or a dodge.
	var signatures := {}
	for preset in Profiles.MOTION_TYPES:
		var profile := Profiles.puppet_profile({"preset": preset})
		assert(not profile["tail_enabled"] and profile["deform_region"] == Vector4.ZERO)
		var puppet := _fixture(profile)
		assert(puppet.mat.get_shader_parameter("tail_enabled") == false)
		puppet.play_windup()
		puppet._process(0.12)
		assert(puppet.travel.x < 0.0 and puppet.rim > 0.0)
		puppet.play_attack(false)
		puppet._process(0.16)
		assert(puppet.travel.x > 0.0 and puppet.pose.is_finite())
		signatures[puppet.travel] = true
		puppet.play_recoil()
		puppet._process(0.14)
		assert(puppet.travel.x < 0.0)
		puppet.play_dodge()
		puppet._process(0.14)
		assert(puppet.travel.x < 0.0 and puppet.travel.y < 0.0)
		puppet.reset_immediate()
		assert(puppet.mat.get_shader_parameter("travel_px") == Vector2.ZERO)
		puppet.get_parent().queue_free()
	assert(signatures.size() == 8)

	var override := Profiles.puppet_profile({"preset": "flyer", "spring_stiffness": 170.0,
		"hover_px": 0.0, "deform_strength": 0.0, "protect_region": Vector4(0.7, 0.3, 0.2, 0.15)})
	var rigid := _fixture(override)
	assert(rigid.stiffness == 170.0)
	assert(rigid.mat.get_shader_parameter("deform_strength") == 0.0)
	assert(rigid.mat.get_shader_parameter("protect_region") == override["protect_region"])
	rigid._process(0.12)
	assert(rigid.mat.get_shader_parameter("travel_px") == Vector2.ZERO)
	rigid.play_attack(false, Profiles.PUPPET_ACTIONS["dive"])
	assert(rigid.travel_goal.y < -14.0)
	rigid.play_hit(1.0)
	rigid._process(0.06)
	assert(rigid.mat.get_shader_parameter("flash_amount") > 0.0 and rigid.travel.x < 0.0)
	rigid.get_parent().queue_free()

	var tail := Profiles.puppet_profile({"preset": "aquatic", "tail_root": Vector2(0.51, 0.58),
		"tail_tip": Vector2(0.86, 0.87), "protect_region_2": Vector4(0.6, 0.4, 0.25, 0.3)})
	assert(tail["tail_enabled"] and tail["pose_scale"].z > 0.0 and tail["tail_wave_amp"] > 0.0)

	if DisplayServer.get_name() == "headless":
		_pass()
	else:
		_verify_mask_pixels()


func _pass() -> void:
	print("V4_PRESETS_PASS 8 profiles, optional rig, borrowed FX and fallback")
	get_tree().quit.call_deferred()


func _fixture(profile: Dictionary) -> DuelPuppet:
	var sprite := TextureRect.new()
	sprite.texture = preload("res://assets/portraits/crimsonfox.png")
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.size = Vector2(112, 112)
	add_child(sprite)
	var puppet := DuelPuppet.new()
	puppet.attach(sprite, profile)
	puppet.set_process(false)
	return puppet


func _verify_mask_pixels() -> void:
	var image := Image.create(112, 112, false, Image.FORMAT_RGBA8)
	for y in 112:
		for x in 112:
			image.set_pixel(x, y, Color(float(x) / 111, float(y) / 111, 0.4))
	var texture := ImageTexture.create_from_image(image)
	var settings := [
		{"deform_strength": 0.0},
		{},
		{"protect_region": Vector4(0.5, 0.5, 0.14, 0.14)},
		{"deform_region": Vector4(0.5, 0.5, 0.14, 0.14)},
	]
	var sprites: Array[TextureRect] = []
	for i in settings.size():
		var puppet := _fixture(Profiles.puppet_profile(settings[i]))
		var sprite: TextureRect = puppet.get_parent()
		sprite.texture = texture
		sprite.position = Vector2(40 + i * 160, 100)
		puppet.mat.set_shader_parameter("squash_y", -0.15)
		puppet.mat.set_shader_parameter("lean_x", 0.18)
		puppet.mat.set_shader_parameter("breath_amp", 0.0)
		sprites.append(sprite)
	await RenderingServer.frame_post_draw
	var screen := get_viewport().get_texture().get_image()
	var inside := Vector2i(55, 55)
	var outside := Vector2i(38, 30)
	var neutral_center := screen.get_pixelv(Vector2i(sprites[0].position) + inside)
	var neutral_outer := screen.get_pixelv(Vector2i(sprites[0].position) + outside)
	assert(screen.get_pixelv(Vector2i(sprites[1].position) + inside) != neutral_center)
	assert(screen.get_pixelv(Vector2i(sprites[2].position) + inside) == neutral_center)
	assert(screen.get_pixelv(Vector2i(sprites[3].position) + outside) == neutral_outer)
	for sprite in sprites:
		sprite.queue_free()
	print("V4_MASK_PIXELS_PASS")
	_pass()
