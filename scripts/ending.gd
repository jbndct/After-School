# res://scripts/ending.gd
extends Control

@export_group("Ending Backgrounds")
@export var bg_ending_a: Texture2D
@export var bg_ending_b: Texture2D
@export var bg_ending_c: Texture2D
@export var bg_ending_d: Texture2D
@export var bg_credits_only: Texture2D

@export_group("Black & White Settings")
## Toggle which endings render in black & white (1.0 = full B&W, 0.0 = full color)
@export var bw_ending_a: bool = false
@export var bw_ending_b: bool = true
@export var bw_ending_c: bool = true
@export var bw_ending_d: bool = true

@onready var background_image: TextureRect = %BackgroundImage
@onready var story_container: VBoxContainer = %StoryContainer
@onready var title_label: RichTextLabel = %TitleLabel
@onready var story_text: RichTextLabel = %StoryText
@onready var credits_container: Control = %CreditsContainer
@onready var credits_text: RichTextLabel = %CreditsText
@onready var hint_label: Label = %HintLabel

enum State { TYPING, WAITING, CREDITS, DONE }
var current_state: State = State.TYPING

var text_length: int = 0
var type_timer: float = 0.0
var type_speed: float = 0.03
var scroll_speed: float = 45.0
var fast_forward_multiplier: float = 6.0
var credits_fast_forwarded: bool = false

func _ready() -> void:
	EventBus.sugalhub_closed.emit()
	_setup_credits()

	if RunState.credits_only:
		RunState.credits_only = false
		_apply_background(bg_credits_only if bg_credits_only else bg_ending_c, true)
		story_container.hide()
		credits_container.show()
		current_state = State.CREDITS
		credits_fast_forwarded = false
		hint_label.text = "[SPACE] Fast Forward"
		return

	story_container.show()
	credits_container.hide()
	hint_label.text = "[SPACE] Fast Forward"

	_evaluate_run()

func _apply_background(tex: Texture2D, is_bw: bool) -> void:
	if tex:
		background_image.texture = tex
	var mat := background_image.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("grayscale", 1.0 if is_bw else 0.0)

