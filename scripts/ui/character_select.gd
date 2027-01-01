class_name CharacterSelect
extends Control

signal match_confirmed(p1_id: String, p2_id: String, stage_id: String)

@export_file("*.tscn") var game_scene_path: String = "res://scenes/main/main.tscn"
@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"

@onready var backdrop: TextureRect = $Backdrop
@onready var p1_sprite: AnimatedSprite2D = %P1PreviewSprite
@onready var p2_sprite: AnimatedSprite2D = %P2PreviewSprite
@onready var p1_name_label: Label = %P1NameLabel
@onready var p2_name_label: Label = %P2NameLabel
@onready var p1_style_label: Label = %P1StyleLabel
@onready var p2_style_label: Label = %P2StyleLabel
@onready var p1_ready_badge: Label = %P1ReadyBadge
@onready var p2_ready_badge: Label = %P2ReadyBadge
@onready var p1_power_bar: ProgressBar = %P1PowerBar
@onready var p1_speed_bar: ProgressBar = %P1SpeedBar
@onready var p1_def_bar: ProgressBar = %P1DefBar
@onready var p2_power_bar: ProgressBar = %P2PowerBar
@onready var p2_speed_bar: ProgressBar = %P2SpeedBar
@onready var p2_def_bar: ProgressBar = %P2DefBar
@onready var stage_button: Button = %StageButton
@onready var click_sfx: AudioStreamPlayer = %ClickSfx
@onready var confirm_sfx: AudioStreamPlayer = %ConfirmSfx
@onready var menu_music: AudioStreamPlayer = %MenuMusic
@onready var transition: SceneTransition = %SceneTransition

var _p1_idx: int = 0
var _p2_idx: int = 1
var _p1_locked: bool = false
var _p2_locked: bool = false
var _stage_idx: int = 0


func _ready() -> void:
	ControlsConfig.ensure_loaded()
	CharacterRoster.ensure_loaded()
	_p1_idx = CharacterRoster.get_index_by_id(CharacterRoster.p1_character_id)
	_p2_idx = CharacterRoster.get_index_by_id(CharacterRoster.p2_character_id)
	_stage_idx = StageConfig.get_stage_index(StageConfig.selected_stage_id)

	(%P1PrevButton as Button).pressed.connect(_change_p1.bind(-1))
	(%P1NextButton as Button).pressed.connect(_change_p1.bind(1))
	(%P1LockButton as Button).pressed.connect(_toggle_p1_lock)

	(%P2PrevButton as Button).pressed.connect(_change_p2.bind(-1))
	(%P2NextButton as Button).pressed.connect(_change_p2.bind(1))
	(%P2LockButton as Button).pressed.connect(_toggle_p2_lock)

	stage_button.pressed.connect(_on_stage_pressed)
	(%StartFightButton as Button).pressed.connect(_on_start_fight_pressed)
	(%BackButton as Button).pressed.connect(_on_back_pressed)
	menu_music.finished.connect(_on_music_finished)

	_refresh_p1()
	_refresh_p2()
	_refresh_stage()

	# Pas de focus : sinon les deux manettes se partagent les mêmes boutons
	for node: Node in find_children("*", "Button", true, false):
		(node as Button).focus_mode = Control.FOCUS_NONE


func _exit_tree() -> void:
	if menu_music != null:
		menu_music.stop()


func _on_music_finished() -> void:
	menu_music.play()


var _starting: bool = false


# Gauche / droite : choisir. Attaque : valider.
# just_pressed = un seul changement par poussée du stick
func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("move_left_p1"):
		_change_p1(-1)
	if Input.is_action_just_pressed("move_right_p1"):
		_change_p1(1)
	if Input.is_action_just_pressed("attack_p1"):
		_toggle_p1_lock()
	if Input.is_action_just_pressed("move_left_p2"):
		_change_p2(-1)
	if Input.is_action_just_pressed("move_right_p2"):
		_change_p2(1)
	if Input.is_action_just_pressed("attack_p2"):
		_toggle_p2_lock()


# Manette : A valider, B annuler ou retour, Y arène, Start combattre
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER:
				_try_start()
			elif key_ev.keycode == KEY_ESCAPE:
				_on_back_pressed()
		return
	if not (event is InputEventJoypadButton):
		return
	var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
	if not joy_ev.pressed:
		return

	var first: bool = joy_ev.device == 0
	var locked: bool = _p1_locked if first else _p2_locked
	match joy_ev.button_index:
		JOY_BUTTON_A:
			if _p1_locked and _p2_locked:
				_try_start()
			elif not locked:
				if first:
					_toggle_p1_lock()
				else:
					_toggle_p2_lock()
		JOY_BUTTON_B:
			if not locked:
				_on_back_pressed()
			elif first:
				_toggle_p1_lock()
			else:
				_toggle_p2_lock()
		JOY_BUTTON_Y:
			_on_stage_pressed()
		JOY_BUTTON_START:
			_try_start()


