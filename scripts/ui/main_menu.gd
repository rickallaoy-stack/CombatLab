class_name MainMenu
extends Control

signal local_match_requested()
signal lan_host_requested(port: int)
signal lan_join_requested(ip: String, port: int)

@export_file("*.tscn") var game_scene_path: String = "res://scenes/main/main.tscn"
@export var default_port: int = 7777

@onready var main_buttons: VBoxContainer = %MainButtons
@onready var lan_panel: PanelContainer = %LanPanel
@onready var controls_panel: PanelContainer = %ControlsPanel
@onready var ip_input: LineEdit = %IpInput
@onready var port_input: LineEdit = %PortInput
@onready var status_label: Label = %StatusLabel
@onready var click_sfx: AudioStreamPlayer = %ClickSfx


func _ready() -> void:
	lan_panel.visible = false
	controls_panel.visible = false
	ip_input.text = "127.0.0.1"
	port_input.text = str(default_port)
	status_label.text = ""

	(%PlayLocalButton as Button).pressed.connect(_on_play_local_pressed)
	(%LanButton as Button).pressed.connect(_on_lan_pressed)
	(%ControlsButton as Button).pressed.connect(_on_controls_pressed)
	(%QuitButton as Button).pressed.connect(_on_quit_pressed)

	(%HostButton as Button).pressed.connect(_on_host_pressed)
	(%JoinButton as Button).pressed.connect(_on_join_pressed)
	(%LanBackButton as Button).pressed.connect(_on_back_pressed)
	(%ControlsBackButton as Button).pressed.connect(_on_back_pressed)


func _play_click() -> void:
	if click_sfx.stream != null:
		click_sfx.play()


func _on_play_local_pressed() -> void:
	_play_click()
	local_match_requested.emit()
	if ResourceLoader.exists(game_scene_path):
		get_tree().change_scene_to_file(game_scene_path)


func _on_lan_pressed() -> void:
	_play_click()
	main_buttons.visible = false
	controls_panel.visible = false
	lan_panel.visible = true
	status_label.text = "Prêt pour connexion LAN (ENet)"


func _on_controls_pressed() -> void:
	_play_click()
	main_buttons.visible = false
	lan_panel.visible = false
	controls_panel.visible = true


func _on_back_pressed() -> void:
	_play_click()
	lan_panel.visible = false
	controls_panel.visible = false
	main_buttons.visible = true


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
