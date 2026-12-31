extends Camera2D

@export var arena_size: Vector2 = Vector2(1280.0, 720.0)
@export var min_zoom: float = 1.05
@export var max_zoom: float = 1.28
@export var follow_speed: float = 6.0
@export var zoom_speed: float = 4.0

var _p1: Node2D
var _p2: Node2D
var _shake_intensity: float = 0.0
var _shake_decay: float = 28.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	limit_left = 0
	limit_top = 0
	limit_right = int(arena_size.x)
	limit_bottom = int(arena_size.y)
	_bind_players.call_deferred()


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


func shake(intensity: float = 6.0) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)


func _on_player_damaged(amount: int) -> void:
	shake(clampf(float(amount) * 0.35, 3.0, 9.0))


func _on_player_ko(_player_id: int) -> void:
	shake(14.0)


func _process(delta: float) -> void:
	var target_pos: Vector2 = arena_size * 0.5
	var target_zoom: float = min_zoom

	if is_instance_valid(_p1) and is_instance_valid(_p2):
		target_pos = (_p1.global_position + _p2.global_position) * 0.5
		target_pos.y = clampf(target_pos.y - 60.0, 320.0, 420.0)
		var dist_x: float = absf(_p1.global_position.x - _p2.global_position.x)
		var t: float = clampf((dist_x - 220.0) / 680.0, 0.0, 1.0)
		target_zoom = lerpf(max_zoom, min_zoom, t)

	var new_zoom: float = lerpf(zoom.x, target_zoom, clampf(zoom_speed * delta, 0.0, 1.0))
	zoom = Vector2(new_zoom, new_zoom)

	# Empêche la caméra de dépasser les bords de l'arène quel que soit le zoom
	var half_view: Vector2 = (arena_size * 0.5) / new_zoom
	target_pos.x = clampf(target_pos.x, half_view.x, arena_size.x - half_view.x)
	target_pos.y = clampf(target_pos.y, half_view.y, arena_size.y - half_view.y)
	position = position.lerp(target_pos, clampf(follow_speed * delta, 0.0, 1.0))

	if _shake_intensity > 0.1:
		offset = Vector2(
			_rng.randf_range(-_shake_intensity, _shake_intensity),
			_rng.randf_range(-_shake_intensity, _shake_intensity)
		)
		_shake_intensity = maxf(0.0, _shake_intensity - _shake_decay * delta)
	else:
		offset = Vector2.ZERO
