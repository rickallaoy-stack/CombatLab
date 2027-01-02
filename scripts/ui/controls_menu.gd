class_name ControlsMenu
extends Control

signal closed()

@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/ui/main_menu.tscn"
var embedded_mode: bool = false

const LISTEN_DEBOUNCE_MS: int = 160
const AXIS_THRESHOLD: float = 0.65
const MAIN_CHARACTERS: Array[String] = ["ryuji", "hikari", "issa", "jay"]

@onready var moves_tab_btn: Button = %MovesTabBtn
@onready var rebind_tab_btn: Button = %RebindTabBtn
@onready var moves_view: VBoxContainer = %MovesView
@onready var rebind_view: VBoxContainer = %RebindView

@onready var support_kb1_btn: Button = %SupportKb1Btn
@onready var support_kb2_btn: Button = %SupportKb2Btn
@onready var support_joy_btn: Button = %SupportJoyBtn
@onready var char_row: HBoxContainer = %CharRow
@onready var moves_list: VBoxContainer = %MovesList

@onready var p1_tab_btn: Button = %P1TabBtn
@onready var p2_tab_btn: Button = %P2TabBtn
@onready var device_btn: Button = %DeviceBtn
@onready var joy_status_label: Label = %JoyStatusLabel
@onready var prompt_label: Label = %PromptLabel
@onready var bindings_list: VBoxContainer = %BindingsList
@onready var reset_btn: Button = %ResetPlayerBtn
@onready var click_sfx: AudioStreamPlayer = %ClickSfx
@onready var transition: SceneTransition = %SceneTransition

