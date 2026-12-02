# res://scripts/sugal_roulette.gd
extends Control

const SLICES := 37
const WIN_POPUP_PATH := "res://scripts/ui/win_popup.gd"

const COLOR_TEXT := Color("#C9B3D6")
const COLOR_WIN := Color("#41B9A7")
const COLOR_LOSE := Color("#FF8A5C")
const COLOR_WARN := Color("#FF6B6B")

const BALL_SIZE := Vector2(18, 18)
const BALL_START_RADIUS := 0.92
const BALL_END_RADIUS := 0.815

@onready var wheel: Control = %Wheel
@onready var btn_red: Button = %BtnRed
@onready var btn_green: Button = %BtnGreen
@onready var btn_black: Button = %BtnBlack
@onready var balance_label: Label = %BalanceLabel
@onready var result_label: Label = %ResultLabel
@onready var bet_dropdown: OptionButton = %BetDropdown
@onready var btn_spin: Button = %BtnSpin
@onready var btn_back: Button = %BtnBack

var hub_controller: Node = null
var bet_amounts: Array[int] = [10, 20, 50, 100]
var current_bet: int = 20
var selected_color: String = ""
var is_spinning: bool = false

var ball: Panel
var ball_angle: float = -PI / 2.0
var ball_radius_ratio: float = BALL_START_RADIUS

func _ready() -> void:
	_find_hub_controller()
	_setup_ui()
	_update_balance()
	_create_ball()

func _find_hub_controller() -> void:
	# The hub normally assigns this before adding the roulette scene.
	# This fallback also supports running the roulette scene through other entry points.
	if is_instance_valid(hub_controller):
		return
	var node := get_parent()
	while node:
		if node.has_method("return_to_menu"):
			hub_controller = node
			return
		node = node.get_parent()

func _setup_ui() -> void:
	for amount in bet_amounts:
		bet_dropdown.add_item("₱" + str(amount))
	bet_dropdown.select(1)
	current_bet = bet_amounts[1]

	btn_red.pressed.connect(_on_bet_selected.bind("RED", btn_red))
	btn_green.pressed.connect(_on_bet_selected.bind("GREEN", btn_green))
	btn_black.pressed.connect(_on_bet_selected.bind("BLACK", btn_black))

	bet_dropdown.item_selected.connect(func(idx):
		current_bet = bet_amounts[idx]
		AudioManager.play_sfx("sfx_ui_click")
	)
	btn_spin.pressed.connect(_on_spin_pressed)
	btn_back.pressed.connect(_on_back_pressed)
	btn_spin.disabled = true

func _on_bet_selected(color: String, active_btn: Button) -> void:
	if is_spinning:
		return
	AudioManager.play_sfx("sfx_ui_click")
	selected_color = color
	btn_spin.disabled = false
	result_label.text = "BETTING ON " + color
	result_label.add_theme_color_override("font_color", COLOR_TEXT)

	for b in [btn_red, btn_green, btn_black]:
		b.modulate = Color(1, 1, 1, 0.45)
		b.scale = Vector2.ONE
	active_btn.modulate = Color.WHITE
	active_btn.pivot_offset = active_btn.size / 2.0
	create_tween().tween_property(active_btn, "scale", Vector2(1.08, 1.08), 0.12)

func _update_balance() -> void:
	balance_label.text = "BALANCE: " + str(RunState.money)

func _on_back_pressed() -> void:
	if is_spinning:
		return
	AudioManager.play_sfx("sfx_ui_click")
	_go_back()

func _go_back() -> void:
	_find_hub_controller()
	if is_instance_valid(hub_controller) and hub_controller.has_method("return_to_menu"):
		hub_controller.call("return_to_menu")
	else:
		push_warning("Roulette: SugalHub controller was not found; cannot return to lobby.")

func _on_spin_pressed() -> void:
	if is_spinning:
		return
	if selected_color.is_empty():
		result_label.text = "PICK A COLOR FIRST"
		result_label.add_theme_color_override("font_color", COLOR_WARN)
		return
	if RunState.money < current_bet:
		AudioManager.play_sfx("sfx_error_buzz")
		result_label.text = "NOT ENOUGH MONEY"
		result_label.add_theme_color_override("font_color", COLOR_WARN)
		return

	AudioManager.play_sfx("sfx_wheel_tick")
	RunState.money -= current_bet
	_update_balance()

	if is_instance_valid(hub_controller) and hub_controller.has_method("increment_play_count"):
		hub_controller.call("increment_play_count")

	is_spinning = true
	_set_controls_enabled(false)
	result_label.text = "NO MORE BETS..."
	result_label.add_theme_color_override("font_color", Color.WHITE)

	var rtp := 1.0
	if is_instance_valid(hub_controller) and hub_controller.has_method("get_rigging_rtp"):
		rtp = hub_controller.call("get_rigging_rtp")

	var forced_loss := rtp <= 1.0
	var target_color: String
	var near_miss_color: String
	if forced_loss:
		target_color = "BLACK" if selected_color == "RED" else "RED"
		near_miss_color = selected_color
	else:
		target_color = selected_color
		near_miss_color = "BLACK" if selected_color == "RED" else "RED"

	_execute_spin(target_color, near_miss_color, forced_loss)

