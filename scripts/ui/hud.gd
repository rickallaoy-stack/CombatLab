class_name CombatHUD
extends Control

signal round_timer_expired()
signal round_intro_finished()

@export var round_duration_seconds: int = 99
@export var timer_running: bool = true

@onready var p1_name_label: Label = $TopMargin/TopRow/P1Panel/Bars/P1Name
@onready var p1_portrait: TextureRect = $TopMargin/TopRow/P1Panel/PortraitFrame/Portrait
@onready var p1_hp_bar: ProgressBar = %P1HpBar
@onready var p1_hp_trail: ProgressBar = %P1HpTrail
@onready var p1_mp_bar: ProgressBar = %P1MpBar
@onready var p1_guard_bar: ProgressBar = %P1GuardBar
@onready var p1_combo_label: Label = %P1ComboLabel

@onready var p2_name_label: Label = $TopMargin/TopRow/P2Panel/Bars/P2Name
@onready var p2_portrait: TextureRect = $TopMargin/TopRow/P2Panel/PortraitFrame/Portrait
@onready var p2_hp_bar: ProgressBar = %P2HpBar
@onready var p2_hp_trail: ProgressBar = %P2HpTrail
@onready var p2_mp_bar: ProgressBar = %P2MpBar
@onready var p2_guard_bar: ProgressBar = %P2GuardBar
@onready var p2_combo_label: Label = %P2ComboLabel

@onready var timer_label: Label = %TimerLabel
@onready var banner_label: Label = %BannerLabel

var _time_left: float = 99.0
var _p1_combo_count: int = 0
var _p2_combo_count: int = 0
var _p1_combo_timer: float = 0.0
var _p2_combo_timer: float = 0.0
var _p1_trail_tween: Tween
var _p2_trail_tween: Tween
var _banner_tween: Tween
var _p1_base_name: String = "P1"
var _p2_base_name: String = "P2"
var _dim_overlay: ColorRect
var _dim_tween: Tween
var _p1_awaken_bar: ProgressBar
var _p2_awaken_bar: ProgressBar
var _p1_player: Node
var _p2_player: Node
var _pulse_time: float = 0.0


func _ready() -> void:
	ControlsConfig.ensure_loaded()
	_time_left = float(round_duration_seconds)
	timer_label.text = str(round_duration_seconds)
	p1_combo_label.visible = false
	p2_combo_label.visible = false
	banner_label.visible = false
	_setup_awakening_dimmer()
	_setup_awakening_bars()
	_apply_roster_metadata()
	_auto_bind_arena_players.call_deferred()


func _setup_awakening_bars() -> void:
	var p1_bars: VBoxContainer = p1_guard_bar.get_parent() as VBoxContainer
	var p2_bars: VBoxContainer = p2_guard_bar.get_parent() as VBoxContainer
	if p1_bars != null:
		_p1_awaken_bar = _create_awakening_bar("P1AwakenBar", false)
		p1_bars.add_child(_p1_awaken_bar)
	if p2_bars != null:
		_p2_awaken_bar = _create_awakening_bar("P2AwakenBar", true)
		p2_bars.add_child(_p2_awaken_bar)


func _create_awakening_bar(bar_name: String, right_to_left: bool) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.name = bar_name
	bar.custom_minimum_size = Vector2(0, 9)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 0.0
	bar.visible = false
	if right_to_left:
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN

	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.08, 0.05, 0.90)
	bg.border_width_left = 1
	bg.border_width_top = 1
	bg.border_width_right = 1
	bg.border_width_bottom = 1
	bg.border_color = Color(0.95, 0.78, 0.28, 0.85)
	bg.corner_radius_top_left = 2
	bg.corner_radius_top_right = 2
	bg.corner_radius_bottom_right = 2
	bg.corner_radius_bottom_left = 2

	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.84, 0.22, 1.0)
	fill.corner_radius_top_left = 1
	fill.corner_radius_top_right = 1
	fill.corner_radius_bottom_right = 1
	fill.corner_radius_bottom_left = 1

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _setup_awakening_dimmer() -> void:
	_dim_overlay = ColorRect.new()
	_dim_overlay.name = "AwakeningDimmer"
	_dim_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_overlay.color = Color(0.02, 0.02, 0.06, 0.0)
	add_child(_dim_overlay)
	move_child(_dim_overlay, 0)


