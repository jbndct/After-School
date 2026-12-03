# res://scripts/tutorial.gd
extends Node2D

const MISSION_BANNER_SCENE := preload("res://scenes/ui/MissionBanner.tscn")
const GAME_THEME: Theme = preload("uid://yxbe4yjhg44k")

@export var custom_theme: Theme = GAME_THEME

# Smart lookups: Finds the nodes automatically to prevent crashes
@onready var player = find_child("Player", true, false)
@onready var instruction_text = find_child("InstructionText", true, false)
@onready var mission_banner: Control = _get_or_create_banner()
@onready var skip_button: Button = _get_or_create_skip_button()
@onready var desk_area = find_child("*Interact*", true, false)
@onready var door_area = find_child("*Door*", true, false)

# Added LEARN_SPRINT to the 5 strict steps
enum Step { WALK_LEFT, WALK_RIGHT, LEARN_SPRINT, INTERACT_BED, EXIT_DOOR }
var current_step: Step = Step.WALK_LEFT
var sprint_timer: float = 0.0
var is_exiting: bool = false

func _active_theme() -> Theme:
	return custom_theme if custom_theme != null else GAME_THEME

func _apply_theme_to_control(ctrl: Control) -> void:
	if ctrl and _active_theme():
		ctrl.theme = _active_theme()

func _get_or_create_banner() -> Control:
	var existing := find_child("MissionBanner", true, false) as Control
	var inst := existing
	if inst == null:
		var layer := find_child("MissionLayer", true, false) as CanvasLayer
		if layer == null:
			layer = CanvasLayer.new()
			layer.name = "MissionLayer"
			layer.layer = 10
			add_child(layer)
		inst = MISSION_BANNER_SCENE.instantiate() as Control
		inst.name = "MissionBanner"
		layer.add_child(inst)

	inst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_theme_to_control(inst)

	var top_box := inst.get_node_or_null("Top") as Control
	if top_box:
		top_box.anchor_left = 0.0
		top_box.anchor_right = 1.0
		top_box.anchor_top = 0.0
		top_box.anchor_bottom = 0.0
		top_box.offset_left = 0.0
		top_box.offset_right = 0.0
		top_box.offset_top = 85.0
		top_box.offset_bottom = 125.0

	return inst

func _get_or_create_skip_button() -> Button:
	var existing := find_child("*Skip*", true, false) as Button
	if existing:
		_apply_theme_to_control(existing)
		return existing

	var parent_node: Node = find_child("TutorialUI", true, false)
	if parent_node == null:
		var layer := CanvasLayer.new()
		layer.name = "SkipTutorialLayer"
		layer.layer = 15
		add_child(layer)
		parent_node = layer

	var btn := Button.new()
	btn.name = "SkipTutorialButton"
	btn.text = "SKIP TUTORIAL"
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -220.0
	btn.offset_top = 14.0
	btn.offset_right = -20.0
	btn.offset_bottom = 66.0
	_apply_theme_to_control(btn)

	parent_node.add_child(btn)
	return btn

func _set_step_mission(title: String, message: String) -> void:
	if instruction_text:
		instruction_text.text = "%s %s" % [title, message]
	if mission_banner and mission_banner.has_method("show_mission"):
		mission_banner.show_mission(message, title)

func _ready() -> void:
	AudioManager.play_bgm("bg1.mp3")

	if instruction_text and instruction_text is Control:
		_apply_theme_to_control(instruction_text as Control)

	if skip_button and not skip_button.pressed.is_connected(_on_skip_tutorial_pressed):
		skip_button.pressed.connect(_on_skip_tutorial_pressed)

	# Hide all "Press E" prompts at the start
	if desk_area:
		var p = desk_area.find_child("*Prompt*", true, false)
		if p:
			p.hide()
	if door_area:
		var p = door_area.find_child("*Prompt*", true, false)
		if p:
			p.hide()

	# Ensure Player can move
	if player and "current_state" in player:
		player.current_state = player.State.FREE

	_update_instructions()

func _on_skip_tutorial_pressed() -> void:
	if is_exiting:
		return
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx("sfx_ui_click")
	_exit_tutorial()

