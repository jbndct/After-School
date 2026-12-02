# res://scripts/sugal_parlay.gd
extends Control

# How many matchups the player must pick. The design shows 6 cards (2 x 3).
# Teams list below has 12 names, so 6 is the maximum. Use 5 if you prefer the old rule.
const MATCHUP_COUNT := 6
const WIN_POPUP_PATH := "res://scripts/ui/win_popup.gd"

const COLOR_TEXT := Color("#C9B3D6")
const ORANGE := Color("#F7640F")
const CREAM := Color("#FFEBD4")
const BROWN := Color("#745C42")
const TEAL := Color("#41B9A7")
const WARN := Color("#FF6B6B")
const LOSE := Color("#FF8A5C")

@onready var draft_phase: Control = %DraftPhase
@onready var sim_phase: Control = %SimPhase
@onready var matchups_grid: GridContainer = %MatchupsGrid
@onready var slip_label: Label = %SlipLabel
@onready var bet_row: Control = %BetRow
@onready var bet_dropdown: OptionButton = %BetDropdown
@onready var btn_lock_in: Button = %BtnLockIn
@onready var btn_back: Button = %BtnBack
@onready var balance_label: Label = %BalanceLabel

@onready var timer_label: Label = %TimerLabel
@onready var live_games_list: VBoxContainer = %LiveGamesList
@onready var boost_container: Control = %BoostContainer
@onready var btn_boost: Button = %BtnBoost
@onready var result_label: Label = %ResultLabel
@onready var btn_continue: Button = %BtnContinue

var hub_controller: Node = null
var bet_amounts: Array[int] = [10, 100, 500, 1000]
var current_bet: int = 100

var match_count: int = MATCHUP_COUNT
var matchups: Array = []
var selected_picks: Dictionary = {}
var total_odds: float = 1.0

# Sim State
var is_simulating: bool = false
var time_remaining: float = 15.0
var live_bars: Array = []
var rigged_to_lose: bool = false
var heartbreaker_index: int = 4
var has_boosted: bool = false

func _ready() -> void:
	_setup_draft_ui()
	_generate_matchups()
	sim_phase.hide()
	boost_container.hide()
	btn_continue.hide()
	btn_lock_in.disabled = true
	btn_lock_in.pressed.connect(_on_lock_in_pressed)
	btn_back.pressed.connect(_on_back_pressed)
	btn_boost.pressed.connect(_on_boost_pressed)
	btn_continue.pressed.connect(_on_back_pressed)
	_update_balance()
	_refresh_slip()

func _setup_draft_ui() -> void:
	for amount in bet_amounts:
		bet_dropdown.add_item("₱" + str(amount))
	bet_dropdown.select(1)
	current_bet = bet_amounts[1]
	bet_dropdown.item_selected.connect(_on_bet_changed)

func _update_balance() -> void:
	balance_label.text = "BALANCE: " + str(RunState.money)

func _generate_matchups() -> void:
	var teams = ["Los Angeles", "Boston", "Miami", "New York", "Chicago", "Golden State", "Philadelphia", "Dallas", "Phoenix", "Denver", "Toronto", "Seattle"]
	teams.shuffle()
	match_count = mini(MATCHUP_COUNT, teams.size() / 2)
	heartbreaker_index = match_count - 1

	for i in range(match_count):
		var team_a = teams.pop_back()
		var team_b = teams.pop_back()
		var odd_a = snapped(randf_range(1.2, 2.5), 0.01)
		var odd_b = snapped(randf_range(1.2, 2.5), 0.01)
		matchups.append({"a": team_a, "b": team_b, "odd_a": odd_a, "odd_b": odd_b})
		_create_matchup_ui(i, team_a, team_b, odd_a, odd_b)

# ---------------- match cards ----------------

func _create_matchup_ui(idx: int, team_a: String, team_b: String, odd_a: float, odd_b: float) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(395, 160)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.098, 0.094, 0.11, 1)
	card_style.set_corner_radius_all(22)
	card_style.content_margin_left = 10
	card_style.content_margin_right = 10
	card_style.content_margin_top = 8
	card_style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", card_style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var slot_a := _make_team_slot(team_a, odd_a)
	var slot_b := _make_team_slot(team_b, odd_b)

	var vs_box := PanelContainer.new()
	vs_box.custom_minimum_size = Vector2(80, 52)
	vs_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vs_style := StyleBoxFlat.new()
	vs_style.bg_color = Color(0.22, 0.21, 0.25, 1)
	vs_style.set_corner_radius_all(10)
	vs_box.add_theme_stylebox_override("panel", vs_style)
	var vs_lbl := Label.new()
	vs_lbl.text = "VS"
	vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_lbl.add_theme_color_override("font_color", Color.WHITE)
	vs_lbl.add_theme_font_size_override("font_size", 26)
	vs_box.add_child(vs_lbl)

	row.add_child(slot_a)
	row.add_child(vs_box)
	row.add_child(slot_b)

	slot_a.pressed.connect(_on_pick_selected.bind(idx, team_a, odd_a, slot_a, slot_b))
	slot_b.pressed.connect(_on_pick_selected.bind(idx, team_b, odd_b, slot_b, slot_a))
	matchups_grid.add_child(card)