func _apply_roster_metadata() -> void:
	var p1_data: Dictionary = CharacterRoster.get_player_character(1)
	var p2_data: Dictionary = CharacterRoster.get_player_character(2)
	var p1_id: String = String(p1_data["id"])
	var p2_id: String = String(p2_data["id"])
	p1_name_label.text = "P1 — %s" % String(p1_data["name"])
	p2_name_label.text = "%s — P2" % String(p2_data["name"])
	_p1_base_name = p1_name_label.text
	_p2_base_name = p2_name_label.text
	var p1_tex: Texture2D = CharacterRoster.load_portrait_for(p1_id)
	if p1_tex != null:
		p1_portrait.texture = p1_tex
	var p2_tex: Texture2D = CharacterRoster.load_portrait_for(p2_id)
	if p2_tex != null:
		p2_portrait.texture = p2_tex
	p1_portrait.material = CharacterRoster.create_material_for(p1_id)
	p2_portrait.material = CharacterRoster.create_material_for(p2_id)


func _process(delta: float) -> void:
	if timer_running and _time_left > 0.0:
		_time_left = maxf(0.0, _time_left - delta)
		timer_label.text = "%02d" % int(ceilf(_time_left))
		if _time_left <= 0.0:
			timer_running = false
			round_timer_expired.emit()

	if _p1_combo_timer > 0.0:
		_p1_combo_timer -= delta
		if _p1_combo_timer <= 0.0:
			_p1_combo_count = 0
			p1_combo_label.visible = false

	if _p2_combo_timer > 0.0:
		_p2_combo_timer -= delta
		if _p2_combo_timer <= 0.0:
			_p2_combo_count = 0
			p2_combo_label.visible = false

	_pulse_time += delta
	_update_awakening_bar_glow(_p1_awaken_bar, _p1_player)
	_update_awakening_bar_glow(_p2_awaken_bar, _p2_player)


func _update_awakening_bar_glow(bar: ProgressBar, player: Node) -> void:
	if bar == null or not bar.visible or player == null or not is_instance_valid(player):
		return
	var awk: Variant = player.get("awakening")
	if awk == null or not (awk is AwakeningComponent):
		return
	var comp: AwakeningComponent = awk as AwakeningComponent
	var sc: Color = Color(1.0, 0.86, 0.32, 1.0)
	var cdata: Variant = player.get("character_data")
	if cdata is CharacterData:
		sc = (cdata as CharacterData).stand_color
	if comp.is_active:
		var glow: float = 1.0 + 0.25 * absf(sin(_pulse_time * 12.0))
		bar.modulate = Color(clampf(sc.r * glow + 0.18, 0.0, 1.5), clampf(sc.g * glow + 0.15, 0.0, 1.5), clampf(sc.b * glow + 0.18, 0.0, 1.5), 1.0)
	elif comp.is_ready_to_activate():
		var pulse: float = 0.85 + 0.32 * absf(sin(_pulse_time * 7.5))
		bar.modulate = Color(clampf(sc.r * pulse + 0.2, 0.0, 1.5), clampf(sc.g * pulse + 0.15, 0.0, 1.5), clampf(sc.b * pulse + 0.2, 0.0, 1.5), 1.0)
	else:
		bar.modulate = Color(0.65 + sc.r * 0.35, 0.65 + sc.g * 0.35, 0.65 + sc.b * 0.35, 0.92)


func bind_players(player_1: Node, player_2: Node) -> void:
	if player_1 != null:
		_p1_player = player_1
		_connect_player_signals(player_1, 1)
	if player_2 != null:
		_p2_player = player_2
		_connect_player_signals(player_2, 2)


func _auto_bind_arena_players() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	var p1: Node = root.find_child("Player1", true, false)
	var p2: Node = root.find_child("Player2", true, false)
	if p1 != null or p2 != null:
		bind_players(p1, p2)


