class_name VictoryScreen
extends Control

signal rematch_requested()
signal main_menu_requested()

@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"
@export var p2_palette_material: ShaderMaterial

@onready var winner_label: Label = %WinnerLabel
@onready var winner_portrait: TextureRect = %WinnerPortrait
@onready var panel: PanelContainer = %VictoryPanel
@onready var click_sfx: AudioStreamPlayer = %ClickSfx


func _ready() -> void:
	visible = false
	(%RematchButton as Button).pressed.connect(_on_rematch_pressed)
	(%MenuButton as Button).pressed.connect(_on_menu_pressed)


func show_winner(winner_id: int) -> void:
	visible = true
	var data: Dictionary = CharacterRoster.get_player_character(winner_id)
	var char_name: String = String(data["name"])
	if winner_id == 2:
		winner_label.text = "JOUEUR 2 (%s) GAGNE !" % char_name
		winner_portrait.flip_h = true
	else:
		winner_label.text = "JOUEUR 1 (%s) GAGNE !" % char_name
		winner_portrait.flip_h = false
	var char_id: String = String(data["id"])
	var portrait_tex: Texture2D = CharacterRoster.load_portrait_for(char_id)
	if portrait_tex != null:
		winner_portrait.texture = portrait_tex
	var mat: ShaderMaterial = CharacterRoster.create_material_for(char_id)
	winner_portrait.material = mat

	panel.scale = Vector2(0.85, 0.85)
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tween: Tween = create_tween().set_parallel(true)
	tween.set_ignore_time_scale(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.28)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _play_click() -> void:
	if click_sfx.stream != null:
		click_sfx.play()


func _on_rematch_pressed() -> void:
	Engine.time_scale = 1.0
	_play_click()
	rematch_requested.emit()
	if rematch_requested.get_connections().is_empty():
		get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	Engine.time_scale = 1.0
	_play_click()
	main_menu_requested.emit()
	if main_menu_requested.get_connections().is_empty() and ResourceLoader.exists(main_menu_scene_path):
		get_tree().change_scene_to_file(main_menu_scene_path)
