class_name DuelFx
extends Control
## 전투 연출 창(DuelView) 안의 기술 연출. 기술 이름 낱말로 연출 종류를 골라 그린다 (skills.json "fx"로 직접 지정 가능).
## 모든 기술 공격은 [기 모으기(cast) → 기술 연출(kind) → 맞는 순간(impact)] 3단계로 재생된다 (DuelView._attack_fx).
## 종류 (속성별):
##   불   spark fireball explosion pillar breath wisps sun lava
##   물   bubbles lance wave beam mist ice song jelly
##   풀   seeds vine thorn petals spores quake rocks mud leafblade seal
##   바람 gust windblade tornado arrows thunder feathers sonic
##   공통 slash whip charge dive melee magic / 단계용 cast impact

var kind := "fireball"
var col := Color.WHITE
var from := Vector2.ZERO     # 공격자 가운데
var to := Vector2.ZERO       # 대상 가운데
var t := 0.0                 # 0 → 1
var seed_v := 0
var owner_view: Node = null  # DuelView (skip 확인용)


## 기술 연출 길이 (초) — 사용자: 화려하게, 길어도 됨 (탭하면 건너뜀)
static func duration(k: String) -> float:
	match k:
		"slash", "whip", "melee":
			return 0.9
		"charge", "dive", "lance":
			return 1.2
		"cast":
			return 0.75
		"impact":
			return 0.6
		"tornado", "quake", "wave", "petals", "feathers", "arrows", "seal", "sun", "lava", "song", "jelly":
			return 2.0
	return 1.6


## 상대에게 돌진해서 치는 종류인가 (아니면 제자리에서 쏨)
static func is_contact(k: String) -> bool:
	return k in ["melee", "slash", "whip", "charge", "dive"]


## 기술 이름·속성·사거리로 연출 종류를 고른다 (앞의 규칙이 먼저)
static func kind_for(skill_name: String, element: String, range_max: int) -> String:
	var rules := [
		["thunder", ["벼락", "번개", "뇌우"]],
		["ice", ["서리", "눈꽃", "눈보라", "얼음"]],
		["song", ["노래", "자장가"]],
		["sonic", ["초음파", "포효", "울음", "진동"]],
		["wisps", ["여우불", "구미호", "도깨비", "귀화", "혼불", "반딧불", "초롱"]],
		["sun", ["태양", "염천", "섬광"]],
		["lava", ["용암", "화산"]],
		["pillar", ["업화"]],
		["explosion", ["폭발", "폭죽", "고리", "마술"]],
		["mist", ["안개"]],
		["breath", ["숨결", "뱉기"]],
		["jelly", ["해파리", "젤리"]],
		["wave", ["해일", "물결", "물보라", "폭포", "물살", "물대포", "창해", "물기둥"]],
		["thorn", ["가시"]],
		["lance", ["창", "독침", "송곳니", "바늘", "부리"]],
		["beam", ["광선", "불빛", "반짝임", "응시", "눈", "빛"]],
		["bubbles", ["방울", "진주", "거품"]],
		["seeds", ["씨앗"]],
		["rocks", ["조약돌", "돌 ", "바위"]],
		["vine", ["덩굴", "뿌리", "속박"]],
		["petals", ["꽃잎", "개화", "화원", "나비", "춤"]],
		["spores", ["포자", "꽃가루", "버섯"]],
		["quake", ["울림", "대지", "사태", "짓누르기", "내려치기", "성채"]],
		["mud", ["진흙", "흙탕물", "늪"]],
		["seal", ["봉인", "문 닫기", "돌 피부", "세계수", "등껍질"]],
		["leafblade", ["잎새", "잎방패"]],
		["feathers", ["깃털", "솜", "구름"]],
		["tornado", ["회오리", "폭풍", "태풍", "하늘솜", "진공"]],
		["arrows", ["화살", "연사"]],
		["windblade", ["칼날", "칼바람", "바람 베기", "일섬", "날개", "날갯짓"]],
		["gust", ["돌풍", "바람", "질풍"]],
		["dive", ["급강하", "강하"]],
		["charge", ["돌격", "돌진", "박치기", "굴리기", "발굽", "껴안기", "통통"]],
		["whip", ["채찍", "혀", "꼬리"]],
		["slash", ["베기", "낫", "발톱", "앞발", "검법", "휘두르기", "물기"]],
		["fireball", ["화염", "불꽃", "불씨", "성냥", "콩", "불"]],
	]
	for r in rules:
		for w in r[1]:
			if skill_name.contains(str(w)):
				return str(r[0])
	if range_max <= 1:
		return "slash"
	match element:
		"fire":
			return "fireball"
		"water":
			return "bubbles"
		"grass":
			return "seeds"
		"wind":
			return "gust"
	return "magic"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_v = randi() % 1000


func _process(_d: float) -> void:
	queue_redraw()


## 같은 연출 안에서는 고정된 의사 난수 (0~1)
func _r(i: int) -> float:
	var x := sin(float(i * 127 + seed_v) * 12.9898) * 43758.5453
	return x - floor(x)


## 연출 하나를 재생하고 끝나면 지운다. 화면을 탭하면(DuelView.skip) 바로 끝.
func play(sec: float) -> void:
	var el := 0.0
	while el < sec:
		if owner_view != null and is_instance_valid(owner_view) and bool(owner_view.get("skip")):
			break
		if not is_inside_tree():
			return
		await get_tree().process_frame
		el += get_process_delta_time()
		t = clampf(el / sec, 0.0, 1.0)
	queue_free()


