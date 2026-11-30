class_name TerrainPainter
extends Node2D
## 원작풍 전투 맵: 칸마다 타일을 따로 그리지 않고, 지형을 하나로 이어진 풍경으로 그린다.
## 전투 시작 때 한 번만 만든다 — 저해상도 지형 색 그림(경계를 노이즈로 흔들어 자연스럽게) + 나무·바위·집 같은 장식.
## 지형 규칙(grid.terrain)은 그대로이고, 그림만 바뀐다. battle.gd가 show_behind_parent로 맨 아래에 깐다.

const RES := 7.0            # 지형 색 그림 한 픽셀 = 월드 7px (선형 보간으로 부드럽게 번진다)
const MARGIN_HEX := 3       # 맵 둘레로 더 그리는 여유 (카메라가 가장자리를 보여 줄 때)

var grid: HexGrid
var theme := "meadow"
var tex: ImageTexture = null
var area := Rect2()
var outer_col := Color(0.2, 0.3, 0.16)
var decos: Array = []       # [{"kind", "pos", "s", "c"}]
var rng := RandomNumberGenerator.new()


## 테마별 색 (평지·숲 바닥·물·모래·용암·바깥)
static func palette(theme_id: String) -> Dictionary:
	var p := {
		"plain": Color8(112, 162, 80), "plain2": Color8(136, 184, 94),
		"forest": Color8(54, 106, 56), "water": Color8(66, 124, 192), "hill": Color8(198, 172, 112),
		"lava": Color8(128, 44, 26), "outer": Color8(84, 128, 64),
	}
	match theme_id:
		"village":
			p["hill"] = Color8(178, 142, 94)          # 흙길
		"ruins", "fortress":
			p["plain"] = Color8(150, 142, 122); p["plain2"] = Color8(170, 162, 140); p["outer"] = Color8(110, 104, 92)
		"swamp":
			p["plain"] = Color8(96, 124, 76); p["plain2"] = Color8(112, 138, 84); p["water"] = Color8(74, 104, 86); p["outer"] = Color8(70, 92, 60)
		"volcano":
			p["plain"] = Color8(104, 82, 70); p["plain2"] = Color8(122, 96, 80); p["outer"] = Color8(70, 52, 46); p["forest"] = Color8(70, 84, 50)
		"canyon", "training":
			p["plain"] = Color8(186, 160, 112); p["plain2"] = Color8(202, 178, 126); p["outer"] = Color8(150, 122, 86); p["hill"] = Color8(214, 190, 136)
		"lakes":
			p["plain"] = Color8(118, 168, 98); p["outer"] = Color8(70, 116, 170)
		"altar":
			p["plain"] = Color8(142, 150, 120); p["plain2"] = Color8(160, 168, 136)
	return p


func build(p_grid: HexGrid, p_theme: String, seed_v: int) -> void:
	grid = p_grid
	theme = p_theme
	rng.seed = seed_v
	var pal := palette(theme)
	outer_col = pal["outer"]
	var hs := grid.size
	var tl := grid.to_pixel(Vector2i(0, 0)) - Vector2(hs * 2.0 * MARGIN_HEX, hs * 2.0 * MARGIN_HEX)
	var br := grid.to_pixel(Vector2i(grid.cols - 1, grid.rows - 1)) + Vector2(hs * 2.0 * MARGIN_HEX, hs * 2.0 * MARGIN_HEX)
	area = Rect2(tl, br - tl)
	var w := int(ceil(area.size.x / RES))
	var h := int(ceil(area.size.y / RES))
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var jitter := FastNoiseLite.new()
	jitter.seed = seed_v
	jitter.frequency = 0.008
	var tone := FastNoiseLite.new()
	tone.seed = seed_v + 7
	tone.frequency = 0.03
	var amp := hs * 0.95   # 경계를 크게 흔들어 육각 모양이 드러나지 않게
	for y in h:
		for x in w:
			var p := tl + Vector2(x * RES, y * RES)
			var jp := p + Vector2(jitter.get_noise_2d(p.x, p.y), jitter.get_noise_2d(p.x + 900.0, p.y - 400.0)) * amp
			var c := grid.from_pixel(jp)
			var tid := grid.terrain_at(c) if grid.in_bounds(c) else _outer_terrain()
			var n := 0.5 + 0.5 * tone.get_noise_2d(p.x, p.y)
			img.set_pixel(x, y, _ground(tid, n, pal))
	# 한 번 더 부드럽게 (축소했다 키우기)
	var small := img.duplicate() as Image
	small.resize(maxi(2, w / 2), maxi(2, h / 2), Image.INTERPOLATE_BILINEAR)
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	tex = ImageTexture.create_from_image(small)
	_make_decos(pal)
	queue_redraw()


