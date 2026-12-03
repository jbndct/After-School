# res://scripts/withdrawal_game.gd
extends Control
## Cash-out "withdrawal" mini game.
## Click the X button `required_clicks` times while gambling ads pop up and thoughts slide across.
## Clicking an AD is a mistake: your progress goes back to 0 (set ADS_ARE_TRAPS to false to turn that off).
## Emits `completed` when the player has clicked enough X buttons.

signal completed

const ORANGE := Color("#F7640F")
const CREAM := Color("#FFEBD4")
const BROWN := Color("#745C42")
const CARD := Color("#E1E6F2")
const PLACEHOLDER := Color("#D9D9D9")

const ADS_ARE_TRAPS := true

# The thoughts that slide across the screen. Add or change lines freely.
const THOUGHTS := ["Isa na lang...", "isa pa!", "Ayoko na", "baka sa sunod swerte"]

@export var required_clicks: int = 3
@export var max_x_on_screen: int = 3
@export var x_lifetime: float = 3.2
@export var max_ads: int = 7
@export var ad_lifetime: float = 4.5
@export var ad_interval: float = 0.9
@export var thought_interval: float = 1.7
## Optional pictures for the ads (a small icon and a big banner). Gray boxes are used when empty.
@export var ad_icon: Texture2D
@export var ad_banner: Texture2D

@onready var ad_layer: Control = %AdLayer
@onready var thought_layer: Control = %ThoughtLayer
@onready var x_layer: Control = %XLayer
@onready var score_label: Label = %ScoreLabel
@onready var flash: ColorRect = %Flash

var clicks: int = 0
var finished: bool = false
var _ad_timer: Timer
var _thought_timer: Timer