# ---------------------------------------------------------------- 그리기 도우미

func _c(a: float, lift: float = 0.0) -> Color:
	var base := col.lightened(lift) if lift >= 0.0 else col.darkened(-lift)
	return Color(base, clampf(a, 0.0, 1.0))


func _ring(c: Vector2, r: float, color: Color, w: float = 4.0) -> void:
	if r > 0.5:
		draw_arc(c, r, 0.0, TAU, 40, color, w, true)


func _glow(c: Vector2, r: float, color: Color) -> void:
	for i in 4:
		draw_circle(c, r * (1.0 - i * 0.22), Color(color, color.a * (0.25 + i * 0.2)))


func _star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := TAU * i / 8.0 - PI / 2.0
		var rr := r if i % 2 == 0 else r * 0.38
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, color)


func _flame(base: Vector2, h: float, w: float, color: Color, wob: float) -> void:
	var tip := base + Vector2(sin(wob) * w * 0.4, -h)
	var pts := PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.6, -h * 0.45), tip,
		base + Vector2(w * 0.6, -h * 0.45), base + Vector2(w, 0), base + Vector2(0, h * 0.25)])
	draw_colored_polygon(pts, color)


func _bolt(a: Vector2, b: Vector2, jag: float, seg: int, salt: int) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var n := (b - a).orthogonal().normalized()
	for i in range(1, seg):
		var k := float(i) / float(seg)
		pts.append(a.lerp(b, k) + n * (_r(salt + i) - 0.5) * jag)
	pts.append(b)
	return pts


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _seg(k: float, a: float, b: float) -> float:
	return clampf((k - a) / maxf(0.001, b - a), 0.0, 1.0)


# ---------------------------------------------------------------- 그리기