func _exit_tutorial() -> void:
	if is_exiting:
		return
	is_exiting = true
	if skip_button:
		skip_button.disabled = true
	if is_instance_valid(player):
		var tutorial_arrow = player.find_child("TutorialArrow", true, false)
		if tutorial_arrow and tutorial_arrow.has_method("set_target"):
			tutorial_arrow.set_target(null)
	if mission_banner and mission_banner.has_method("hide_mission"):
		mission_banner.hide_mission()
	RunState.current_phase = "morning"
	RunState.previous_location = "tutorial"
	SceneManager.load_scene("room")

func _process(delta: float) -> void:
	if is_exiting or not is_instance_valid(player):
		return

	var player_x: float = player.global_position.x

	# STEP 1: Walk to the far left
	if current_step == Step.WALK_LEFT:
		if player_x < -450.0:
			current_step = Step.WALK_RIGHT
			_update_instructions()

	# STEP 2: Walk to the far right
	elif current_step == Step.WALK_RIGHT:
		if player_x > 700.0:
			current_step = Step.LEARN_SPRINT
			_update_instructions()

	# STEP 3: Learn to Sprint
	elif current_step == Step.LEARN_SPRINT:
		var is_moving: bool = Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")
		var is_sprinting: bool = Input.is_key_pressed(KEY_SHIFT)

		if is_moving and is_sprinting:
			sprint_timer += delta
			if sprint_timer > 3.0:
				current_step = Step.INTERACT_BED
				_update_instructions()

func _unhandled_input(event: InputEvent) -> void:
	if is_exiting or not is_instance_valid(player):
		return

	var pressed_interact: bool = event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.is_echo() and event.keycode == KEY_E)
	if not pressed_interact:
		return

	# STEP 4: Check if touching bed/chair area
	if current_step == Step.INTERACT_BED and desk_area:
		if desk_area.get_overlapping_bodies().has(player):
			var p = desk_area.find_child("*Prompt*", true, false)
			if p:
				p.hide()
			current_step = Step.EXIT_DOOR
			_update_instructions()

	# STEP 5: Check if touching door
	elif current_step == Step.EXIT_DOOR and door_area:
		if door_area.get_overlapping_bodies().has(player):
			_exit_tutorial()

func _update_instructions() -> void:
	var tutorial_arrow = null
	if player:
		tutorial_arrow = player.find_child("TutorialArrow", true, false)

	match current_step:
		Step.WALK_LEFT:
			_set_step_mission("TUTORYAL 1/5:", "Maglakad pakaliwa (A key o Left Arrow) papunta sa dulo.")
			if tutorial_arrow and tutorial_arrow.has_method("set_target"):
				tutorial_arrow.set_target(null)

		Step.WALK_RIGHT:
			_set_step_mission("TUTORYAL 2/5:", "Maglakad pakanan (D key o Right Arrow) papunta sa dulo.")
			if tutorial_arrow and tutorial_arrow.has_method("set_target"):
				tutorial_arrow.set_target(null)

		Step.LEARN_SPRINT:
			_set_step_mission("TUTORYAL 3/5:", "Pindutin nang matagal ang [SHIFT] habang naglalakad para tumakbo (Sprint).")
			if tutorial_arrow and tutorial_arrow.has_method("set_target"):
				tutorial_arrow.set_target(null)

		Step.INTERACT_BED:
			_set_step_mission("TUTORYAL 4/5:", "Sundan ang dilaw na arrow. Lumapit sa mga upuan at pindutin ang [E].")
			if tutorial_arrow and desk_area and tutorial_arrow.has_method("set_target"):
				tutorial_arrow.set_target(desk_area)
			if desk_area:
				var p = desk_area.find_child("*Prompt*", true, false)
				if p:
					p.show()

		Step.EXIT_DOOR:
			_set_step_mission("TUTORYAL 5/5:", "Mahusay! Sundan ang arrow papunta sa pinto. Pindutin ang [E] para simulan.")
			if tutorial_arrow and door_area and tutorial_arrow.has_method("set_target"):
				tutorial_arrow.set_target(door_area)
			if door_area:
				var p = door_area.find_child("*Prompt*", true, false)
				if p:
					p.show()
