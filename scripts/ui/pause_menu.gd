class_name PauseMenu
extends Control

signal resumed()

const CONTROLS_MENU_SCENE: PackedScene = preload("res://scenes/ui/controls_menu.tscn")

@export_file("*.tscn") var character_select_scene_path: String = "res://scenes/ui/character_select.tscn"
@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"

@onready var card: PanelContainer = %PauseCard
@onready var resume_btn: Button = %ResumeBtn
@onready var restart_btn: Button = %RestartBtn
@onready var controls_btn: Button = %ControlsBtn
@onready var char_select_btn: Button = %CharSelectBtn
@onready var main_menu_btn: Button = %MainMenuBtn
@onready var controls_mount: Control = %ControlsMount
@onready var click_sfx: AudioStreamPlayer = %ClickSfx

var _is_paused: bool = false
var _can_pause: bool = true
var _controls_overlay: ControlsMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	controls_mount.visible = false

	resume_btn.pressed.connect(_on_resume_pressed)
	restart_btn.pressed.connect(_on_restart_pressed)
	controls_btn.pressed.connect(_on_controls_pressed)
	char_select_btn.pressed.connect(_on_char_select_pressed)
	main_menu_btn.pressed.connect(_on_main_menu_pressed)


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
	Engine.time_scale = 1.0


func set_can_pause(enabled: bool) -> void:
	_can_pause = enabled
	if not enabled and _is_paused:
		close_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_pause:
		return

	var is_pause_trigger: bool = false
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			is_pause_trigger = true
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_START:
			is_pause_trigger = true

	if not is_pause_trigger:
		return

	# Si l'overlay Commandes est ouvert, Échap/Start ferme d'abord l'overlay (sauf s'il écoute une touche)
	if _controls_overlay != null and is_instance_valid(_controls_overlay):
		if _controls_overlay.is_listening():
			return
		get_viewport().set_input_as_handled()
		_close_controls_overlay()
		return

	get_viewport().set_input_as_handled()
	if _is_paused:
		close_pause()
	else:
		open_pause()


func open_pause() -> void:
	if _is_paused or not _can_pause:
		return
	_is_paused = true
	visible = true
	card.visible = true
	controls_mount.visible = false
	get_tree().paused = true
	_play_click()

	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.92, 0.92)
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true)
	tween.tween_property(card, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	resume_btn.grab_focus()


func close_pause() -> void:
	if not _is_paused:
		return
	_close_controls_overlay()
	_is_paused = false
	visible = false
	get_tree().paused = false
	_play_click()
	resumed.emit()


func _on_resume_pressed() -> void:
	close_pause()


func _on_restart_pressed() -> void:
	_play_click()
	_is_paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _on_controls_pressed() -> void:
	_play_click()
	if _controls_overlay != null and is_instance_valid(_controls_overlay):
		return
	var inst: Node = CONTROLS_MENU_SCENE.instantiate()
	if inst is ControlsMenu:
		_controls_overlay = inst as ControlsMenu
		_controls_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		_controls_overlay.embedded_mode = true
		_controls_overlay.closed.connect(_close_controls_overlay)
		controls_mount.add_child(_controls_overlay)
		controls_mount.visible = true
		card.visible = false


func _close_controls_overlay() -> void:
	if _controls_overlay != null and is_instance_valid(_controls_overlay):
		_controls_overlay.queue_free()
	_controls_overlay = null
	controls_mount.visible = false
	if _is_paused:
		card.visible = true
		controls_btn.grab_focus()


func _on_char_select_pressed() -> void:
	_play_click()
	_is_paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	if ResourceLoader.exists(character_select_scene_path):
		get_tree().change_scene_to_file(character_select_scene_path)


func _on_main_menu_pressed() -> void:
	_play_click()
	_is_paused = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	if ResourceLoader.exists(main_menu_scene_path):
		get_tree().change_scene_to_file(main_menu_scene_path)


func _play_click() -> void:
	if click_sfx != null and click_sfx.stream != null:
		click_sfx.play()
