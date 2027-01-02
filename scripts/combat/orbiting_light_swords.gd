class_name OrbitingLightSwords
extends Node2D

# Couronne d'épées de lumière en orbite autour d'Hikari (Mode Éveil).
# Double rôle :
# 1. Bouclier offensif : tranche les ennemis trop proches (cooldown par cible).
# 2. Stock d'épées pour le tir téléguidé (HomingLightSword) qui se détache directement de l'orbite.

const SWORD_TEX: Texture2D = preload("res://assets/effects/light_sword/light_sword_0.png")
const HIT_SPARK_SCENE: PackedScene = preload("res://assets/effects/hit_spark.tscn")

var owner_player: PlayerController
var max_swords: int = 4
var orbit_radius_x: float = 58.0
var orbit_radius_y: float = 18.0
var orbit_height_offset: float = -54.0
var orbit_speed: float = 2.9
var sword_damage: int = 7
var sword_guard_damage: float = 16.0
var sword_hit_cooldown: float = 0.55
var hit_radius_x: float = 68.0
var hit_depth: float = 34.0

var _swords: Array[Sprite2D] = []
var _spawn_scales: Array[float] = []
var _orbit_angle: float = 0.0
var _target_cooldowns: Dictionary = {}
var _add_mat: CanvasItemMaterial


func _ready() -> void:
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func get_sword_count() -> int:
	return _swords.size()


func summon_swords(target_count: int) -> int:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var clamped: int = clampi(target_count, 1, maxi(1, max_swords))
	var added: int = 0
	while _swords.size() < clamped:
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = SWORD_TEX
		spr.material = _add_mat
		spr.modulate = Color(1.15, 0.96, 0.42, 0.95)
		spr.scale = Vector2(0.05, 0.05)
		add_child(spr)
		_swords.append(spr)
		_spawn_scales.append(0.05)
		added += 1
	_update_sword_transforms(0.0)
	return added


func pop_launch_position(facing: int) -> Dictionary:
	# Détache l'épée la plus avancée du côté où regarde Hikari et renvoie sa position monde + hauteur
	if _swords.is_empty():
		return {}
	var best_idx: int = 0
	var best_score: float = -INF
	for i: int in range(_swords.size()):
		var spr: Sprite2D = _swords[i]
		var score: float = spr.position.x * float(facing)
		if score > best_score:
			best_score = score
			best_idx = i
	var chosen: Sprite2D = _swords[best_idx]
	var local_pos: Vector2 = chosen.position
	_swords.remove_at(best_idx)
	_spawn_scales.remove_at(best_idx)
	chosen.queue_free()

	var base_pos: Vector2 = owner_player.global_position if is_instance_valid(owner_player) else global_position
	var launch_ground: Vector2 = base_pos + Vector2(local_pos.x, clampf(local_pos.y * 0.25, -18.0, 18.0))
	var launch_height: float = clampf(-local_pos.y + (owner_player.z_pos if is_instance_valid(owner_player) else 0.0), 34.0, 120.0)
	return {
		"ground_pos": launch_ground,
		"height": launch_height,
	}


func clear_swords() -> void:
	for spr: Sprite2D in _swords:
		if is_instance_valid(spr):
			spr.queue_free()
	_swords.clear()
	_spawn_scales.clear()
	_target_cooldowns.clear()


func _physics_process(delta: float) -> void:
	if _swords.is_empty():
		return
	if owner_player == null or not is_instance_valid(owner_player) or owner_player.hp <= 0:
		clear_swords()
		return

	_orbit_angle = wrapf(_orbit_angle + orbit_speed * delta, 0.0, TAU)
	_update_sword_transforms(delta)
	_tick_cooldowns(delta)
	_check_orbit_hits()


func _update_sword_transforms(delta: float) -> void:
	var count: int = _swords.size()
	if count == 0:
		return
	for i: int in range(count):
		var spr: Sprite2D = _swords[i]
		if not is_instance_valid(spr):
			continue
		var ang: float = _orbit_angle + (TAU * float(i) / float(count))
		var ox: float = cos(ang) * orbit_radius_x
		var depth_factor: float = sin(ang)
		var oy: float = orbit_height_offset + depth_factor * orbit_radius_y + sin(ang * 2.0) * 3.0
		spr.position = Vector2(ox, oy)
		# Légère inclinaison dynamique vers l'extérieur de l'anneau
		spr.rotation = cos(ang) * 0.28 + PI
		# Effet 2.5D devant / derrière Hikari
		spr.z_index = 2 if depth_factor >= 0.0 else -1
		var target_scale: float = 0.34 + 0.08 * (depth_factor * 0.5 + 0.5)
		var cur_s: float = _spawn_scales[i]
		cur_s = move_toward(cur_s, target_scale, 2.8 * delta) if delta > 0.0 else cur_s
		_spawn_scales[i] = cur_s
		spr.scale = Vector2(cur_s, cur_s)
		var alpha: float = 0.72 + 0.28 * (depth_factor * 0.5 + 0.5)
		spr.modulate = Color(1.48, 1.22, 0.55, alpha)


func _tick_cooldowns(delta: float) -> void:
	var expired: Array[int] = []
	for key_var: Variant in _target_cooldowns.keys():
		var tid: int = int(key_var)
		var rem: float = float(_target_cooldowns[tid]) - delta
		if rem <= 0.0:
			expired.append(tid)
		else:
			_target_cooldowns[tid] = rem
	for tid: int in expired:
		_target_cooldowns.erase(tid)


func _check_orbit_hits() -> void:
	if owner_player.controls_locked:
		return
	var origin: Vector2 = owner_player.global_position
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == owner_player or target.hp <= 0 or target.is_invulnerable or target.state == PlayerController.State.THROWN:
			continue
		var tid: int = target.get_instance_id()
		if _target_cooldowns.has(tid):
			continue
		var gap: Vector2 = target.global_position - origin
		if absf(gap.x) <= hit_radius_x and absf(gap.y) <= hit_depth and absf(target.z_pos - owner_player.z_pos) < 88.0:
			_target_cooldowns[tid] = sword_hit_cooldown
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 6.0:
				away = owner_player.facing
			target.take_damage(sword_damage, {
				"direction": away,
				"attacker": owner_player,
				"is_projectile": false,
				"knockback": Vector2(210.0, 0.0),
				"guard_knockback_ratio": 0.45,
				"guard_damage": sword_guard_damage,
				"causes_knockdown": false,
				"hitstop_duration": 0.032,
			})
			_spawn_hit_spark(target.global_position + Vector2(0.0, -48.0 - target.z_pos))


func _spawn_hit_spark(world_pos: Vector2) -> void:
	if owner_player == null or owner_player.get_parent() == null:
		return
	var spark: Node = HIT_SPARK_SCENE.instantiate()
	if spark is Node2D:
		(spark as Node2D).global_position = world_pos
		owner_player.get_parent().add_child(spark)
