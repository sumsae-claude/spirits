class_name MiniMap
extends Control
## 전체지도 (원작처럼): 맵 전체를 작게 — 지형 색, 아군 파랑 / 적 빨강 점, 지금 보이는 범위 네모.
## 누르거나 끌면 그 자리로 카메라가 간다.

var battle: Node = null
const W := 260.0


func setup(b: Node) -> void:
	battle = b
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resize()


func _resize() -> void:
	if battle == null:
		return
	var r: Rect2 = battle._map_rect()
	custom_minimum_size = Vector2(W, W * r.size.y / maxf(1.0, r.size.x))


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _k() -> float:
	return W / maxf(1.0, (battle._map_rect() as Rect2).size.x)


func _draw() -> void:
	if battle == null:
		return
	var r: Rect2 = battle._map_rect()
	var k := _k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.09, 0.92))
	var g: HexGrid = battle.grid
	var cell := maxf(2.0, HexGrid.SQRT3 * g.size * k)
	for row in battle.rows:
		for col in battle.cols:
			var c := Vector2i(col, row)
			var p: Vector2 = (g.to_pixel(c) - r.position) * k
			var tid: String = g.terrain_at(c)
			var colr := GameData.terrain_color(tid) if tid != "plain" else Color(0.42, 0.5, 0.36)
			draw_rect(Rect2(p - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), colr)
	for o in battle.units:
		var u = o
		if not u.is_active():
			continue
		var p: Vector2 = (u.draw_pos - r.position) * k
		var col := Color(0.35, 0.7, 1.0) if u.team == 0 else Color(1.0, 0.35, 0.3)
		draw_circle(p, 5.0 if u.is_summoner else 3.5, col)
		if u.is_summoner:
			draw_arc(p, 6.5, 0.0, TAU, 12, Color.WHITE, 1.5)
	# 지금 보이는 범위
	var cam: Camera2D = battle.cam
	var view: Vector2 = battle._view_size()
	var top: float = battle.MAP_TOP / cam.zoom.x
	var vr := Rect2((cam.position + Vector2(0, top) - r.position) * k, view * k)
	draw_rect(vr, Color(1.0, 0.9, 0.5), false, 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), UIKit.GOLD.darkened(0.2), false, 2.0)


func _gui_input(event: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		p = (event as InputEventMouseButton).position
	elif event is InputEventMouseMotion and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		p = (event as InputEventMouseMotion).position
	if p.x < 0.0:
		return
	accept_event()
	var r: Rect2 = battle._map_rect()
	battle._cam_focus(r.position + p / _k(), true)
