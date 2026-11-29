class_name TitleBG
extends Control
## 타이틀 화면 배경: 밤하늘 그라데이션 + 반짝이는 별 + 천천히 도는 마법진 + 네 속성 빛 알갱이 + 떠다니는 정령들.
## 모두 코드로 그린다 (그림 파일 없음).

const EL_COLORS := {
	"fire": Color(1.0, 0.45, 0.25),
	"water": Color(0.35, 0.65, 1.0),
	"grass": Color(0.45, 0.9, 0.4),
	"wind": Color(0.85, 0.95, 1.0),
}

var time := 0.0
var stars: Array = []      # [pos(0~1), size, phase]
var motes: Array = []      # [x(0~1), speed, phase, color]
var spirits: Array = []    # [TextureRect, angle offset]
var circle_center := Vector2(0.5, 0.47)   # 화면 비율
var show_spirits := true                  # 정령사 만들기 화면에서는 끔 (글을 가리지 않게)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		stars.append([Vector2(rng.randf(), rng.randf() * 0.7), rng.randf_range(1.0, 2.6), rng.randf() * TAU])
	var cols := EL_COLORS.values()
	for i in 40:
		motes.append([rng.randf(), rng.randf_range(0.02, 0.06), rng.randf(), cols[i % cols.size()]])
	# 네 속성 첫 정령이 마법진 둘레를 천천히 돈다
	var ids := ["emberbean", "dewdrop", "pebble", "breezebird"] if show_spirits else []
	for i in ids.size():
		var tr := TextureRect.new()
		tr.texture = load("res://assets/sprites/spirits/%s.png" % ids[i])
		tr.custom_minimum_size = Vector2(96, 96)
		tr.size = Vector2(96, 96)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
		spirits.append([tr, TAU * i / ids.size()])


func _process(delta: float) -> void:
	time += delta
	var c := size * circle_center
	var rx := minf(size.x * 0.36, 300.0)
	var ry := rx * 0.42
	for o in spirits:
		var tr: TextureRect = o[0]
		var a: float = o[1] + time * 0.35
		var depth := (sin(a) + 1.0) * 0.5          # 0 = 뒤, 1 = 앞
		var s := lerpf(0.7, 1.15, depth)
		tr.scale = Vector2(s, s)
		tr.pivot_offset = tr.size * 0.5
		tr.position = c + Vector2(cos(a) * rx, sin(a) * ry - 30.0 + sin(time * 2.0 + a) * 8.0) - tr.size * 0.5
		tr.modulate = Color(1, 1, 1, lerpf(0.55, 1.0, depth))
		tr.z_index = 1 if depth > 0.5 else 0
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# 하늘: 위 남색 → 아래 보라 (가로 띠로 그라데이션)
	var top := Color(0.04, 0.05, 0.13)
	var bottom := Color(0.2, 0.1, 0.25)
	var bands := 32
	for i in bands:
		var k := float(i) / float(bands - 1)
		draw_rect(Rect2(0, h * float(i) / bands, w, h / bands + 1.0), top.lerp(bottom, k))
	# 별
	for st in stars:
		var p: Vector2 = st[0]
		var tw := 0.5 + 0.5 * sin(time * 2.0 + float(st[2]))
		draw_circle(Vector2(p.x * w, p.y * h), float(st[1]) * (0.6 + 0.4 * tw), Color(1, 1, 0.9, 0.3 + 0.6 * tw))
	# 먼 산 실루엣
	var hills := PackedVector2Array([Vector2(0, h)])
	for i in 13:
		var x := w * float(i) / 12.0
		hills.append(Vector2(x, h * 0.78 - sin(float(i) * 1.7) * 40.0 - cos(float(i) * 0.9) * 26.0))
	hills.append(Vector2(w, h))
	draw_colored_polygon(hills, Color(0.08, 0.06, 0.14))
	if show_spirits:
		_draw_circle_magic()
	_draw_motes()


func _draw_circle_magic() -> void:
	var w := size.x
	var h := size.y
	# 마법진
	var c := size * circle_center
	var rx := minf(w * 0.36, 300.0)
	var ry := rx * 0.42
	var glow := 0.6 + 0.2 * sin(time * 1.5)
	for i in 3:
		_ellipse(c, rx * (1.0 + i * 0.08), ry * (1.0 + i * 0.08), Color(1.0, 0.85, 0.45, (0.5 - i * 0.15) * glow), 3.0 - i)
	_ellipse(c, rx * 0.72, ry * 0.72, Color(0.75, 0.6, 1.0, 0.5 * glow), 2.0)
	# 육각별: 두 삼각형이 반대로 돈다
	for tri in 2:
		var pts := PackedVector2Array()
		var rot := time * (0.25 if tri == 0 else -0.25) + (PI / 3.0 if tri == 1 else 0.0)
		for j in 4:
			var a := rot + TAU * j / 3.0
			pts.append(c + Vector2(cos(a) * rx * 0.7, sin(a) * ry * 0.7))
		draw_polyline(pts, Color(1.0, 0.9, 0.6, 0.55 * glow), 2.0)
	# 둘레의 작은 룬 점
	for j in 16:
		var a := -time * 0.15 + TAU * j / 16.0
		draw_circle(c + Vector2(cos(a) * rx * 0.86, sin(a) * ry * 0.86), 3.0, Color(1.0, 0.85, 0.5, 0.7 * glow))


func _draw_motes() -> void:
	var w := size.x
	var h := size.y
	# 속성 빛 알갱이 (아래에서 위로 떠오름)
	for m in motes:
		var y := 1.0 - fmod(float(m[2]) + time * float(m[1]), 1.0)
		var x := float(m[0]) + sin(time + float(m[2]) * 10.0) * 0.02
		var col: Color = m[3]
		var a2 := sin(y * PI)
		draw_circle(Vector2(x * w, y * h), 3.5, Color(col, 0.7 * a2))
		draw_circle(Vector2(x * w, y * h), 8.0, Color(col, 0.12 * a2))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)
