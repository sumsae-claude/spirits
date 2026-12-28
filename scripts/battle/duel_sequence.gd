extends Control
## 한 번의 시전을 예고 → 발사/타격 → 기술 문양의 절정 → 잔광으로 그린다.

const MOVES = preload("res://scripts/battle/duel_moves.gd")
const ATLAS = preload("res://assets/battle/duel_motifs.svg")
const HEAVEN_GATE_OFFSET := Vector2(78.0, -19.0)
const GLYPHS := ["ember", "drop", "leaf", "feather", "fang", "stone", "snow", "bolt", "petal", "blade", "crescent", "note",
	"pearl", "thorn", "star", "bubble", "seed", "rune", "wave", "wing", "claw", "eye", "cloud", "spear",
	"hammer", "trident", "sickle", "arrow", "fox", "flower"]
const INKS := ["ff993e", "55d9fc", "a0db63", "a4eee4", "f6cd95", "d3a778", "9debff", "ffe374",
	"ffacd0", "b4e9f1", "ffe4ab", "e7b9fc", "bbdaf8", "9ad791", "ffdc7b", "8debfc", "ddc47b",
	"ddb3ff", "64e5ef", "f4c9e4", "ffb094", "ce99ef", "e2e1fa", "9de5dd", "ffa95c", "84e2df", "d3e599", "f2dc90", "ffb65f", "ffabcd"]

var origin := Vector2.ZERO
var target := Vector2.ZERO
var progress := 0.0
var seconds: float
var release_start: float
var impact_time: float
var release_effect: DuelFx
var motion: String
var glyph: String
var finish: String
var beats: int
var ink: Color
var accent: Color
var stage: int
var facing: float
var phase_angle: float
var profile: Dictionary = {}   # 모션 프로파일 (duel_profiles.gd): 꼬리 불꽃·화염구 심·후속 폭발·잔불
var sheet: Texture2D = null    # 프로파일의 4×4 VFX 시트 (줄: 0 마법진 / 1 화염구 / 2 폭발 / 3 연기·잔불)
var hit := true                # 명중이면 대상에서 폭발, 빗나감이면 대상 뒤쪽 땅에서 작게
var puppet_impact := false
var sample_atlas: Texture2D
var sample_effect: Texture2D
var sample: Dictionary = {}


func configure(caster: Spirit, action: Dictionary, start: Vector2, end: Vector2, element_color: Color, custom_release: String = "", prof: Dictionary = {}) -> void:
	profile = prof
	origin = start
	target = end
	facing = signf(end.x - start.x)
	accent = element_color.lightened(0.18)
	var basic := str(action["type"]) == "attack"
	var key := str(action.get("skill_id", ""))
	if basic:
		key = "summoner_" + caster.element() if caster is Summoner else caster.species_id
	var catalog: Dictionary = MOVES.BASIC if basic else MOVES.SKILLS
	var score: Array = catalog.get(key, ["arc", "star", "flare", 2])
	motion = score[0]
	glyph = score[1]
	finish = score[2]
	beats = score[3]
	stage = GameData.stage_of(caster.species_id)
	ink = Color(INKS[GLYPHS.find(glyph)])
	phase_angle = deg_to_rad(float(posmod(key.hash(), 360)))
	var windup := (0.20 if basic else 0.28) + float(prof.get("windup_extra", 0.0))
	var travel := (0.93 if basic else 1.10) + 0.13 * (beats - 1)
	var recovery := (0.25 if basic else 0.39) + 0.045 * stage + float(prof.get("tail_extra", 0.0))
	if str(prof.get("sheet", "")) != "" and ResourceLoader.exists(str(prof["sheet"])):
		sheet = load(str(prof["sheet"]))
	seconds = windup + travel + recovery
	release_start = windup / seconds
	impact_time = (windup + travel) / seconds
	sample = prof.get("cast_preview", {})
	if not sample.is_empty():
		sample_atlas = load(str(sample["path"]))
		if sample_atlas != null:
			seconds = float(sample.get("seconds", 3.1))
			var effect_path := str(sample.get("effect_path", ""))
			if not effect_path.is_empty() and ResourceLoader.exists(effect_path):
				sample_effect = load(effect_path)
			release_start = float(sample["release"])
			impact_time = float(sample["impact"])
	if custom_release != "" and sample_atlas == null:
		release_effect = DuelFx.new()
		release_effect.kind = custom_release
		release_effect.from = origin
		release_effect.to = target
		release_effect.col = element_color
		release_effect.size = size
		release_effect.hide()
		add_child(release_effect)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func sync_puppet_impact() -> void:
	puppet_impact = true
	if not hit:
		target += Vector2(facing * 62.0, 40.0)
		if release_effect != null:
			release_effect.to = target


