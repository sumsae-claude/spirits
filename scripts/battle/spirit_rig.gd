class_name SpiritRig
extends Control
## 정령 일러스트 메시 변형 (V4 전투 애니메이션).
## 원본 일러스트를 격자 메시로 덮고 꼭짓점만 움직인다 → 그림체·색·얼굴·장식은 그대로, 이음새·빈틈 없음.
## 부위 영역·체형은 rig_shapes.gd. 부모 TextureRect 위에 같은 크기로 붙고, 부모는 자기 그림을 숨긴다
## (부모의 위치·크기·기울기·색(플래시)·투명도는 그대로 따라온다).
## 자세 값 (0~1, DuelView가 매 프레임 넣음): crouch(웅크림) spread(꼬리 펼침·기 모으기) lunge(내밀기) recoil(반동) hit(피격 움츠림)

const Shapes = preload("res://scripts/battle/rig_shapes.gd")
const GRID := 20

var rig: Dictionary = {}
var body: Dictionary = {}
var tex: Texture2D
var flip := false
var crouch := 0.0
var spread := 0.0
var lunge := 0.0
var recoil := 0.0
var hit := 0.0
var time := 0.0

var _rest := PackedVector2Array()
var _uvs := PackedVector2Array()
var _idx := PackedInt32Array()
var _cols := PackedColorArray()
var _parts := {}
var _tail_mean := 0.0


## 리그 데이터가 있는 정령이면 TextureRect에 붙여 돌려준다 (없으면 null → 예전처럼 그림 한 장)
static func attach(tr: TextureRect, species_id: String) -> SpiritRig:
	var r := Shapes.for_species(species_id)
	if r.is_empty() or tr.texture == null:
		return null
	var s := SpiritRig.new()
	s.rig = r
	s.body = Shapes.BODY.get(str(r.get("build", "quadruped")), Shapes.BODY["quadruped"])
	s.tex = tr.texture
	s.flip = tr.flip_h
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.texture_filter = tr.texture_filter
	tr.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.self_modulate.a = 0.0    # 원본 그림은 리그가 대신 그린다
	return s


func _ready() -> void:
	for key in ["head", "ears", "chest", "body", "tail", "legs_f", "legs_b", "wings", "fins"]:
		if rig.has(key):
			var a: Array = rig[key]
			_parts[key] = [Vector2(a[0], a[1]), Vector2(a[2], a[3])]
	if rig.has("tail") and rig.has("tail_root"):
		var tc: Vector2 = _parts["tail"][0]
		_tail_mean = (tc - _v("tail_root")).angle()
	for y in GRID + 1:
		for x in GRID + 1:
			var p := Vector2(float(x) / GRID, float(y) / GRID)
			_rest.append(p)
			_uvs.append(p)
			_cols.append(Color.WHITE)
	for y in GRID:
		for x in GRID:
			var i := y * (GRID + 1) + x
			_idx.append_array([i, i + 1, i + GRID + 2, i, i + GRID + 2, i + GRID + 1])


func _process(delta: float) -> void:
	time += delta     # 배속이면 delta가 커져 같이 빨라진다
	queue_redraw()


func _v(key: String) -> Vector2:
	var a: Array = rig.get(key, [0.5, 0.5])
	return Vector2(a[0], a[1])


## 부위 가중치: 타원 안 = 1, 가장자리에서 부드럽게 0
func _w(p: Vector2, key: String) -> float:
	if not _parts.has(key):
		return 0.0
	var c: Vector2 = _parts[key][0]
	var r: Vector2 = _parts[key][1]
	var d := Vector2((p.x - c.x) / r.x, (p.y - c.y) / r.y).length()
	return 1.0 - smoothstep(0.55, 1.35, d)


## 꼭짓점마다 변하지 않는 값(부위 가중치·꼬리/귀 기준 거리·각도)은 처음 한 번만 계산해 둔다 → 매 프레임은 계산만 (모바일 60FPS)
var _k := {}     # 이름 → PackedFloat32Array / PackedVector2Array
var _bp := {}    # 체형 세기 (float)