# ---------------- the X button (drawn in code) ----------------
class XButton extends Control:
	signal pressed
	var hover := false

	func _init() -> void:
		custom_minimum_size = Vector2(120, 120)
		size = Vector2(120, 120)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)

	func _on_enter() -> void:
		hover = true
		queue_redraw()

	func _on_exit() -> void:
		hover = false
		queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0
		draw_circle(c, r, Color("#FF7A2A") if hover else Color("#F7640F"))
		var cream := Color("#FFEBD4")
		var d := r * 0.38
		draw_line(c + Vector2(-d, -d), c + Vector2(d, d), cream, r * 0.28, true)
		draw_line(c + Vector2(-d, d), c + Vector2(d, -d), cream, r * 0.28, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()


# ---------------- the thought cloud (drawn in code) ----------------
class Cloud extends Control:
	func _draw() -> void:
		var col := Color("#E1E6F2")
		var w := size.x
		var h := size.y
		draw_circle(Vector2(w * 0.27, h * 0.40), h * 0.24, col)
		draw_circle(Vector2(w * 0.50, h * 0.30), h * 0.25, col)
		draw_circle(Vector2(w * 0.74, h * 0.40), h * 0.23, col)
		draw_circle(Vector2(w * 0.22, h * 0.62), h * 0.20, col)
		draw_circle(Vector2(w * 0.78, h * 0.62), h * 0.20, col)
		draw_circle(Vector2(w * 0.38, h * 0.78), h * 0.17, col)
		draw_circle(Vector2(w * 0.62, h * 0.76), h * 0.19, col)
		var body := StyleBoxFlat.new()
		body.bg_color = col
		body.set_corner_radius_all(int(h * 0.22))
		draw_style_box(body, Rect2(w * 0.10, h * 0.35, w * 0.80, h * 0.42))


func _ready() -> void:
	_update_score()

	_ad_timer = Timer.new()
	_ad_timer.wait_time = ad_interval
	_ad_timer.timeout.connect(_spawn_ad)
	add_child(_ad_timer)
	_ad_timer.start()

	_thought_timer = Timer.new()
	_thought_timer.wait_time = thought_interval
	_thought_timer.timeout.connect(_spawn_thought)
	add_child(_thought_timer)
	_thought_timer.start()

	for i in range(max_x_on_screen):
		_spawn_x_after(0.25 + i * 0.45)
	for i in range(3):
		_spawn_ad()
	_spawn_thought()


func _update_score() -> void:
	score_label.text = "%d/%d" % [clicks, required_clicks]


func _random_pos(item_size: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	return Vector2(
		randf_range(40.0, maxf(41.0, vp.x - item_size.x - 40.0)),
		randf_range(40.0, maxf(41.0, vp.y - item_size.y - 40.0)))


# ---------------- X buttons ----------------

func _spawn_x_after(delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(_spawn_x)

func _spawn_x() -> void:
	if finished or not is_inside_tree():
		return
	var x := XButton.new()
	x_layer.add_child(x)
	x.position = _random_pos(x.size)
	x.pivot_offset = x.size / 2.0
	x.scale = Vector2.ZERO
	x.pressed.connect(_on_x_pressed.bind(x))

	var tw := x.create_tween()
	tw.tween_property(x, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(x_lifetime)
	tw.tween_property(x, "scale", Vector2.ZERO, 0.2)
	tw.tween_callback(_expire_x.bind(x))
	x.set_meta("life_tween", tw)

func _expire_x(x: Control) -> void:
	if is_instance_valid(x):
		x.queue_free()
	_spawn_x_after(randf_range(0.2, 0.7))

func _on_x_pressed(x: Control) -> void:
	if finished or not is_instance_valid(x):
		return
	var life = x.get_meta("life_tween", null)
	if life:
		life.kill()
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE

	clicks += 1
	AudioManager.play_sfx("sfx_ui_click")
	_update_score()

	var pop := x.create_tween()
	pop.tween_property(x, "scale", Vector2(1.4, 1.4), 0.08)
	pop.tween_property(x, "scale", Vector2.ZERO, 0.12)
	pop.tween_callback(x.queue_free)

	if clicks >= required_clicks:
		_finish()
	else:
		_spawn_x_after(randf_range(0.3, 0.8))


# ---------------- gambling ads ----------------

func _spawn_ad() -> void:
	if finished or ad_layer.get_child_count() >= max_ads:
		return
	var ad := _make_ad(randi() % 3)
	ad.modulate.a = 0.0
	ad_layer.add_child(ad)
	# wait for the ad to size itself, then place it
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(ad):
		return
	ad.position = _random_pos(ad.size)
	ad.pivot_offset = ad.size / 2.0
	ad.scale = Vector2(0.7, 0.7)

	var tw := ad.create_tween()
	tw.tween_property(ad, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(ad, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(ad_lifetime)
	tw.tween_property(ad, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ad.queue_free)

func _make_ad(kind: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD
	sb.set_corner_radius_all(26 if kind == 0 else 34)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	sb.shadow_size = 14
	sb.shadow_color = Color(0, 0, 0, 0.25)
	p.add_theme_stylebox_override("panel", sb)

	if kind == 0:
		# big ad with a banner
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 16)
		p.add_child(v)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 18)
		v.add_child(head)
		var ic := _icon(72)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ic)
		head.add_child(_rich("[b]Become a\nmillionaire!!![/b]", 200, 28))
		v.add_child(_banner(300, 150))
	else:
		# wide ad (kind 1) or testimonial (kind 2)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		p.add_child(row)
		var ic2 := _icon(100)
		ic2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic2)
		var title := "Become a millionaire!!!" if kind == 1 else "Ibana Teriyaki"
		var body := "Win the jackpot in a spin! Play now!" if kind == 1 else "I actually won 100,000 pesos! Try now!"
		row.add_child(_rich("[b]%s[/b]\n%s" % [title, body], 320, 26))

	for child in p.get_children():
		_ignore_mouse(child)
	if ADS_ARE_TRAPS:
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(_on_ad_input.bind(p))
	else:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _icon(px: int) -> Control:
	if ad_icon:
		var tr := TextureRect.new()
		tr.texture = ad_icon
		tr.custom_minimum_size = Vector2(px, px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		return tr
	return _gray_box(Vector2(px, px), 16)

func _banner(w: int, h: int) -> Control:
	if ad_banner:
		var tr := TextureRect.new()
		tr.texture = ad_banner
		tr.custom_minimum_size = Vector2(w, h)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		return tr
	return _gray_box(Vector2(w, h), 18)

func _gray_box(box_size: Vector2, radius: int) -> Panel:
	var pn := Panel.new()
	pn.custom_minimum_size = box_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLACEHOLDER
	sb.set_corner_radius_all(radius)
	pn.add_theme_stylebox_override("panel", sb)
	return pn

func _rich(text: String, width: int, font_size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(width, 0)
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_font_size_override("bold_font_size", font_size)
	r.add_theme_color_override("default_color", BROWN)
	r.text = text
	return r

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)

func _on_ad_input(event: InputEvent, ad: Control) -> void:
	if finished or not is_instance_valid(ad):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_ad_clicked(ad)

# clicking an ad is a mistake: progress goes back to 0
func _on_ad_clicked(ad: Control) -> void:
	AudioManager.play_sfx("sfx_error_buzz")
	clicks = 0
	_update_score()
	flash.modulate.a = 0.35
	create_tween().tween_property(flash, "modulate:a", 0.0, 0.4)
	_spawn_thought()
	ad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := ad.create_tween()
	tw.tween_property(ad, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(ad, "modulate:a", 0.0, 0.15)
	tw.tween_callback(ad.queue_free)


# ---------------- sliding thoughts ----------------

func _spawn_thought() -> void:
	if finished or thought_layer.get_child_count() >= 4:
		return
	var w := 300.0
	var h := 190.0
	var cloud := Cloud.new()
	cloud.size = Vector2(w, h)
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = THOUGHTS.pick_random()
	lbl.theme_type_variation = &"KeyLabel"
	lbl.add_theme_font_size_override("font_size", 36)
	lbl.add_theme_color_override("font_color", BROWN)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 50.0
	lbl.offset_right = -50.0
	lbl.offset_top = 20.0
	lbl.offset_bottom = -20.0

	thought_layer.add_child(cloud)
	var vp := get_viewport_rect().size
	var from_left := randf() < 0.5
	var y := randf_range(60.0, maxf(61.0, vp.y - h - 60.0))
	cloud.position = Vector2(-w if from_left else vp.x, y)
	var end_x := vp.x if from_left else -w

	var tw := cloud.create_tween()
	tw.tween_property(cloud, "position:x", end_x, randf_range(7.0, 11.0))
	tw.tween_callback(cloud.queue_free)


# ---------------- done ----------------

func _finish() -> void:
	finished = true
	_ad_timer.stop()
	_thought_timer.stop()
	AudioManager.play_sfx("sfx_correct_ding")
	for layer in [ad_layer, thought_layer]:
		for c in layer.get_children():
			c.create_tween().tween_property(c, "modulate:a", 0.0, 0.4)
	await get_tree().create_timer(0.7).timeout
	completed.emit()
