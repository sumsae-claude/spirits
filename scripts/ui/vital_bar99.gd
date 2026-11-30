class_name VitalBar99
extends Control
## HP·MP 막대: 전체 길이 = 99(원작 최대치). 최대치까지는 옅게, 지금 값은 진하게.

var cur := 0
var mx := 1
var cap := 99
var col := Color(0.4, 0.9, 0.45)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.12, 0.12, 0.17))
	var mw := w * clampf(float(mx) / float(cap), 0.0, 1.0)
	var cw := w * clampf(float(cur) / float(cap), 0.0, 1.0)
	draw_rect(Rect2(0, 0, mw, h), Color(col, 0.28))
	draw_rect(Rect2(0, 0, cw, h), col)
	draw_rect(Rect2(0, 0, cw, h * 0.35), Color(1, 1, 1, 0.18))
	# 최대치 눈금
	if mx < cap:
		draw_line(Vector2(mw, -1), Vector2(mw, h + 1), Color(col.lightened(0.4), 0.9), 2.0)
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.6), false, 1.0)
