extends Node2D

const HIT_SPARK_SCENE: PackedScene = preload("res://assets/effects/hit_spark.tscn")

@export var speed: float = 520.0
@export var damage: int = 12
@export var depth_tolerance: float = 25.0
@export var ki_tint: Color = Color.WHITE
@export var knockback: Vector2 = Vector2(340.0, 120.0)
@export var guard_knockback_ratio: float = 0.5
@export var guard_damage: float = 30.0
@export var causes_knockdown: bool = false
@export var knockdown_duration: float = 0.75
@export var hitstop_duration: float = 0.055

var direction: int = 1
var shooter: Node
var origin_y: float = 0.0
var reflected: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var area: Area2D = $Area2D


func _ready() -> void:
	add_to_group("projectiles")
	if is_zero_approx(origin_y):
		origin_y = global_position.y
	sprite.play(&"projectile")
	sprite.flip_h = direction < 0
	sprite.modulate = ki_tint
	area.collision_layer = 8
	area.collision_mask = 4
	area.monitoring = true
	area.area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	position.x += float(direction) * speed * delta
	if position.x < -120.0 or position.x > 1420.0:
		queue_free()
		return
	if ProjectileRules.check(self, origin_y):
		return


func _on_area_entered(hit_area: Area2D) -> void:
	var target: Node = hit_area.get_parent()
	if target == null or target == shooter:
		return
	if target is Node2D:
		var target_y: float = (target as Node2D).global_position.y
		if absf(target_y - origin_y) > depth_tolerance:
			return
	if target.has_method("take_damage"):
		if target.get("is_invulnerable") == true:
			return
		var hit_info: Dictionary = {
			"direction": direction,
			"knockback": knockback,
			"guard_knockback_ratio": guard_knockback_ratio,
			"guard_damage": guard_damage,
			"causes_knockdown": causes_knockdown,
			"knockdown_duration": knockdown_duration,
			"hitstop_duration": hitstop_duration,
			"is_projectile": true,
			"projectile": self,
			"attacker": shooter,
		}
		target.call("take_damage", damage, hit_info)
		if is_queued_for_deletion():
			return
		if reflected:
			set_deferred("reflected", false)
			return
		_spawn_impact()
		queue_free()
	elif target.has_method("take_hit"):
		target.call("take_hit", 1)
		_spawn_impact()
		queue_free()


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
	hitstop_duration = maxf(hitstop_duration, 0.075)
	position = reflector.position + Vector2(float(direction) * 48.0, -48.0)
	origin_y = reflector.global_position.y
	scale = Vector2(minf(scale.x * 1.35, 2.2), minf(scale.y * 1.35, 2.2))
	if sprite != null:
		sprite.flip_h = direction < 0
		sprite.modulate = tint


func _spawn_impact() -> void:
	if get_parent() == null:
		return
	var spark: Node = HIT_SPARK_SCENE.instantiate()
	if spark is Node2D:
		(spark as Node2D).global_position = global_position
		get_parent().add_child(spark)
