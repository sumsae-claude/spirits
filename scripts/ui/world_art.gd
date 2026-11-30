class_name WorldArt
extends RefCounted
## 챕터 지도·대륙 지도 그림 (원작풍 세계 지도): 노이즈로 해안선·땅빛을 그린 저해상도 그림 + 산·숲·물결 장식.
## 지점은 world_map.gd가 빛(파랑 = 갈 수 있음, 금색 = 지나감, 빨강 = 아직 못 감)으로 그린다.

const RES := 2.0

## 지역 속성별 땅 색 [낮은 땅, 높은 땅]
const BIOME := {
	"grass": [Color8(98, 150, 76), Color8(140, 178, 96)],
	"fire": [Color8(150, 104, 70), Color8(196, 140, 88)],
	"water": [Color8(110, 160, 120), Color8(150, 190, 140)],
	"wind": [Color8(196, 176, 120), Color8(220, 204, 150)],
	"city": [Color8(150, 150, 140), Color8(180, 180, 168)],
	"ash": [Color8(118, 110, 116), Color8(146, 138, 142)],       # 세렌 대륙 잿빛 황야
	"dungeon": [Color8(84, 70, 96), Color8(108, 92, 120)],       # 실타래 미궁 둘레
	"temple": [Color8(226, 220, 196), Color8(246, 240, 214)],    # 원초의 신전 섬
}

## 세계 지도의 땅 덩어리: [가운데(비율), 반지름(비율)]
const LANDMASSES := [
	[Vector2(0.25, 0.5), Vector2(0.23, 0.38)],    # 루미나 대륙
	[Vector2(0.75, 0.5), Vector2(0.2, 0.34)],     # 세렌 대륙
	[Vector2(0.885, 0.13), Vector2(0.055, 0.07)], # 원초의 신전 섬
	[Vector2(0.5, 0.86), Vector2(0.05, 0.05)],    # 바다의 작은 섬
	[Vector2(0.52, 0.2), Vector2(0.035, 0.04)],
]
const SEA := Color8(52, 98, 150)
const SEA2 := Color8(78, 130, 178)
const SHORE := Color8(222, 206, 150)


