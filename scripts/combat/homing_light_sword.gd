class_name HomingLightSword
extends Node2D

# Épée de Lumière téléguidée (Mode Éveil d'Hikari) :
# Lente mais persistante, traque la cible en X, profondeur Y et hauteur Z,
# met une forte pression sur la garde et reste renvoyable par le Contre-Blast d'Issa.

const SWORD_TEX: Texture2D = preload("res://assets/effects/light_sword/light_sword_0.png")
const HIT_SPARK_SCENE: PackedScene = preload("res://assets/effects/hit_spark.tscn")

const HIT_HALF_W: float = 40.0
const HIT_DEPTH: float = 34.0
const HIT_HEIGHT_TOLERANCE: float = 52.0
const ARENA_MIN_X: float = -120.0
const ARENA_MAX_X: float = 1420.0
const ARENA_MIN_Y: float = 310.0
const ARENA_MAX_Y: float = 690.0

var shooter: Node
var direction: int = 1
var speed: float = 230.0
var turn_rate: float = 3.2
var damage: int = 15
var knockback: Vector2 = Vector2(360.0, 175.0)
var guard_damage: float = 42.0
var causes_knockdown: bool = true
var max_lifetime: float = 4.2
var launch_delay: float = 0.14
var origin_y: float = 0.0
var height: float = 52.0
var reflected: bool = false

var sprite: Sprite2D
var _shadow: Sprite2D
var _trail: CPUParticles2D
var _velocity: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _target: PlayerController
var _tint: Color = Color(1.52, 1.28, 0.62, 1.0)


func _ready() -> void:
	add_to_group("projectiles")
	if is_zero_approx(origin_y):
		origin_y = global_position.y
	if direction == 0:
		direction = 1
	_velocity = Vector2(float(direction), 0.0) * speed

	_create_shadow()
	_create_sword_visual()
	_create_trail()
	_update_visual_transform()


func _create_shadow() -> void:
	_shadow = Sprite2D.new()
	var img: Image = Image.create(32, 12, false, Image.FORMAT_RGBA8)
	var cx: float = 15.5
	var cy: float = 5.5
	for y: int in range(12):
		for x: int in range(32):
			var dx: float = (float(x) - cx) / 15.5
			var dy: float = (float(y) - cy) / 5.5
			var d: float = dx * dx + dy * dy
			if d <= 1.0:
				var alpha: float = (1.0 - d) * 0.36
				img.set_pixel(x, y, Color(1.0, 0.85, 0.32, alpha))
	_shadow.texture = ImageTexture.create_from_image(img)
	_shadow.z_index = -1
	add_child(_shadow)


func _create_sword_visual() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite = Sprite2D.new()
	sprite.texture = SWORD_TEX
	sprite.material = add_mat
	sprite.scale = Vector2(0.46, 0.46)
	sprite.modulate = _tint
	sprite.z_index = 4
	add_child(sprite)


func _create_trail() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail = CPUParticles2D.new()
	_trail.material = add_mat
	_trail.z_index = 3
	_trail.amount = 14
	_trail.lifetime = 0.32
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 6.0
	_trail.gravity = Vector2.ZERO
	_trail.initial_velocity_min = 6.0
	_trail.initial_velocity_max = 18.0
	_trail.scale_amount_min = 2.0
	_trail.scale_amount_max = 4.0
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.82, 0.95),
		Color(1.0, 0.82, 0.25, 0.65),
		Color(1.0, 0.58, 0.10, 0.0),
	])
	_trail.color_ramp = grad
	add_child(_trail)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= max_lifetime:
		_spawn_impact()
		queue_free()
		return

	_target = _find_target()

	# Courte phase de verrouillage au départ avant la poursuite fluide
	if _elapsed < launch_delay:
		if _target != null:
			var lock_dir: Vector2 = (_target.global_position - global_position).normalized()
			if lock_dir.length_squared() > 0.001:
				var target_ang: float = lock_dir.angle()
				var cur_ang: float = _velocity.angle()
				var next_ang: float = _rotate_toward(cur_ang, target_ang, turn_rate * 2.2 * delta)
				_velocity = Vector2.from_angle(next_ang) * speed
		position += _velocity * (0.28 * delta)
	else:
		if _target != null:
			var desired_pos: Vector2 = _target.global_position
			var to_target: Vector2 = desired_pos - global_position
			if to_target.length_squared() > 4.0:
				var desired_angle: float = to_target.angle()
				var cur_angle: float = _velocity.angle()
				var next_angle: float = _rotate_toward(cur_angle, desired_angle, turn_rate * delta)
				_velocity = Vector2.from_angle(next_angle) * speed
			var desired_height: float = clampf(48.0 + _target.z_pos, 32.0, 150.0)
			height = move_toward(height, desired_height, 140.0 * delta)
		position += _velocity * delta

	position.y = clampf(position.y, ARENA_MIN_Y, ARENA_MAX_Y)
	origin_y = global_position.y
	if absf(_velocity.x) > 4.0:
		direction = 1 if _velocity.x > 0.0 else -1

	_update_visual_transform()

	if position.x < ARENA_MIN_X or position.x > ARENA_MAX_X:
		queue_free()
		return

	if ProjectileRules.check(self, origin_y):
		return

	# Collision avec les combattants
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var cand: PlayerController = node as PlayerController
		if cand == shooter or cand.hp <= 0 or cand.is_invulnerable:
			continue
		var gap: Vector2 = cand.global_position - global_position
		var cand_center_h: float = 48.0 + cand.z_pos
		if absf(gap.x) <= HIT_HALF_W and absf(gap.y) <= HIT_DEPTH and absf(cand_center_h - height) <= HIT_HEIGHT_TOLERANCE:
			var hit_dir: int = direction
			if absf(gap.x) > 4.0:
				hit_dir = 1 if gap.x > 0.0 else -1
			var hit_info: Dictionary = {
				"direction": hit_dir,
				"attacker": shooter,
				"is_projectile": true,
				"projectile": self,
				"knockback": knockback,
				"guard_knockback_ratio": 0.55,
				"guard_damage": guard_damage,
				"causes_knockdown": causes_knockdown,
				"knockdown_duration": 0.8,
				"hitstop_duration": 0.065,
			}
			cand.take_damage(damage, hit_info)
			if is_queued_for_deletion():
				return
			if reflected:
				set_deferred("reflected", false)
				return
			_spawn_impact()
			queue_free()
			return

	# Casse les caisses sur son passage
	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp:
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= HIT_HALF_W and absf(pgap.y) <= HIT_DEPTH and height <= 95.0:
					prop.take_hit(2)
					_spawn_impact()
					queue_free()
					return