var _active_tab: String = "moves" # "moves" ou "rebind"
var _support_mode: String = "kb1" # "kb1", "kb2" ou "joy"
var _selected_char_id: String = "hikari"
var _char_buttons: Dictionary = {}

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
	CharacterRoster.ensure_loaded()

	moves_tab_btn.pressed.connect(_switch_tab.bind("moves"))
	rebind_tab_btn.pressed.connect(_switch_tab.bind("rebind"))

	support_kb1_btn.pressed.connect(_select_support.bind("kb1"))
	support_kb2_btn.pressed.connect(_select_support.bind("kb2"))
	support_joy_btn.pressed.connect(_select_support.bind("joy"))

	p1_tab_btn.pressed.connect(_select_player.bind(1))
	p2_tab_btn.pressed.connect(_select_player.bind(2))
	device_btn.pressed.connect(_on_cycle_device_pressed)
	reset_btn.pressed.connect(_on_reset_player_pressed)
	(%BackBtn as Button).pressed.connect(_on_back_pressed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	if embedded_mode and MAIN_CHARACTERS.has(CharacterRoster.p1_character_id):
		_selected_char_id = CharacterRoster.p1_character_id

	_build_char_buttons()
	_build_rebind_rows()
	_select_player(1)
	_refresh_joy_status()
	_switch_tab("moves")

	if embedded_mode:
		var bg: Node = get_node_or_null("Backdrop")
		if bg is CanvasItem:
			(bg as CanvasItem).visible = false


func is_listening() -> bool:
	return _listening


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _switch_tab(tab_id: String) -> void:
	_cancel_listening()
	_play_click()
	_active_tab = tab_id
	var is_moves: bool = (tab_id == "moves")
	moves_view.visible = is_moves
	rebind_view.visible = not is_moves
	reset_btn.visible = not is_moves
	moves_tab_btn.modulate = Color(1.0, 0.92, 0.52, 1.0) if is_moves else Color(0.72, 0.72, 0.8, 1.0)
	rebind_tab_btn.modulate = Color(0.58, 0.92, 1.0, 1.0) if not is_moves else Color(0.72, 0.72, 0.8, 1.0)
	if is_moves:
		_refresh_moves_view()


func _select_support(mode: String) -> void:
	_play_click()
	_support_mode = mode
	_refresh_moves_view()


func _build_char_buttons() -> void:
	for child: Node in char_row.get_children():
		child.queue_free()
	_char_buttons.clear()

	for char_id: String in MAIN_CHARACTERS:
		var res: CharacterData = CharacterRoster.get_character_resource(char_id)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(145, 34)
		btn.add_theme_font_size_override("font_size", 15)
		btn.text = res.display_name if res != null else char_id.to_upper()
		btn.pressed.connect(_select_character.bind(char_id))
		char_row.add_child(btn)
		_char_buttons[char_id] = btn


func _select_character(char_id: String) -> void:
	_play_click()
	_selected_char_id = char_id
	_refresh_moves_view()


func _refresh_moves_view() -> void:
	support_kb1_btn.modulate = Color(1.0, 0.9, 0.48, 1.0) if _support_mode == "kb1" else Color(0.7, 0.7, 0.78, 1.0)
	support_kb2_btn.modulate = Color(0.55, 0.9, 1.0, 1.0) if _support_mode == "kb2" else Color(0.7, 0.7, 0.78, 1.0)
	support_joy_btn.modulate = Color(0.58, 0.96, 0.68, 1.0) if _support_mode == "joy" else Color(0.7, 0.7, 0.78, 1.0)

	for cid_var: Variant in _char_buttons.keys():
		var cid: String = String(cid_var)
		var cbtn: Button = _char_buttons[cid] as Button
		var selected: bool = (cid == _selected_char_id)
		cbtn.modulate = Color(1.0, 0.88, 0.42, 1.0) if selected else Color(0.68, 0.68, 0.76, 1.0)

	for child: Node in moves_list.get_children():
		child.queue_free()

	var m: String = _support_mode
	var k_up: String = ControlsConfig.get_binding_token("move_up", m)
	var k_down: String = ControlsConfig.get_binding_token("move_down", m)
	var k_left: String = ControlsConfig.get_binding_token("move_left", m)
	var k_right: String = ControlsConfig.get_binding_token("move_right", m)
	var k_run: String = ControlsConfig.get_binding_token("run", m)
	var k_jump: String = ControlsConfig.get_binding_token("jump", m)
	var k_atk: String = ControlsConfig.get_binding_token("attack", m)
	var k_chg: String = ControlsConfig.get_binding_token("charge", m)
	var k_awk: String = ControlsConfig.get_binding_token("awaken", m)

	var dir_txt: String = "Stick Gauche ou Croix" if m == "joy" else "%s / %s / %s / %s" % [k_up, k_left, k_down, k_right]
	var lr_txt: String = "Gauche ou Droite" if m == "joy" else "%s ou %s" % [k_left, k_right]

	# Section 1 : Coups et actions de base (communs à tous)
	_add_section_header("COUPS & ACTIONS DE BASE")
	_add_move_row("Déplacement 2.5D", dir_txt, "Déplacement sur les 4 axes de l'arène")
	_add_move_row("Course", "%s + Direction" % k_run, "Sprint rapide (désactive la garde auto)")
	_add_move_row("Dash avant", "%s ×2 (double pression)" % k_run, "Impulsion rapide vers l'avant (annulable par une attaque)")
	_add_move_row("Saut / Saut Boosté", "%s  (×2 en l'air : 10 MP)" % k_jump, "Saut vertical puis ruée aérienne")
	_add_move_row("Garde Semi-Auto", "Face à l'attaque (sans courir)", "Bloque auto ; brise-garde si jauge vide")
	_add_move_row("Combo de base (×3)", "%s → %s → %s" % [k_atk, k_atk, k_atk], "Enchaînement 3 coups (3e coup = au sol)")
	_add_move_row("Grab & Projection", "%s + %s (au sol)" % [k_down, k_atk], "Saisit l'adversaire ; %s pour choisir le sens" % lr_txt)
	_add_move_row("Lancer un objet", "%s (objet porté)" % k_atk, "Lance le Crâne-boulet ramassé dans les caisses")
	_add_move_row("Charge d'énergie (MP)", "%s (maintenu au sol)" % k_chg, "Recharge rapidement la barre de Mana")

	# Section 2 : Coups uniques du personnage sélectionné
	var char_res: CharacterData = CharacterRoster.get_character_resource(_selected_char_id)
	var char_title: String = char_res.display_name if char_res != null else _selected_char_id.to_upper()
	var char_style: String = char_res.fighting_style if char_res != null else ""
	_add_section_header("TECHNIQUES UNIQUES — %s (%s)" % [char_title, char_style])

	if char_res != null:
		for i: int in range(char_res.combo_attacks.size()):
			var atk: AttackData = char_res.combo_attacks[i]
			if atk != null:
				var kd_tag: String = " • Mise au sol" if atk.causes_knockdown else ""
				_add_move_row(
					"Combo %d — %s" % [i + 1, atk.display_name],
					"%s (coup %d)" % [k_atk, i + 1],
					"%d dmg%s" % [atk.damage, kd_tag]
				)

	match _selected_char_id:
		"ryuji":
			_add_move_row("Hadou Ki (25 MP)", "%s + %s" % [k_chg, k_atk], "Projectile d'énergie bleu à distance (12 dmg)")
		"hikari":
			_add_move_row("Dash-Kick Solaire (25 MP)", "%s + %s" % [k_chg, k_atk], "Ruée coup de pied volant doré • 14 dmg + au sol (actif aussi en Éveil)")
			_add_move_row("Éveil — HALO DE LUMIÈRE", "%s (maintenir 0,6 s)" % k_awk, "Jauge pleine (ou 50 % sous 35 % PV, 1×/round) • Stand + écho pendant 8 s")
			_add_move_row("Épées Orbitales (Éveil, 20 MP)", "%s + %s + %s" % [k_chg, k_up, k_atk], "Invoque 4 épées en orbite autour d'Hikari (bouclier 7 dmg + stock téléguidé)")
			_add_move_row("Épée Téléguidée (Éveil, 12/18 MP)", "%s + %s + %s" % [k_chg, lr_txt, k_atk], "Lance une épée lente qui traque l'adversaire • 15 dmg + forte pression garde")
			_add_move_row("Coup Final — Pluie d'Épées (Éveil)", "%s + %s" % [k_awk, k_atk], "Consomme le temps restant • Cercle magique + pluie d'épées multi-hits (26 dmg)")
		"issa":
			_add_move_row("Posture Contre Physique (25 MP)", "%s + %s (Neutre)" % [k_chg, k_atk], "Si frappé au CàC : frappe au sol + Colonne de Feu accroupie (13 dmg + au sol)")
			_add_move_row("Posture Contre-Blast ×2 (25 MP)", "%s + %s + %s" % [k_chg, lr_txt, k_atk], "Si touché par un blast : le renvoie avec dégâts ×2 et vitesse ×2")
			_add_move_row("Spécial Bas / Haut", "%s + %s/%s + %s" % [k_chg, k_down, k_up, k_atk], "Emplacements libres (prioritaires sur le Grab)")
		"jay":
			_add_move_row("Orbe de Répulsion (25 MP)", "%s + %s" % [k_chg, k_atk], "Sphère magenta autour de Jay • 14 dmg + fort recul + au sol (actif aussi en Éveil)")
			_add_move_row("Éveil — SINGULARITÉ", "%s (maintenir 0,6 s)" % k_awk, "Jauge pleine (ou 50 % sous 35 % PV, 1×/round) • Stand cramoisi + écho pendant 8 s")
			_add_move_row("Attraction Gravitationnelle (Éveil, 16 MP)", "%s + %s + %s" % [k_chg, lr_txt, k_atk], "Vortex qui aspire l'adversaire devant Jay • 10 dmg + ouvre un combo/Grab")
			_add_move_row("Écrasement Gravitationnel (Éveil, 22 MP)", "%s + %s + %s" % [k_chg, k_up, k_atk], "Pilier de gravité qui plaque au sol (même en l'air) • 16 dmg + au sol")
			_add_move_row("Coup Final — SINGULARITÉ (Éveil)", "%s + %s" % [k_awk, k_atk], "Consomme le temps restant • Trou noir aspirant + méga-onde (26 dmg)")


func _add_section_header(title: String) -> void:
	var panel: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.16, 0.30, 0.9)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", sb)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38, 1.0))
	panel.add_child(lbl)
	moves_list.add_child(panel)


