# res://scripts/sugal_roulette.gd
extends Control

const SLICES := 37
const WIN_POPUP_PATH := "res://scripts/ui/win_popup.gd"

const COLOR_TEXT := Color("#C9B3D6")
const COLOR_WIN := Color("#41B9A7")
const COLOR_LOSE := Color("#FF8A5C")
const COLOR_WARN := Color("#FF6B6B")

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

func _ready() -> void:
	_setup_ui()
	_update_balance()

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
	AudioManager.play_sfx("sfx_ui_click")
	if is_spinning:
		return
	selected_color = color
	btn_spin.disabled = false
	result_label.text = "BETTING ON " + color
	result_label.add_theme_color_override("font_color", COLOR_TEXT)
	for b in [btn_red, btn_green, btn_black]:
		b.modulate = Color(1, 1, 1, 0.45)
		b.scale = Vector2.ONE
	active_btn.modulate = Color(1, 1, 1, 1)
	active_btn.pivot_offset = active_btn.size / 2.0
	create_tween().tween_property(active_btn, "scale", Vector2(1.08, 1.08), 0.12)

func _update_balance() -> void:
	balance_label.text = "BALANCE: " + str(RunState.money)

func _on_back_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if is_spinning:
		return
	_go_back()

# goes back to the SugalHub lobby
func _go_back() -> void:
	var hub = hub_controller
	if hub == null and get_tree().current_scene and get_tree().current_scene.has_method("return_to_menu"):
		hub = get_tree().current_scene
	print("Roulette: LOBBY pressed, hub = ", hub)
	if hub:
		hub.return_to_menu()
	else:
		push_warning("Roulette: no hub to return to (is this scene running on its own?)")

func _on_spin_pressed() -> void:
	if is_spinning:
		return
	if RunState.money < current_bet:
		AudioManager.play_sfx("sfx_error_buzz")
		result_label.text = "NOT ENOUGH MONEY"
		result_label.add_theme_color_override("font_color", COLOR_WARN)
		return

	AudioManager.play_sfx("sfx_wheel_tick")
	RunState.money -= current_bet
	_update_balance()
	if hub_controller:
		hub_controller.increment_play_count()

	is_spinning = true
	btn_spin.disabled = true
	btn_back.disabled = true
	bet_dropdown.disabled = true
	result_label.text = "NO MORE BETS..."
	result_label.add_theme_color_override("font_color", Color.WHITE)

	var rtp = hub_controller.get_rigging_rtp() if hub_controller else 1.0
	var forced_loss = rtp <= 1.0
	var target_color = ""
	var near_miss_color = ""

	if forced_loss:
		target_color = "BLACK" if selected_color == "RED" else "RED"
		near_miss_color = selected_color
	else:
		target_color = selected_color
		near_miss_color = "BLACK" if selected_color == "RED" else "RED"

	_execute_spin(target_color, near_miss_color, forced_loss)

# Picks which slice the wheel stops on, and how far from its center.
# offset is a fraction of one slice: 0 = dead center, +-0.5 = the edge to the neighbor.
func _pick_slice(target: String, near_miss: String, forced_loss: bool) -> Dictionary:
	var candidates: Array = []
	for i in range(SLICES):
		if wheel.color_of(i) != target:
			continue
		if forced_loss:
			# stop right at the edge beside a slice of the color the player bet on
			for dir in [-1, 1]:
				var neighbor: int = posmod(i + dir, SLICES)
				if wheel.color_of(neighbor) == near_miss:
					candidates.append({"index": i, "offset": dir * randf_range(0.32, 0.46)})
		else:
			candidates.append({"index": i, "offset": randf_range(-0.2, 0.2)})

	if candidates.is_empty():
		for i in range(SLICES):
			if wheel.color_of(i) == target:
				candidates.append({"index": i, "offset": randf_range(-0.3, 0.3)})
	return candidates.pick_random()

func _execute_spin(target_color: String, near_miss_color: String, forced_loss: bool) -> void:
	var step := TAU / SLICES
	var pick: Dictionary = _pick_slice(target_color, near_miss_color, forced_loss)
	var slice_index: int = pick["index"]
	var offset: float = pick["offset"]

	# slice i sits under the pointer when rotation = -(i * step + offset)
	var target_angle := fposmod(-(slice_index * step + offset * step), TAU)
	var current_angle := fposmod(wheel.rotation, TAU)
	var travel := fposmod(target_angle - current_angle, TAU) + TAU * randi_range(5, 7)
	
	wheel.pivot_offset = wheel.size / 2.0

	var tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(wheel, "rotation", wheel.rotation + travel, 5.0)
	
	await tween.finished
	_end_spin(slice_index, target_color)

func _end_spin(slice_index: int, landed_color: String) -> void:
	var won: bool = landed_color == selected_color
	if won:
		AudioManager.play_sfx("sfx_coin_fountain")
		var multiplier = 7 if landed_color == "GREEN" else 2
		var win_amt = current_bet * multiplier
		RunState.money += win_amt
		result_label.text = "WINNER! +₱" + str(win_amt)
		result_label.add_theme_color_override("font_color", COLOR_WIN)
	else:
		AudioManager.play_sfx("sfx_error_buzz")
		result_label.text = "LANDED ON %d %s" % [slice_index, landed_color]
		result_label.add_theme_color_override("font_color", COLOR_LOSE)

	_update_balance()
	# controls come back first, so the player can never get stuck
	is_spinning = false
	btn_spin.disabled = false
	btn_back.disabled = false
	bet_dropdown.disabled = false

	if won:
		await _show_win_popup()

func _show_win_popup() -> void:
	if not ResourceLoader.exists(WIN_POPUP_PATH):
		push_warning("Win popup script not found at " + WIN_POPUP_PATH)
		return
	var popup = load(WIN_POPUP_PATH).new()
	add_child(popup)
	await popup.closed