func _outer_terrain() -> String:
	match theme:
		"forest", "forest_road", "swamp":
			return "forest"
		"lakes":
			return "water"
		"canyon", "training":
			return "hill"
	return "plain"


func _ground(tid: String, n: float, pal: Dictionary) -> Color:
	match tid:
		"forest":
			return (pal["forest"] as Color).lerp((pal["forest"] as Color).lightened(0.15), n)
		"water":
			return (pal["water"] as Color).lerp((pal["water"] as Color).lightened(0.18), n)
		"hill":
			return (pal["hill"] as Color).lerp((pal["hill"] as Color).darkened(0.1), n)
		"lava":
			return (pal["lava"] as Color).lerp(Color8(196, 78, 30), n * 0.6)
	return (pal["plain"] as Color).lerp(pal["plain2"], n)


## 장식 목록 (한 번 정해 두고 _draw에서 그린다)
func _make_decos(pal: Dictionary) -> void:
	decos.clear()
	for row in range(-MARGIN_HEX, grid.rows + MARGIN_HEX):
		for col in range(-MARGIN_HEX, grid.cols + MARGIN_HEX):
			var c := Vector2i(col, row)
			var center := grid.to_pixel(c)
			var inside := grid.in_bounds(c)
			var tid := grid.terrain_at(c) if inside else _outer_terrain()
			var hs := grid.size
			match tid:
				"forest":
					for i in 4 + rng.randi() % 2:
						decos.append({"kind": "tree", "pos": center + Vector2(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.7, 0.7)) * hs, "s": rng.randf_range(1.05, 1.45),
							"c": Color8(46, 108, 52) if theme != "swamp" else Color8(64, 96, 58)})
				"rock":
					var k := "boulder"
					match theme:
						"village":
							k = "house"
						"ruins", "fortress", "altar":
							k = "pillar"
						"canyon", "training":
							k = "cliff"
					decos.append({"kind": k, "pos": center, "s": 1.0, "c": Color.WHITE})
				"water":
					for i in 2:
						decos.append({"kind": "ripple", "pos": center + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.4, 0.4)) * hs, "s": rng.randf_range(0.7, 1.1), "c": Color(1, 1, 1, 0.5)})
					if theme == "swamp" and rng.randf() < 0.4:
						decos.append({"kind": "reed", "pos": center + Vector2(rng.randf_range(-0.4, 0.4), 0.2) * hs, "s": 1.0, "c": Color8(90, 120, 60)})
				"hill":
					if theme == "village":
						continue   # 흙길은 깔끔하게
					for i in 3:
						decos.append({"kind": "pebble", "pos": center + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.5)) * hs, "s": 1.0, "c": (pal["hill"] as Color).darkened(0.25)})
				"lava":
					decos.append({"kind": "crack", "pos": center, "s": rng.randf_range(0.8, 1.2), "c": Color8(255, 150, 60)})
				_:
					if not inside and rng.randf() < 0.35:
						decos.append({"kind": "tree", "pos": center + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * hs, "s": 1.0, "c": Color8(60, 112, 58)})
					elif rng.randf() < 0.22:
						var fk := "flower" if theme in ["meadow", "village", "altar"] and rng.randf() < 0.5 else "tuft"
						if theme in ["ruins", "fortress"]:
							fk = "crack_stone"
						elif theme in ["volcano"]:
							fk = "ash"
						elif theme in ["canyon", "training"]:
							fk = "pebble"
						decos.append({"kind": fk, "pos": center + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.5)) * hs, "s": 1.0,
							"c": [Color8(250, 236, 120), Color8(255, 255, 255), Color8(240, 160, 180)][rng.randi() % 3]})
	# 나무는 아래쪽이 앞에 오게
	decos.sort_custom(func(a, b): return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y)


func _draw() -> void:
	if tex == null:
		return
	draw_rect(Rect2(area.position - Vector2(3000, 3000), area.size + Vector2(6000, 6000)), outer_col)
	draw_texture_rect(tex, area, false)
	for d in decos:
		_draw_deco(d)


