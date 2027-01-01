extends Node2D

# Orbe de repulsion de Jay : l'entoure, repousse et blesse une seule fois
const FRAMES := "res://assets/effects/orb/orb_frames.tres"
const RADIUS := 100.0   # portee gauche / droite
const DEPTH := 45.0     # portee haut / bas
const PUSH := 620.0     # force du recul

var caster: Node2D
var damage: int = 14
var already_hit: Array = []
var sprite: AnimatedSprite2D


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = load(FRAMES)
	sprite.position.y = -45.0  # centre sur le torse
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play("orb")
	sprite.modulate = Color(1.25, 1.25, 1.25)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(caster) or caster.hp <= 0:
		queue_free()
		return
	position = caster.position + Vector2(0.0, 1.0)
	# Active seulement quand la sphere est ouverte
	if sprite.frame < 2 or sprite.frame > 5:
		return
	for player in get_tree().get_nodes_in_group("players"):
		if player == caster or player in already_hit or player.hp <= 0:
			continue
		var gap: Vector2 = player.global_position - caster.global_position
		if absf(gap.x) <= RADIUS and absf(gap.y) <= DEPTH and player.z_pos < 100.0:
			already_hit.append(player)
			var away: int = 1 if gap.x >= 0.0 else -1
			player.take_damage(damage, {
				"direction": away,
				"knockback": Vector2(PUSH, 0.0),
				"causes_knockdown": true,
			})
