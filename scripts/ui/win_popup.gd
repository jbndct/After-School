# res://scripts/ui/win_popup.gd
extends Control
## Full-screen "WON! Paldo ka!" chip. Used by slots, roulette and parlay:
##   var popup = load("res://scripts/ui/win_popup.gd").new()
##   add_child(popup)
##   await popup.closed
## Click / Space / Enter closes it early. It always closes by itself.

signal closed

@export var hold_time: float = 2.2

var _closing := false
var _can_skip := false
var _dimmer: ColorRect
var _chip: Control

# the poker chip, drawn in code
class Chip extends Control:
	func _draw() -> void:
		var teal := Color("#41B9A7")
		var cream := Color("#FFEBD4")
		var teal_light := Color("#7ED6C9")
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(c, r, teal)
		draw_circle(c, r * 0.87, cream)
		for i in range(8):
			var dir := Vector2.from_angle(i * TAU / 8.0)
			var perp := Vector2(-dir.y, dir.x)
			var hw := r * 0.085
			var a := c + dir * r * 0.70
			var b := c + dir * r * 0.96
			draw_colored_polygon(PackedVector2Array([a + perp * hw, b + perp * hw, b - perp * hw, a - perp * hw]), teal)
		draw_circle(c, r * 0.64, teal)
		draw_circle(c, r * 0.54, teal_light)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_dimmer = ColorRect.new()
	_dimmer.color = Color(0, 0, 0, 0.86)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dimmer)
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_chip = Chip.new()
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip)
	_chip.size = Vector2(600, 600)
	_chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_chip.pivot_offset = Vector2(300, 300)

	# tilted text group
	var texts := Control.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_child(texts)
	texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texts.pivot_offset = Vector2(300, 300)
	texts.rotation_degrees = -12.0

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -14)
	texts.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var won := Label.new()
	won.text = "WON!"
	won.theme_type_variation = &"TitleLabel"
	won.add_theme_font_size_override("font_size", 130)
	won.add_theme_color_override("font_color", Color("#F7640F"))
	won.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	won.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(won)

	var sub := Label.new()
	sub.text = "Paldo ka!"
	sub.theme_type_variation = &"KeyLabel"
	sub.add_theme_font_size_override("font_size", 54)
	sub.add_theme_color_override("font_color", Color("#FFEBD4"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sub)

	# pop-in
	_dimmer.modulate.a = 0.0
	_chip.modulate.a = 0.0
	_chip.scale = Vector2(0.2, 0.2)
	_chip.rotation_degrees = -25.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dimmer, "modulate:a", 1.0, 0.3)
	tw.tween_property(_chip, "modulate:a", 1.0, 0.2)
	tw.tween_property(_chip, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_chip, "rotation_degrees", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_run_timeline()


func _run_timeline() -> void:
	await get_tree().create_timer(0.6).timeout
	_can_skip = true
	await get_tree().create_timer(hold_time).timeout
	_close()


func _gui_input(event: InputEvent) -> void:
	if _can_skip and event is InputEventMouseButton and event.pressed:
		_close()


func _unhandled_input(event: InputEvent) -> void:
	if _can_skip and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dimmer, "modulate:a", 0.0, 0.25)
	tw.tween_property(_chip, "modulate:a", 0.0, 0.25)
	await tw.finished
	closed.emit()
	queue_free()
