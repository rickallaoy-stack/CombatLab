class_name MainMenu
extends Control

signal local_match_requested()
signal lan_host_requested(port: int)
signal lan_join_requested(ip: String, port: int)
signal stage_changed(stage_id: String)

@export_file("*.tscn") var game_scene_path: String = "res://scenes/ui/character_select.tscn"
@export_file("*.tscn") var awakening_lab_scene_path: String = "res://scenes/main/awakening_test_lab.tscn"
@export_file("*.tscn") var controls_scene_path: String = "res://scenes/ui/controls_menu.tscn"
@export var default_port: int = 7777

@onready var backdrop: TextureRect = $Backdrop
@onready var main_buttons: VBoxContainer = %MainButtons
@onready var stage_button: Button = %StageButton
@onready var lan_panel: PanelContainer = %LanPanel
@onready var controls_panel: PanelContainer = %ControlsPanel
@onready var ip_input: LineEdit = %IpInput
@onready var port_input: LineEdit = %PortInput
@onready var status_label: Label = %StatusLabel
@onready var click_sfx: AudioStreamPlayer = %ClickSfx
@onready var menu_music: AudioStreamPlayer = %MenuMusic
@onready var transition: SceneTransition = %SceneTransition

var _stage_index: int = 0


func _ready() -> void:
	ControlsConfig.ensure_loaded()
	lan_panel.visible = false
	controls_panel.visible = false
	ip_input.text = "127.0.0.1"
	port_input.text = str(default_port)
	status_label.text = ""

	_stage_index = StageConfig.get_stage_index(StageConfig.selected_stage_id)
	_refresh_stage_preview()

	(%PlayLocalButton as Button).pressed.connect(_on_play_local_pressed)
	var lab_btn: Button = get_node_or_null("%AwakeningLabButton") as Button
	if lab_btn != null:
		lab_btn.pressed.connect(_on_awakening_lab_pressed)
	stage_button.pressed.connect(_on_stage_pressed)
	(%LanButton as Button).pressed.connect(_on_lan_pressed)
	(%ControlsButton as Button).pressed.connect(_on_controls_pressed)
	(%QuitButton as Button).pressed.connect(_on_quit_pressed)

	(%HostButton as Button).pressed.connect(_on_host_pressed)
	(%JoinButton as Button).pressed.connect(_on_join_pressed)
	(%LanBackButton as Button).pressed.connect(_on_back_pressed)
	(%ControlsBackButton as Button).pressed.connect(_on_back_pressed)

	menu_music.finished.connect(_on_menu_music_finished)

	_setup_gamepad()
	(%PlayLocalButton as Button).grab_focus()

	lan_host_requested.connect(Network.host)
	lan_join_requested.connect(Network.join)
	Network.status_changed.connect(_on_network_status_changed)
	Network.leave()


# Ajoute A (valider) et B (retour) aux actions de menu de Godot
func _setup_gamepad() -> void:
	var mappings: Array[Array] = [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]
	for pair: Array in mappings:
		var action_name: StringName = pair[0] as StringName
		var btn_idx: JoyButton = pair[1] as JoyButton
		var ev: InputEventJoypadButton = InputEventJoypadButton.new()
		ev.device = -1 # toutes les manettes
		ev.button_index = btn_idx
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not main_buttons.visible:
		_on_back_pressed()


func _on_network_status_changed(text: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = text


func _on_menu_music_finished() -> void:
	menu_music.play()


func _exit_tree() -> void:
	if menu_music != null:
		menu_music.stop()
	if Network != null and Network.status_changed.is_connected(_on_network_status_changed):
		Network.status_changed.disconnect(_on_network_status_changed)


func _play_click() -> void:
	if click_sfx.stream != null:
		click_sfx.play()


func _refresh_stage_preview() -> void:
	var stage: Dictionary = StageConfig.stages[_stage_index]
	StageConfig.selected_stage_id = String(stage["id"])
	stage_button.text = "ARÈNE : %s  ▸" % String(stage["label"]).to_upper()
	var tex_path: String = String(stage["texture"])
	if ResourceLoader.exists(tex_path):
		var loaded: Resource = load(tex_path)
		if loaded is Texture2D:
			backdrop.texture = loaded as Texture2D


func _on_stage_pressed() -> void:
	_play_click()
	_stage_index = (_stage_index + 1) % StageConfig.stages.size()
	_refresh_stage_preview()
	stage_changed.emit(StageConfig.selected_stage_id)


func _on_play_local_pressed() -> void:
	_play_click()
	local_match_requested.emit()
	if ResourceLoader.exists(game_scene_path):
		if transition != null:
			transition.fade_to_scene(game_scene_path)
		else:
			get_tree().change_scene_to_file(game_scene_path)


func _on_awakening_lab_pressed() -> void:
	_play_click()
	if ResourceLoader.exists(awakening_lab_scene_path):
		if transition != null:
			transition.fade_to_scene(awakening_lab_scene_path)
		else:
			get_tree().change_scene_to_file(awakening_lab_scene_path)


func _on_lan_pressed() -> void:
	_play_click()
	main_buttons.visible = false
	controls_panel.visible = false
	lan_panel.visible = true
	status_label.text = "Prêt pour connexion LAN (ENet)"
	(%HostButton as Button).grab_focus()


func _on_controls_pressed() -> void:
	_play_click()
	if ResourceLoader.exists(controls_scene_path):
		if transition != null:
			transition.fade_to_scene(controls_scene_path)
		else:
			get_tree().change_scene_to_file(controls_scene_path)
		return
	main_buttons.visible = false
	lan_panel.visible = false
	controls_panel.visible = true
	(%ControlsBackButton as Button).grab_focus()


func _on_back_pressed() -> void:
	_play_click()
	lan_panel.visible = false
	controls_panel.visible = false
	main_buttons.visible = true
	(%PlayLocalButton as Button).grab_focus()


func _on_host_pressed() -> void:
	_play_click()
	var port: int = int(port_input.text) if port_input.text.is_valid_int() else default_port
	status_label.text = "Hébergement sur le port %d..." % port
	lan_host_requested.emit(port)


func _on_join_pressed() -> void:
	_play_click()
	var ip: String = ip_input.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	var port: int = int(port_input.text) if port_input.text.is_valid_int() else default_port
	status_label.text = "Connexion à %s:%d..." % [ip, port]
	lan_join_requested.emit(ip, port)


func _on_quit_pressed() -> void:
	_play_click()
	get_tree().quit()
