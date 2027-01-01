extends Node2D

# Vague Croissant de Lumière (Stand d'Hikari — Avant + Spécial)
const FRAMES_PATH: String = "res://assets/effects/light_wave/wave_frames.tres"
const HIT_SPARK_SCENE: PackedScene = preload("res://assets/effects/hit_spark.tscn")
const HIT_HALF_W: float = 48.0
const DEPTH: float = 34.0

var shooter: Node
var direction: int = 1
var speed: float = 760.0
var damage: int = 15
var knockback: Vector2 = Vector2(420.0, 170.0)
var guard_damage: float = 38.0
var causes_knockdown: bool = true
var origin_y: float = 0.0
var reflected: bool = false

var sprite: AnimatedSprite2D
var _travelled: float = 0.0


func _ready() -> void:
	add_to_group("projectiles")
	if is_zero_approx(origin_y):
		origin_y = global_position.y
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	sprite.scale = Vector2(0.85, 0.85)
	sprite.flip_h = direction < 0
	sprite.position.y = -48.0
	add_child(sprite)
	sprite.play(&"wave")


func _physics_process(delta: float) -> void:
	var step: float = speed * delta
	position.x += float(direction) * step
	_travelled += step
	if _travelled > 1350.0 or position.x < -140.0 or position.x > 1440.0:
		queue_free()
		return
	if ProjectileRules.check(self, origin_y):
		return

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == shooter or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= HIT_HALF_W and absf(target.global_position.y - origin_y) <= DEPTH and target.z_pos < 110.0:
			var hit_info: Dictionary = {
				"direction": direction,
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
			target.take_damage(damage, hit_info)
			if is_queued_for_deletion():
				return
			if reflected:
				set_deferred("reflected", false)
				return
			_spawn_impact()
			queue_free()
			return

	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp:
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= HIT_HALF_W and absf(prop.global_position.y - origin_y) <= DEPTH:
					prop.take_hit(2)
					_spawn_impact()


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
	knockback = knockback * 1.35
	guard_damage = guard_damage * 1.5
	causes_knockdown = true
	position = reflector.position + Vector2(float(direction) * 48.0, 0.0)
	origin_y = reflector.global_position.y
	scale = Vector2(minf(scale.x * 1.3, 2.1), minf(scale.y * 1.3, 2.1))
	if sprite != null:
		sprite.flip_h = direction < 0
		sprite.modulate = tint


func _spawn_impact() -> void:
	if get_parent() == null:
		return
	var spark: Node = HIT_SPARK_SCENE.instantiate()
	if spark is Node2D:
		(spark as Node2D).global_position = global_position + Vector2(0.0, -48.0)
		get_parent().add_child(spark)
