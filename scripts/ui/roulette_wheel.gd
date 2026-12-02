# res://scripts/ui/roulette_wheel.gd
@tool
extends Control
## Roulette wheel drawn in code. Use two copies:
##   mode 0 (Rotating): rim + the 37 colored slices  (this is the part that spins)
##   mode 1 (Static):   cream ring, center hub, star and the pointer (never rotates)
## Slice 0 is green, odd slices red, even slices black. Slice 0 sits at the top at rotation 0.

const SLICES := 37

@export_enum("Rotating", "Static") var mode: int = 0:
	set(value):
		mode = value
		queue_redraw()

const RIM := Color("#262626")
const RED := Color("#C8232C")
const GREEN := Color("#11875A")
const BLACK := Color("#222222")
const CREAM := Color("#FFEBD4")
const INNER := Color("#222222")
const INNER_EDGE := Color("#2E2E2E")


func _ready() -> void:
	pivot_offset = size / 2.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size / 2.0
		queue_redraw()

func color_of(i: int) -> String:
	if i == 0:
		return "GREEN"
	return "RED" if i % 2 == 1 else "BLACK"


func _slice_color(i: int) -> Color:
	match color_of(i):
		"GREEN":
			return GREEN
		"RED":
			return RED
	return BLACK


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	if mode == 0:
		_draw_rotating(c, r)
	else:
		_draw_static(c, r)


func _draw_rotating(c: Vector2, r: float) -> void:
	draw_circle(c, r, RIM)
	var step := TAU / SLICES
	for i in range(SLICES):
		var mid := -PI / 2.0 + i * step
		_draw_ring_slice(c, r * 0.70, r * 0.93, mid - step / 2.0, mid + step / 2.0, _slice_color(i))
	for i in range(SLICES):
		var a := -PI / 2.0 + (i - 0.5) * step
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * r * 0.70, c + dir * r * 0.93, Color(0, 0, 0, 0.55), 2.0)


func _draw_ring_slice(c: Vector2, r_in: float, r_out: float, a0: float, a1: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 4
	for k in range(n + 1):
		var a := lerpf(a0, a1, float(k) / n)
		pts.append(c + Vector2(cos(a), sin(a)) * r_out)
	for k in range(n, -1, -1):
		var a := lerpf(a0, a1, float(k) / n)
		pts.append(c + Vector2(cos(a), sin(a)) * r_in)
	draw_colored_polygon(pts, col)


func _draw_static(c: Vector2, r: float) -> void:
	# cream ring + dark hub
	draw_arc(c, r * 0.63, 0.0, TAU, 160, CREAM, r * 0.14, true)
	draw_circle(c, r * 0.56, INNER)
	draw_arc(c, r * 0.47, 0.0, TAU, 128, INNER_EDGE, 5.0, true)
	# 4-point star behind the SPIN button
	var pts := PackedVector2Array()
	for k in range(8):
		var ang := -PI / 2.0 + k * PI / 4.0
		var rad := r * 0.31 if k % 2 == 0 else r * 0.10
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, CREAM)
	# pointer at 12 o'clock
	var p := c + Vector2(0.0, -r * 0.815)
	draw_circle(p, r * 0.036, CREAM)
	draw_circle(p, r * 0.016, Color("#8A8A8A"))
