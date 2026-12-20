extends Control

const Motion = preload("res://scripts/battle/field_motion.gd")
const TILES := 4
const ZOOM := 2.5

var _spirit: Spirit
var _sprite: Texture2D
var _sheet: AnimatedTexture
var _sampled_walk := false
var _grass: Texture2D
var _moving := true
var _direction := 1.0
var _position := 0.0
var _steps := 0.0
var _phase := 0.0
var _time := 0.0


func setup(spirit: Spirit) -> void:
	_spirit = spirit
	_sprite = GameData.battle_sprite_for(spirit)
	_sheet = _sprite as AnimatedTexture if spirit is Summoner else null
	_sampled_walk = GameData.has_spirit_preview(spirit)
	_grass = GameData.battle_tex("bg_grass")
	custom_minimum_size = Vector2(0, 318)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _sampled_walk else CanvasItem.TEXTURE_FILTER_NEAREST


func resource_label() -> String:
	if _sampled_walk:
		return "%d프레임 · 대기 %.0f FPS · 이동은 맵 걸음과 동기화" % [GameData.SPIRIT_WALK_FRAMES, GameData.SPIRIT_WALK_FPS]
	if _sheet != null:
		return "%d프레임 · 대기 %.0f FPS · 이동은 맵 걸음과 동기화" % [_sheet.frames, GameData.WALK_FPS]
	if _sprite != null:
		return "맵 스프라이트 · 공용 걷기 모션"
	return "전용 맵 스프라이트 없음 · 기본 원형 표식"


func set_moving(moving: bool) -> void:
	_moving = moving


func reverse() -> void:
	_direction *= -1.0
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _moving:
		var advance := delta / Motion.STEP_SEC
		_phase += advance * (Motion.SPIRIT_FRAMES_PER_TILE if _sampled_walk else Motion.SUMMONER_FRAMES_PER_TILE)
		_steps += advance
		var wrapped := fposmod(_position + advance * _direction, TILES * 2.0)
		_position = float(TILES) - absf(wrapped - TILES)
		if wrapped > TILES:
			_direction *= -1.0
	else:
		_phase += delta * (GameData.SPIRIT_WALK_FPS if _sampled_walk else GameData.WALK_FPS)
	queue_redraw()


func _draw() -> void:
	if _spirit == null:
		return
	if _grass != null:
		draw_texture_rect(_grass, Rect2(Vector2.ZERO, size), false, Color(0.59, 0.68, 0.66))
	var col := GameData.element_color(_spirit.element())
	var span := size.x - 164.0
	var baseline := size.y * 0.71
	for i in TILES + 1:
		var center := Vector2(82.0 + span * float(i) / TILES, baseline)
		_draw_marker(center, 40.0, 17.0, Color(0.72, 0.85, 0.75, 0.34))
	var foot := Vector2(82.0 + span * _position / TILES, baseline)
	_draw_marker(foot, 33.0, 13.0, Color(col, 0.48))
	var tex := _sprite
	if _sheet != null:
		tex = GameData.summoner_map_frame(_sheet, posmod(floori(_phase), _sheet.frames))
	elif _sampled_walk:
		tex = GameData.spirit_preview_walk_frame(_spirit, floori(_phase))
	if tex == null:
		draw_circle(foot - Vector2(0, 38), 38.0, col.darkened(0.22), true, -1, true)
		draw_string(get_theme_default_font(), foot + Vector2(-13, -30), _spirit.display_name().left(1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		return
	var side := 60.0 * ZOOM
	var pose := Vector3(sin(_time * 3.0) * 1.5, 0.0, 0.0)
	if _sheet != null or _sampled_walk:
		pose = Vector3.ZERO
	elif _moving:
		pose = Motion.step_pose(_steps)
	draw_set_transform(foot, pose.y, Vector2(1.0 + pose.z, 1.0 - pose.z))
	var sprite_rect := Rect2(Vector2(-side * 0.5, -side + pose.x * ZOOM), Vector2(side, side))
	if (_sheet != null or _sampled_walk) and _direction < 0.0:
		sprite_rect.size.x *= -1.0
	draw_texture_rect(tex, sprite_rect, false)
	draw_set_transform(Vector2.ZERO)


func _draw_marker(center: Vector2, radius_x: float, radius_y: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(center + Vector2(radius_x, radius_y) * Vector2.from_angle(TAU * float(i) / 24.0))
	draw_colored_polygon(points, color)