func _bake() -> void:
	for key in ["breath", "ear", "tail_sway", "crouch", "lunge", "recoil", "hit", "wing", "fin"]:
		_bp[key] = float(body.get(key, 0.0))
	var n := _rest.size()
	var names := ["up", "wh", "we", "wc", "wb", "wt", "wf", "wwing", "wfin", "chx", "tdist", "treach", "toff"]
	for nm in names:
		var arr := PackedFloat32Array()
		arr.resize(n)
		_k[nm] = arr
	var g := float(rig.get("ground", 0.92))
	var root := _v("tail_root")
	var chest_c: Vector2 = _parts["chest"][0] if _parts.has("chest") else Vector2.ZERO
	var chest_r: Vector2 = _parts["chest"][1] if _parts.has("chest") else Vector2.ONE
	for i in n:
		var p := _rest[i]
		var we := _w(p, "ears")
		var wh := maxf(_w(p, "head"), we)      # 귀는 머리와 한 덩어리로 움직인다 (+ 따로 쫑긋)
		var wc := _w(p, "chest")
		(_k["up"] as PackedFloat32Array)[i] = clampf((g - p.y) / g, 0.0, 1.0)   # 발 0 → 위 1
		(_k["wh"] as PackedFloat32Array)[i] = wh
		(_k["we"] as PackedFloat32Array)[i] = we
		(_k["wc"] as PackedFloat32Array)[i] = wc
		(_k["wb"] as PackedFloat32Array)[i] = _w(p, "body")
		(_k["wt"] as PackedFloat32Array)[i] = _w(p, "tail") * (1.0 - maxf(wh, wc))   # 꼬리를 펼쳐도 얼굴은 끌려가지 않게
		(_k["wf"] as PackedFloat32Array)[i] = _w(p, "legs_f")
		(_k["wwing"] as PackedFloat32Array)[i] = _w(p, "wings")
		(_k["wfin"] as PackedFloat32Array)[i] = _w(p, "fins")
		(_k["chx"] as PackedFloat32Array)[i] = (p.x - chest_c.x) / chest_r.x
		var rel := p - root
		(_k["tdist"] as PackedFloat32Array)[i] = rel.length()
		(_k["treach"] as PackedFloat32Array)[i] = clampf(rel.length() / 0.32, 0.0, 1.0)
		(_k["toff"] as PackedFloat32Array)[i] = rel.angle() - _tail_mean


