extends Node2D

# Orbe de répulsion de Jay : l'entoure, repousse et blesse une seule fois
const FRAMES_PATH: String = "res://assets/effects/orb/orb_frames.tres"
const RADIUS: float = 100.0 # portée gauche / droite
const DEPTH: float = 45.0   # portée haut / bas
const PUSH: float = 620.0   # force du recul

var caster: PlayerController
var damage: int = 14
var already_hit: Array[Node] = []
var sprite: AnimatedSprite2D


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	var frames_res: Resource = load(FRAMES_PATH)
	if frames_res is SpriteFrames:
		sprite.sprite_frames = frames_res as SpriteFrames
	sprite.position.y = -45.0 # centré sur le torse
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"orb")
	sprite.modulate = Color(1.25, 1.25, 1.25, 1.0)
	add_to_group("barriers")
	set_meta("block", Vector2(100.0, 45.0))


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(caster) or caster.hp <= 0:
		queue_free()
		return
	position = caster.position + Vector2(0.0, 1.0)
	# Active seulement quand la sphère est ouverte
	if sprite == null or sprite.frame < 2 or sprite.frame > 5:
		return
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var player: PlayerController = node as PlayerController
		if player == caster or player in already_hit or player.hp <= 0 or player.is_invulnerable:
			continue
		var gap: Vector2 = player.global_position - caster.global_position
		if absf(gap.x) <= RADIUS and absf(gap.y) <= DEPTH and player.z_pos < 100.0:
			already_hit.append(player)
			var away: int = 1 if gap.x >= 0.0 else -1
			player.take_damage(damage, {
				"direction": away,
				"attacker": caster,
				"is_projectile": false,
				"knockback": Vector2(PUSH, 0.0),
				"causes_knockdown": true,
			})
