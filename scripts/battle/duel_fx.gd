class_name DuelFx
extends Control
## 전투 연출 창(DuelView) 안의 기술 연출. 기술 이름·속성으로 연출 종류를 골라 그린다.
## kind: melee slash whip pierce orb burst breath beam wave storm rain vine quake thunder petals ice magic
## (skills.json의 "fx"가 있으면 그것을 쓴다)

var kind := "orb"
var col := Color.WHITE
var from := Vector2.ZERO     # 공격자 가운데
var to := Vector2.ZERO       # 대상 가운데
var t := 0.0                 # 0 → 1
var seed_v := 0


## 연출 길이 (초)
static func duration(k: String) -> float:
	match k:
		"slash", "whip", "pierce", "melee":
			return 0.35
		"thunder", "beam":
			return 0.5
		"storm", "rain", "petals", "quake", "vine":
			return 0.75
	return 0.6


## 상대에게 돌진해서 치는 종류인가 (아니면 제자리에서 쏨)
static func is_contact(k: String) -> bool:
	return k in ["melee", "slash", "whip", "pierce"]


## 기술 이름·속성·사거리로 연출 종류를 고른다
static func kind_for(skill_name: String, element: String, range_max: int) -> String:
	var rules := [
		["thunder", ["벼락", "번개", "뇌우"]],
		["ice", ["서리", "눈꽃", "눈보라", "얼음"]],
		["vine", ["덩굴", "뿌리", "속박", "가시덩굴"]],
		["petals", ["꽃잎", "잎새 폭풍", "포자", "꽃가루", "개화", "솜털", "깃털 회오리", "나비", "반딧불"]],
		["rain", ["진흙비", "깃털 비", "사태", "연사", "날리기", "미사일", "흙탕물"]],
		["wave", ["해일", "물결", "물보라", "폭포", "물살", "물대포"]],
		["storm", ["폭풍", "회오리", "돌풍", "태풍", "칼바람", "바람 베기", "하늘솜"]],
		["burst", ["폭발", "폭죽", "업화", "불벼락", "화산", "고리", "마술", "춤"]],
		["breath", ["숨결", "포효", "울음", "초음파", "노래", "자장가", "안개"]],
		["beam", ["광선", "섬광", "불빛", "응시", "눈", "반짝임", "태양"]],
		["quake", ["울림", "진동", "봉인", "문 닫기", "대지", "짓누르기", "내려치기", "돌 피부"]],
		["pierce", ["창", "침", "송곳", "바늘", "부리", "화살"]],
		["whip", ["채찍", "혀", "꼬리"]],
		["slash", ["베기", "칼날", "낫", "일섬", "검법", "휘두르기", "발톱", "앞발", "날개"]],
		["melee", ["박치기", "물기", "돌격", "급강하", "발차기", "껴안기", "발굽", "굴리기", "치기", "통통", "돌진"]],
	]
	for r in rules:
		for w in r[1]:
			if skill_name.contains(str(w)):
				return str(r[0])
	return "orb" if range_max >= 2 else "melee"


func _process(_d: float) -> void:
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_v = randi() % 1000


func _rand(i: int) -> float:
	# 같은 연출 안에서는 고정된 의사 난수 (0~1)
	var x := sin(float(i * 127 + seed_v) * 12.9898) * 43758.5453
	return x - floor(x)