static func _noise(seed_v: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	return n


## 챕터(지역) 지도: 가운데 큰 땅 + 둘레 바다, 물 지역은 호수 몇 개
static func region_texture(sz: Vector2, el: String, seed_v: int) -> ImageTexture:
	var w := int(ceil(sz.x / RES))
	var h := int(ceil(sz.y / RES))
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var shape := _noise(seed_v, 0.006)
	var tone := _noise(seed_v + 3, 0.02)
	var lake := _noise(seed_v + 9, 0.007)
	var river := _noise(seed_v + 21, 0.004)
	var cols: Array = BIOME.get(el, BIOME["grass"])
	for y in h:
		for x in w:
			var p := Vector2(x * RES, y * RES)
			var u := p / sz - Vector2(0.5, 0.5)
			var edge := maxf(absf(u.x) * 2.0, absf(u.y) * 2.0)   # 0 가운데 → 1 가장자리
			var land := 1.0 - edge * 1.22 + shape.get_noise_2d(p.x, p.y) * 0.35
			var n := 0.5 + 0.5 * tone.get_noise_2d(p.x, p.y)
			# 원작풍 양피지 지도: 점묘 보라 바다 + 갈색·주황·분홍 겹 해안선 + 양피지 땅
			var c: Color
			var dith := (float((x * 7 + y * 13) % 5) - 2.0) * 0.012
			if land < 0.0:
				c = Color8(104, 100, 160).lerp(Color8(140, 138, 198), clampf(1.0 + land * 5.0, 0.0, 1.0) * 0.7 + n * 0.3)
				c = c.lightened(0.05) if (x + y) % 2 == 0 else c.darkened(0.05)
			elif land < 0.012:
				c = Color8(100, 62, 38)
			elif land < 0.03:
				c = Color8(224, 160, 80)
			elif land < 0.045:
				c = Color8(226, 172, 184)
			else:
				c = Color8(218, 198, 156).lerp(Color8(198, 176, 134), n).lerp(cols[0], 0.1)
				c = c.lightened(dith)
				if el == "water" and lake.get_noise_2d(p.x, p.y) > 0.32:
					c = Color8(126, 124, 184)
				elif el == "fire" and lake.get_noise_2d(p.x, p.y) > 0.4:
					c = Color8(150, 60, 34)   # 용암 지대
				if land > 0.12 and absf(river.get_noise_2d(p.x, p.y)) < 0.016:
					c = Color8(214, 92, 40) if el == "fire" else Color8(236, 226, 200)   # 강 = 옅은 선 (불 지역은 용암 강)
			img.set_pixel(x, y, c)
	img.resize(int(sz.x), int(sz.y), Image.INTERPOLATE_NEAREST)   # 원작 도트 느낌 (점묘 바다가 살게)
	return ImageTexture.create_from_image(img)


## 지역 지도 장식: 지점 근처는 비우고 산·숲·물결을 흩뿌린다
static func region_decos(sz: Vector2, el: String, avoid: Array, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out := []
	var kinds := {"grass": ["tree", "tree", "tree", "mountain"], "fire": ["volcano", "mountain", "mountain", "tree"],
		"water": ["tree", "tree", "mountain", "reed"], "wind": ["mesa", "mesa", "mountain", "tree"]}
	var pool: Array = kinds.get(el, kinds["grass"])
	for i in 170:
		var p := Vector2(rng.randf_range(0.04, 0.96) * sz.x, rng.randf_range(0.04, 0.96) * sz.y)
		var ok := true
		for a in avoid:
			if p.distance_to(a) < 70.0:
				ok = false
				break
		if not ok:
			continue
		var u := p / sz - Vector2(0.5, 0.5)
		if maxf(absf(u.x), absf(u.y)) > 0.42:
			out.append({"k": "wave", "p": p, "s": 1.0})
			continue
		out.append({"k": pool[rng.randi() % pool.size()], "p": p, "s": rng.randf_range(0.8, 1.3)})
	out.sort_custom(func(a, b): return (a["p"] as Vector2).y < (b["p"] as Vector2).y)
	return out


## 대륙 지도: 네 지역이 속성 땅빛으로 이어진 큰 섬 + 가운데 도시
static func continent_texture(sz: Vector2, centers: Dictionary, city: Vector2, seed_v: int) -> ImageTexture:
	var w := int(ceil(sz.x / RES))
	var h := int(ceil(sz.y / RES))
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var shape := _noise(seed_v, 0.005)
	var tone := _noise(seed_v + 5, 0.02)
	var warp := _noise(seed_v + 11, 0.008)
	for y in h:
		for x in w:
			var p := Vector2(x * RES, y * RES)
			var u := (p / sz - Vector2(0.5, 0.5)) * 2.0
			var land := 1.0 - u.length() * 0.95 + shape.get_noise_2d(p.x, p.y) * 0.4
			var n := 0.5 + 0.5 * tone.get_noise_2d(p.x, p.y)
			var c: Color
			if land < 0.0:
				c = SEA.lerp(SEA2, clampf(1.0 + land * 3.0, 0.0, 1.0) * 0.8 + n * 0.2)
			elif land < 0.05:
				c = SHORE
			else:
				# 가장 가까운 지역 속성 (경계를 노이즈로 흔든다)
				var q := p / sz + Vector2(warp.get_noise_2d(p.x, p.y), warp.get_noise_2d(p.x + 500.0, p.y)) * 0.08
				var best := "city"
				var bd := q.distance_to(city) * 1.7
				for el in centers:
					var d := q.distance_to(centers[el])
					if d < bd:
						bd = d
						best = str(el)
				var cs: Array = BIOME[best]
				c = (cs[0] as Color).lerp(cs[1], n)
			img.set_pixel(x, y, c)
	img.resize(int(sz.x), int(sz.y), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


## 세계 지도 (화면보다 큰 그림): 루미나·세렌 두 대륙 + 하늘섬 + 작은 섬들. spots = {id: {"p": 비율 위치, "biome"}}
static func world_texture(sz: Vector2, spots: Dictionary, seed_v: int) -> ImageTexture:
	var w := int(ceil(sz.x / (RES * 1.5)))
	var h := int(ceil(sz.y / (RES * 1.5)))
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var shape := _noise(seed_v, 0.004)
	var tone := _noise(seed_v + 5, 0.016)
	var warp := _noise(seed_v + 11, 0.006)
	var river := _noise(seed_v + 21, 0.003)
	for y in h:
		for x in w:
			var p := Vector2(x, y) * RES * 1.5
			var f := p / sz
			var land := -1.0
			for m in LANDMASSES:
				var d := (f - (m[0] as Vector2)) / (m[1] as Vector2)
				land = maxf(land, 1.0 - d.length())
			land += shape.get_noise_2d(p.x, p.y) * 0.32
			var n := 0.5 + 0.5 * tone.get_noise_2d(p.x, p.y)
			var c: Color
			if land < 0.0:
				c = SEA.lerp(SEA2, clampf(1.0 + land * 3.0, 0.0, 1.0) * 0.8 + n * 0.2)
			elif land < 0.04:
				c = SHORE
			else:
				var q := f + Vector2(warp.get_noise_2d(p.x, p.y), warp.get_noise_2d(p.x + 500.0, p.y)) * 0.05
				var best := "city"
				var bd := 99.0
				for id in spots:
					var dd := q.distance_to(spots[id]["p"])
					if dd < bd:
						bd = dd
						best = str(spots[id]["biome"])
				var cs: Array = BIOME.get(best, BIOME["city"])
				c = (cs[0] as Color).lerp(cs[1], n)
				if land > 0.12 and absf(river.get_noise_2d(p.x, p.y)) < 0.018 and best != "temple":
					c = SEA2   # 강
			img.set_pixel(x, y, c)
	img.resize(int(sz.x / 2.0), int(sz.y / 2.0), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


## 세계 지도 장식: 땅 위 산·숲·화산·폐허, 바다 물결·배, 하늘섬 구름
static func world_decos(sz: Vector2, spots: Dictionary, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out := []
	var by_biome := {"grass": ["tree", "tree", "tree"], "fire": ["volcano", "mountain"], "water": ["tree", "reed"],
		"wind": ["mesa", "mountain"], "city": ["tree"], "ash": ["ruin", "deadtree", "mountain"], "dungeon": ["ruin", "deadtree"], "temple": ["cloud"]}
	for i in 520:
		var f := Vector2(rng.randf(), rng.randf())
		var land := -1.0
		for m in LANDMASSES:
			land = maxf(land, 1.0 - ((f - (m[0] as Vector2)) / (m[1] as Vector2)).length())
		var near := false
		for id in spots:
			if f.distance_to(spots[id]["p"]) < 0.045:
				near = true
				break
		if near:
			continue
		var p := f * sz
		if land < -0.15:
			if rng.randf() < 0.25:
				out.append({"k": "wave", "p": p, "s": 1.4})
			continue
		if land < 0.08:
			continue
		var best := "city"
		var bd := 99.0
		for id in spots:
			var dd := f.distance_to(spots[id]["p"])
			if dd < bd:
				bd = dd
				best = str(spots[id]["biome"])
		var pool: Array = by_biome.get(best, ["tree"])
		out.append({"k": pool[rng.randi() % pool.size()], "p": p, "s": rng.randf_range(1.0, 1.6)})
	out.append({"k": "ship", "p": Vector2(0.5, 0.55) * sz, "s": 1.6})
	out.sort_custom(func(a, b): return (a["p"] as Vector2).y < (b["p"] as Vector2).y)
	return out


## 장식 하나 그리기 (CanvasItem 위에)
static func draw_deco(ci: CanvasItem, d: Dictionary, t: float) -> void:
	var p: Vector2 = d["p"]
	var s: float = d["s"]
	match str(d["k"]):
		"tree":
			ci.draw_circle(p + Vector2(2, 6) * s, 9.0 * s, Color(0, 0, 0, 0.18))
			ci.draw_circle(p, 9.0 * s, Color8(48, 104, 52))
			ci.draw_circle(p + Vector2(-3, -3) * s, 5.0 * s, Color8(84, 146, 76))
			ci.draw_circle(p + Vector2(10, 4) * s, 7.0 * s, Color8(56, 116, 58))
		"mountain":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 12) * s, p + Vector2(0, -20) * s, p + Vector2(22, 12) * s]), Color8(120, 110, 100))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 12) * s, p + Vector2(0, -20) * s, p + Vector2(-2, 12) * s]), Color8(150, 140, 128))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -11) * s, p + Vector2(0, -20) * s, p + Vector2(6, -11) * s]), Color8(240, 240, 245))
		"volcano":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 12) * s, p + Vector2(-6, -16) * s, p + Vector2(6, -16) * s, p + Vector2(24, 12) * s]), Color8(110, 70, 56))
			ci.draw_circle(p + Vector2(0, -18) * s, 5.0 * s, Color(1.0, 0.5, 0.15, 0.6 + 0.3 * sin(t * 3.0)))
			ci.draw_circle(p + Vector2(4, -30) * s, 4.0 * s, Color(0.5, 0.45, 0.45, 0.5))
		"mesa":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 10) * s, p + Vector2(-18, -10) * s, p + Vector2(18, -10) * s, p + Vector2(24, 10) * s]), Color8(178, 136, 92))
			ci.draw_rect(Rect2(p + Vector2(-18, -10) * s, Vector2(36, 5) * s), Color8(212, 180, 128))
		"reed":
			for i in 3:
				ci.draw_line(p + Vector2(-4 + i * 4, 6), p + Vector2(-5 + i * 5, -8), Color8(80, 120, 70), 2.0)
		"ruin":
			ci.draw_rect(Rect2(p + Vector2(-14, -10) * s, Vector2(6, 20) * s), Color8(170, 164, 156))
			ci.draw_rect(Rect2(p + Vector2(6, -4) * s, Vector2(6, 14) * s), Color8(150, 144, 136))
			ci.draw_rect(Rect2(p + Vector2(-16, 10) * s, Vector2(30, 4) * s), Color8(120, 114, 108))
		"deadtree":
			ci.draw_line(p + Vector2(0, 10) * s, p + Vector2(0, -10) * s, Color8(80, 66, 60), 3.0)
			ci.draw_line(p + Vector2(0, -2) * s, p + Vector2(-7, -9) * s, Color8(80, 66, 60), 2.0)
			ci.draw_line(p + Vector2(0, -5) * s, p + Vector2(6, -12) * s, Color8(80, 66, 60), 2.0)
		"cloud":
			for i in 3:
				ci.draw_circle(p + Vector2(-10 + i * 10, sin(t + i) * 2.0) * s, 8.0 * s, Color(1, 1, 1, 0.75))
		"ship":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-16, 0) * s, p + Vector2(16, 0) * s, p + Vector2(10, 8) * s, p + Vector2(-10, 8) * s]), Color8(120, 78, 44))
			ci.draw_line(p + Vector2(0, 0), p + Vector2(0, -24) * s, Color8(90, 60, 36), 2.0)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(1, -22) * s, p + Vector2(14, -6) * s, p + Vector2(1, -4) * s]), Color8(240, 236, 220))
		"wave":
			var pts := PackedVector2Array()
			for i in 5:
				pts.append(p + Vector2(-10.0 + 5.0 * i, sin(i * 1.5 + t * 1.5) * 2.0))
			ci.draw_polyline(pts, Color(1, 1, 1, 0.35), 2.0)


## 지도 테두리 (양피지 느낌) + 나침반
static func draw_frame(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color8(92, 64, 36), false, 10.0)
	ci.draw_rect(r.grow(-7.0), Color8(214, 180, 120), false, 3.0)
	var c := r.position + r.size - Vector2(56, 56)
	for i in 4:
		var a := TAU * i / 4.0 - PI / 2.0
		var tip := c + Vector2(cos(a), sin(a)) * 26.0
		var side := Vector2(cos(a + PI / 2.0), sin(a + PI / 2.0)) * 6.0
		ci.draw_colored_polygon(PackedVector2Array([tip, c + side, c - side]), Color8(230, 200, 140) if i == 0 else Color8(180, 150, 100))
	ci.draw_circle(c, 5.0, Color8(92, 64, 36))
