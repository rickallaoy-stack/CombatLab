extends Node2D

# Colonne de feu d'Issa : jaillit devant lui et touche une seule fois
const DIR: String = "res://assets/effects/fire/"
const HALF_WIDTH: float = 45.0
const DEPTH: float = 28.0 # écart haut / bas accepté

var caster: Node2D
var damage: int = 13
var direction: int = 1
var already_hit: Array[Node] = []
var sprite: AnimatedSprite2D


func _ready() -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_animation(&"fire")
	frames.set_animation_speed(&"fire", 6.0)
	frames.set_animation_loop(&"fire", false)
	for i: int in range(6):
		var tex: Resource = load(DIR + "fire_%d.png" % i)
		if tex is Texture2D:
			frames.add_frame(&"fire", tex as Texture2D)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position.y = -70.0 # la base du feu touche le sol
	add_child(sprite)
	sprite.animation_finished.connect(queue_free)
	sprite.play(&"fire")
	add_to_group("barriers")
	set_meta("block", Vector2(55.0, 30.0))


func _physics_process(_delta: float) -> void:
	if sprite == null or sprite.frame > 3: # les flammes retombent : plus de dégâts
		return
	for node: Node in get_tree().get_nodes_in_group("players"):
		if not (node is PlayerController):
			continue
		var player: PlayerController = node as PlayerController
		if player == caster or player in already_hit or player.hp <= 0 or player.is_invulnerable:
			continue
		var gap: Vector2 = player.global_position - global_position
		if absf(gap.x) <= HALF_WIDTH and absf(gap.y) <= DEPTH and player.z_pos < 110.0:
			already_hit.append(player)
			player.take_damage(damage, {"direction": direction, "causes_knockdown": true})