func _draw() -> void:
	var k := clampf(t, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.82, 1.0, k)
	var dir := (to - from).normalized()
	var nrm := dir.orthogonal()
	var w := size.x
	var h := size.y
	match kind:
		# ------------------------------------------------ 단계: 기 모으기 / 맞는 순간
		"cast":
			var g := _ease_out(k)
			# 발밑 마법진 (회전하는 두 고리 + 룬 점)
			var base := from + Vector2(0, 46)
			for i in 2:
				var rr := 30.0 + i * 16.0
				draw_arc(base, rr * g, k * 4.0 * (1 if i == 0 else -1), k * 4.0 * (1 if i == 0 else -1) + TAU * 0.85, 32, _c(0.9 * fade, 0.3), 3.0)
			for j in 8:
				var a := TAU * j / 8.0 + k * 3.0
				draw_circle(base + Vector2(cos(a) * 46.0 * g, sin(a) * 14.0 * g), 3.0, _c(fade, 0.6))
			# 사방에서 빛 알갱이가 모여든다
			for j in 22:
				var a := TAU * _r(j) + j
				var dist := 90.0 * (1.0 - g) + 6.0
				var p := from + Vector2(cos(a), sin(a)) * dist * (0.6 + _r(j + 40) * 0.6)
				draw_line(p, p - Vector2(cos(a), sin(a)) * 10.0, _c(0.9 * fade, 0.4), 2.0)
			_glow(from, 26.0 * g, _c(0.55 * fade, 0.5))
			# 위로 솟는 기둥 빛
			draw_rect(Rect2(from.x - 20.0 * g, from.y - 90.0, 40.0 * g, 140.0), _c(0.14 * fade, 0.6))
		"impact":
			# 번쩍 → 충격파 고리 2겹 → 파편
			if k < 0.25:
				draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, 0.55 * (1.0 - k / 0.25)))
			for i in 3:
				var q := _seg(k, i * 0.12, 0.7 + i * 0.1)
				_ring(to, 10.0 + q * (70.0 + i * 25.0), _c((1.0 - q) * 0.9, 0.3 - i * 0.1), 5.0 - i)
			for j in 16:
				var a := TAU * _r(j + 7)
				var q := _ease_out(k)
				var p := to + Vector2(cos(a), sin(a)) * (14.0 + q * (50.0 + _r(j) * 60.0)) + Vector2(0, q * q * 30.0)
				draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), _c(1.0 - k, 0.2 + _r(j + 3) * 0.5))
			_star(to, 30.0 * (1.0 - k), Color(1, 1, 1, 1.0 - k))

		# ------------------------------------------------ 불
		"spark":
			# 톡톡 튀는 불똥 여러 발이 포물선으로 날아가 팡
			for j in 9:
				var st := _r(j) * 0.4
				var q := _seg(k, st, st + 0.5)
				if q <= 0.0 or q >= 1.0:
					if q >= 1.0:
						_star(to + Vector2((_r(j + 9) - 0.5) * 60.0, (_r(j + 19) - 0.5) * 50.0), 10.0 * fade, _c(fade, 0.5))
					continue
				var p := from.lerp(to + Vector2((_r(j + 9) - 0.5) * 60.0, (_r(j + 19) - 0.5) * 50.0), q) + Vector2(0, -sin(q * PI) * (50.0 + _r(j + 29) * 40.0))
				_glow(p, 9.0, _c(1.0, 0.3))
				draw_circle(p, 3.0, Color(1, 1, 0.85))
		"fireball":
			# 소용돌이치며 커지는 불덩이 → 꼬리 불꽃 → 폭발
			var q := _seg(k, 0.0, 0.7)
			var p := from.lerp(to, _ease_out(q) if q < 1.0 else 1.0)
			if k < 0.72:
				for j in 10:
					var tp := from.lerp(to, maxf(0.0, _ease_out(q) - j * 0.035))
					_glow(tp + nrm * sin(k * 30.0 + j) * 4.0, 22.0 - j * 1.8, _c(0.7 - j * 0.06, 0.1))
				for j in 6:
					var a := k * 20.0 + TAU * j / 6.0
					_flame(p + Vector2(cos(a), sin(a)) * 12.0, 26.0, 9.0, _c(0.85, 0.3), k * 40.0 + j)
				_glow(p, 18.0, Color(1, 0.95, 0.7, 0.9))
			else:
				var e := _seg(k, 0.72, 1.0)
				_glow(to, 30.0 + e * 60.0, _c(0.8 * (1.0 - e), 0.2))
				for j in 14:
					var a := TAU * j / 14.0
					_flame(to + Vector2(cos(a), sin(a)) * e * 50.0, 30.0 * (1.0 - e) + 6.0, 10.0, _c(1.0 - e, 0.35), j)
		"explosion":
			# 작은 씨앗 불이 날아가 → 3번 연쇄 폭발
			if k < 0.35:
				var p := from.lerp(to, _ease_out(k / 0.35))
				_glow(p, 10.0, _c(1.0, 0.4))
			else:
				for i in 3:
					var q := _seg(k, 0.35 + i * 0.15, 0.8 + i * 0.07)
					if q <= 0.0 or q >= 1.0:
						continue
					var c := to + Vector2((_r(i + 50) - 0.5) * 70.0, (_r(i + 60) - 0.5) * 50.0)
					_glow(c, 20.0 + q * 70.0, _c(0.85 * (1.0 - q), 0.2))
					_glow(c, 10.0 + q * 35.0, Color(1, 0.97, 0.75, 0.9 * (1.0 - q)))
					_ring(c, 20.0 + q * 90.0, _c(1.0 - q, 0.5), 4.0)
					for j in 10:
						var a := TAU * _r(j + i * 10)
						draw_circle(c + Vector2(cos(a), sin(a)) * q * (60.0 + _r(j + 70) * 40.0), 4.0 * (1.0 - q) + 1.0, _c(1.0 - q, 0.5))
		"pillar":
			# 대상 발밑에서 불기둥이 연달아 솟구친다
			for i in 5:
				var q := _seg(k, i * 0.1, 0.55 + i * 0.1)
				if q <= 0.0:
					continue
				var x := to.x + (i - 2) * 26.0
				var hh := sin(q * PI) * (150.0 + _r(i) * 40.0)
				for j in 4:
					_flame(Vector2(x, to.y + 50.0), hh * (1.0 - j * 0.2), 22.0 - j * 4.0, _c(0.85 * fade, j * 0.18), k * 50.0 + i + j)
			_glow(to + Vector2(0, 40), 60.0 * fade, _c(0.3 * fade, 0.3))
		"breath":
			# 입에서 뿜어 나가는 원뿔 불길 (퍼지는 불덩이 여러 줄)
			for j in 40:
				var st := _r(j) * 0.55
				var q := _seg(k, st, st + 0.45)
				if q <= 0.0 or q >= 1.0:
					continue
				var spread := (_r(j + 100) - 0.5) * 0.7
				var dd := dir.rotated(spread)
				var p := from + dd * q * from.distance_to(to) * 1.15
				_glow(p, 8.0 + q * 18.0, _c(0.75 * (1.0 - q * 0.6), q * 0.2))
		"wisps":
			# 도깨비불 여럿이 공격자 둘레를 돌다가 하나씩 날아가 꽂힌다
			for j in 6:
				var launch := 0.3 + j * 0.08
				var a := k * 9.0 + TAU * j / 6.0
				var orbit := from + Vector2(cos(a) * 46.0, sin(a) * 26.0 - 30.0)
				var q := _seg(k, launch, launch + 0.3)
				var p := orbit.lerp(to + Vector2((_r(j) - 0.5) * 30.0, (_r(j + 5) - 0.5) * 30.0), _ease_out(q))
				if q >= 1.0:
					_ring(to, 20.0 + (k - launch - 0.3) * 120.0, _c(0.6 * fade, 0.4), 3.0)
					continue
				_glow(p, 14.0, _c(0.8, 0.3))
				_flame(p + Vector2(0, 6), 22.0, 8.0, _c(0.9, 0.5), k * 40.0 + j)
				draw_circle(p, 4.0, Color(1, 1, 0.9))
		"sun":
			# 하늘에 작은 태양이 떠오르며 빛줄기 → 대상에 거대한 빛기둥
			var sp := Vector2(lerpf(from.x, to.x, 0.5), 30.0)
			var g := _seg(k, 0.0, 0.45)
			for j in 16:
				var a := TAU * j / 16.0 + k * 2.0
				draw_line(sp, sp + Vector2(cos(a), sin(a)) * 60.0 * g, _c(0.6 * fade, 0.5), 3.0)
			_glow(sp, 30.0 * g, Color(1, 0.95, 0.7, 0.95 * fade))
			var b := _seg(k, 0.45, 0.9)
			if b > 0.0:
				var ww := 50.0 * sin(b * PI)
				draw_rect(Rect2(to.x - ww * 0.5, 0, ww, to.y + 50.0), _c(0.6 * fade, 0.4))
				draw_rect(Rect2(to.x - ww * 0.2, 0, ww * 0.4, to.y + 50.0), Color(1, 1, 0.9, 0.9 * fade))
				_glow(to, 50.0 * b, _c(0.6 * fade, 0.5))
		"lava":
			# 땅이 갈라지고 용암이 대상 쪽으로 흘러가 분출
			for j in 8:
				var q := _seg(k, j * 0.05, 0.5 + j * 0.05)
				var x := lerpf(from.x, to.x, q)
				draw_line(Vector2(x - 14, to.y + 52 + (_r(j) - 0.5) * 10), Vector2(x + 14, to.y + 52 + (_r(j + 1) - 0.5) * 10), _c(0.8 * fade, 0.2), 6.0)
			var e := _seg(k, 0.5, 1.0)
			if e > 0.0:
				for j in 18:
					var a := -PI / 2.0 + (_r(j) - 0.5) * 1.6
					var spd := 80.0 + _r(j + 30) * 90.0
					var p := to + Vector2(0, 40) + Vector2(cos(a), sin(a)) * spd * e + Vector2(0, 160.0 * e * e)
					_glow(p, 9.0, _c(fade, 0.25 + _r(j) * 0.3))
				_flame(to + Vector2(0, 52), 110.0 * sin(e * PI), 34.0, _c(0.85 * fade, 0.2), k * 30.0)

		# ------------------------------------------------ 물
		"bubbles":
			# 크고 작은 물방울이 흔들리며 날아가 터진다
			for j in 14:
				var st := _r(j) * 0.45
				var q := _seg(k, st, st + 0.45)
				var r := 5.0 + _r(j + 20) * 9.0
				var dest := to + Vector2((_r(j + 40) - 0.5) * 50.0, (_r(j + 60) - 0.5) * 50.0)
				if q >= 1.0:
					_ring(dest, r + (k - st - 0.45) * 80.0, Color(1, 1, 1, 0.6 * fade), 2.0)
					continue
				if q <= 0.0:
					continue
				var p := from.lerp(dest, q) + nrm * sin(q * 12.0 + j) * 10.0
				draw_circle(p, r, _c(0.45, 0.2))
				_ring(p, r, _c(0.9, 0.5), 2.0)
				draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.85))
		"lance":
			# 물(또는 속성)의 창이 회전하며 빛나다가 일직선으로 꿰뚫는다
			var g := _seg(k, 0.0, 0.4)
			var q := _seg(k, 0.4, 0.75)
			var tip := from.lerp(to + dir * 30.0, _ease_out(q))
			var tail := tip - dir * 90.0 * g
			draw_line(tail, tip, _c(0.9, 0.3), 9.0)
			draw_line(tail, tip, Color(1, 1, 1, 0.9), 3.0)
			draw_colored_polygon(PackedVector2Array([tip + dir * 22.0, tip + nrm * 11.0, tip - nrm * 11.0]), Color(1, 1, 1))
			for j in 8:
				var a := k * 15.0 + j
				draw_circle(tail.lerp(tip, float(j) / 8.0) + nrm * sin(a) * 10.0, 3.0, _c(0.7, 0.5))
			if q >= 1.0:
				var e := _seg(k, 0.75, 1.0)
				for j in 12:
					var a := dir.angle() + (_r(j) - 0.5) * 1.4
					draw_line(to, to + Vector2(cos(a), sin(a)) * (30.0 + e * 70.0), _c(1.0 - e, 0.5), 3.0)
		"wave":
			# 높은 파도가 화면을 가로질러 덮친다 (물보라·거품)
			var x := lerpf(from.x - 60.0, to.x + 90.0, _ease_out(k))
			var side := 1.0 if dir.x >= 0.0 else -1.0
			for layer in 3:
				var pts := PackedVector2Array()
				var top := 90.0 + layer * 30.0
				pts.append(Vector2(x - side * 260.0, h))
				for j in 15:
					var f := float(j) / 14.0
					var xx := x - side * (260.0 - f * 260.0)
					var yy := h - top * sin(f * PI * 0.5) - sin(f * 9.0 + k * 12.0 + layer) * 8.0
					pts.append(Vector2(xx, yy))
				pts.append(Vector2(x, h))
				draw_colored_polygon(pts, _c((0.55 - layer * 0.12) * fade, layer * 0.2))
			for j in 20:
				var p := Vector2(x - side * _r(j) * 60.0, h - 90.0 - _r(j + 5) * 80.0 + sin(k * 10.0 + j) * 6.0)
				draw_circle(p, 3.0 + _r(j + 9) * 3.0, Color(1, 1, 1, 0.8 * fade))
		"beam":
			# 빛을 모았다가 굵은 광선 → 끝에서 번쩍
			var g := _seg(k, 0.0, 0.35)
			_glow(from, 24.0 * g, _c(0.8, 0.5))
			for j in 8:
				var a := TAU * j / 8.0 + k * 6.0
				draw_line(from + Vector2(cos(a), sin(a)) * 40.0 * (1.0 - g), from, _c(0.6, 0.6), 2.0)
			var b := _seg(k, 0.35, 0.95)
			if b > 0.0:
				var ww := 26.0 * sin(b * PI) + 4.0
				draw_line(from, to, _c(0.55 * fade, 0.2), ww + 14.0)
				draw_line(from, to, _c(0.9 * fade, 0.5), ww)
				draw_line(from, to, Color(1, 1, 1, fade), ww * 0.35)
				for j in 10:
					var p := from.lerp(to, fmod(_r(j) + k * 2.0, 1.0))
					draw_circle(p + nrm * (_r(j + 3) - 0.5) * ww * 2.0, 3.0, Color(1, 1, 1, fade))
				_glow(to, 30.0 + b * 30.0, _c(0.6 * fade, 0.5))
		"mist":
			# 짙은 안개가 흘러가 대상을 감싼다
			for j in 26:
				var st := _r(j) * 0.4
				var q := _seg(k, st, st + 0.6)
				if q <= 0.0:
					continue
				var p := from.lerp(to, _ease_out(q)) + Vector2((_r(j + 10) - 0.5) * 80.0, (_r(j + 20) - 0.5) * 60.0) * q
				draw_circle(p, 16.0 + q * 22.0, Color(col.lightened(0.6), 0.22 * fade))
		"ice":
			# 얼음 결정이 공중에 생겨 회전하며 꽂히고, 대상이 얼어붙는다
			for j in 12:
				var st := 0.15 + _r(j) * 0.35
				var q := _seg(k, st, st + 0.35)
				var spawn := from + Vector2((_r(j + 5) - 0.5) * 120.0, -40.0 - _r(j + 9) * 50.0)
				var dest := to + Vector2((_r(j + 15) - 0.5) * 60.0, (_r(j + 25) - 0.5) * 60.0)
				var p := spawn.lerp(dest, _ease_out(q))
				var d := (dest - spawn).normalized() * 14.0
				var al := 1.0 if q < 1.0 else fade
				draw_colored_polygon(PackedVector2Array([p + d, p + d.orthogonal() * 0.45, p - d, p - d.orthogonal() * 0.45]), Color(0.86, 0.96, 1.0, al))
			var fz := _seg(k, 0.6, 0.9)
			if fz > 0.0:
				for j in 6:
					var a := TAU * j / 6.0
					draw_line(to, to + Vector2(cos(a), sin(a)) * 50.0 * fz, Color(0.85, 0.97, 1.0, 0.9 * fade), 3.0)
				draw_circle(to, 40.0 * fz, Color(0.8, 0.95, 1.0, 0.25 * fade))
		"song":
			# 음표가 물결을 타고 퍼져 나가 대상을 감싼다
			for i in 4:
				var q := _seg(k, i * 0.12, 0.7 + i * 0.08)
				if q > 0.0 and q < 1.0:
					draw_arc(from, 20.0 + q * from.distance_to(to), dir.angle() - 0.5, dir.angle() + 0.5, 20, _c((1.0 - q) * 0.8, 0.4), 3.0)
			for j in 12:
				var st := _r(j) * 0.5
				var q := _seg(k, st, st + 0.5)
				if q <= 0.0 or q >= 1.0:
					continue
				var p := from.lerp(to, q) + Vector2(0, sin(q * 10.0 + j) * 18.0 - 20.0)
				draw_circle(p, 5.0, _c(1.0, 0.5))
				draw_line(p + Vector2(4, 0), p + Vector2(4, -16), _c(1.0, 0.5), 2.0)
				draw_line(p + Vector2(4, -16), p + Vector2(10, -12), _c(1.0, 0.5), 2.0)
			_ring(to, 30.0 + sin(k * 12.0) * 6.0, _c(0.5 * fade, 0.5), 2.0)
		"jelly":
			# 반투명 해파리 빛이 여러 개 떠올라 촉수를 늘어뜨리며 내려꽂힌다
			for j in 5:
				var st := j * 0.08
				var q := _seg(k, st, st + 0.6)
				var p := Vector2(to.x + (j - 2) * 30.0, lerpf(-30.0, to.y - 10.0, _ease_out(q)))
				draw_arc(p, 16.0, PI, TAU, 16, _c(0.8, 0.4), 6.0)
				draw_circle(p, 14.0, _c(0.3, 0.5))
				for tt in 4:
					var x := p.x - 10.0 + tt * 7.0
					draw_line(Vector2(x, p.y), Vector2(x + sin(k * 10.0 + tt + j) * 6.0, p.y + 30.0), _c(0.7, 0.6), 2.0)
			_glow(to, 40.0 * _seg(k, 0.6, 1.0), _c(0.4 * fade, 0.5))

		# ------------------------------------------------ 풀
		"seeds":
			# 씨앗이 연달아 발사되고 맞은 자리에서 새싹이 돋는다
			for j in 8:
				var st := j * 0.06
				var q := _seg(k, st, st + 0.35)
				var dest := to + Vector2((_r(j) - 0.5) * 50.0, (_r(j + 9) - 0.5) * 50.0)
				if q > 0.0 and q < 1.0:
					var p := from.lerp(dest, q) + Vector2(0, -sin(q * PI) * 30.0)
					draw_circle(p, 5.0, _c(1.0, -0.2))
					draw_circle(p + Vector2(-1, -1), 2.0, _c(1.0, 0.6))
				elif q >= 1.0:
					var g := _seg(k, st + 0.35, st + 0.6)
					draw_line(dest, dest + Vector2(0, -14.0 * g), _c(fade, 0.0), 2.0)
					draw_circle(dest + Vector2(-5, -14.0 * g), 4.0 * g, _c(fade, 0.4))
					draw_circle(dest + Vector2(5, -14.0 * g), 4.0 * g, _c(fade, 0.4))
		"vine":
			# 땅에서 덩굴 여러 가닥이 솟아 대상을 칭칭 감는다
			for v in 4:
				var pts := PackedVector2Array()
				var g := _seg(k, v * 0.06, 0.6 + v * 0.06)
				var start := Vector2(lerpf(from.x, to.x, 0.25 + v * 0.1), h)
				for j in 16:
					var f := float(j) / 15.0 * g
					var p := start.lerp(to, f)
					p += Vector2(sin(f * 10.0 + v * 2.0) * 22.0 * (1.0 - f), 0)
					pts.append(p)
				if pts.size() > 1:
					draw_polyline(pts, _c(fade, -0.25), 8.0)
					draw_polyline(pts, _c(fade, 0.3), 3.0)
					var tip := pts[pts.size() - 1]
					draw_circle(tip, 6.0, _c(fade, 0.45))
			var wr := _seg(k, 0.6, 0.95)
			if wr > 0.0:
				for j in 3:
					draw_arc(to + Vector2(0, -10 + j * 14), 30.0, 0.0, TAU * wr, 24, _c(fade, -0.1), 5.0)
		"thorn":
			# 가시가 땅에서 줄줄이 솟구치며 다가와 대상 아래서 크게 터진다
			for j in 7:
				var q := _seg(k, j * 0.07, j * 0.07 + 0.3)
				if q <= 0.0:
					continue
				var x := lerpf(from.x, to.x, float(j + 1) / 7.0)
				var hh := sin(minf(q, 1.0) * PI) * (30.0 + j * 10.0) if j < 6 else _ease_out(q) * 90.0 * fade
				draw_colored_polygon(PackedVector2Array([Vector2(x - 10, to.y + 52), Vector2(x, to.y + 52 - hh), Vector2(x + 10, to.y + 52)]), _c(1.0, -0.15))
				draw_line(Vector2(x, to.y + 52), Vector2(x, to.y + 52 - hh), _c(1.0, 0.4), 2.0)
		"petals":
			# 꽃잎이 소용돌이치며 휘날려 대상을 감싼다
			for j in 36:
				var st := _r(j) * 0.35
				var q := _seg(k, st, st + 0.65)
				if q <= 0.0:
					continue
				var a := float(j) * 0.8 + k * 9.0
				var c := from.lerp(to, _ease_out(q))
				var rr := 40.0 * (1.0 - q * 0.5)
				var p := c + Vector2(cos(a) * rr, sin(a) * rr * 0.6)
				var d := Vector2(cos(a * 2.0), sin(a * 2.0)) * 6.0
				draw_colored_polygon(PackedVector2Array([p - d, p + d.orthogonal() * 0.6, p + d, p - d.orthogonal() * 0.6]), _c(fade, 0.35 + _r(j) * 0.4))
		"spores":
			# 포자 구름이 뭉게뭉게 퍼지며 반짝인다
			for j in 30:
				var st := _r(j) * 0.4
				var q := _seg(k, st, st + 0.6)
				if q <= 0.0:
					continue
				var p := from.lerp(to, q) + Vector2((_r(j + 3) - 0.5) * 90.0, (_r(j + 7) - 0.5) * 70.0) * q + Vector2(0, -q * 20.0)
				draw_circle(p, 4.0 + _r(j + 11) * 5.0, Color(col.lightened(0.5), 0.6 * fade))
				if fmod(k * 8.0 + _r(j), 1.0) < 0.2:
					_star(p, 5.0, Color(1, 1, 0.8, fade))
		"quake":
			# 땅이 들썩이고 균열이 대상까지 번지며 바위가 솟는다
			for j in 9:
				var q := _seg(k, j * 0.05, 0.4 + j * 0.05)
				var x := lerpf(from.x, to.x, float(j) / 8.0)
				var y := to.y + 52.0
				draw_line(Vector2(x, y), Vector2(x + 18 * q, y + (_r(j) - 0.5) * 12.0), Color(0.15, 0.1, 0.05, fade), 4.0)
			var e := _seg(k, 0.45, 0.95)
			for j in 7:
				var x := to.x + (j - 3) * 18.0
				var hh := sin(e * PI) * (25.0 + _r(j) * 40.0)
				draw_rect(Rect2(x - 8, to.y + 52 - hh, 16, hh), _c(fade, -0.1 + _r(j + 5) * 0.3))
			for j in 10:
				var a := -PI / 2.0 + (_r(j + 20) - 0.5) * 1.8
				var p := to + Vector2(0, 40) + Vector2(cos(a), sin(a)) * e * 90.0 + Vector2(0, e * e * 80.0)
				draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), _c(fade, 0.0))
		"rocks":
			# 돌덩이 여러 개가 포물선으로 날아가 쿵쿵 떨어진다
			for j in 6:
				var st := j * 0.09
				var q := _seg(k, st, st + 0.4)
				var dest := to + Vector2((_r(j) - 0.5) * 50.0, (_r(j + 6) - 0.5) * 40.0)
				if q > 0.0 and q < 1.0:
					var p := from.lerp(dest, q) + Vector2(0, -sin(q * PI) * 80.0)
					var s := 8.0 + _r(j + 12) * 8.0
					draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(0.55, 0.5, 0.45))
					draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s * 0.5, s * 0.4)), Color(0.75, 0.7, 0.62))
				elif q >= 1.0:
					_ring(dest, (k - st - 0.4) * 120.0, Color(0.7, 0.6, 0.5, fade * 0.7), 3.0)
		"mud":
			# 진흙 덩이가 비처럼 쏟아져 철퍽
			for j in 18:
				var st := _r(j) * 0.5
				var q := _seg(k, st, st + 0.4)
				var x := to.x + (_r(j + 4) - 0.5) * 110.0
				if q > 0.0 and q < 1.0:
					draw_circle(Vector2(x, lerpf(-10.0, to.y + 40.0, q)), 6.0, Color(0.45, 0.32, 0.2))
				elif q >= 1.0:
					draw_arc(Vector2(x, to.y + 42.0), 10.0 + (k - st - 0.4) * 30.0, PI, TAU, 12, Color(0.5, 0.38, 0.25, fade), 4.0)
		"seal":
			# 대상 둘레에 큰 마법진(봉인 문양)이 그려지고 빛 기둥으로 봉한다
			var g := _seg(k, 0.0, 0.6)
			draw_arc(to + Vector2(0, 40), 70.0, -PI / 2.0, -PI / 2.0 + TAU * g, 48, _c(fade, 0.3), 4.0)
			draw_arc(to + Vector2(0, 40), 54.0, PI / 2.0, PI / 2.0 + TAU * g, 48, _c(fade, 0.5), 2.0)
			for j in 6:
				if g > float(j) / 6.0:
					var a := TAU * j / 6.0 + k
					_star(to + Vector2(0, 40) + Vector2(cos(a) * 62.0, sin(a) * 20.0), 7.0, _c(fade, 0.6))
			var b := _seg(k, 0.6, 1.0)
			if b > 0.0:
				draw_rect(Rect2(to.x - 40, 0, 80, to.y + 50), _c(0.35 * sin(b * PI), 0.5))
		"leafblade":
			# 날카로운 잎사귀 칼날이 회전하며 X자로 벤다
			for j in 6:
				var st := j * 0.08
				var q := _seg(k, st, st + 0.4)
				if q <= 0.0 or q >= 1.0:
					continue
				var p := from.lerp(to, q) + nrm * sin(q * PI) * (j % 2 * 2 - 1) * 50.0
				var a := k * 25.0 + j
				var d := Vector2(cos(a), sin(a)) * 14.0
				draw_colored_polygon(PackedVector2Array([p - d, p + d.orthogonal() * 0.35, p + d, p - d.orthogonal() * 0.35]), _c(1.0, 0.2))
			var x := _seg(k, 0.6, 0.9)
			if x > 0.0:
				draw_line(to + Vector2(-40, -40), to + Vector2(-40, -40).lerp(Vector2(40, 40), x), Color(1, 1, 1, fade), 4.0)
				draw_line(to + Vector2(40, -40), to + Vector2(40, -40).lerp(Vector2(-40, 40), x), Color(1, 1, 1, fade), 4.0)

		# ------------------------------------------------ 바람
		"gust":
			# 바람 줄기 여러 가닥이 휘몰아 지나간다
			for j in 16:
				var st := _r(j) * 0.4
				var q := _seg(k, st, st + 0.5)
				if q <= 0.0 or q >= 1.0:
					continue
				var y := lerpf(from.y, to.y, q) + (_r(j + 8) - 0.5) * 90.0
				var x := lerpf(from.x, to.x + dir.x * 60.0, q)
				var pts := PackedVector2Array()
				for s in 8:
					pts.append(Vector2(x - dir.x * s * 9.0, y + sin(s * 0.9 + k * 10.0) * 5.0))
				draw_polyline(pts, Color(col.lightened(0.6), 0.8 * (1.0 - q)), 3.0)
			_ring(to, 30.0 + k * 40.0, Color(1, 1, 1, 0.4 * fade), 2.0)
		"windblade":
			# 초승달 모양 바람 칼날이 연속으로 날아가 베어 가른다
			for j in 4:
				var st := j * 0.12
				var q := _seg(k, st, st + 0.35)
				if q <= 0.0 or q >= 1.0:
					continue
				var p := from.lerp(to, q)
				var ang := dir.angle()
				draw_arc(p, 26.0, ang - 1.2, ang + 1.2, 16, Color(1, 1, 1, 0.95), 6.0)
				draw_arc(p, 20.0, ang - 1.0, ang + 1.0, 16, _c(0.8, 0.5), 3.0)
			var x := _seg(k, 0.55, 0.85)
			if x > 0.0:
				for j in 3:
					var o := Vector2((j - 1) * 14.0, 0)
					draw_line(to + Vector2(-45, -35) + o, to + Vector2(-45, -35).lerp(Vector2(45, 35), x) + o, Color(1, 1, 1, fade), 3.0)
		"tornado":
			# 대상 위치에 회오리가 생겨 커졌다 흩어진다 (먼지·잎이 빨려 들어감)
			var g := sin(_seg(k, 0.0, 1.0) * PI)
			for j in 40:
				var hh := float(j) / 40.0
				var a := float(j) * 0.55 + k * 18.0
				var r := (10.0 + hh * 60.0) * g
				var p := to + Vector2(cos(a) * r, 50.0 - hh * 160.0)
				draw_circle(p, 3.0 + hh * 2.0, Color(col.lightened(0.5), 0.7 * g))
			for j in 4:
				draw_arc(to + Vector2(0, 50.0 - j * 35.0), (20.0 + j * 14.0) * g, k * 10.0, k * 10.0 + 4.0, 16, Color(1, 1, 1, 0.5 * g), 2.0)
		"arrows":
			# 바람 화살이 여러 발 연사된다
			for j in 8:
				var st := j * 0.07
				var q := _seg(k, st, st + 0.3)
				var dest := to + Vector2((_r(j) - 0.5) * 40.0, (_r(j + 8) - 0.5) * 50.0)
				if q > 0.0 and q < 1.0:
					var p := from.lerp(dest, q)
					var d := (dest - from).normalized()
					draw_line(p - d * 34.0, p, _c(0.6, 0.5), 3.0)
					draw_line(p - d * 34.0, p, Color(1, 1, 1, 0.8), 1.0)
					draw_colored_polygon(PackedVector2Array([p + d * 10.0, p + d.orthogonal() * 5.0, p - d.orthogonal() * 5.0]), Color(1, 1, 1))
				elif q >= 1.0:
					_star(dest, 8.0 * fade, _c(fade, 0.6))
		"thunder":
			# 하늘이 어두워지고 번개가 여러 번 내리꽂힌다
			draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.05, 0.15, 0.35 * sin(k * PI)))
			for i in 3:
				var st := 0.15 + i * 0.22
				var q := _seg(k, st, st + 0.18)
				if q <= 0.0 or q >= 1.0:
					continue
				var x := to.x + (i - 1) * 24.0
				var pts := _bolt(Vector2(x + 30.0, -10.0), to + Vector2((i - 1) * 10.0, 0), 50.0, 9, i * 31 + int(k * 4.0))
				var flash := 1.0 if fmod(q * 5.0, 1.0) < 0.6 else 0.4
				draw_polyline(pts, _c(flash, 0.6), 9.0)
				draw_polyline(pts, Color(1, 1, 1, flash), 3.0)
				draw_rect(Rect2(0, 0, w, h), Color(1, 1, 0.9, 0.18 * (1.0 - q)))
				_glow(to, 40.0, _c(0.6 * (1.0 - q), 0.6))
		"feathers":
			# 하얀 깃털이 흩날리며 쏟아진다
			for j in 22:
				var st := _r(j) * 0.5
				var q := _seg(k, st, st + 0.5)
				if q <= 0.0 or q >= 1.0:
					continue
				var p := Vector2(to.x + (_r(j + 3) - 0.5) * 120.0 + sin(q * 8.0 + j) * 16.0, lerpf(-20.0, to.y + 30.0, q))
				var a := sin(q * 6.0 + j) * 0.8
				var d := Vector2(cos(a), sin(a)) * 10.0
				draw_line(p - d, p + d, Color(1, 1, 1, 0.95), 4.0)
				draw_line(p - d, p + d, _c(0.8, 0.5), 1.0)
		"sonic":
			# 음파 고리가 겹겹이 퍼져 나가 대상을 뒤흔든다
			for i in 7:
				var q := _seg(k, i * 0.09, 0.45 + i * 0.09)
				if q <= 0.0 or q >= 1.0:
					continue
				var c := from.lerp(to, q)
				var r := 14.0 + q * 34.0
				draw_arc(c, r, dir.angle() - 1.1, dir.angle() + 1.1, 20, _c(1.0 - q * 0.5, 0.4), 4.0)
			if k > 0.5:
				_ring(to, (k - 0.5) * 140.0, _c(0.6 * fade, 0.3), 3.0)

		# ------------------------------------------------ 공통 근접
		"slash":
			# 세 갈래 참격 + 번쩍
			for i in 3:
				var q := _seg(k, i * 0.12, 0.45 + i * 0.12)
				if q <= 0.0:
					continue
				var a0 := -2.4 + i * 0.4
				draw_arc(to, 38.0 + i * 10.0, a0, a0 + 2.2 * _ease_out(q), 24, Color(1, 1, 1, fade), 6.0 - i)
				draw_arc(to, 34.0 + i * 10.0, a0, a0 + 2.2 * _ease_out(q), 24, _c(0.8 * fade, 0.4), 3.0)
			_star(to, 24.0 * sin(k * PI), Color(1, 1, 0.9, fade))
		"whip":
			# 채찍(꼬리·혀)이 휘어 날아가 찰싹
			var pts := PackedVector2Array()
			var g := _seg(k, 0.0, 0.6)
			for j in 18:
				var s := float(j) / 17.0 * g
				var p := from.lerp(to, s)
				p += nrm * sin(s * 12.0 + k * 8.0) * 24.0 * (1.0 - s)
				pts.append(p)
			if pts.size() > 1:
				draw_polyline(pts, _c(fade, -0.2), 7.0)
				draw_polyline(pts, _c(fade, 0.4), 2.0)
			if k > 0.6:
				_star(to, 26.0 * fade, Color(1, 1, 0.9, fade))
		"charge", "dive":
			# 돌진: 잔상이 남고 부딪치는 순간 큰 충격
			for j in 6:
				var p := from.lerp(to, float(j) / 6.0)
				draw_circle(p, 24.0 - j * 2.0, _c(0.18 * (1.0 - k), 0.3))
			for j in 10:
				var a := TAU * j / 10.0
				draw_line(to + Vector2(cos(a), sin(a)) * (16.0 + k * 30.0), to + Vector2(cos(a), sin(a)) * (34.0 + k * 50.0), Color(1, 1, 0.85, fade), 4.0)
			_ring(to, 20.0 + k * 70.0, _c(fade, 0.4), 5.0)
		"melee":
			for j in 8:
				var a := TAU * j / 8.0
				draw_line(to + Vector2(cos(a), sin(a)) * (14.0 + k * 20.0), to + Vector2(cos(a), sin(a)) * (26.0 + k * 34.0), Color(1, 1, 0.8, fade), 4.0)
		_:
			# magic: 별 무리가 모였다 터짐
			for j in 10:
				var a := TAU * j / 10.0 + k * 3.0
				_star(to + Vector2(cos(a), sin(a)) * 70.0 * (1.0 - k), 8.0, _c(sin(k * PI), 0.5))
			_ring(to, 10.0 + k * 60.0, _c(fade, 0.3), 4.0)
