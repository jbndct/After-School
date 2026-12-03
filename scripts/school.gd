# res://scripts/school.gd
extends Node2D

const MISSION_BANNER_SCENE := preload("res://scenes/ui/MissionBanner.tscn")

@onready var player = $Player
@onready var objective_label = $Player/ObjectiveLabel
@onready var mission_banner: Control = _get_or_create_banner()
@onready var interact_prompt = $InteractableItem/InteractPrompt
@onready var door_prompt = $ExitDoor/DoorPrompt

var player_in_interact_zone: bool = false
var player_at_door: bool = false
var _last_banner_msg: String = ""

func _get_or_create_banner() -> Control:
	var existing := find_child("MissionBanner", true, false) as Control
	if existing:
		return existing
	var layer := CanvasLayer.new()
	layer.name = "MissionLayer"
	layer.layer = 10
	add_child(layer)
	var inst := MISSION_BANNER_SCENE.instantiate() as Control
	inst.name = "MissionBanner"
	layer.add_child(inst)
	return inst

func _set_mission(message: String, title: String = "MISSION:") -> void:
	if objective_label:
		objective_label.text = message
	if mission_banner and mission_banner.has_method("show_mission"):
		if message != _last_banner_msg:
			_last_banner_msg = message
			mission_banner.show_mission(message, title)

func _ready() -> void:
	if RunState.previous_location == "scholarship":
		player.global_position.x = 500
	else:
		player.global_position.x = 100

	interact_prompt.visible = false
	door_prompt.visible = false

	if not DialogManager.dialog_finished.is_connected(_on_dialogue_finished):
		DialogManager.dialog_finished.connect(_on_dialogue_finished)

	update_state()
	AudioManager.play_bgm("bgm_hub")

func update_state() -> void:
	var arrow = player.get_node_or_null("TutorialArrow")

	if RunState.previous_location == "scholarship":
		_set_mission(DialogManager.get_text("obj_school_leave"))
		if arrow: arrow.set_target($ExitDoor)

		var result_key = "school_result"
		if not RunState.completed_dialogues.has(result_key):
			if player and "current_state" in player:
				player.current_state = player.State.LOCKED

			var dialog_id = "school_passed" if RunState.scholarship_passed else "school_failed"
			DialogManager.start_world_dialog(dialog_id, player.global_position)
			RunState.completed_dialogues[result_key] = true
		else:
			_on_dialogue_finished()

	else:
		_set_mission(DialogManager.get_text("obj_school_exam"))
		if arrow: arrow.set_target($InteractableItem)

		var arrival_key = "school_arrival"
		if not RunState.completed_dialogues.has(arrival_key):
			if player and "current_state" in player:
				player.current_state = player.State.LOCKED

			DialogManager.start_world_dialog("school_arrival", player.global_position)
			RunState.completed_dialogues[arrival_key] = true
		else:
			_on_dialogue_finished()

func _unhandled_input(event: InputEvent) -> void:
	if DialogManager.is_dialog_active: return

	if event.is_action_pressed("interact"):
		if player_in_interact_zone:
			if RunState.previous_location != "scholarship":
				var arrow = player.get_node_or_null("TutorialArrow")
				if arrow: arrow.set_target(null)
				if mission_banner and mission_banner.has_method("hide_mission"):
					mission_banner.hide_mission()
				SceneManager.load_scene("scholarship")
			else:
				_set_mission(DialogManager.get_text("warn_school_exam_done"), "WARNING:")
				await get_tree().create_timer(2.0).timeout
				_last_banner_msg = ""
				update_state()

		elif player_at_door:
			if RunState.previous_location == "scholarship":
				var arrow = player.get_node_or_null("TutorialArrow")
				if arrow: arrow.set_target(null)
				if mission_banner and mission_banner.has_method("hide_mission"):
					mission_banner.hide_mission()
				SceneManager.advance_story("school")
			else:
				_set_mission(DialogManager.get_text("warn_school_no_exam"), "WARNING:")
				await get_tree().create_timer(2.0).timeout
				_last_banner_msg = ""
				update_state()

func _on_dialogue_finished() -> void:
	if player and "current_state" in player:
		player.current_state = player.State.FREE
	if player_at_door and RunState.previous_location == "scholarship":
		door_prompt.visible = true
	if player_in_interact_zone and RunState.previous_location != "scholarship":
		interact_prompt.visible = true

func _on_interactable_item_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_in_interact_zone = true
		if RunState.previous_location != "scholarship":
			interact_prompt.visible = true

func _on_interactable_item_body_exited(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_in_interact_zone = false
		interact_prompt.visible = false

func _on_exit_door_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_at_door = true
		if RunState.previous_location == "scholarship":
			door_prompt.visible = true

func _on_exit_door_body_exited(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player_at_door = false
		door_prompt.visible = false