func _deform_all(out: PackedVector2Array) -> void:
	var UP: PackedFloat32Array = _k["up"]
	var WH: PackedFloat32Array = _k["wh"]
	var WE: PackedFloat32Array = _k["we"]
	var WC: PackedFloat32Array = _k["wc"]
	var WB: PackedFloat32Array = _k["wb"]
	var WT: PackedFloat32Array = _k["wt"]
	var WF: PackedFloat32Array = _k["wf"]
	var WW: PackedFloat32Array = _k["wwing"]
	var WN: PackedFloat32Array = _k["wfin"]
	var CHX: PackedFloat32Array = _k["chx"]
	var TD: PackedFloat32Array = _k["tdist"]
	var TR: PackedFloat32Array = _k["treach"]
	var TO: PackedFloat32Array = _k["toff"]
	var has_tail := rig.has("tail_root")
	var has_ear := rig.has("ear_base")
	var root := _v("tail_root")
	var eb := _v("ear_base")
	var wr := _v("wing_root")
	# 프레임마다 한 번만 구하는 값
	var br := sin(time * 2.4)
	var nod := sin(time * 2.4 - 0.7)
	var breath := _bp["breath"] as float
	var c: float = crouch * _bp["crouch"]
	var l: float = lunge * _bp["lunge"]
	var r: float = recoil * _bp["recoil"]
	var h: float = hit * _bp["hit"]
	var tail_bias := lunge * 0.24 - recoil * 0.12 - hit * 0.2        # 따라옴·반동·움찔
	var twitch := pow(maxf(0.0, sin(time * 0.9)), 14.0) * sin(time * 30.0) * 0.18
	var ea: float = (sin(time * 1.4) * 0.04 + twitch) * _bp["ear"] - c * 0.1 + h * 0.08
	var wa: float = sin(time * 6.0) * 0.3 * _bp["wing"] * (1.0 + spread)
	for i in _rest.size():
		var p := _rest[i]
		var up := UP[i]
		var wh := WH[i]
		var wc := WC[i]
		var wb := WB[i]
		var wt := WT[i]
		var d := Vector2.ZERO
		# 대기: 숨 쉬기 (위쪽이 오르내리고 가슴이 살짝 부푼다), 머리가 반 박자 늦게 끄덕
		d.y += -br * 0.007 * breath * up + nod * 0.005 * wh
		d.x += br * 0.005 * breath * wc * CHX[i]
		# 웅크림: 몸을 낮추고(발은 고정) 고개를 숙이며 앞으로
		d.y += c * (0.075 * up + 0.04 * wh + 0.018 * wc)
		d.x += c * (0.025 * wh + 0.01 * wc)
		# 내밀기: 머리·가슴 → 몸통 순으로 앞으로, 앞다리가 뻗는다
		d.x += l * (0.065 * wh + 0.05 * wc + 0.028 * wb + 0.035 * WF[i])
		d.y += l * (-0.018 * wh - 0.008 * wc)
		# 반동: 몸을 뒤로 당긴다
		d.x -= r * (0.055 * wh + 0.045 * wc + 0.02 * wb)
		d.y -= r * 0.018 * wh
		# 피격: 고개를 움츠리고 몸을 뒤로 접는다
		d.x -= h * (0.07 * wh + 0.055 * wc + 0.035 * wb + 0.02 * wt)
		d.y += h * (0.045 * wh + 0.025 * wc + 0.03 * up)
		var q := p + d
		# 꼬리: 뿌리를 중심으로 끝으로 갈수록 크게 — 대기 살랑(물결이 끝으로 번짐) / 기 모을 때 부채처럼 펼치며 일렁 / 내밀 때 뒤따름
		if wt > 0.001 and has_tail:
			var dist := TD[i]
			var reach := TR[i]
			var ang: float = sin(time * 1.9 - dist * 7.0) * 0.07 * _bp["tail_sway"]
			ang += TO[i] * spread * 0.22 + sin(time * 10.0 - dist * 12.0) * 0.06 * spread + tail_bias
			var moved := root + (p - root).rotated(ang * reach) * (1.0 + 0.08 * spread * reach)
			q = q.lerp(moved + d * (1.0 - reach * 0.6), wt)   # 뿌리 근처는 몸통을 따라 이음새 없이
		# 귀: 가끔 쫑긋, 웅크리면 뒤로 젖힘
		var we := WE[i]
		if we > 0.001 and has_ear:
			q = q.lerp(eb + d + (p - eb).rotated(-ea), we)
		# 날개·지느러미 (비행형·수중형용)
		if WW[i] > 0.001:
			q = q.lerp(wr + d + (p - wr).rotated(-wa), WW[i])
		if WN[i] > 0.001:
			q.y += sin(time * 4.0 + p.x * 10.0) * 0.01 * _bp["fin"] * WN[i]
		out[i] = q


func _draw() -> void:
	if tex == null or _rest.is_empty():
		return
	if _k.is_empty():
		_bake()
	var pts := PackedVector2Array()
	pts.resize(_rest.size())
	_deform_all(pts)
	var sz := size
	for i in pts.size():
		var q := pts[i]
		if flip:
			q.x = 1.0 - q.x    # 화면 x만 뒤집고 uv는 그대로 → 그림이 좌우 반전 (오른쪽 정령이 왼쪽을 봄)
		pts[i] = q * sz
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _idx, pts, _cols, _uvs,
		PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## 자세를 대기로 (연출 끝·스킵)
func rest_pose() -> void:
	crouch = 0.0
	spread = 0.0
	lunge = 0.0
	recoil = 0.0
	hit = 0.0
