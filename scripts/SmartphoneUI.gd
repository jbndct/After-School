
# res://scripts/SmartphoneUI.gd
extends CanvasLayer

@onready var phone_bg = $PhoneBackground
@onready var home_screen = $PhoneBackground/HomeScreen
@onready var app_epera = $PhoneBackground/AppEpera

@onready var balance_label = $PhoneBackground/AppEpera/BalanceLabel
@onready var btn_sugal_app = $PhoneBackground/HomeScreen/AppGrid/BtnSugal

var btn_back: Button


func _ready() -> void:
	phone_bg.show()
	home_screen.show()
	app_epera.hide()

	_create_back_button()

	GameState.money_changed.connect(_on_money_changed)
	GameState.sugal_unlocked.connect(_on_sugal_unlocked)

	_on_money_changed(GameState.hand)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_phone"):
		if phone_bg.visible:
			AudioManager.play_sfx("sfx_ui_click")
			phone_bg.hide()
		else:
			AudioManager.play_sfx("sfx_phone_buzz")
			phone_bg.show()


# Opens the E-Pera app.
func _on_BtnEPera_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")

	home_screen.hide()
	app_epera.show()


# Creates the Back button inside AppEpera.
func _create_back_button() -> void:
	btn_back = Button.new()
	btn_back.name = "BtnBack"
	btn_back.text = "←"
	
	
	btn_back.flat = true
	btn_back.add_theme_stylebox_override(
		"normal", StyleBoxEmpty.new()
	)
	btn_back.add_theme_stylebox_override(
		"hover", StyleBoxEmpty.new()
	)
	btn_back.add_theme_stylebox_override(
		"pressed", StyleBoxEmpty.new()
	)
	btn_back.add_theme_stylebox_override(
		"focus", StyleBoxEmpty.new()
	)
	
	btn_back.add_theme_color_override("font_color", Color.ORANGE_RED)
	btn_back.add_theme_color_override("font_hover_color", Color("#C9B3D6"))

	btn_back.position = Vector2((app_epera.size.x - 120) /2, app_epera.size.y - 60)
	btn_back.size = Vector2(120, 45)

	btn_back.z_index = 10
	btn_back.pressed.connect(_on_btn_back_pressed)

	app_epera.add_child(btn_back)


# Returns to the phone home screen.
func _on_btn_back_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")

	app_epera.hide()
	home_screen.show()


func _on_BtnSugal_pressed() -> void:
	AudioManager.play_sfx("sfx_ui_click")

	GameState.last_scene_path = get_tree().current_scene.scene_file_path
	print("SAVED RETURN PATH: ", GameState.last_scene_path)

	get_tree().change_scene_to_file("res://scenes/minigames/SugalHub.tscn")


func _on_money_changed(new_amount: int) -> void:
	balance_label.text = "Balance: ₱" + str(new_amount)


func _on_sugal_unlocked() -> void:
	btn_sugal_app.disabled = false