func _connect_player_signals(player: Node, slot: int) -> void:
	if player.has_signal("health_changed"):
		var cb_hp: Callable = _on_p1_health_changed if slot == 1 else _on_p2_health_changed
		if not player.is_connected("health_changed", cb_hp):
			player.connect("health_changed", cb_hp)
	if player.has_signal("mana_changed"):
		var cb_mp: Callable = _on_p1_mana_changed if slot == 1 else _on_p2_mana_changed
		if not player.is_connected("mana_changed", cb_mp):
			player.connect("mana_changed", cb_mp)
	if player.has_signal("guard_changed"):
		var cb_guard: Callable = _on_p1_guard_changed if slot == 1 else _on_p2_guard_changed
		if not player.is_connected("guard_changed", cb_guard):
			player.connect("guard_changed", cb_guard)
	if player.has_signal("stand_changed"):
		var cb_stand: Callable = _on_p1_stand_changed if slot == 1 else _on_p2_stand_changed
		if not player.is_connected("stand_changed", cb_stand):
			player.connect("stand_changed", cb_stand)
	if player.has_signal("awakening_changed"):
		var cb_awk: Callable = _on_p1_awakening_changed if slot == 1 else _on_p2_awakening_changed
		if not player.is_connected("awakening_changed", cb_awk):
			player.connect("awakening_changed", cb_awk)
		var bar: ProgressBar = _p1_awaken_bar if slot == 1 else _p2_awaken_bar
		var awk_node: Variant = player.get("awakening")
		if bar != null and awk_node is AwakeningComponent:
			var comp: AwakeningComponent = awk_node as AwakeningComponent
			bar.visible = comp.is_supported()
			var cdata: Variant = player.get("character_data")
			if cdata is CharacterData:
				var sc: Color = (cdata as CharacterData).stand_color
				var fill_sb: StyleBoxFlat = bar.get_theme_stylebox("fill") as StyleBoxFlat
				var bg_sb: StyleBoxFlat = bar.get_theme_stylebox("background") as StyleBoxFlat
				if fill_sb != null:
					fill_sb.bg_color = sc
				if bg_sb != null:
					bg_sb.border_color = Color(sc.r, sc.g, sc.b, 0.85)
			_update_awakening_bar(bar, comp.gauge, comp.gauge_max)
	if player.has_signal("awakening_flash_requested"):
		if not player.is_connected("awakening_flash_requested", play_awakening_dim):
			player.connect("awakening_flash_requested", play_awakening_dim)
	if player.has_signal("player_damaged"):
		# Si P1 prend un coup, c'est le combo de P2 qui augmente (et inversement)
		var cb_dmg: Callable = _on_p1_damaged if slot == 1 else _on_p2_damaged
		if not player.is_connected("player_damaged", cb_dmg):
			player.connect("player_damaged", cb_dmg)
	if player.has_signal("player_knocked_out"):
		if not player.is_connected("player_knocked_out", _on_player_knocked_out):
			player.connect("player_knocked_out", _on_player_knocked_out)


func show_banner(text: String, duration: float = 1.4, tint: Color = Color.WHITE) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	banner_label.text = text
	banner_label.visible = true
	banner_label.pivot_offset = banner_label.size * 0.5
	banner_label.scale = Vector2(1.45, 1.45)
	banner_label.modulate = Color(tint.r, tint.g, tint.b, 1.0)
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.22)
	_banner_tween.tween_callback(func() -> void: banner_label.visible = false)


func play_round_intro(round_number: int = 1) -> void:
	timer_running = false
	if _banner_tween != null:
		_banner_tween.kill()
	banner_label.visible = true
	banner_label.pivot_offset = banner_label.size * 0.5
	banner_label.text = "ROUND %d" % round_number
	banner_label.scale = Vector2(1.4, 1.4)
	banner_label.modulate = Color(1.0, 0.92, 0.55, 1.0)

	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(0.65)
	_banner_tween.tween_callback(func() -> void:
		banner_label.text = "FIGHT!"
		banner_label.pivot_offset = banner_label.size * 0.5
		banner_label.scale = Vector2(1.65, 1.65)
		banner_label.modulate = Color(1.0, 0.42, 0.22, 1.0)
		timer_running = true
		round_intro_finished.emit()
	)
	_banner_tween.tween_property(banner_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(0.55)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.22)
	_banner_tween.tween_callback(func() -> void: banner_label.visible = false)


func _on_p1_health_changed(current: int, maximum: int) -> void:
	_update_hp_bars(p1_hp_bar, p1_hp_trail, current, maximum, true)


func _on_p2_health_changed(current: int, maximum: int) -> void:
	_update_hp_bars(p2_hp_bar, p2_hp_trail, current, maximum, false)