func reflect_by(reflector: Node2D, damage_mult: float = 2.0, speed_mult: float = 2.0, tint: Color = Color(1.0, 0.36, 0.14, 1.0)) -> void:
	reflected = true
	shooter = reflector
	var new_dir: int = -direction if direction != 0 else 1
	if reflector.get("facing") is int:
		var rf: int = int(reflector.get("facing"))
		if rf != 0:
			new_dir = rf
	direction = new_dir
	damage = maxi(1, int(round(float(damage) * damage_mult)))
	speed = speed * speed_mult
	turn_rate = turn_rate * 1.25
	knockback = knockback * 1.3
	guard_damage = guard_damage * 1.4
	causes_knockdown = true
	_elapsed = launch_delay
	max_lifetime = maxf(max_lifetime, 4.2)
	_velocity = Vector2(float(direction), 0.0) * speed
	position = reflector.position + Vector2(float(direction) * 48.0, 0.0)
	origin_y = reflector.global_position.y
	_tint = tint
	if sprite != null:
		sprite.modulate = tint
		sprite.scale = Vector2(0.58, 0.58)
	_update_visual_transform()


func _find_target() -> PlayerController:
	var best: PlayerController
	var best_dist_sq: float = INF
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var cand: PlayerController = node as PlayerController
		if cand == shooter or cand.hp <= 0 or cand.state == PlayerController.State.KO:
			continue
		var d2: float = global_position.distance_squared_to(cand.global_position)
		if d2 < best_dist_sq:
			best_dist_sq = d2
			best = cand
	return best


func _update_visual_transform() -> void:
	var visual_y: float = -height
	if sprite != null:
		sprite.position = Vector2(0.0, visual_y)
		# light_sword_0.png pointe vers le bas (+PI/2) -> on soustrait PI/2 pour aligner la pointe sur _velocity
		sprite.rotation = _velocity.angle() - PI * 0.5
		if _elapsed > max_lifetime - 0.35:
			var fade: float = clampf((max_lifetime - _elapsed) / 0.35, 0.0, 1.0)
			sprite.modulate = Color(_tint.r, _tint.g, _tint.b, _tint.a * fade)
	if _trail != null:
		_trail.position = Vector2(0.0, visual_y)
	if _shadow != null:
		var s: float = clampf(1.0 - (height / 240.0), 0.45, 1.0)
		_shadow.scale = Vector2(s, s)


func _rotate_toward(from_angle: float, to_angle: float, max_step: float) -> float:
	var diff: float = wrapf(to_angle - from_angle, -PI, PI)
	if absf(diff) <= max_step:
		return to_angle
	return from_angle + signf(diff) * max_step


func _spawn_impact() -> void:
	if get_parent() == null:
		return
	var spark: Node = HIT_SPARK_SCENE.instantiate()
	if spark is Node2D:
		(spark as Node2D).global_position = global_position + Vector2(0.0, -height)
		get_parent().add_child(spark)
