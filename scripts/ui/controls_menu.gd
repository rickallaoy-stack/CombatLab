class_name ControlsMenu
extends Control

signal closed()

@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"
var embedded_mode: bool = false

const LISTEN_DEBOUNCE_MS: int = 160
const AXIS_THRESHOLD: float = 0.65

@onready var p1_tab_btn: Button = %P1TabBtn
@onready var p2_tab_btn: Button = %P2TabBtn
@onready var device_btn: Button = %DeviceBtn
@onready var joy_status_label: Label = %JoyStatusLabel
@onready var prompt_label: Label = %PromptLabel
@onready var bindings_list: VBoxContainer = %BindingsList
@onready var click_sfx: AudioStreamPlayer = %ClickSfx
@onready var transition: SceneTransition = %SceneTransition

var _current_player: int = 1
var _listening: bool = false
var _listen_mode: String = "" # "key" ou "joy"
var _listen_base_id: String = ""
var _listen_button: Button
var _listen_started_ms: int = 0
var _key_buttons: Dictionary = {}
var _joy_buttons: Dictionary = {}


func _ready() -> void:
	ControlsConfig.ensure_loaded()
	p1_tab_btn.pressed.connect(_select_player.bind(1))
	p2_tab_btn.pressed.connect(_select_player.bind(2))
	device_btn.pressed.connect(_on_cycle_device_pressed)
	(%ResetPlayerBtn as Button).pressed.connect(_on_reset_player_pressed)
	(%BackBtn as Button).pressed.connect(_on_back_pressed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	_build_rows()
	_select_player(1)
	_refresh_joy_status()
	if embedded_mode:
		var bg: Node = get_node_or_null("Backdrop")
		if bg is CanvasItem:
			(bg as CanvasItem).visible = false


func is_listening() -> bool:
	return _listening


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_refresh_joy_status()
	_refresh_device_button()


func _refresh_joy_status() -> void:
	var pads: PackedInt32Array = Input.get_connected_joypads()
	if pads.is_empty():
		joy_status_label.text = "🎮 Aucune manette détectée (branche une manette Xbox / PlayStation pour la configurer)"
		joy_status_label.modulate = Color(1.0, 0.78, 0.45, 1.0)
	else:
		var parts: PackedStringArray = PackedStringArray()
		for dev: int in pads:
			parts.append("Manette %d : %s" % [dev + 1, Input.get_joy_name(dev)])
		joy_status_label.text = "🎮 Manettes branchées — " + "  |  ".join(parts)
		joy_status_label.modulate = Color(0.55, 0.96, 0.65, 1.0)


func _refresh_device_button() -> void:
	var dev_id: int = ControlsConfig.get_player_device(_current_player)
	device_btn.text = "🎮 MANETTE P%d : %s  ▸" % [_current_player, ControlsConfig.format_device_name(dev_id)]


func _on_cycle_device_pressed() -> void:
	_cancel_listening()
	_play_click()
	var current: int = ControlsConfig.get_player_device(_current_player)
	var next_dev: int = 0
	match current:
		0:
			next_dev = 1
		1:
			next_dev = ControlsConfig.DEVICE_ALL
		_:
			next_dev = 0
	ControlsConfig.set_player_device(_current_player, next_dev)
	_refresh_device_button()
	prompt_label.text = "Manette de Joueur %d réglée sur : %s" % [_current_player, ControlsConfig.format_device_name(next_dev)]


func _build_rows() -> void:
	for child: Node in bindings_list.get_children():
		child.queue_free()
	_key_buttons.clear()
	_joy_buttons.clear()

	for item: Dictionary in ControlsConfig.ACTIONS:
		var base_id: String = String(item["id"])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)

		var lbl: Label = Label.new()
		lbl.text = String(item["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 16)
		row.add_child(lbl)

		var key_btn: Button = Button.new()
		key_btn.custom_minimum_size = Vector2(230, 34)
		key_btn.add_theme_font_size_override("font_size", 14)
		key_btn.pressed.connect(_start_listening.bind(base_id, "key", key_btn))
		row.add_child(key_btn)
		_key_buttons[base_id] = key_btn

		var joy_btn: Button = Button.new()
		joy_btn.custom_minimum_size = Vector2(250, 34)
		joy_btn.add_theme_font_size_override("font_size", 14)
		joy_btn.pressed.connect(_start_listening.bind(base_id, "joy", joy_btn))
		row.add_child(joy_btn)
		_joy_buttons[base_id] = joy_btn

		bindings_list.add_child(row)


func _select_player(player_id: int) -> void:
	_cancel_listening()
	_play_click()
	_current_player = player_id
	p1_tab_btn.modulate = Color(1.0, 0.92, 0.55, 1.0) if player_id == 1 else Color(0.7, 0.7, 0.78, 1.0)
	p2_tab_btn.modulate = Color(0.55, 0.9, 1.0, 1.0) if player_id == 2 else Color(0.7, 0.7, 0.78, 1.0)
	_refresh_device_button()
	_refresh_labels()


func _refresh_labels(custom_status: String = "") -> void:
	for item: Dictionary in ControlsConfig.ACTIONS:
		var base_id: String = String(item["id"])
		var act: StringName = ControlsConfig.get_action_name(base_id, _current_player)
		var kb: Button = _key_buttons[base_id] as Button
		var jb: Button = _joy_buttons[base_id] as Button
		kb.text = ControlsConfig.format_key_event(ControlsConfig.get_key_event(act))
		kb.modulate = Color.WHITE
		jb.text = ControlsConfig.format_joy_events(act)
		jb.modulate = Color.WHITE
	if custom_status.is_empty():
		prompt_label.text = "Clique sur une touche Clavier ou Manette de Joueur %d pour la modifier" % _current_player
	else:
		prompt_label.text = custom_status


func _start_listening(base_id: String, mode: String, btn: Button) -> void:
	if _listening and _listen_base_id == base_id and _listen_mode == mode:
		_cancel_listening()
		return
	_cancel_listening()
	_play_click()
	_listening = true
	_listen_mode = mode
	_listen_base_id = base_id
	_listen_button = btn
	_listen_started_ms = Time.get_ticks_msec()
	btn.text = "▶ APPUYER..."
	btn.modulate = Color(1.0, 0.85, 0.32, 1.0)
	var action_label: String = ControlsConfig.get_action_label(base_id)
	if mode == "key":
		prompt_label.text = "⌨ [%s] Appuie sur une touche CLAVIER (Échap pour annuler)..." % action_label
	else:
		prompt_label.text = "🎮 [%s] Appuie sur un bouton / stick / gâchette MANETTE (Échap pour annuler)..." % action_label


func _cancel_listening() -> void:
	if not _listening:
		return
	_listening = false
	_listen_mode = ""
	_listen_base_id = ""
	_listen_button = null
	_refresh_labels()


func _input(event: InputEvent) -> void:
	if not _listening:
		return
	if Time.get_ticks_msec() - _listen_started_ms < LISTEN_DEBOUNCE_MS:
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE:
			_cancel_listening()
			return
		if _listen_mode == "key":
			var status: String = ControlsConfig.rebind_key(_listen_base_id, _current_player, ke)
			_play_click()
			_listening = false
			_listen_button = null
			_refresh_labels(status)
		return

	if _listen_mode == "joy":
		if event is InputEventJoypadButton:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			if jb.pressed:
				get_viewport().set_input_as_handled()
				var status: String = ControlsConfig.rebind_joy(_listen_base_id, _current_player, jb)
				_play_click()
				_listening = false
				_listen_button = null
				_refresh_labels(status)
		elif event is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
			var is_trigger: bool = (jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT)
			var triggered: bool = jm.axis_value >= AXIS_THRESHOLD if is_trigger else absf(jm.axis_value) >= AXIS_THRESHOLD
			if triggered:
				get_viewport().set_input_as_handled()
				var status: String = ControlsConfig.rebind_joy(_listen_base_id, _current_player, jm)
				_play_click()
				_listening = false
				_listen_button = null
				_refresh_labels(status)


func _on_reset_player_pressed() -> void:
	_cancel_listening()
	_play_click()
	ControlsConfig.reset_to_defaults(_current_player)
	_refresh_device_button()
	_refresh_labels("↺ Commandes de Joueur %d réinitialisées par défaut !" % _current_player)


func _on_back_pressed() -> void:
	_cancel_listening()
	_play_click()
	if embedded_mode:
		closed.emit()
		return
	if ResourceLoader.exists(main_menu_scene_path):
		if transition != null:
			transition.fade_to_scene(main_menu_scene_path)
		else:
			get_tree().change_scene_to_file(main_menu_scene_path)


func _play_click() -> void:
	if click_sfx != null and click_sfx.stream != null:
		click_sfx.play()
