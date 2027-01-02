extends Node2D

# Coup Final SINGULARITÉ (Mode Éveil de Jay) :
# 1. Un cercle runique cramoisi s'ouvre au sol et un trou noir crépitant attire l'adversaire (2 ticks gravitationnels).
# 2. Détonation sphérique massive qui projette et met au sol (total exact = total_damage au centre).

const FRAMES_PATH: String = "res://assets/effects/gravity_singularity/gravity_singularity_frames.tres"
const PULL_RADIUS_X: float = 210.0
const PULL_DEPTH: float = 72.0
const BLAST_HALF_WIDTH: float = 152.0
const BLAST_DEPTH: float = 62.0

var caster: PlayerController
var total_damage: int = 26
var side_damage: int = 18
var sprite: AnimatedSprite2D
var _tick1_done: bool = false
var _tick2_done: bool = false
var _blast_done: bool = false
var _props_hit: Array[Node] = []


func _ready() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	sprite.position.y = -104.0
	sprite.scale = Vector2(1.14, 1.14)
	sprite.modulate = Color(1.52, 0.56, 1.18, 1.0)
	sprite.z_index = 4
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"singularity")


func _physics_process(delta: float) -> void:
	if sprite == null:
		return
	var f: int = sprite.frame

	# Frames 2..4 : le trou noir aspire l'ennemi vers le centre du cercle
	if f >= 2 and f <= 4:
		for node: Node in get_tree().get_nodes_in_group("players"):
			if not (node is PlayerController):
				continue
			var target: PlayerController = node as PlayerController
			if target == caster or target.hp <= 0 or target.is_invulnerable or target.state == PlayerController.State.THROWN:
				continue
			var to_center: Vector2 = global_position - target.global_position
			if absf(to_center.x) <= PULL_RADIUS_X and absf(to_center.y) <= PULL_DEPTH and to_center.length() > 10.0:
				var step: Vector2 = to_center.normalized() * minf(360.0 * delta, to_center.length() - 8.0)
				target.global_position.x = clampf(target.global_position.x + step.x, 40.0, 1240.0)
				target.global_position.y = clampf(target.global_position.y + step.y * 0.65, 320.0, 680.0)

	var tick_dmg: int = maxi(1, int(round(float(total_damage) * 0.2)))
	var blast_center_dmg: int = maxi(tick_dmg, total_damage - tick_dmg * 2)
	var blast_outer_dmg: int = maxi(1, side_damage - maxi(1, int(round(float(side_damage) * 0.2))) * 2)

	if f >= 3 and not _tick1_done:
		_tick1_done = true
		_deal_gravity_tick(tick_dmg)

	if f >= 4 and not _tick2_done:
		_tick2_done = true
		_deal_gravity_tick(tick_dmg)

	if f >= 6 and not _blast_done:
		_blast_done = true
		_deal_singularity_blast(blast_center_dmg, blast_outer_dmg)


func _deal_gravity_tick(dmg: int) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and cam.has_method("trigger_hitstop"):
		cam.call("trigger_hitstop", 0.03, 4.5)
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= BLAST_HALF_WIDTH and absf(gap.y) <= BLAST_DEPTH and target.z_pos < 160.0:
			var hit_dir: int = caster.facing if is_instance_valid(caster) else (1 if gap.x >= 0.0 else -1)
			target.take_damage(dmg, {
				"direction": hit_dir,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2.ZERO,
				"guard_damage": 14.0,
				"causes_knockdown": false,
				"hitstop_duration": 0.025,
			})


func _deal_singularity_blast(center_dmg: int, outer_dmg: int) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam != null and cam.has_method("trigger_hitstop"):
		cam.call("trigger_hitstop", 0.095, 10.5)

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= BLAST_HALF_WIDTH and absf(gap.y) <= BLAST_DEPTH and target.z_pos < 180.0:
			var is_center: bool = absf(gap.x) <= BLAST_HALF_WIDTH * 0.68
			var dmg: int = center_dmg if is_center else outer_dmg
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 12.0 and is_instance_valid(caster):
				away = caster.facing
			target.take_damage(dmg, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(540.0, 260.0),
				"guard_damage": 48.0,
				"causes_knockdown": true,
				"knockdown_duration": 1.0,
				"hitstop_duration": 0.085,
			})

	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp and not (child in _props_hit):
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= BLAST_HALF_WIDTH and absf(pgap.y) <= BLAST_DEPTH:
					_props_hit.append(prop)
					prop.take_hit(3)