func _set_controls_enabled(enabled: bool) -> void:
	# Spin stays disabled until a color has been selected again.
	btn_spin.disabled = not enabled or selected_color.is_empty()
	btn_back.disabled = not enabled
	bet_dropdown.disabled = not enabled
	btn_red.disabled = not enabled
	btn_green.disabled = not enabled
	btn_black.disabled = not enabled

func _pick_slice(target: String, near_miss: String, forced_loss: bool) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for i in range(SLICES):
		if wheel.color_of(i) != target:
			continue
		if forced_loss:
			for dir in [-1, 1]:
				var neighbor: int = posmod(i + dir, SLICES)
				if wheel.color_of(neighbor) == near_miss:
					candidates.append({"index": i})
		else:
			candidates.append({"index": i})

	if candidates.is_empty():
		for i in range(SLICES):
			if wheel.color_of(i) == target:
				candidates.append({"index": i})

	if candidates.is_empty():
		push_error("Roulette: no wheel slice found for color " + target)
		return {"index": 0}
	return candidates.pick_random()

func _execute_spin(target_color: String, near_miss_color: String, forced_loss: bool) -> void:
	var step := TAU / SLICES
	var pick := _pick_slice(target_color, near_miss_color, forced_loss)
	var slice_index: int = pick["index"]

	# The selected slice's center must finish at the 12 o'clock position.
	var target_angle := fposmod(-slice_index * step, TAU)
	var current_angle := fposmod(wheel.rotation, TAU)
	var travel := fposmod(target_angle - current_angle, TAU) + TAU * randi_range(5, 7)

	ball_angle = -PI / 2.0
	ball_radius_ratio = BALL_START_RADIUS
	_set_ball_position()

	# Parallel wheel and ball movement; the ball circles opposite the wheel
	# while gradually moving inward into the pockets.
	var spin_tween := create_tween().set_parallel(true)
	spin_tween.tween_property(wheel, "rotation", wheel.rotation + travel, 5.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spin_tween.tween_method(_set_ball_angle, ball_angle, ball_angle - TAU * randi_range(8, 11), 5.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spin_tween.tween_method(_set_ball_radius, BALL_START_RADIUS, BALL_END_RADIUS, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await spin_tween.finished
	_set_ball_angle(-PI / 2.0)
	_set_ball_radius(BALL_END_RADIUS)
	_end_spin(slice_index, target_color)

func _end_spin(slice_index: int, landed_color: String) -> void:
	var won := landed_color == selected_color
	if won:
		AudioManager.play_sfx("sfx_coin_fountain")
		var multiplier := 7 if landed_color == "GREEN" else 2
		var win_amt := current_bet * multiplier
		RunState.money += win_amt
		result_label.text = "WINNER! +₱" + str(win_amt)
		result_label.add_theme_color_override("font_color", COLOR_WIN)
	else:
		AudioManager.play_sfx("sfx_error_buzz")
		result_label.text = "LANDED ON %d %s" % [slice_index, landed_color]
		result_label.add_theme_color_override("font_color", COLOR_LOSE)

	_update_balance()
	is_spinning = false
	_set_controls_enabled(true)

	# A win popup temporarily blocks the screen, then automatically closes.
	if won:
		await _show_win_popup()

func _show_win_popup() -> void:
	if not ResourceLoader.exists(WIN_POPUP_PATH):
		push_warning("Win popup script not found at " + WIN_POPUP_PATH)
		return
	var popup = load(WIN_POPUP_PATH).new()
	add_child(popup)
	await popup.closed

func _create_ball() -> void:
	ball = Panel.new()
	ball.name = "RouletteBall"
	ball.size = BALL_SIZE
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.z_index = 20

	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_left = 9
	style.corner_radius_bottom_right = 9
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color("#D8D8D8")
	ball.add_theme_stylebox_override("panel", style)

	wheel.get_parent().add_child(ball)
	_set_ball_position()

func _set_ball_angle(angle: float) -> void:
	ball_angle = angle
	_set_ball_position()

func _set_ball_radius(radius_ratio: float) -> void:
	ball_radius_ratio = radius_ratio
	_set_ball_position()

func _set_ball_position() -> void:
	if not is_instance_valid(ball):
		return
	var center := wheel.position + wheel.size / 2.0
	var radius := minf(wheel.size.x, wheel.size.y) / 2.0 * ball_radius_ratio
	var offset := Vector2(cos(ball_angle), sin(ball_angle)) * radius
	ball.position = center + offset - BALL_SIZE / 2.0