func _make_team_slot(team: String, odd: float) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(150, 140)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.focus_mode = Control.FOCUS_NONE
	slot.set_meta("odd", odd)
	_apply_slot_style(slot, false)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	slot.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var circle := Panel.new()
	circle.custom_minimum_size = Vector2(72, 72)
	circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	circle.add_theme_stylebox_override("panel", _round_style(Color.WHITE))
	var initials := Label.new()
	initials.text = _initials(team)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.add_theme_color_override("font_color", Color(0.2, 0.2, 0.25))
	initials.add_theme_font_size_override("font_size", 26)
	circle.add_child(initials)
	initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(circle)

	var name_lbl := Label.new()
	name_lbl.text = team
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.add_theme_font_size_override("font_size", 20)
	box.add_child(name_lbl)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pill_lbl := Label.new()
	pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill_lbl.add_theme_font_size_override("font_size", 16)
	pill.add_child(pill_lbl)
	box.add_child(pill)

	slot.set_meta("pill", pill)
	slot.set_meta("pill_label", pill_lbl)
	_set_pill(slot, false)
	_ignore_mouse(box)
	return slot

func _initials(team: String) -> String:
	var parts := team.split(" ")
	if parts.size() >= 2:
		return (parts[0].substr(0, 1) + parts[1].substr(0, 1)).to_upper()
	return team.substr(0, 2).to_upper()

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)

func _round_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(100)
	return sb

func _slot_style(selected: bool, hover: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(18)
	if selected:
		sb.bg_color = Color(0.97, 0.39, 0.06, 0.25)
		sb.set_border_width_all(4)
		sb.border_color = ORANGE
	else:
		sb.bg_color = Color(1, 1, 1, 0.10) if hover else Color(1, 1, 1, 0.0)
	return sb

func _apply_slot_style(slot: Button, selected: bool) -> void:
	slot.add_theme_stylebox_override("normal", _slot_style(selected, false))
	slot.add_theme_stylebox_override("hover", _slot_style(selected, true))
	slot.add_theme_stylebox_override("pressed", _slot_style(selected, true))
	slot.add_theme_stylebox_override("hover_pressed", _slot_style(selected, true))
	slot.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _set_pill(slot: Button, selected: bool) -> void:
	var pill: PanelContainer = slot.get_meta("pill")
	var lbl: Label = slot.get_meta("pill_label")
	var odd: float = slot.get_meta("odd")
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	if selected:
		sb.bg_color = ORANGE
		lbl.text = "PICKED"
		lbl.add_theme_color_override("font_color", Color.WHITE)
	else:
		sb.bg_color = CREAM
		lbl.text = "BET %sx" % str(odd)
		lbl.add_theme_color_override("font_color", BROWN)
	pill.add_theme_stylebox_override("panel", sb)

func _set_selected(slot: Button, selected: bool) -> void:
	_apply_slot_style(slot, selected)
	_set_pill(slot, selected)

# ---------------- betting ----------------

func _on_pick_selected(match_idx: int, team_name: String, odd: float, active_slot: Button, inactive_slot: Button) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	_set_selected(active_slot, true)
	_set_selected(inactive_slot, false)
	selected_picks[match_idx] = {"team": team_name, "odd": odd}
	_refresh_slip()

func _refresh_slip() -> void:
	total_odds = 1.0
	for pick in selected_picks.values():
		total_odds *= pick["odd"]
	total_odds = snapped(total_odds, 0.01)

	var payout := int(current_bet * total_odds)
	var funds_ok: bool = RunState.money >= current_bet
	var txt := "%d/%d picked  |  Odds %sx  |  Win ₱%d" % [selected_picks.size(), match_count, str(total_odds), payout]
	if not funds_ok:
		txt += "  (NOT ENOUGH MONEY)"
	slip_label.text = txt
	slip_label.add_theme_color_override("font_color", COLOR_TEXT if funds_ok else WARN)
	btn_lock_in.disabled = selected_picks.size() < match_count or not funds_ok

func _on_bet_changed(idx: int) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	current_bet = bet_amounts[idx]
	_refresh_slip()

func _on_back_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if is_simulating:
		return
	_go_back()

# goes back to the SugalHub lobby
func _go_back() -> void:
	var hub = hub_controller
	if hub == null and get_tree().current_scene and get_tree().current_scene.has_method("return_to_menu"):
		hub = get_tree().current_scene
	print("Parlay: LOBBY pressed, hub = ", hub)
	if hub:
		hub.return_to_menu()
	else:
		push_warning("Parlay: no hub to return to (is this scene running on its own?)")

func _on_lock_in_pressed() -> void:
	if RunState.money < current_bet:
		AudioManager.play_sfx("sfx_error_buzz")
		return

	AudioManager.play_sfx("sfx_ui_click")
	AudioManager.play_sfx("sfx_tension_tick")
	RunState.money -= current_bet
	_update_balance()
	if hub_controller:
		hub_controller.increment_play_count()

	var rtp = hub_controller.get_rigging_rtp() if hub_controller else 1.0
	rigged_to_lose = rtp < 1.0
	draft_phase.hide()
	bet_row.hide()
	btn_back.disabled = true
	sim_phase.show()
	_setup_live_bars()
	is_simulating = true

# ---------------- live simulation ----------------

func _setup_live_bars() -> void:
	for i in range(match_count):
		var pick = selected_picks[i]
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		var lbl := Label.new()
		lbl.text = pick["team"]
		lbl.custom_minimum_size = Vector2(210, 0)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_font_size_override("font_size", 24)
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.min_value = -20
		bar.max_value = 20
		bar.value = 0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 34)
		var sb_bg := StyleBoxFlat.new()
		sb_bg.bg_color = Color(0.45, 0.12, 0.16, 1)
		sb_bg.set_corner_radius_all(10)
		bar.add_theme_stylebox_override("background", sb_bg)
		var sb_fill := StyleBoxFlat.new()
		sb_fill.bg_color = TEAL
		sb_fill.set_corner_radius_all(10)
		bar.add_theme_stylebox_override("fill", sb_fill)
		hbox.add_child(lbl)
		hbox.add_child(bar)
		live_games_list.add_child(hbox)
		live_bars.append(bar)

