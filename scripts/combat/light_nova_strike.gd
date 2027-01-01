extends Node2D

# Nova Solaire (Stand d'Hikari — Bas + Spécial) : onde de choc dorée circulaire qui repousse et met au sol
const FRAMES_PATH: String = "res://assets/effects/light_nova/nova_frames.tres"
const RADIUS: float = 148.0
const DEPTH: float = 52.0
const PUSH: float = 580.0

var caster: PlayerController
var damage: int = 16
var already_hit: Array[Node] = []
var sprite: AnimatedSprite2D
var _juiced: bool = false


func _ready() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	sprite.position.y = -48.0
	sprite.scale = Vector2(1.45, 1.45)
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"nova")


func _physics_process(_delta: float) -> void:
	if is_instance_valid(caster):
		position = caster.position + Vector2(0.0, 2.0)
	if sprite == null:
		return
	var f: int = sprite.frame
	if f >= 2 and not _juiced:
		_juiced = true
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null and cam.has_method("trigger_hitstop"):
			cam.call("trigger_hitstop", 0.065, 8.0)
	if f < 2 or f > 5:
		return

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target in already_hit or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= RADIUS and absf(gap.y) <= DEPTH and target.z_pos < 120.0:
			already_hit.append(target)
			var away: int = 1 if gap.x >= 0.0 else -1
			target.take_damage(damage, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(PUSH, 220.0),
				"guard_damage": 44.0,
				"causes_knockdown": true,
				"knockdown_duration": 0.9,
				"hitstop_duration": 0.075,
			})

	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp and not (child in already_hit):
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= RADIUS and absf(pgap.y) <= DEPTH:
					already_hit.append(prop)
					prop.take_hit(3)