func _try_start() -> void:
	if _p1_locked and _p2_locked and not _starting:
		_starting = true
		_on_start_fight_pressed()


func _play_click() -> void:
	if click_sfx.stream != null:
		click_sfx.play()


func _play_confirm() -> void:
	if confirm_sfx.stream != null:
		confirm_sfx.play()


func _change_p1(delta_idx: int) -> void:
	if _p1_locked:
		return
	_play_click()
	_p1_idx = posmod(_p1_idx + delta_idx, CharacterRoster.characters.size())
	_refresh_p1()


func _change_p2(delta_idx: int) -> void:
	if _p2_locked:
		return
	_play_click()
	_p2_idx = posmod(_p2_idx + delta_idx, CharacterRoster.characters.size())
	_refresh_p2()


func _toggle_p1_lock() -> void:
	_p1_locked = not _p1_locked
	_play_confirm()
	p1_ready_badge.visible = _p1_locked
	(%P1LockButton as Button).text = "ANNULER (F)" if _p1_locked else "PRÊT (F)"
	if _p1_locked and p1_sprite.sprite_frames != null and p1_sprite.sprite_frames.has_animation("special"):
		p1_sprite.play("special")
		await get_tree().create_timer(0.45).timeout
		if is_instance_valid(p1_sprite):
			p1_sprite.play("idle")


func _toggle_p2_lock() -> void:
	_p2_locked = not _p2_locked
	_play_confirm()
	p2_ready_badge.visible = _p2_locked
	(%P2LockButton as Button).text = "ANNULER (K)" if _p2_locked else "PRÊT (K)"
	if _p2_locked and p2_sprite.sprite_frames != null and p2_sprite.sprite_frames.has_animation("special"):
		p2_sprite.play("special")
		await get_tree().create_timer(0.45).timeout
		if is_instance_valid(p2_sprite):
			p2_sprite.play("idle")


func _refresh_p1() -> void:
	var data: Dictionary = CharacterRoster.characters[_p1_idx]
	var char_id: String = String(data["id"])
	CharacterRoster.p1_character_id = char_id
	p1_name_label.text = String(data["name"])
	p1_style_label.text = String(data["style"])
	p1_power_bar.value = float(data["power"])
	p1_speed_bar.value = float(data["speed"])
	p1_def_bar.value = float(data["defense"])
	var frames: SpriteFrames = CharacterRoster.load_frames_for(char_id)
	if frames != null:
		p1_sprite.sprite_frames = frames
		p1_sprite.play("idle")
	p1_sprite.material = CharacterRoster.create_material_for(char_id)
	p1_ready_badge.visible = _p1_locked


func _refresh_p2() -> void:
	var data: Dictionary = CharacterRoster.characters[_p2_idx]
	var char_id: String = String(data["id"])
	CharacterRoster.p2_character_id = char_id
	p2_name_label.text = String(data["name"])
	p2_style_label.text = String(data["style"])
	p2_power_bar.value = float(data["power"])
	p2_speed_bar.value = float(data["speed"])
	p2_def_bar.value = float(data["defense"])
	var frames: SpriteFrames = CharacterRoster.load_frames_for(char_id)
	if frames != null:
		p2_sprite.sprite_frames = frames
		p2_sprite.play("idle")
	p2_sprite.material = CharacterRoster.create_material_for(char_id)
	p2_ready_badge.visible = _p2_locked


func _refresh_stage() -> void:
	var stage: Dictionary = StageConfig.stages[_stage_idx]
	StageConfig.selected_stage_id = String(stage["id"])
	stage_button.text = "ARÈNE : %s  ▸" % String(stage["label"]).to_upper()
	var tex_path: String = String(stage["texture"])
	if ResourceLoader.exists(tex_path):
		var loaded: Resource = load(tex_path)
		if loaded is Texture2D:
			backdrop.texture = loaded as Texture2D


func _on_stage_pressed() -> void:
	_play_click()
	_stage_idx = (_stage_idx + 1) % StageConfig.stages.size()
	_refresh_stage()


func _on_start_fight_pressed() -> void:
	_play_confirm()
	match_confirmed.emit(CharacterRoster.p1_character_id, CharacterRoster.p2_character_id, StageConfig.selected_stage_id)
	if ResourceLoader.exists(game_scene_path):
		if transition != null:
			transition.fade_to_scene(game_scene_path)
		else:
			get_tree().change_scene_to_file(game_scene_path)


func _on_back_pressed() -> void:
	_play_click()
	if ResourceLoader.exists(main_menu_scene_path):
		if transition != null:
			transition.fade_to_scene(main_menu_scene_path)
		else:
			get_tree().change_scene_to_file(main_menu_scene_path)
