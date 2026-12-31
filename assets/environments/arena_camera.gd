extends Camera2D

@export var arena_size: Vector2 = Vector2(1280.0, 720.0)
@export var min_zoom: float = 1.05
@export var max_zoom: float = 1.28
@export var follow_speed: float = 6.0
@export var zoom_speed: float = 4.0

const HITSTOP_TIME_SCALE: float = 0.04
const KO_FREEZE_DURATION: float = 0.12
const KO_SLOWMO_DURATION: float = 1.05
const KO_SLOWMO_SCALE: float = 0.22
const KO_RECOVER_DURATION: float = 0.35

var _p1: Node2D
var _p2: Node2D
var _shake_intensity: float = 0.0
var _shake_decay: float = 34.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _last_usec: int = 0
var _hitstop_remaining: float = 0.0
var _ko_phase: int = 0 # 0=inactif, 1=gel KO, 2=ralenti KO, 3=retour fluide
var _ko_timer: float = 0.0
var _ko_zoom_bonus: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_last_usec = Time.get_ticks_usec()
	Engine.time_scale = 1.0
	limit_left = 0
	limit_top = 0
	limit_right = int(arena_size.x)
	limit_bottom = int(arena_size.y)
	_bind_players.call_deferred()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _bind_players() -> void:
	var p1_node: Node = get_parent().get_node_or_null("Actors/Player1")
	var p2_node: Node = get_parent().get_node_or_null("Actors/Player2")
	if p1_node is Node2D:
		_p1 = p1_node as Node2D
		_connect_shake_signals(_p1)
	if p2_node is Node2D:
		_p2 = p2_node as Node2D
		_connect_shake_signals(_p2)


func _connect_shake_signals(player: Node) -> void:
	if player.has_signal("player_damaged") and not player.is_connected("player_damaged", _on_player_damaged):
		player.connect("player_damaged", _on_player_damaged)
	if player.has_signal("player_knocked_out") and not player.is_connected("player_knocked_out", _on_player_ko):
		player.connect("player_knocked_out", _on_player_ko)


func shake(intensity: float = 5.0) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)


func trigger_hitstop(duration: float, shake_strength: float = 0.0) -> void:
	if shake_strength > 0.0:
		shake(shake_strength)
	if _ko_phase != 0 or duration <= 0.0:
		return
	_hitstop_remaining = maxf(_hitstop_remaining, clampf(duration, 0.015, 0.14))
	Engine.time_scale = HITSTOP_TIME_SCALE


func trigger_ko_slowmo() -> void:
	_hitstop_remaining = 0.0
	_ko_phase = 1
	_ko_timer = KO_FREEZE_DURATION
	_ko_zoom_bonus = 0.08
	Engine.time_scale = HITSTOP_TIME_SCALE
	shake(11.0)


func _on_player_damaged(amount: int) -> void:
	# Légère secousse proportionnelle aux dégâts (fallback si trigger_hitstop n'a pas déjà secoué)
	shake(clampf(float(amount) * 0.32, 2.5, 7.5))


func _on_player_ko(_player_id: int) -> void:
	trigger_ko_slowmo()


func _update_time_effects(real_dt: float) -> void:
	if _ko_phase == 1:
		_ko_timer -= real_dt
		if _ko_timer <= 0.0:
			_ko_phase = 2
			_ko_timer = KO_SLOWMO_DURATION
			Engine.time_scale = KO_SLOWMO_SCALE
		return

	if _ko_phase == 2:
		_ko_timer -= real_dt
		if _ko_timer <= 0.0:
			_ko_phase = 3
			_ko_timer = KO_RECOVER_DURATION
		return

	if _ko_phase == 3:
		_ko_timer -= real_dt
		var ratio: float = 1.0 - clampf(_ko_timer / KO_RECOVER_DURATION, 0.0, 1.0)
		Engine.time_scale = lerpf(KO_SLOWMO_SCALE, 1.0, ratio)
		_ko_zoom_bonus = lerpf(0.08, 0.0, ratio)
		if _ko_timer <= 0.0:
			_ko_phase = 0
			_ko_zoom_bonus = 0.0
			Engine.time_scale = 1.0
		return

	if _hitstop_remaining > 0.0:
		_hitstop_remaining -= real_dt
		if _hitstop_remaining <= 0.0:
			_hitstop_remaining = 0.0
			Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_usec) / 1000000.0, 0.0, 0.1)
	_last_usec = now_usec

	_update_time_effects(real_dt)

	var target_pos: Vector2 = arena_size * 0.5
	var target_zoom: float = min_zoom

	if is_instance_valid(_p1) and is_instance_valid(_p2):
		target_pos = (_p1.global_position + _p2.global_position) * 0.5
		target_pos.y = clampf(target_pos.y - 60.0, 320.0, 420.0)
		var dist_x: float = absf(_p1.global_position.x - _p2.global_position.x)
		var t: float = clampf((dist_x - 220.0) / 680.0, 0.0, 1.0)
		target_zoom = lerpf(max_zoom, min_zoom, t) + _ko_zoom_bonus

	var follow_dt: float = real_dt if _ko_phase != 0 else delta
	var new_zoom: float = lerpf(zoom.x, target_zoom, clampf(zoom_speed * follow_dt, 0.0, 1.0))
	zoom = Vector2(new_zoom, new_zoom)

	# Empêche la caméra de dépasser les bords de l'arène quel que soit le zoom
	var half_view: Vector2 = (arena_size * 0.5) / new_zoom
	target_pos.x = clampf(target_pos.x, half_view.x, arena_size.x - half_view.x)
	target_pos.y = clampf(target_pos.y, half_view.y, arena_size.y - half_view.y)
	position = position.lerp(target_pos, clampf(follow_speed * follow_dt, 0.0, 1.0))

	if _shake_intensity > 0.1:
		offset = Vector2(
			_rng.randf_range(-_shake_intensity, _shake_intensity),
			_rng.randf_range(-_shake_intensity, _shake_intensity)
		)
		_shake_intensity = maxf(0.0, _shake_intensity - _shake_decay * real_dt)
	else:
		offset = Vector2.ZERO