func _update_hp_bars(bar: ProgressBar, trail: ProgressBar, current: int, maximum: int, is_p1: bool) -> void:
	var safe_max: float = maxf(1.0, float(maximum))
	var clamped: float = clampf(float(current), 0.0, safe_max)
	bar.max_value = safe_max
	trail.max_value = safe_max
	bar.value = clamped
	if is_p1:
		if _p1_trail_tween != null:
			_p1_trail_tween.kill()
		_p1_trail_tween = create_tween()
		_p1_trail_tween.tween_interval(0.18)
		_p1_trail_tween.tween_property(trail, "value", clamped, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		if _p2_trail_tween != null:
			_p2_trail_tween.kill()
		_p2_trail_tween = create_tween()
		_p2_trail_tween.tween_interval(0.18)
		_p2_trail_tween.tween_property(trail, "value", clamped, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_p1_mana_changed(current: int, maximum: int) -> void:
	p1_mp_bar.max_value = maxf(1.0, float(maximum))
	p1_mp_bar.value = clampf(float(current), 0.0, p1_mp_bar.max_value)


func _on_p2_mana_changed(current: int, maximum: int) -> void:
	p2_mp_bar.max_value = maxf(1.0, float(maximum))
	p2_mp_bar.value = clampf(float(current), 0.0, p2_mp_bar.max_value)


func _on_p1_guard_changed(current: float, maximum: float) -> void:
	_update_guard_bar(p1_guard_bar, current, maximum)


func _on_p2_guard_changed(current: float, maximum: float) -> void:
	_update_guard_bar(p2_guard_bar, current, maximum)


func _on_p1_awakening_changed(current: float, maximum: float) -> void:
	_update_awakening_bar(_p1_awaken_bar, current, maximum)


func _on_p2_awakening_changed(current: float, maximum: float) -> void:
	_update_awakening_bar(_p2_awaken_bar, current, maximum)


func _update_awakening_bar(bar: ProgressBar, current: float, maximum: float) -> void:
	if bar == null:
		return
	var safe_max: float = maxf(1.0, maximum)
	bar.max_value = safe_max
	bar.value = clampf(current, 0.0, safe_max)


func play_awakening_dim(dim_alpha: float = 0.48, duration: float = 0.42) -> void:
	if _dim_overlay == null:
		return
	if _dim_tween != null:
		_dim_tween.kill()
	_dim_overlay.color = Color(0.02, 0.02, 0.06, clampf(dim_alpha, 0.0, 0.85))
	_dim_tween = create_tween()
	_dim_tween.set_ignore_time_scale(true)
	_dim_tween.tween_interval(maxf(0.05, duration * 0.45))
	_dim_tween.tween_property(_dim_overlay, "color:a", 0.0, maxf(0.12, duration * 0.55)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _get_stand_ui_color(player: Node) -> Color:
	if player != null and is_instance_valid(player):
		var cdata: Variant = player.get("character_data")
		if cdata is CharacterData:
			return (cdata as CharacterData).stand_color
	return Color(1.0, 0.9, 0.42, 1.0)


func _on_p1_stand_changed(active: bool, stand_name: String) -> void:
	if active:
		var col: Color = _get_stand_ui_color(_p1_player)
		p1_name_label.text = "%s  ★ %s" % [_p1_base_name, stand_name]
		p1_name_label.modulate = col
		show_banner(stand_name + "!", 0.95, col)
	else:
		p1_name_label.text = _p1_base_name
		p1_name_label.modulate = Color.WHITE


func _on_p2_stand_changed(active: bool, stand_name: String) -> void:
	if active:
		var col: Color = _get_stand_ui_color(_p2_player)
		p2_name_label.text = "%s ★  %s" % [stand_name, _p2_base_name]
		p2_name_label.modulate = col
		show_banner(stand_name + "!", 0.95, col)
	else:
		p2_name_label.text = _p2_base_name
		p2_name_label.modulate = Color.WHITE


func _update_guard_bar(bar: ProgressBar, current: float, maximum: float) -> void:
	if bar == null:
		return
	var safe_max: float = maxf(1.0, maximum)
	bar.max_value = safe_max
	bar.value = clampf(current, 0.0, safe_max)
	var ratio: float = bar.value / safe_max
	if ratio <= 0.01:
		bar.modulate = Color(1.0, 0.3, 0.8, 1.0)
	elif ratio <= 0.35:
		bar.modulate = Color(1.0, 0.68, 0.28, 1.0)
	else:
		bar.modulate = Color.WHITE


func _on_p1_damaged(_amount: int) -> void:
	_p2_combo_count += 1
	_p2_combo_timer = 1.6
	if _p2_combo_count >= 2:
		p2_combo_label.text = "%d HITS!" % _p2_combo_count
		p2_combo_label.visible = true


func _on_p2_damaged(_amount: int) -> void:
	_p1_combo_count += 1
	_p1_combo_timer = 1.6
	if _p1_combo_count >= 2:
		p1_combo_label.text = "%d HITS!" % _p1_combo_count
		p1_combo_label.visible = true


func _on_player_knocked_out(_player_id: int) -> void:
	timer_running = false
	show_banner("K.O.!", 1.9, Color(1.0, 0.34, 0.26, 1.0))