func _evaluate_run() -> void:
	var ending_title := ""
	var ending_body := ""

	# BULLETPROOF CHECK 1: Did he reach the exact tuition goal?
	var tuition_paid: bool = RunState.money >= 15000

	# BULLETPROOF CHECK 2: Did he gamble at all?
	var gambled: bool = RunState.gambling_attempted

	if tuition_paid and not gambled:
		# WON + CLEAN (Did the hard work)
		ending_title = "[center]ENDING A: Matuwid na daan.[/center]"
		ending_body = "[center]Natapos na. Hindi may putok ng paputok o malakas na palakpakan. Tahimik lang. Pero hawak ni Diego ang katibayan ng lahat ng araw na tiniis niya. Ang 3,000, ang 5,000, ang 7,000, bawat piso na pinaghandaan, hindi pinaglaruan. Maraming beses na itinanong ng utak niya kung may mas madaling daan. Ngayon, alam na niya ang sagot. Hindi ang pagiging perpekto ang nagpapanalo sa kanya, kundi ang hindi sumuko nang hindi pa tapos ang laban. Saan ka pupunta mula dito?[/center]"
		_apply_background(bg_ending_a, bw_ending_a)

	elif tuition_paid and gambled:
		# WON + GAMBLED (Got the money, but got addicted)
		ending_title = "[center]ENDING B: Paldo, Pero...[/center]"
		ending_body = "[center]Umaapaw ang palakpakan. Nabayaran ang tuition. Nakakain siya kinabukasan. Sa mata ng lahat, natapos niya ang laban. Pero sa mga susunod na araw, pagkatapos ng lahat, binuksan niya muli ang app. Hindi dahil kailangan niya ng pera. Dahil gusto niyang maulit ang pakiramdam. Isang laro pa lang. Pero ang 'isa pa' ay naging sampung beses. Sampung beses ay naging gabi. At ang gabi ay naging ugali na hindi niya napansin na lumagkit sa kanya. Nagtapos nga si Diego ng pag-aaral. Pero hindi siya ang Diego na nagsimula. At hindi niya alam kung kailan eksaktong nawala yung bersyon niya na may kontrol pa. Ikaw ang pumili para sa kanya noon. Alam mo bang ganito ang magiging katapusan ng isang 'oo'? Ano ang gagawin mo kung mabibigyan ka ng pagkakataong muli?[/center]"
		_apply_background(bg_ending_b, bw_ending_b)

	elif not tuition_paid and gambled:
		# LOST + GAMBLED (Lost the tuition money to the casino)
		ending_title = "[center]ENDING C: Saan nga ba ako patungo?[/center]"
		ending_body = "[center]Natalo. Hindi lang ang pera — natalo rin ang bersyon ni Diego na naniniwala pa sa sarili niya. Dahil sa isang sandali ng inip at pag-asa sa maling bagay, nawasak ang pinaghandaan niyang buwan. Hindi siya masamang tao. Naliit lang siya sa tamang sandali, ng tamang ad, ng tamang pangako. Ngayon, nakatayo siya sa harap ng bukas na hindi niya inaasahan. Hindi malinaw kung saan patungo. Ikaw — kung ikaw ang pumili para sa kanya, anong nararamdaman mo ngayon?[/center]"
		_apply_background(bg_ending_c, bw_ending_c)

	elif not tuition_paid and not gambled:
		# LOST + CLEAN (Failed to get 15k, but stayed honest)
		ending_title = "[center]ENDING D: Mahirap maging mahirap.[/center]"
		ending_body = "[center]Naka-kandado na ang gate. Wala ang pangalan ni Diego sa listahan — hindi dahil hindi siya nagsikap, kundi dahil ang sistema ay hindi dinisenyo para sa mga katulad niya. Ginawa niya ang lahat ng tamang bagay. Nag-aral. Nagtatrabaho. Hindi nagpadala. At hindi pa rin sapat. Tumalikod siya nang tahimik — walang luha, walang sigaw. Tanging yung uri ng pagod na hindi mapapawi ng tulog. Mayroon talagang mga taong ginagawa ang lahat ng tama, at naiiwanan pa rin. Ikaw — kung nasa katayuan mo si Diego, anong pagbabago sa labas niya ang sana ay nagawa mong baguhin?[/center]"
		_apply_background(bg_ending_d, bw_ending_d)

	title_label.text = ending_title
	story_text.text = ending_body
	text_length = story_text.get_parsed_text().length()
	story_text.visible_characters = 0

func _setup_credits() -> void:
	credits_text.text = """[center]

[b]AFTER SCHOOL[/b]
A Software Engineering Project

[b]TEAM[/b]
John Benedict Baladia
Kirsten Gail Querubin
Arwen Fajardo

[b]ADVOCACY[/b]
Thousands of Filipino students work double shifts just to stay enrolled. 
Predatory gambling apps target the desperate and the young. 
Education is not a privilege. It is a right worth protecting.

[/center]"""

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_handle_space_press()

func _handle_space_press() -> void:
	match current_state:
		State.TYPING:
			_transition_to_waiting()
		State.WAITING:
			_start_credits()
		State.CREDITS:
			credits_fast_forwarded = not credits_fast_forwarded
			hint_label.text = "[SPACE] Fast Forward ON" if credits_fast_forwarded else "[SPACE] Fast Forward"

func _process(delta: float) -> void:
	match current_state:
		State.TYPING:
			type_timer += delta
			if type_timer >= type_speed:
				type_timer = 0.0
				story_text.visible_characters += 1
				if story_text.visible_characters >= text_length:
					_transition_to_waiting()

		State.CREDITS:
			var speed := scroll_speed * (fast_forward_multiplier if credits_fast_forwarded else 1.0)
			credits_container.position.y -= speed * delta
			if credits_container.position.y < -credits_text.size.y - 100.0:
				current_state = State.DONE
				SceneManager.load_scene("menu")

func _transition_to_waiting() -> void:
	story_text.visible_characters = text_length
	current_state = State.WAITING
	hint_label.text = "[SPACE] Credits"

func _start_credits() -> void:
	story_container.hide()
	credits_container.show()
	current_state = State.CREDITS
	credits_fast_forwarded = false
	hint_label.text = "[SPACE] Fast Forward"