func _add_move_row(move_name: String, input_text: String, desc_text: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var name_lbl: Label = Label.new()
	name_lbl.text = move_name
	name_lbl.custom_minimum_size = Vector2(260, 0)
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
	row.add_child(name_lbl)

	var key_panel: PanelContainer = PanelContainer.new()
	key_panel.custom_minimum_size = Vector2(270, 0)
	var ksb: StyleBoxFlat = StyleBoxFlat.new()
	ksb.bg_color = Color(0.14, 0.13, 0.24, 0.95)
	ksb.border_width_left = 1
	ksb.border_width_top = 1
	ksb.border_width_right = 1
	ksb.border_width_bottom = 1
	ksb.border_color = Color(0.85, 0.72, 0.36, 0.65)
	ksb.corner_radius_top_left = 4
	ksb.corner_radius_top_right = 4
	ksb.corner_radius_bottom_left = 4
	ksb.corner_radius_bottom_right = 4
	ksb.content_margin_left = 8.0
	ksb.content_margin_right = 8.0
	ksb.content_margin_top = 3.0
	ksb.content_margin_bottom = 3.0
	key_panel.add_theme_stylebox_override("panel", ksb)

	var input_lbl: Label = Label.new()
	input_lbl.text = input_text
	input_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	input_lbl.add_theme_font_size_override("font_size", 14)
	input_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.54, 1.0))
	key_panel.add_child(input_lbl)
	row.add_child(key_panel)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = desc_text
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.82, 0.85, 0.94, 1.0))
	row.add_child(desc_lbl)

	moves_list.add_child(row)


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


func _build_rebind_rows() -> void:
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
		key_btn.custom_minimum_size = Vector2(230, 32)
		key_btn.add_theme_font_size_override("font_size", 14)
		key_btn.pressed.connect(_start_listening.bind(base_id, "key", key_btn))
		row.add_child(key_btn)
		_key_buttons[base_id] = key_btn

		var joy_btn: Button = Button.new()
		joy_btn.custom_minimum_size = Vector2(250, 32)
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
	_refresh_rebind_labels()


func _refresh_rebind_labels(custom_status: String = "") -> void:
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
	_refresh_rebind_labels()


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
			_refresh_rebind_labels(status)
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
				_refresh_rebind_labels(status)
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
				_refresh_rebind_labels(status)


func _on_reset_player_pressed() -> void:
	_cancel_listening()
	_play_click()
	ControlsConfig.reset_to_defaults(_current_player)
	_refresh_device_button()
	_refresh_rebind_labels("↺ Commandes de Joueur %d réinitialisées par défaut !" % _current_player)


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
