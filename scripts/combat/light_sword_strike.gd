extends Node2D

# Épée de Lumière (Stand d'Hikari) : tombe du ciel puis fait jaillir des lames dorées gauche/droite
const FRAMES_PATH: String = "res://assets/effects/light_sword/light_sword_frames.tres"
const CENTER_HALF_WIDTH: float = 72.0
const WIDE_HALF_WIDTH: float = 165.0
const DEPTH: float = 42.0

var caster: PlayerController
var center_damage: int = 18
var side_damage: int = 14
var already_hit: Array[Node] = []
var sprite: AnimatedSprite2D
var _impact_juiced: bool = false


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	# Ligne de sol de la planche (360x186) à y=176 -> décalage -83px pose la base au sol
	sprite.position.y = -83.0
	sprite.modulate = Color(1.55, 1.38, 0.92, 1.0)
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"light_sword")


func _physics_process(_delta: float) -> void:
	if sprite == null:
		return
	var f: int = sprite.frame

	# Tremblement caméra pile à l'impact de l'épée au sol (frame 2)
	if f >= 2 and not _impact_juiced:
		_impact_juiced = true
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null and cam.has_method("trigger_hitstop"):
			cam.call("trigger_hitstop", 0.06, 7.5)

	# Frames 0-1 : descente du ciel (anticipation) ; Frame 7 : dissipation
	if f < 2 or f > 6:
		return

	var active_half_w: float = CENTER_HALF_WIDTH if f < 4 else WIDE_HALF_WIDTH
	var dmg: int = center_damage if f < 4 else side_damage

	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var target: PlayerController = node as PlayerController
		if target == caster or target in already_hit or target.hp <= 0 or target.is_invulnerable:
			continue
		var gap: Vector2 = target.global_position - global_position
		if absf(gap.x) <= active_half_w and absf(gap.y) <= DEPTH and target.z_pos < 130.0:
			already_hit.append(target)
			var away: int = 1 if gap.x >= 0.0 else -1
			if absf(gap.x) < 10.0 and is_instance_valid(caster):
				away = caster.facing
			target.take_damage(dmg, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(460.0 if f >= 4 else 360.0, 220.0),
				"guard_damage": 45.0 if f < 4 else 38.0,
				"causes_knockdown": true,
				"knockdown_duration": 0.9,
				"hitstop_duration": 0.075,
			})

	# Brise aussi les caisses dans la zone lumineuse
	if get_parent() != null:
		for child: Node in get_parent().get_children():
			if child is BreakableProp and not (child in already_hit):
				var prop: BreakableProp = child as BreakableProp
				var pgap: Vector2 = prop.global_position - global_position
				if absf(pgap.x) <= active_half_w and absf(pgap.y) <= DEPTH:
					already_hit.append(prop)
					prop.take_hit(3)
