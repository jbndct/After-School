# res://scripts/sugal_hub.gd
extends MinigameBase

const SLOTS_SCENE := "res://scenes/minigames/sugal_slots.tscn"
const PARLAY_SCENE := "res://scenes/minigames/sugal_parlay.tscn"
const ROULETTE_SCENE := "res://scenes/minigames/sugal_roulette.tscn"
const WITHDRAWAL_SCENE := "res://scenes/minigames/WithdrawalGame.tscn"

@onready var game_container: Control = %GameContainer
@onready var menu_ui: Control = %MenuUI
@onready var btn_slots: TextureButton = %BtnSlots
@onready var btn_parlay: TextureButton = %BtnParlay
@onready var btn_roulette: TextureButton = %BtnRoulette
@onready var btn_exit: TextureButton = %BtnExit

var required_exit_clicks: int = 0
var withdrawal_active: bool = false
var is_exiting: bool = false

var active_game_instance: Node = null
var withdrawal_instance: Node = null

func _ready() -> void:
	AudioManager.play_bgm("bgm_sugal")
	
	minigame_id = "sugal"
	reward_amount = 0
	is_active = true 
	
	if "is_dialog_active" in DialogManager:
		DialogManager.is_dialog_active = false
		
	GameState.sugal_opened = true
	GameState.sugal_session_active = true
	
	_setup_button_connections()
	show_menu()

func _setup_button_connections() -> void:
	btn_slots.pressed.connect(_on_game_selected.bind(SLOTS_SCENE))
	btn_parlay.pressed.connect(_on_game_selected.bind(PARLAY_SCENE))
	btn_roulette.pressed.connect(_on_game_selected.bind(ROULETTE_SCENE))
	btn_exit.pressed.connect(_on_cash_out_pressed)
	
	for tile in [btn_slots, btn_parlay, btn_roulette, btn_exit]:
		_setup_tile(tile)

# Picture tiles: hide the colored placeholder once a Texture Normal is set, add a hover pop
func _setup_tile(tile: TextureButton) -> void:
	var fallback = tile.get_node_or_null("Fallback")
	if fallback:
		fallback.visible = tile.texture_normal == null
	tile.pivot_offset = tile.custom_minimum_size / 2.0
	tile.mouse_entered.connect(_tile_scale.bind(tile, 1.05))
	tile.mouse_exited.connect(_tile_scale.bind(tile, 1.0))

func _tile_scale(tile: Control, amount: float) -> void:
	create_tween().tween_property(tile, "scale", Vector2(amount, amount), 0.12)

func show_menu() -> void:
	menu_ui.show()
	menu_ui.modulate.a = 0.0
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(menu_ui, "modulate:a", 1.0, 0.6)

func _on_game_selected(scene_path: String) -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if is_instance_valid(active_game_instance):
		return
	if ResourceLoader.exists(scene_path):
		var game_scene = load(scene_path)
		active_game_instance = game_scene.instantiate()
		if "hub_controller" in active_game_instance:
			active_game_instance.hub_controller = self
		else:
			push_warning("SugalHub: " + scene_path + " has no hub_controller variable, LOBBY won't work")
		game_container.add_child(active_game_instance)
		menu_ui.hide()
	else:
		push_error("SugalHub: scene not found -> " + scene_path)
		AudioManager.play_sfx("sfx_error_buzz")
		_shake_ui(menu_ui)

func return_to_menu() -> void:
	print("SugalHub: return_to_menu() called")
	if is_instance_valid(active_game_instance):
		active_game_instance.queue_free()
	active_game_instance = null
	show_menu()

func get_rigging_rtp() -> float:
	var total_plays = RunState.get_meta("sugal_plays") if RunState.has_meta("sugal_plays") else 0
	var phase = total_plays % 10

	# Win probability per phase
	var win_chance: float
	match phase:
		0: win_chance = 0.95  # near-guaranteed hook
		1: win_chance = 0.75  # still feels good
		2: win_chance = 0.50  # coin flip, player doesn't notice the drop yet
		3: win_chance = 0.20  # first cold streak hits
		4: win_chance = 0.10  # brutal drought
		5: win_chance = 0.10  # still nothing
		6: win_chance = 0.10  # rock bottom
		7: win_chance = 0.35  # tease, feels like it's coming back
		8: win_chance = 0.20  # rug pull, false hope crushed
		9: win_chance = 0.65  # strong close so cycle 2 feels promising
		_: win_chance = 0.10

	if randf() < win_chance:
		return 1.5  # win, whatever your standard payout multiplier is
	return 0.0      # loss

func increment_play_count() -> void:
	var total_plays = RunState.get_meta("sugal_plays") if RunState.has_meta("sugal_plays") else 0
	RunState.set_meta("sugal_plays", total_plays + 1)
	RunState.gambling_attempted = true

# ---------------- cash out = the withdrawal mini game ----------------

func _on_cash_out_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")
	if withdrawal_active: return
	
	# Increment the actual visit tracker first
	GameState.sugal_visits += 1
	
	# Visit 1 requires 3 X clicks, visit 2 requires 4, etc.
	required_exit_clicks = GameState.sugal_visits + 2
	
	if required_exit_clicks <= 0:
		execute_exit()
		return

	if not ResourceLoader.exists(WITHDRAWAL_SCENE):
		push_error("SugalHub: withdrawal scene missing at " + WITHDRAWAL_SCENE + " (leaving without the mini game)")
		execute_exit()
		return
	
	withdrawal_active = true
	menu_ui.hide()
	AudioManager.play_sfx("sfx_heartbeat_fast")

	withdrawal_instance = load(WITHDRAWAL_SCENE).instantiate()
	withdrawal_instance.required_clicks = required_exit_clicks
	withdrawal_instance.completed.connect(execute_exit)
	add_child(withdrawal_instance)

func _shake_ui(node: Control) -> void:
	var tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var orig_pos = node.position
	tween.tween_property(node, "position:x", orig_pos.x - 10, 0.05)
	tween.tween_property(node, "position:x", orig_pos.x + 10, 0.05)
	tween.tween_property(node, "position:x", orig_pos.x - 10, 0.05)
	tween.tween_property(node, "position:x", orig_pos.x, 0.05)

func execute_exit() -> void:
	if is_exiting: return
	is_exiting = true
	GameState.sugal_session_active = false
	finish_game(true)
