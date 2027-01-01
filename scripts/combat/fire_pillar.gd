extends Node2D

# Colonne de feu d'Issa : jaillit devant lui et touche une seule fois
const DIR := "res://assets/effects/fire/"
const HALF_WIDTH := 45.0
const DEPTH := 28.0  # ecart haut / bas accepte

var caster: Node2D
var damage: int = 13
var direction: int = 1
var already_hit: Array = []
var sprite: AnimatedSprite2D


func _ready() -> void:
	var frames := SpriteFrames.new()
	frames.add_animation("fire")
	frames.set_animation_speed("fire", 6.0)
	frames.set_animation_loop("fire", false)
	for i in 6:
		frames.add_frame("fire", load(DIR + "fire_%d.png" % i))
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position.y = -70.0  # la base du feu touche le sol
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play("fire")


func _physics_process(_delta: float) -> void:
	if sprite.frame > 3:  # les flammes retombent : plus de degats
		return
	for player in get_tree().get_nodes_in_group("players"):
		if player == caster or player in already_hit or player.hp <= 0:
			continue
		var gap: Vector2 = player.global_position - global_position
		if absf(gap.x) <= HALF_WIDTH and absf(gap.y) <= DEPTH and player.z_pos < 110.0:
			already_hit.append(player)
			player.take_damage(damage, {"direction": direction, "causes_knockdown": true})