func _process(delta: float) -> void:
	if not is_simulating:
		return

	time_remaining -= delta
	timer_label.text = "LIVE: " + str(max(0, snapped(time_remaining, 0.1))) + "s"

	if int(time_remaining * 10) % 5 == 0:
		for i in range(live_bars.size()):
			var bar = live_bars[i]
			var is_trap = (rigged_to_lose and i == heartbreaker_index)
			if is_trap:
				if time_remaining > 5.0:
					bar.value = move_toward(bar.value, randf_range(-5, 2), 2)
				elif time_remaining > 1.0 and not has_boosted:
					bar.value = -8
					boost_container.show()
				elif time_remaining <= 0.1:
					bar.value = -20
			else:
				bar.value = move_toward(bar.value, randf_range(5, 15), 3)

	if time_remaining <= 0:
		_end_simulation()

func _on_boost_pressed() -> void:
	if RunState.money < 50:
		return
	AudioManager.play_sfx("sfx_correct_ding")
	RunState.money -= 50
	_update_balance()
	has_boosted = true
	boost_container.hide()
	var trap_bar = live_bars[heartbreaker_index]
	var tween = create_tween().set_trans(Tween.TRANS_BOUNCE)
	tween.tween_property(trap_bar, "value", 5, 0.5)

func _end_simulation() -> void:
	is_simulating = false
	btn_back.disabled = false
	boost_container.hide()
	var won := true
	for bar in live_bars:
		if bar.value <= 0:
			won = false

	var did_win: bool = won and not rigged_to_lose
	if did_win:
		AudioManager.play_sfx("sfx_coin_fountain")
		var payout = int(current_bet * total_odds)
		RunState.money += payout
		result_label.text = "PARLAY HIT! +₱" + str(payout)
		result_label.add_theme_color_override("font_color", TEAL)
	else:
		AudioManager.play_sfx("sfx_error_buzz")
		result_label.text = "PARLAY BUSTED."
		result_label.add_theme_color_override("font_color", LOSE)

	_update_balance()
	# the exit button appears first, so the player can never get stuck
	btn_continue.show()
	if did_win:
		await _show_win_popup()

func _show_win_popup() -> void:
	if not ResourceLoader.exists(WIN_POPUP_PATH):
		push_warning("Win popup script not found at " + WIN_POPUP_PATH)
		return
	var popup = load(WIN_POPUP_PATH).new()
	add_child(popup)
	await popup.closed