func _draw() -> void:
	var k := clampf(t, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.75, 1.0, k)
	var dir := (to - from).normalized()
	var side := 1.0 if dir.x >= 0.0 else -1.0
	match kind:
		"slash":
			for i in 3:
				var a0 := -1.9 + i * 0.35 + k * 1.6
				draw_arc(to + Vector2(-6 * side, 0), 34.0 + i * 8.0, a0, a0 + 1.4, 14, Color(col.lightened(0.5), fade), 5.0 - i)
			draw_line(to + Vector2(-40, -36), to + Vector2(-40, -36).lerp(Vector2(40, 36), k) , Color(1, 1, 1, fade), 3.0)
		"whip":
			var pts := PackedVector2Array()
			for i in 13:
				var s := float(i) / 12.0 * k
				var p := from.lerp(to, s)
				p.y += sin(s * 14.0 + k * 6.0) * 18.0 * (1.0 - s)
				pts.append(p)
			if pts.size() > 1:
				draw_polyline(pts, Color(col, fade), 6.0)
				draw_polyline(pts, Color(col.lightened(0.5), fade), 2.0)
		"pierce":
			var tip := from.lerp(to, minf(1.0, k * 1.4))
			draw_line(tip - dir * 70.0, tip, Color(col.lightened(0.4), fade), 6.0)
			draw_colored_polygon(PackedVector2Array([tip + dir * 16.0, tip + dir.orthogonal() * 8.0, tip - dir.orthogonal() * 8.0]), Color(1, 1, 1, fade))
			if k > 0.7:
				_ring(to, 10.0 + (k - 0.7) * 120.0, Color(col, fade))
		"melee":
			if k > 0.3:
				var q := (k - 0.3) / 0.7
				for i in 8:
					var a := TAU * i / 8.0
					draw_line(to + Vector2(cos(a), sin(a)) * (14.0 + q * 20.0), to + Vector2(cos(a), sin(a)) * (26.0 + q * 34.0), Color(1, 1, 0.8, fade), 4.0)
		"orb":
			var p := from.lerp(to, minf(1.0, k * 1.5))
			if k < 0.66:
				for i in 5:
					var tp := from.lerp(to, maxf(0.0, k * 1.5 - i * 0.06))
					draw_circle(tp, 13.0 - i * 2.2, Color(col, 0.8 - i * 0.14))
				draw_circle(p, 7.0, Color(1, 1, 1, 0.9))
			else:
				var q := (k - 0.66) / 0.34
				draw_circle(to, 16.0 + q * 34.0, Color(col, 0.6 * (1.0 - q)))
				_ring(to, 20.0 + q * 50.0, Color(col.lightened(0.4), 1.0 - q))
		"burst":
			# 작은 불씨가 날아가 크게 터진다
			if k < 0.35:
				draw_circle(from.lerp(to, k / 0.35), 9.0, Color(col.lightened(0.3), 1.0))
			else:
				var q := (k - 0.35) / 0.65
				draw_circle(to, 20.0 + q * 70.0, Color(col, 0.55 * (1.0 - q)))
				draw_circle(to, 10.0 + q * 40.0, Color(1, 0.95, 0.7, 0.7 * (1.0 - q)))
				for i in 12:
					var a := TAU * i / 12.0 + _rand(i)
					var r := 20.0 + q * (60.0 + _rand(i + 20) * 40.0)
					draw_circle(to + Vector2(cos(a), sin(a)) * r, 6.0 * (1.0 - q) + 1.0, Color(col.lightened(0.4), 1.0 - q))
		"breath":
			for i in 5:
				var s := clampf(k * 1.4 - i * 0.1, 0.0, 1.0)
				if s <= 0.0 or s >= 1.0:
					continue
				var c := from.lerp(to, s)
				var r := 10.0 + s * 40.0
				_ring(c, r, Color(col.lightened(0.3), (1.0 - s) * fade))
				draw_arc(c, r * 0.7, 0, TAU, 20, Color(col, 0.4 * (1.0 - s)), 3.0)
		"beam":
			var w := 18.0 * sin(k * PI)
			draw_line(from, to, Color(col, 0.7 * fade), w + 8.0)
			draw_line(from, to, Color(1, 1, 1, fade), maxf(1.0, w * 0.4))
			_ring(to, 14.0 + k * 30.0, Color(col.lightened(0.4), fade))
		"wave":
			var x := lerpf(from.x, to.x + 60.0 * side, k)
			for i in 3:
				var pts := PackedVector2Array()
				var h := 70.0 - i * 18.0
				for j in 11:
					var yy := lerpf(to.y + 50.0, to.y - h, float(j) / 10.0)
					pts.append(Vector2(x - side * (i * 22.0 + sin(float(j) * 0.7 + k * 10.0) * 8.0), yy))
				draw_polyline(pts, Color(col.lightened(0.2 * i), fade * (1.0 - i * 0.25)), 7.0 - i * 2)
			for i in 6:
				draw_circle(Vector2(x - side * _rand(i) * 40.0, to.y - 60.0 * _rand(i + 9)), 4.0, Color(1, 1, 1, fade * 0.8))
		"storm":
			for i in 18:
				var a := float(i) * 0.7 + k * 14.0
				var hgt := float(i) / 18.0
				var r := 10.0 + hgt * 46.0
				var p := to + Vector2(cos(a) * r, 46.0 - hgt * 110.0)
				draw_circle(p, 3.5, Color(col.lightened(0.3), fade * (0.4 + 0.6 * sin(k * PI))))
			draw_arc(to + Vector2(0, 40), 50.0 * sin(k * PI), 0, TAU, 24, Color(col, 0.6 * fade), 3.0)
		"rain":
			for i in 14:
				var start := _rand(i) * 0.5
				var s := clampf((k - start) / 0.45, 0.0, 1.0)
				if s <= 0.0:
					continue
				var tx := to.x + (_rand(i + 30) - 0.5) * 110.0
				var p := Vector2(tx - 30.0 * side * (1.0 - s), lerpf(-20.0, to.y + 30.0, s))
				if s < 1.0:
					draw_line(p - Vector2(-10 * side, 18), p, Color(col.lightened(0.3), 0.9), 4.0)
				else:
					_ring(Vector2(tx, to.y + 30.0), 10.0, Color(col, fade * 0.7))
		"vine":
			for v in 3:
				var pts := PackedVector2Array()
				var off := (v - 1) * 24.0
				for j in 12:
					var s := float(j) / 11.0 * k
					var p := Vector2(lerpf(from.x, to.x, s), lerpf(from.y + 50.0, to.y + 10.0, s) + off * (1.0 - s))
					p.y += sin(s * 12.0 + v) * 12.0
					pts.append(p)
				draw_polyline(pts, Color(col.darkened(0.2), fade), 6.0)
				draw_polyline(pts, Color(col.lightened(0.3), fade), 2.0)
				if k > 0.5:
					var leaf := pts[pts.size() - 1]
					draw_circle(leaf, 6.0, Color(col.lightened(0.4), fade))
		"quake":
			var q := sin(k * PI)
			for i in 6:
				var a := float(i) / 6.0
				var base := Vector2(lerpf(from.x, to.x, a), to.y + 50.0)
				draw_line(base, base + Vector2((_rand(i) - 0.5) * 30.0, -24.0 * q), Color(col.darkened(0.3), fade), 5.0)
			for i in 8:
				var rx := to.x + (_rand(i + 5) - 0.5) * 90.0
				var ry := to.y + 40.0 - q * (30.0 + _rand(i) * 40.0)
				draw_rect(Rect2(rx - 6, ry - 6, 12, 12), Color(col.lightened(0.1), fade))
		"thunder":
			var pts := PackedVector2Array([Vector2(to.x + 20.0, -10.0)])
			var y := -10.0
			var i := 0
			while y < to.y:
				y += 26.0
				i += 1
				pts.append(Vector2(to.x + (_rand(i) - 0.5) * 40.0, minf(y, to.y)))
			var flash := 1.0 if fmod(k * 6.0, 1.0) < 0.6 else 0.3
			draw_polyline(pts, Color(col.lightened(0.5), fade * flash), 8.0)
			draw_polyline(pts, Color(1, 1, 1, fade * flash), 3.0)
			_ring(to, 10.0 + k * 50.0, Color(col, fade))
		"petals":
			for i in 16:
				var s := clampf(k * 1.3 - _rand(i) * 0.3, 0.0, 1.0)
				var a := float(i) * 0.9 + s * 9.0
				var c := from.lerp(to, s)
				var p := c + Vector2(cos(a), sin(a)) * 30.0 * (1.0 - s * 0.6)
				draw_circle(p, 5.0, Color(col.lightened(0.35 + 0.2 * _rand(i + 3)), fade))
		"ice":
			for i in 8:
				var s := clampf(k * 1.5 - _rand(i) * 0.4, 0.0, 1.0)
				var p := from.lerp(to + Vector2((_rand(i + 1) - 0.5) * 50.0, (_rand(i + 2) - 0.5) * 50.0), s)
				var d := dir * 14.0
				draw_colored_polygon(PackedVector2Array([p + d, p + d.orthogonal() * 0.4, p - d, p - d.orthogonal() * 0.4]), Color(0.85, 0.95, 1.0, fade))
			if k > 0.6:
				_ring(to, 20.0 + (k - 0.6) * 90.0, Color(0.8, 0.95, 1.0, fade))
		_:
			# magic: 별 모양이 모였다가 터진다
			var q := sin(k * PI)
			for i in 8:
				var a := TAU * i / 8.0 + k * 3.0
				draw_circle(to + Vector2(cos(a), sin(a)) * (60.0 * (1.0 - k)), 5.0, Color(col.lightened(0.4), q))
			_ring(to, 10.0 + k * 40.0, Color(col, fade))


func _ring(c: Vector2, r: float, color: Color) -> void:
	draw_arc(c, r, 0.0, TAU, 28, color, 4.0)


## 연출 하나를 재생하고 끝나면 지운다
func play(sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "t", 1.0, sec)
	await tw.finished
	queue_free()
