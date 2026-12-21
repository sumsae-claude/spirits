extends RefCounted
## Stage-independent painted cast, projectile and impact in the app review fixture.

const ROOT := "res://tests/water_lance_handoff/frames/"
const CAST_FLOOR := Vector2(191.5, 199.0)
const DURATION := 2.45
const SPEED := 485.0
const COLUMNS := 6

static func enabled() -> bool:
	return "--water-lance-review" in OS.get_cmdline_user_args()


static func matches(duel: Control, side: int, action: Dictionary) -> bool:
	return enabled() and side == 0 and duel._fighters[0].species_id == "tidesprite" 		and action.get("skill_id") == "water_lance"


static func _settings() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROOT + "meta.json"))


static func _vec(values: Array) -> Vector2:
	return Vector2(values[0], values[1])


static func _cast_scale(data: Dictionary) -> float:
	return float(data.reference_body_height) * float(data.reference_view_scale) / float(data.cast_body_height)


static func _cast_point(data: Dictionary, values: Array, scale: float) -> Vector2:
	return CAST_FLOOR + (_vec(values) - _vec(data.cast_foot)) * scale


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
	var scale := _cast_scale(data)
	caster.size = caster.texture.get_size() * scale
	caster.position = _cast_point(data, data.rest_origin, scale)
	caster.flip_h = false
	caster.pivot_offset = caster.size * 0.5
	duel._home[0] = caster.position
	var target: TextureRect = duel._sprites[1]
	var rig := str(duel._fighters[1].species_id)
	if rig == "torchimp":
		target.position.y += 22.0
	elif rig == "glowfairy":
		target.position.y -= 16.0
	duel._home[1] = target.position


static func _layer(duel: Control, image: Texture2D, size: Vector2, depth: int) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture = image
	node.size = size
	duel._field.add_child(node)
	duel._field.move_child(node, depth)
	return node


static func _update(sheet: AtlasTexture, dimensions: Vector2, frame: int) -> void:
	sheet.region = Rect2(Vector2(frame % COLUMNS, floori(frame / float(COLUMNS))) * dimensions, dimensions)


static func _sheet(name: String, size: Vector2) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = load(ROOT + name + ".png")
	t.filter_clip = true
	assert(t.atlas != null)
	_update(t, size, 0)
	return t


static func _aim_at(sprite: TextureRect) -> Vector2:
	var tex_size := sprite.texture.get_size()
	var img := sprite.texture.get_image()
	var body := img.get_used_rect()
	var scale := minf(sprite.size.x / tex_size.x, sprite.size.y / tex_size.y)
	var offset := (sprite.size - tex_size * scale) * 0.5
	var center := Vector2(body.position) + Vector2(body.size) * Vector2(0.35, 0.51)
	if sprite.flip_h:
		center.x = tex_size.x - (body.position.x + body.size.x * 0.65)
	return sprite.position + offset + center * scale


static func play(duel: Control, title: String, tint: Color, hit: bool, prof: Dictionary) -> void:
	var data := _settings()
	var caster_dim := _vec(data.cast_size)
	var projectile_dim := _vec(data.flight_size)
	var splash_dim := _vec(data.impact_size)
	var p_sheet := _sheet("flight", projectile_dim)
	var c_sheet := _sheet("cast", caster_dim)
	var s_sheet := _sheet("impact", splash_dim)
	var scale := _cast_scale(data)
	var caster := _layer(duel, c_sheet, caster_dim * scale, 1)
	var projectile := _layer(duel, p_sheet, projectile_dim * 0.88, 2)
	var splash := _layer(duel, s_sheet, splash_dim * float(data.impact_scale), 2)
	var tip := _vec(data.flight_anchor) * 0.88
	var splash_pivot := _vec(data.impact_anchor) * float(data.impact_scale)
	projectile.pivot_offset = tip
	splash.pivot_offset = splash_pivot
	projectile.hide()
	splash.hide()
	caster.position = _cast_point(data, data.cast_origin, scale)
	var start := _cast_point(data, data.launch, scale)
	var target: TextureRect = duel._sprites[1]
	var aim := _aim_at(target)
	var delta := aim - start
	var end := aim if hit else aim + Vector2(114, 25)
	var release := float(data.release)
	var hit_at := release + delta.length() / SPEED
	var flight_end := hit_at if hit else release + end.distance_to(start) / SPEED
	projectile.rotation = (end - start).angle()
	splash.position = aim - splash_pivot
	duel._sprites[0].hide()
	duel._skill_title(title, tint)

	var elapsed := 0.0
	while elapsed < hit_at and not duel.skip and duel.is_inside_tree():
		if not hit and elapsed >= hit_at - 0.19 and duel._reacted[1] != "miss":
			duel._react_miss(1)
			var home: Vector2 = duel._home[1]
			var hop: Tween = duel.create_tween()
			hop.tween_property(target, "position", home + Vector2(9, -33), 0.11).set_ease(Tween.EASE_OUT)
			hop.tween_interval(0.27)
			hop.tween_property(target, "position", home, 0.17).set_ease(Tween.EASE_IN)
		_tick(data, caster, c_sheet, projectile, p_sheet, splash, s_sheet,
			elapsed, start, end, tip, hit_at, flight_end, hit)
		await duel.get_tree().process_frame
		elapsed += duel.get_process_delta_time()
	if duel.skip:
		_cleanup(duel, caster, projectile, splash)
		return
	_tick(data, caster, c_sheet, projectile, p_sheet, splash, s_sheet,
		elapsed, start, end, tip, hit_at, flight_end, hit)
	if hit:
		duel._react_hit(1, prof)
		var tex := GameData.spirit_preview_texture(duel._fighters[1], "hit")
		assert(tex == null or tex == target.texture)
		duel._shake_field(4, 0.16)
	else:
		assert(duel._reacted[1] == "miss" and not splash.visible)
	print("MODULAR_LANCE ", duel._fighters[1].species_id, " hit=",hit, " start=",start, " aim=",aim,
		" impact=",hit_at, " frame=",Engine.get_process_frames())
	_tail(duel, data, caster, c_sheet, projectile, p_sheet, splash, s_sheet,
		elapsed, start, end, tip, hit_at, flight_end, hit)


