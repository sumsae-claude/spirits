extends RefCounted
## Plays the original painted lance at its authored height and timing in the review scene.

const ROOT := "res://tests/water_lance_handoff/frames/"
const COLUMNS := 6


static func enabled() -> bool:
	return "--water-lance-review" in OS.get_cmdline_user_args()


static func matches(duel: Control, side: int, action: Dictionary) -> bool:
	return enabled() and side == 0 and duel._fighters[0].species_id == "tidesprite" \
		and action.get("skill_id") == "water_lance"


static func _settings() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROOT + "meta.json"))


static func _vec(values: Array) -> Vector2:
	return Vector2(values[0], values[1])


static func prepare(duel: Control) -> void:
	if not enabled() or duel._fighters[0].species_id != "tidesprite":
		return
	var data := _settings()
	var caster: TextureRect = duel._sprites[0]
	if duel._puppets[0] != null:
		duel._puppets[0].queue_free()
		duel._puppets[0] = null
	caster.material = null
	caster.texture = load(ROOT + "rest.png")
	caster.size = caster.texture.get_size()
	caster.position = _vec(data.stage_origin) + _vec(data.rest_origin)
	caster.flip_h = false
	caster.pivot_offset = caster.size * 0.5
	duel._home[0] = caster.position

	# The fixture demonstrates two different defender heights with one launch.
	var target: TextureRect = duel._sprites[1]
	var species: String = duel._fighters[1].species_id
	if species == "torchimp":
		target.position.y += 22.0
	elif species == "glowfairy":
		target.position.y -= 16.0
	duel._home[1] = target.position


static func _seek(view: TextureRect, frame: int) -> void:
	var atlas := view.texture as AtlasTexture
	var size := view.size
	atlas.region = Rect2(Vector2(frame % COLUMNS, floori(frame / float(COLUMNS))) * size, size)


static func _layer(duel: Control, name: String, position: Vector2, size: Vector2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(ROOT + name + ".png")
	atlas.filter_clip = true
	assert(atlas.atlas != null)
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture = atlas
	view.position = position
	view.size = size
	_seek(view, 0)
	duel._field.add_child(view)
	duel._field.move_child(view, 1)
	return view


static func _frame(data: Dictionary, cast: TextureRect, splash: TextureRect, elapsed: float) -> void:
	var frame := clampi(floori(elapsed * float(data.source_fps)), 0, int(data.frame_count) - 1)
	_seek(cast, frame)
	if splash != null:
		var splash_frame := frame - int(data.impact_frame)
		splash.visible = splash_frame >= 0
		if splash.visible:
			_seek(splash, clampi(splash_frame, 0, int(data.impact_count) - 1))


static func play(duel: Control, title: String, tint: Color, hit: bool, prof: Dictionary) -> void:
	var data := _settings()
	var origin := _vec(data.stage_origin)
	var cast := _layer(duel, "cast", origin, _vec(data.cast_size))
	var splash: TextureRect = null
	if hit:
		splash = _layer(duel, "impact", origin + _vec(data.impact_origin), _vec(data.impact_size))
		splash.hide()
	duel._sprites[0].hide()
	duel._skill_title(title, tint)
	var hit_at := float(data.impact_frame) / float(data.source_fps)
	var elapsed := 0.0
	while elapsed < hit_at and not duel.skip and duel.is_inside_tree():
		if not hit and elapsed >= hit_at - 0.17 and duel._reacted[1] != "miss":
			duel._react_miss(1)
		_frame(data, cast, splash, elapsed)
		await duel.get_tree().process_frame
		elapsed += duel.get_process_delta_time()
	if duel.skip:
		_cleanup(duel, cast, splash)
		return
	_frame(data, cast, splash, elapsed)
	if hit:
		duel._react_hit(1, prof)
		var image := GameData.spirit_preview_texture(duel._fighters[1], "hit")
		assert(image == null or image == duel._sprites[1].texture)
		duel._shake_field(4.0, 0.16)
	else:
		assert(duel._reacted[1] == "miss" and splash == null)
	print("ORIGINAL_LANCE ", duel._fighters[1].species_id, " hit=", hit,
		" source=", data.source, " fixed_origin=", origin, " target_y=", duel._home[1].y,
		" impact_frame=", data.impact_frame)
	_tail(duel, data, cast, splash, elapsed)


static func _tail(duel: Control, data: Dictionary, cast: TextureRect, splash: TextureRect, elapsed: float) -> void:
	duel._tails += 1
	var duration := float(data.frame_count) / float(data.source_fps)
	while elapsed < duration and not duel.skip and duel.is_inside_tree():
		_frame(data, cast, splash, elapsed)
		var settled := smoothstep(duration - 0.14, duration, elapsed)
		if settled > 0.0:
			duel._sprites[0].show()
			duel._sprites[0].modulate.a = settled
			cast.modulate.a = 1.0 - settled
			if splash != null:
				splash.modulate.a = 1.0 - settled
		await duel.get_tree().process_frame
		elapsed += duel.get_process_delta_time()
	_cleanup(duel, cast, splash)
	duel._tails -= 1


static func _cleanup(duel: Control, cast: TextureRect, splash: TextureRect) -> void:
	cast.hide()
	cast.queue_free()
	if splash != null:
		splash.hide()
		splash.queue_free()
	duel._sprites[0].modulate.a = 1.0
	duel._sprites[0].show()
