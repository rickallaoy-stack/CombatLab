extends Node2D

# Vortex d'Attraction Gravitationnelle (Mode Éveil de Jay — Spécial Avant) :
# Aspire l'adversaire devant Jay pour l'amener à portée de combo / Grab,
# puis inflige une implosion légère qui le laisse debout juste devant Jay.

const FRAMES_PATH: String = "res://assets/effects/gravity_pull/gravity_pull_frames.tres"
const PULL_RADIUS_X: float = 260.0
const PULL_DEPTH: float = 68.0
const HIT_RADIUS_X: float = 115.0
const HIT_DEPTH: float = 54.0

var caster: PlayerController
var facing: int = 1
var pull_speed: float = 640.0
var damage: int = 10
var guard_damage: float = 28.0
var sprite: AnimatedSprite2D
var _imploded: bool = false
var _already_hit: Array[Node] = []


func _ready() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	sprite.position.y = -52.0
	sprite.scale = Vector2(0.86, 0.86)
	sprite.modulate = Color(1.52, 0.56, 1.18, 1.0)
	sprite.z_index = 4
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"pull")


func _physics_process(delta: float) -> void:
	if sprite == null:
		return
	var f: int = sprite.frame

	# Frames 0..4 : aspiration active vers le point juste devant Jay
	if f <= 4 and is_instance_valid(caster):
		var anchor: Vector2 = caster.global_position + Vector2(float(facing) * 62.0, 0.0)
		for node: Node in get_tree().get_nodes_in_group("players"):
			if not (node is PlayerController):
				continue
			var target: PlayerController = node as PlayerController
			if target == caster or target.hp <= 0 or target.is_invulnerable or target.state == PlayerController.State.THROWN:
				continue
			var gap_from_vortex: Vector2 = target.global_position - global_position
			if absf(gap_from_vortex.x) <= PULL_RADIUS_X and absf(gap_from_vortex.y) <= PULL_DEPTH:
				var to_anchor: Vector2 = anchor - target.global_position
				if to_anchor.length() > 14.0:
					var step: Vector2 = to_anchor.normalized() * minf(pull_speed * delta, to_anchor.length() - 12.0)
					target.global_position.x = clampf(target.global_position.x + step.x, 40.0, 1240.0)
					target.global_position.y = clampf(target.global_position.y + step.y * 0.65, 320.0, 680.0)

	# Frame 4 : flash d'implosion centrale (dégâts + petit hitstun, laisse debout pour enchaîner)
	if f >= 4 and not _imploded:
		_imploded = true
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null and cam.has_method("trigger_hitstop"):
			cam.call("trigger_hitstop", 0.055, 6.2)

		var hit_center: Vector2 = (caster.global_position + Vector2(float(facing) * 68.0, 0.0)) if is_instance_valid(caster) else global_position
		for node: Node in get_tree().get_nodes_in_group("players"):
			if not (node is PlayerController):
				continue
			var target: PlayerController = node as PlayerController
			if target == caster or target in _already_hit or target.hp <= 0 or target.is_invulnerable:
				continue
			var gap_c: Vector2 = target.global_position - hit_center
			var gap_v: Vector2 = target.global_position - global_position
			var in_zone: bool = (absf(gap_c.x) <= HIT_RADIUS_X and absf(gap_c.y) <= HIT_DEPTH) or (absf(gap_v.x) <= HIT_RADIUS_X and absf(gap_v.y) <= HIT_DEPTH)
			if in_zone and target.z_pos < 120.0:
				_already_hit.append(target)
				target.take_damage(damage, {
					"direction": facing,
					"attacker": caster,
					"is_projectile": false,
					"knockback": Vector2.ZERO,
					"guard_damage": guard_damage,
					"causes_knockdown": false,
					"hitstop_duration": 0.05,
				})