func advance(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	if release_effect != null:
		release_effect.visible = progress >= release_start and progress < impact_time
		release_effect.t = clampf(inverse_lerp(release_start, impact_time, progress), 0.0, 1.0)
	queue_redraw()


func _stamp(motif: String, at: Vector2, diameter: float, angle: float, opacity: float) -> void:
	if diameter < 1.0 or opacity <= 0.005:
		return
	var idx := GLYPHS.find(motif)
	var region := Rect2(Vector2(idx % 6, floori(idx / 6.0)) * 96, Vector2(96, 96))
	draw_set_transform(at, angle)
	draw_texture_rect_region(ATLAS, Rect2(Vector2.ONE * -diameter * 0.5, Vector2.ONE * diameter), region,
		Color(1, 1, 1, clampf(opacity, 0, 1)))
	draw_set_transform(Vector2.ZERO)


func _glow(at: Vector2, radius: float, tint: Color, opacity: float) -> void:
	for i in range(5, 0, -1):
		draw_circle(at, maxf(0.1, radius * i / 5.0), Color(tint, opacity * (0.15 if i == 1 else 0.07)), true, -1, true)


func _stroke(points: PackedVector2Array, color: Color, width: float, opacity: float) -> void:
	draw_polyline(points, Color(color, opacity * 0.16), width * 2.8, true)
	draw_polyline(points, Color(color, opacity * 0.88), width, true)
	draw_polyline(points, Color(color.lightened(0.82), opacity), maxf(1, width * 0.28), true)


func _ellipse(at: Vector2, radius: float, height: float, angle: float, opacity: float) -> void:
	var points := PackedVector2Array()
	for j in 49:
		var a := TAU * j / 48.0
		points.append(at + Vector2(cos(a) * radius, sin(a) * height).rotated(angle))
	_stroke(points, ink, 2.4, opacity)


func _draw() -> void:
	var t := progress
	if sample_atlas != null:
		_draw_sample(t)
		return
	var veil := smoothstep(0, 0.14, t) * (1.0 - smoothstep(0.82, 1.0, t))
	draw_rect(Rect2(Vector2.ZERO, (get_parent() as Control).size), Color(0.075, 0.055, 0.15, veil * 0.16))
	if t < release_start:
		_windup(t / release_start)
	elif t < impact_time:
		if release_effect == null:
			_release(inverse_lerp(release_start, impact_time, t))
	else:
		_finale(inverse_lerp(impact_time, 1.0, t))


func _draw_sample(t: float) -> void:
	var count := int(sample["frames"])
	var frame := mini(count - 1, floori(t * count))
	var dimensions := Vector2(float(sample["frame_width"]), float(sample["frame_height"]))
	var source := Vector2(frame % 5, floori(frame / 5.0)) * dimensions
	draw_set_transform(origin, 0, Vector2(facing, 1.0))
	var offset := Vector2(float(sample["offset_x"]), float(sample["offset_y"]))
	if sample_effect != null:
		_draw_sample_effect(t * count)
	# 크기 등급: 발밑을 고정하고 배율을 바꾸되, 돌진은 원래 닿던 곳까지 간다
	var fit: Dictionary = sample.get("fit", {})
	var k := float(fit.get("scale", 1.0))
	var shift := Vector2(0.0, float(fit.get("foot", 0.0)) * (1.0 - k) + float(fit.get("ground", 0.0)))
	if fit.has("mesh"):
		_draw_sample_mesh(fit["mesh"], source, dimensions)
		draw_set_transform(Vector2.ZERO)
		return
	if fit.has("drop"):
		shift.y += float(fit["drop"][frame])
	if fit.has("body"):
		shift.x = float(fit["body"][frame])
	draw_texture_rect_region(sample_atlas, Rect2(offset * k + shift, dimensions * k), Rect2(source, dimensions), Color.WHITE, false, true)
	draw_set_transform(Vector2.ZERO)


## 몸과 효과가 한 그림인 공격: 세로 띠마다 크기를 달리해 효과가 창 밖으로 잘리지 않게 한다.
## 띠 = [원본 가로 위치(0~1), x, 위, 아래]
func _draw_sample_mesh(strips: Array, source: Vector2, dimensions: Vector2) -> void:
	var sheet_size := sample_atlas.get_size()
	var colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	for i in strips.size() - 1:
		var a: Array = strips[i]
		var b: Array = strips[i + 1]
		var ua := (source.x + float(a[0]) * dimensions.x) / sheet_size.x
		var ub := (source.x + float(b[0]) * dimensions.x) / sheet_size.x
		var top := source.y / sheet_size.y
		var bottom := (source.y + dimensions.y) / sheet_size.y
		draw_polygon(PackedVector2Array([Vector2(a[1], a[2]), Vector2(b[1], b[2]), Vector2(b[1], b[3]), Vector2(a[1], a[3])]),
			colors, PackedVector2Array([Vector2(ua, top), Vector2(ub, top), Vector2(ub, bottom), Vector2(ua, bottom)]), sample_atlas)


## clock: 시전 칸 단위 시각. effect.rate는 시전 한 칸에 넘어가는 이펙트 칸 수(기본 1)이며
## impact_frame은 이펙트 칸 기준이다.
func _draw_sample_effect(clock: float) -> void:
	var effect: Dictionary = sample["effect"]
	var rate := float(effect.get("rate", 1))
	var effect_frame := floori(minf(clock, float(sample["frames"]) - 0.001) * rate) - int(float(effect["start_frame"]) * rate)
	var impact := int(effect["impact_frame"])
	var fades := not hit and not bool(effect.get("keep_on_miss", false))   # keep_on_miss: 빗나가도 연출은 끝까지, 상대만 피한다
	if effect_frame < 0 or effect_frame >= int(effect["frames"]) or (fades and effect_frame >= impact):
		return
	var dimensions := Vector2(float(effect["frame_width"]), float(effect["frame_height"]))
	var source := Vector2(effect_frame % 5, floori(effect_frame / 5.0)) * dimensions
	var offset := Vector2(float(effect["offset_x"]), float(effect["offset_y"]))
	var opacity := 1.0 if not fades else 1.0 - smoothstep(float(impact - 4), float(impact), float(effect_frame))
	var area := Rect2(offset, dimensions)
	var fit: Dictionary = sample.get("fit", {})
	if fit.has("fx"):
		var m: Array = fit["fx"][effect_frame]
		var zoom := Vector2(float(m[2]), float(m[3]))
		area = Rect2(offset * zoom + Vector2(float(m[0]), float(m[1])), dimensions * zoom)
	draw_texture_rect_region(sample_effect, area, Rect2(source, dimensions), Color(1, 1, 1, opacity), false, true)


func _windup(q: float) -> void:
	if motion == "heaven_descent":
		var gate := origin + HEAVEN_GATE_OFFSET * Vector2(facing, 1.0)
		_heaven_gate(gate, smoothstep(0.0, 0.75, q), smoothstep(0.0, 0.28, q))
		return
	var alpha := sin(q * PI)
	var open := smoothstep(0.0, 0.6, q)
	if sheet != null:
		# 마법진: 발밑에서 프레임 0→3으로 피어나며 커진다 + 금빛 입자가 솟는다
		_sheet(0, 3.0 * smoothstep(0.0, 0.85, q), origin + Vector2(0, 44), lerpf(110.0, 190.0, smoothstep(0.0, 0.7, q)), smoothstep(0.0, 0.12, q) * (1.0 - smoothstep(0.8, 1.0, q)))   # 발사 뒤엔 층이 캐릭터 위로 올라가므로 그 전에 사라진다
		_rising_sparks(q, 1.0)
	if int(profile.get("tails", 0)) > 0:
		_flame_tails(open, alpha, q)
	if bool(profile.get("core", false)):
		_glow(origin + Vector2(0, 6), 30 * open, Color("#fff0b0"), alpha * 0.9)
	_glow(origin, (36 + stage * 8) * open, ink, alpha)
	_ellipse(origin + Vector2(0, 39), 61 * open, 10 * open, 0, alpha)
	var count := 3 + mini(beats, 6)
	for i in count:
		var a := phase_angle + TAU * i / count + facing * q * 1.9
		var dist := lerpf(81.0, 17.0, q)
		var tip := origin + Vector2(cos(a), sin(a) * 0.75) * dist
		var tail := tip + Vector2.from_angle(a - facing * 0.42) * 15
		draw_line(tail, tip, Color(ink, alpha * 0.6), 2, true)
		_stamp(glyph, tip, 7 + 16 * alpha, a + 1.0, alpha)


## 각 타격의 이동 궤적. 탄막·낙하·구르기·채찍 등은 같은 문양이어도 타이밍과 실루엣이 다르다.
func _path(u: float, i: int) -> Vector2:
	var lane := (float(i) / maxi(1, beats - 1) - 0.5) if beats > 1 else 0.0
	var travel := origin.lerp(target, u)
	var arch := sin(PI * u)
	match motion:
		"fall":
			return target + Vector2(facing * (lane * 145 - 35 * (1 - u)), lerpf(-target.y - 20, 30 * lane, u * u))
		"spiral", "chant":
			var a := phase_angle + u * TAU * 1.55 + i * 2.4
			var radius := arch * (46 if motion == "spiral" else 61)
			return travel + Vector2(cos(a) * radius, sin(a) * radius * 0.78 - 15 * arch)
		"sweep", "scissor":
			var angle := lerpf(-2.6, 0.85, u)
			var tilt := -1 if motion == "scissor" and i % 2 == 1 else 1
			return target + Vector2(cos(angle) * facing * 65, tilt * sin(angle) * 59 + lane * 21)
		"dive":
			return travel + Vector2(facing * 20 * arch, -74 * arch + lane * 20 * u)
		"roll":
			return travel + Vector2(0, 29 - 52 * absf(sin(PI * u * (2 + i % 2))))
		"tether":
			return travel + Vector2(0, sin(2.5 * PI * u + i * 0.75) * arch * 43 + lane * u * 40)
		"surge":
			return travel + Vector2(0, -26 * arch + sin(u * TAU + i) * 17)
		"beam", "thrust":
			return travel + Vector2(0, 28 * lane * u)
		"volley":
			return travel + Vector2(0, (lane * 84 - 13) * arch + 16 * lane * u)
	return travel + Vector2(0, -(42 + 25 * sin(i * 1.7)) * arch)


func _release(q: float) -> void:
	if motion == "heaven_descent":
		_heaven_flame(q)
		return
	if sheet != null:
		_rising_sparks(1.0 + q, 1.0 - smoothstep(0.0, 0.5, q))
		_sheet_volley(q)
		return
	# 한 발이 궤적 중반을 지난 뒤 다음 발을 놓아 연사의 문양이 뭉치지 않게 한다.
	var travel_beats := 1.75
	var beat_time := q * (beats - 1 + travel_beats)
	for i in beats:
		var u := (beat_time - i) / travel_beats
		if u <= 0 or u >= 1:
			continue
		var p := _path(u, i)
		var tail_length := 0.21
		if motion in ["beam", "tether", "surge"]:
			tail_length = 0.92
		var points := PackedVector2Array()
		for j in 19:
			points.append(_path(maxf(0, u - tail_length * (1.0 - j / 18.0)), i))
		var alpha := smoothstep(0, 0.09, u) * (1.0 - smoothstep(0.86, 1.0, u))
		var width := 11.0 if motion in ["beam", "surge", "sweep", "scissor"] else 4.5
		_stroke(points, ink.lerp(accent, 0.2), width + stage, alpha)
		var angle := (p - _path(maxf(0, u - 0.02), i)).angle() + PI / 4.0
		if glyph in ["drop", "note", "wave", "ember", "eye"]:
			angle = facing * sin(u * TAU + i) * 0.23
		if motion in ["roll", "spiral"]:
			angle += u * TAU * facing
		var diameter := (51 + stage * 8 + width) * (0.7 + 0.3 * sin(u * PI))
		_glow(p, diameter * 0.65, ink, alpha)
		_stamp(glyph, p, diameter, angle, alpha)
		if bool(profile.get("core", false)):
			# 화염구의 하얀 심 + 꼬리처럼 흩날리는 불티
			_glow(p, diameter * 0.32, Color("#fff4c4"), alpha)
			draw_circle(p, maxf(0.1, diameter * 0.12), Color(1, 1, 0.9, alpha), true, -1, true)
			for j in 4:
				var back := points[maxi(0, 14 - j * 3)] + Vector2(sin(u * 20.0 + j * 1.7 + i) * 7, cos(u * 17.0 + j) * 6)
				draw_circle(back, 2.5 + (3 - j) * 0.8, Color(1.0, 0.6 + j * 0.08, 0.25, alpha * (0.9 - j * 0.18)), true, -1, true)
		for j in 3:
			var dust := points[4 + j * 4] + Vector2(0, sin(i * 3 + j + u * TAU) * 9)
			_stamp("star", dust, 6 + 4 * j, u + j, alpha * 0.7)


func _heaven_gate(gate: Vector2, open: float, alpha: float) -> void:
	_glow(gate, 41.0 * open, ink, alpha)
	_ellipse(gate, 13.0 * open, 39.0 * open, 0.0, alpha)
	_ellipse(gate, 9.0 * open, 33.0 * open, 0.0, alpha * 0.58)


func _heaven_flame(q: float) -> void:
	var gate := origin + HEAVEN_GATE_OFFSET * Vector2(facing, 1.0)
	_heaven_gate(gate, 1.0 + 0.24 * smoothstep(0.0, 0.2, q), 1.0 - smoothstep(0.12, 0.5, q))
	var landing := _sheet_landing()
	var at := gate.lerp(landing, q)
	var tail := gate.lerp(landing, maxf(0.0, q - 0.27))
	var direction := (landing - gate).angle()
	var alpha := smoothstep(0.0, 0.12, q) * (1.0 - smoothstep(0.91, 1.0, q))
	_stroke(PackedVector2Array([tail, at]), ink, 15.0, alpha)
	_glow(at, 39.0, ink, alpha)
	_sheet(1, 3.0 * smoothstep(0.0, 0.55, q), at, 130.0, alpha,
		direction if facing > 0.0 else direction - PI, facing < 0.0)


func _finale(q: float) -> void:
	if sheet != null:
		_sheet_finale(q)
		return
	if puppet_impact:
		if not hit:
			var dust := 1.0 - smoothstep(0.02, 0.72, q)
			var radius := 10.0 + 32.0 * smoothstep(0.0, 0.6, q)
			_glow(target, radius, ink, dust * 0.65)
			_ellipse(target, radius, radius * 0.27, 0.0, dust * 0.8)
			_stamp(glyph, target + Vector2(0.0, -radius * 0.24), 16.0 + radius * 0.28, facing * 0.25, dust)
			return
		# 작은 첫 섬광을 피격·히트스톱과 같은 프레임에 보여 준다.
		_glow(target, 34.0, ink, 1.0 - smoothstep(0.0, 0.2, q))
	var rise := smoothstep(0, 0.32, q)
	var alpha := smoothstep(0, 0.17, q) * (1.0 - smoothstep(0.47, 1.0, q))
	var r := (57.0 + beats * 3 + stage * 6) * rise
	_glow(target, r * 1.3, ink, alpha)
	match finish:
		"canopy", "cage":
			_branches(r, alpha, finish == "canopy")
		"crest", "falls":
			_waterfall(q, r, alpha, finish == "crest")
		"fortress":
			for i in 5:
				var x := target.x + (i - 2) * r * 0.39
				var foot := target.y + 37
				var top := foot - (0.82 + 0.35 * (1.0 - absf(i - 2) / 2.0)) * r
				var width := maxf(0.5, r * 0.36)
				draw_rect(Rect2(x - width * 0.5, top, width, foot - top), Color(ink.darkened(0.38), alpha * 0.86))
				var rim := PackedVector2Array()
				for step in [Vector2(-0.5, 0), Vector2(-0.5, -8), Vector2(-0.18, -8), Vector2(-0.18, 0),
						Vector2(0.18, 0), Vector2(0.18, -8), Vector2(0.5, -8), Vector2(0.5, 0)]:
					rim.append(Vector2(x + step.x * width, top + step.y))
				_stroke(rim, ink, 2.5, alpha)
				_stamp("rune", Vector2(x, top + 16), width * 0.7, 0, alpha)
		"shard", "fracture":
			_spires(r, alpha)
		"sun", "eclipse", "seal", "halo", "ripple", "choir":
			_orbits(q, r, alpha)
		"thunder":
			for i in 3:
				var base := target + Vector2((i - 1) * r * 0.55, 8)
				var bolt := PackedVector2Array([base + Vector2(facing * 21, -r * 1.7), base + Vector2(-12, -r * 0.8), base + Vector2(12, -r), base])
				_stroke(bolt, ink, 6, alpha)
		"cross":
			for i in [-1, 1]:
				var d := Vector2(facing * r, i * r * 0.63)
				_stroke(PackedVector2Array([target - d, target + d]), ink, 5.0, alpha)
		"bloom", "tails", "cyclone", "nova", "flare":
			_crown(q, r, alpha)
	if int(profile.get("after_bursts", 0)) > 0:
		_after_bursts(q, r)
	if int(profile.get("embers", 0)) > 0:
		_embers(q)
	# 잔광은 폭발이 가라앉은 뒤까지 바람에 흩어진다.
	for i in (10 + beats):
		var a := phase_angle + TAU * i / (10 + beats)
		var drift := Vector2(cos(a) * (42 + 70 * q), sin(a) * (23 + 50 * q) - 26 * q)
		var fade := sin(PI * q) * (0.5 + 0.5 * sin(i * 2 + q * PI))
		_stamp("star", target + drift, 6 + 9 * fade, a + q, fade)


func _crown(q: float, r: float, alpha: float) -> void:
	var count := beats if finish == "tails" else 7
	var stamp := "flower" if finish == "bloom" else glyph
	for i in count:
		var a := phase_angle + TAU * i / count
		var points := PackedVector2Array()
		for j in 15:
			var u := j / 14.0
			var bend := 1.9 if finish in ["tails", "cyclone"] else 0.35
			var d := Vector2.from_angle(a + facing * bend * (u + q))
			points.append(target + Vector2(d.x, d.y * 0.78) * r * u)
		_stroke(points, ink, 3 + 4 * sin(PI * q), alpha)
		_stamp(stamp, points[-1], (30 if finish == "bloom" else 23) * sin(PI * q) + 5, a + q, alpha)
	_ellipse(target, r * 0.52, r * 0.49, 0, alpha * 0.65)


func _orbits(q: float, r: float, alpha: float) -> void:
	var center := target
	var stamp := glyph
	var squash := 0.68
	match finish:
		"sun":
			center.y -= 23 * sin(PI * q)
			_glow(center, r, Color("#ffb24a"), alpha)
			draw_circle(center, maxf(0.1, r * 0.40), Color("#ffdd89", alpha), true, -1, true)
			stamp = "ember"
			squash = 1.0
		"eclipse":
			draw_circle(center, maxf(0.1, r * 0.45), Color(0.13, 0.09, 0.28, alpha * 0.9))
			stamp = "crescent"
		"seal": stamp = "rune"
		"choir": stamp = "note"
		"ripple":
			center.y += 24
			squash = 0.28
		"halo": center.y -= 18
	for i in 3:
		var rad := r * (0.51 + i * 0.23)
		_ellipse(center, rad, rad * squash, 0.12 * (i - 1), alpha * (1.0 - i * 0.18))
	for i in 8:
		var a := TAU * i / 8.0 + q * facing + phase_angle
		_stamp(stamp, center + Vector2(cos(a), sin(a) * squash) * r, 14 + 9 * sin(q * PI), a * 0.2, alpha)


func _branches(r: float, alpha: float, tree: bool) -> void:
	for i in 7:
		var side := (i - 3) / 3.0
		var root := target + Vector2(side * (8 if tree else 57), 47)
		var crown := root + Vector2(side * r * (0.9 if tree else -0.58), -r * (1.45 - absf(side) * 0.30))
		var mid := root.lerp(crown, 0.5) + Vector2(side * -18, -6)
		_stroke(PackedVector2Array([root, mid, crown]), ink, 5.0 + (1.0 - absf(side)) * 3, alpha)
		_stamp("leaf" if tree else glyph, crown, r * 0.48, side * 0.8, alpha)
		_stamp("leaf" if tree else "thorn", mid + Vector2(side * 9, -5), r * 0.30, side * 2.3, alpha)


func _spires(r: float, alpha: float) -> void:
	var rock := Color("#a89986") if finish != "shard" else Color("#93e5ff")
	for i in 7:
		var lane := (i - 3) / 3.0
		var foot := target + Vector2(lane * r, 39)
		var tip := foot + Vector2(lane * r * 0.3, -r * (1.3 - 0.6 * absf(lane)))
		var edge := foot + Vector2(13, 1)
		draw_colored_polygon(PackedVector2Array([foot - Vector2(13, 0), tip, edge]), Color(rock.darkened(0.23), alpha))
		draw_colored_polygon(PackedVector2Array([foot, tip, edge]), Color(rock.lightened(0.4), alpha))
		_stamp("snow" if finish == "shard" else "stone", tip - Vector2(0, 9), 19, lane, alpha)


func _waterfall(q: float, r: float, alpha: float, crest: bool) -> void:
	for i in 6:
		var lane := (i - 2.5) / 2.5
		var points := PackedVector2Array()
		for j in 21:
			var u := j / 20.0
			var p := target + Vector2(lane * r, lerpf(-r, 35, u))
			if crest:
				p.x += facing * sin(u * PI * 1.5 + q) * r * 0.55
				p.y -= cos(lane * 1.2) * 16
			points.append(p)
		_stroke(points, ink, 5.0, alpha)
		_stamp(glyph, points[4], 26, lane * 0.35, alpha)
	_ellipse(target + Vector2(0, 38), r, r * 0.18, 0, alpha)


# ---------------------------------------------------------------- 프로파일 전용 (duel_profiles.gd)

## 준비 동작: 공격자 뒤로 불꽃 꼬리가 부채처럼 펼쳐져 일렁인다 (홍련여우의 아홉 꼬리)
func _flame_tails(open: float, alpha: float, q: float) -> void:
	var n := int(profile.get("tails", 0))
	var root := origin + Vector2(-facing * 18, 14)
	for i in n:
		var side := (float(i) / maxi(1, n - 1)) - 0.5          # -0.5 ~ 0.5
		var base_a := PI * 0.5 + facing * (PI * 0.5 + side * 2.2)   # 뒤쪽 위로 부채꼴
		var length := (46.0 + 14.0 * (1.0 - absf(side) * 2.0)) * open
		var pts := PackedVector2Array()
		for j in 9:
			var u := j / 8.0
			var wave := sin(q * 14.0 + i * 1.3 + u * 4.0) * 0.35 * u
			var dir := Vector2.from_angle(-(base_a + wave))
			pts.append(root + Vector2(dir.x, dir.y * 0.9) * length * u)
		var col := Color("#ff5a2a").lerp(Color("#ffd36a"), 0.5 + 0.5 * sin(q * 9.0 + i))
		draw_polyline(pts, Color(col, alpha * 0.22), 13.0, true)
		draw_polyline(pts, Color(col, alpha * 0.85), 6.0, true)
		draw_polyline(pts, Color(1, 0.95, 0.8, alpha), 2.0, true)
		draw_circle(pts[-1], 4.0 * open, Color(1, 0.9, 0.6, alpha), true, -1, true)


## 후속 폭발: 첫 폭발 뒤로 대상 둘레에서 작은 폭발이 차례로 터진다 (다단 히트처럼)
func _after_bursts(q: float, r: float) -> void:
	var n := int(profile.get("after_bursts", 0))
	for k in n:
		var start := 0.12 + k * 0.2
		var qq := clampf((q - start) / 0.38, 0.0, 1.0)
		if qq <= 0.0 or qq >= 1.0:
			continue
		var at := target + Vector2(facing * (k % 2 * 2 - 1) * (26 + k * 10), -18 + k * 22)
		var a := sin(qq * PI)
		var rad := r * (0.35 + 0.5 * qq)
		_glow(at, rad, Color("#ff7a30"), a)
		_glow(at, rad * 0.5, Color("#fff0b0"), a)
		var ring := PackedVector2Array()
		for j in 25:
			var ang := TAU * j / 24.0
			ring.append(at + Vector2(cos(ang), sin(ang) * 0.8) * rad)
		_stroke(ring, Color("#ffb050"), 3.0, a * 0.8)
		for j in 6:
			var ang := phase_angle + TAU * j / 6.0 + k
			_stamp("ember", at + Vector2.from_angle(ang) * rad * 0.9, 12 + 8 * a, ang, a)


## 잔불: 폭발에서 튄 불티가 위로 솟았다가 떨어지며 꺼진다
func _embers(q: float) -> void:
	var n := int(profile.get("embers", 0))
	for i in n:
		var a := phase_angle + TAU * i / n + sin(i * 3.1) * 0.4
		var speed := 70.0 + 50.0 * (0.5 + 0.5 * sin(i * 1.9))
		var v := Vector2(cos(a) * speed, -absf(sin(a)) * speed - 40.0)
		var tt := q * 1.1
		var p := target + v * tt + Vector2(0, 160.0 * tt * tt)   # 중력
		var fade := (1.0 - smoothstep(0.5, 1.0, q)) * smoothstep(0.0, 0.06, q)
		var col := Color("#ffd060").lerp(Color("#ff4020"), q)
		draw_circle(p, 2.0 + 2.5 * (1.0 - q), Color(col, fade), true, -1, true)


# ---------------------------------------------------------------- VFX 스프라이트 시트 (프로파일 "sheet")

## 시트의 row 줄을 f(0~3, 소수)번째 프레임으로 그린다. 이웃 프레임을 겹쳐 그려 프레임 사이가 부드럽게 이어진다.
func _sheet(row: int, f: float, at: Vector2, width: float, alpha: float, angle: float = 0.0, flip: bool = false) -> void:
	if sheet == null or alpha <= 0.01 or width < 2.0:
		return
	f = clampf(f, 0.0, 3.0)
	var i0 := floori(f)
	var i1 := mini(3, i0 + 1)
	var fr := f - i0
	var cell := sheet.get_width() / 4.0
	var sz := Vector2(width, width)
	draw_set_transform(at, angle, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect_region(sheet, Rect2(-sz * 0.5, sz), Rect2(Vector2(i0, row) * cell, Vector2(cell, cell)), Color(1, 1, 1, alpha))
	if i1 != i0 and fr > 0.01:
		draw_texture_rect_region(sheet, Rect2(-sz * 0.5, sz), Rect2(Vector2(i1, row) * cell, Vector2(cell, cell)), Color(1, 1, 1, alpha * fr))
	draw_set_transform(Vector2.ZERO)


## 마법진에서 솟는 금빛 입자
func _rising_sparks(q: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	for i in 14:
		var k := fposmod(q * 0.9 + i * 0.137, 1.0)
		var x := origin.x + sin(i * 2.3) * 70.0
		var y := origin.y + 50.0 - k * 120.0
		var a := alpha * sin(k * PI)
		draw_circle(Vector2(x, y), 2.0 + (i % 3), Color(1.0, 0.85, 0.4, a), true, -1, true)


## 화염구 연쇄: 박자마다 화염구(시트 1줄)가 커지며 날아가고, 뒤로 작은 화염구가 꼬리처럼 따라온다
func _sheet_volley(q: float) -> void:
	var travel_beats := 1.5
	var beat_time := q * (beats - 1 + travel_beats)
	for i in beats:
		var u := (beat_time - i) / travel_beats
		if u <= 0 or u >= 1:
			continue
		var alpha := smoothstep(0, 0.08, u) * (1.0 - smoothstep(0.9, 1.0, u))
		for k in range(2, -1, -1):          # 꼬리 둘 → 머리
			var uk := maxf(0.0, u - k * 0.07)
			var p := origin.lerp(target, uk) + Vector2(0, -sin(PI * uk) * (26 + 10 * (i % 2)) + (i - (beats - 1) * 0.5) * 6.0 * sin(PI * uk))
			var nxt := origin.lerp(target, minf(1.0, uk + 0.02)) + Vector2(0, -sin(PI * minf(1.0, uk + 0.02)) * (26 + 10 * (i % 2)))
			var dir := (nxt - p).angle()
			var w := lerpf(64.0, 118.0, smoothstep(0.0, 0.55, uk)) * (1.0 - k * 0.24)
			var ang := dir if facing > 0 else dir - PI
			_glow(p, w * 0.32, Color("#ff9a40"), alpha * (0.6 - k * 0.15))
			_sheet(1, 3.0 * smoothstep(0.0, 0.6, uk), p, w, alpha * (1.0 - k * 0.3), ang, facing < 0)


func _sheet_landing() -> Vector2:
	return target + (Vector2(0.0, 6.0) if hit else Vector2(facing * 44.0, 46.0))


## 마무리: 폭발(시트 2줄)이 터졌다가 연기·잔불(시트 3줄)로 흩어진다. 빗나감이면 대상 뒤쪽 땅에서 작게.
func _sheet_finale(q: float) -> void:
	var at := _sheet_landing()
	var scale_k := 1.0 if hit else 0.6
	var boom := 1.0 - smoothstep(0.34, 0.55, q)
	_glow(at, 120.0 * scale_k * smoothstep(0.0, 0.08, q), Color("#ffb050"), boom * 0.8)
	_sheet(2, 3.0 * smoothstep(0.0, 0.24, q), at + Vector2(0, -24) * scale_k, lerpf(170.0, 250.0, smoothstep(0.0, 0.3, q)) * scale_k, boom)
	var smoke := smoothstep(0.26, 0.38, q) * (1.0 - smoothstep(0.82, 1.0, q))
	_sheet(3, 3.0 * smoothstep(0.3, 1.0, q), at + Vector2(facing * 8.0, -30) * scale_k, 230.0 * scale_k, smoke)
	if int(profile.get("embers", 0)) > 0 and hit:
		var save := target
		target = at
		_embers(q)
		target = save