static func _tick(data: Dictionary, caster: TextureRect, c_sheet: AtlasTexture, projectile: TextureRect,
		p_sheet: AtlasTexture, splash: TextureRect, s_sheet: AtlasTexture, elapsed: float, start: Vector2,
		end: Vector2, tip: Vector2, hit_at: float, flight_end: float, hit: bool) -> void:
	var release := float(data.release)
	var cast := clampi(int(elapsed * float(data.cast_count) / DURATION), 0, int(data.cast_count) - 1)
	_update(c_sheet, _vec(data.cast_size), cast)
	var p := clampf(inverse_lerp(release, flight_end, elapsed), 0.0, 1.0)
	var dissipate := 1.0 - smoothstep(0.0, 0.095, elapsed - hit_at) if hit else 1.0 - smoothstep(0.79, 1.0, p)
	projectile.visible = elapsed >= release and dissipate > 0.01
	if projectile.visible:
		var flight := clampi(int(p * (int(data.flight_count) - 1)), 0, int(data.flight_count) - 1)
		_update(p_sheet, _vec(data.flight_size), flight)
		projectile.position = start.lerp(end, p) - tip
		projectile.scale.x = lerpf(0.19, 1.0, smoothstep(0, 0.42, p)) * lerpf(0.34, 1.0, dissipate)
		projectile.scale.y = lerpf(0.62, 1.0, dissipate)
		projectile.modulate.a = smoothstep(0.0, 0.11, p) * dissipate
	var t := elapsed - hit_at
	splash.visible = hit and t >= 0.0 and t < 0.82
	if splash.visible:
		var n := clampi(int(t * int(data.impact_count) / 0.82), 0, int(data.impact_count) - 1)
		_update(s_sheet, _vec(data.impact_size), n)
		splash.modulate.a = 1.0 - smoothstep(0.62, 0.82, t)


static func _tail(duel: Control, data: Dictionary, caster: TextureRect, c_sheet: AtlasTexture,
		projectile: TextureRect, p_sheet: AtlasTexture, splash: TextureRect, s_sheet: AtlasTexture,
		t: float, start: Vector2, end: Vector2, tip: Vector2, hit_at: float, flight_end: float, hit: bool) -> void:
	duel._tails += 1
	while t < DURATION and not duel.skip and duel.is_inside_tree():
		_tick(data, caster, c_sheet, projectile, p_sheet, splash, s_sheet, t, start, end, tip, hit_at, flight_end, hit)
		var settled := smoothstep(DURATION - 0.16, DURATION, t)
		if settled > 0.0:
			duel._sprites[0].show()
			duel._sprites[0].modulate.a = settled
			caster.modulate.a = 1.0 - settled
		await duel.get_tree().process_frame
		t += duel.get_process_delta_time()
	_cleanup(duel, caster, projectile, splash)
	duel._tails -= 1


static func _cleanup(duel: Control, a: TextureRect, b: TextureRect, c: TextureRect) -> void:
	for node in [a,b,c]:
		node.hide()
		node.queue_free()
	duel._sprites[0].modulate.a = 1.0
	duel._sprites[0].show()
