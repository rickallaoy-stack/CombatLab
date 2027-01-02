extends Node2D

# Écrasement Gravitationnel (Mode Éveil de Jay — Spécial Haut) :
# Un cercle de gravité s'ouvre au sol, puis un pilier de pression violet s'abat verticalement,
# plaque au sol même les ennemis en l'air, casse la garde et met au sol.

const FRAMES_PATH: String = "res://assets/effects/gravity_crush/gravity_crush_frames.tres"
const HIT_HALF_WIDTH: float = 104.0
const HIT_DEPTH: float = 48.0

var caster: PlayerController
var damage: int = 16
var guard_damage: float = 44.0
var sprite: AnimatedSprite2D
var _already_hit: Array[Node] = []
var _juiced: bool = false


func _ready() -> void:
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.material = add_mat
	sprite.position.y = -108.0
	sprite.scale = Vector2(1.06, 1.06)
	sprite.modulate = Color(1.50, 0.62, 1.32, 1.0)
	sprite.z_index = 4
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"crush")


func _physics_process(_delta: float) -> void:
	if sprite == null:
		return
	var f: int = sprite.frame

	# Frames 0..2 : ouverture du cercle (anticipation) ; Frames 3..5 : colonne d'écrasement active
	if f >= 3 and not _juiced:
		_juiced = true
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null and cam.has_method("trigger_hitstop"):
			cam.call("trigger_hitstop", 0.07, 8.2)

	if f < 3 or f > 5:
		return

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target in _already_hit or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= HIT_HALF_WIDTH and absf(gap.y) <= HIT_DEPTH and target.z_pos < 220.0:
			_already_hit.append(target)
			# Plaque brutalement les adversaires aériens au sol
			if target.z_pos > 0.0:
				target.z_velocity = minf(target.z_velocity, -560.0)
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 10.0 and is_instance_valid(caster):
				away = caster.facing
			target.take_damage(damage, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(240.0, 0.0),
				"guard_damage": guard_damage,
				"causes_knockdown": true,
				"knockdown_duration": 0.95,
				"hitstop_duration": 0.07,
			})

	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp and not (child in _already_hit):
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= HIT_HALF_WIDTH and absf(pgap.y) <= HIT_DEPTH:
					_already_hit.append(prop)
					prop.take_hit(3)