func _draw_deco(d: Dictionary) -> void:
	var p: Vector2 = d["pos"]
	var s: float = d["s"]
	var c: Color = d["c"]
	match str(d["kind"]):
		"tree":
			var r := 15.0 * s
			draw_circle(p + Vector2(2, r * 0.55), r * 0.95, Color(0, 0, 0, 0.22))
			draw_circle(p, r, c.darkened(0.25))
			draw_circle(p + Vector2(-r * 0.15, -r * 0.2), r * 0.82, c)
			draw_circle(p + Vector2(-r * 0.35, -r * 0.45), r * 0.4, c.lightened(0.25))
		"boulder":
			var r := grid.size * 0.72
			draw_circle(p + Vector2(3, r * 0.5), r * 0.9, Color(0, 0, 0, 0.25))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r, r * 0.5), p + Vector2(-r * 0.7, -r * 0.5), p + Vector2(0, -r * 0.85), p + Vector2(r * 0.85, -r * 0.3), p + Vector2(r, r * 0.55)]), Color8(108, 104, 98))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.7, -r * 0.5), p + Vector2(0, -r * 0.85), p + Vector2(r * 0.2, -r * 0.05), p + Vector2(-r * 0.3, r * 0.1)]), Color8(160, 156, 148))
		"cliff":
			var r := grid.size * 0.62
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r, r * 0.55), p + Vector2(-r * 0.8, -r * 0.6), p + Vector2(r * 0.7, -r * 0.7), p + Vector2(r, r * 0.55)]), Color8(150, 112, 78))
			draw_rect(Rect2(p + Vector2(-r * 0.8, -r * 0.7), Vector2(r * 1.5, r * 0.3)), Color8(196, 160, 110))
			for i in 3:
				draw_line(p + Vector2(-r * 0.5 + i * r * 0.5, -r * 0.35), p + Vector2(-r * 0.6 + i * r * 0.5, r * 0.45), Color8(118, 86, 60), 2.0)
		"house":
			var r := grid.size * 0.7
			draw_rect(Rect2(p + Vector2(-r * 0.8, -r * 0.2), Vector2(r * 1.6, r * 0.95)), Color8(226, 206, 168))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.15), p + Vector2(0, -r * 0.95), p + Vector2(r, -r * 0.15)]), Color8(176, 74, 58))
			draw_rect(Rect2(p + Vector2(-r * 0.18, r * 0.25), Vector2(r * 0.36, r * 0.5)), Color8(120, 82, 52))
			draw_rect(Rect2(p + Vector2(r * 0.35, r * 0.05), Vector2(r * 0.3, r * 0.25)), Color8(150, 200, 230))
		"pillar":
			var r := grid.size * 0.6
			draw_circle(p + Vector2(3, r * 0.9), r * 0.8, Color(0, 0, 0, 0.25))
			draw_rect(Rect2(p + Vector2(-r * 0.45, -r * 1.1), Vector2(r * 0.9, r * 1.9)), Color8(196, 190, 176))
			draw_rect(Rect2(p + Vector2(-r * 0.45, -r * 1.1), Vector2(r * 0.3, r * 1.9)), Color8(220, 216, 204))
			draw_rect(Rect2(p + Vector2(-r * 0.65, r * 0.65), Vector2(r * 1.3, r * 0.3)), Color8(150, 144, 132))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.45, -r * 1.1), p + Vector2(r * 0.1, -r * 1.35), p + Vector2(r * 0.45, -r * 1.0)]), Color8(170, 164, 150))
		"ripple":
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(p + Vector2(-14.0 * s + 4.7 * s * i, sin(i * 1.4) * 2.5))
			draw_polyline(pts, c, 2.0)
		"reed":
			for i in 3:
				draw_line(p + Vector2(-5 + i * 5, 6), p + Vector2(-6 + i * 6, -12), c, 2.0)
		"pebble":
			draw_circle(p, 3.0, c)
		"crack":
			var pts := PackedVector2Array([p + Vector2(-16, -6) * s, p + Vector2(-4, 2) * s, p + Vector2(4, -4) * s, p + Vector2(16, 6) * s])
			draw_polyline(pts, Color(c, 0.9), 3.0)
			draw_polyline(pts, Color(1, 0.9, 0.6, 0.7), 1.0)
		"flower":
			draw_circle(p, 2.6, c)
			draw_circle(p + Vector2(5, 3), 2.2, c)
		"tuft":
			draw_line(p, p + Vector2(-3, -6), Color8(70, 120, 56), 2.0)
			draw_line(p, p + Vector2(0, -8), Color8(80, 136, 62), 2.0)
			draw_line(p, p + Vector2(3, -6), Color8(70, 120, 56), 2.0)
		"crack_stone":
			draw_line(p, p + Vector2(10, 4), Color(0, 0, 0, 0.25), 2.0)
			draw_line(p + Vector2(10, 4), p + Vector2(14, -3), Color(0, 0, 0, 0.25), 2.0)
		"ash":
			draw_circle(p, 2.5, Color8(70, 60, 56))
