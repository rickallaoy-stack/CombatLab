extends Node2D

# Crane a boulet : au sol -> porte -> lance -> casse
enum Mode { GROUND, CARRIED, THROWN, BROKEN }

const DIR := "res://assets/effects/skull/"
const SPEED := 520.0
const DAMAGE := 15
const HIT_RANGE := Vector2(40.0, 28.0)  # x = largeur, y = meme ligne

var mode: Mode = Mode.GROUND
var holder: Node2D
var direction: int = 1
var travelled: float = 0.0
var sprite: AnimatedSprite2D


func _ready() -> void:
	var frames := SpriteFrames.new()
	var anims := {"idle": ["idle_0", "idle_1", "idle_2", "idle_3"], "fly": ["fly_0", "fly_1"], "break": ["break"]}
	for anim in anims:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, 8.0)
		for file in anims[anim]:
			frames.add_frame(anim, load(DIR + file + ".png"))
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(0.8, 0.8)
	sprite.position.y = -30.0
	add_child(sprite)
	sprite.play("idle")
	
	var shadow := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 16:
		points.append(Vector2(cos(i * TAU / 16.0) * 18.0, sin(i * TAU / 16.0) * 5.0))
	shadow.polygon = points
	shadow.color = Color(0, 0, 0, 0.35)
	add_child(shadow)
	move_child(shadow, 0)


func _physics_process(delta: float) -> void:
	match mode:
		Mode.GROUND:
			for player in get_tree().get_nodes_in_group("players"):
				if player.carried_item == null and player.hp > 0 and player.z_pos <= 0.0 and _touches(player):
					holder = player
					player.carried_item = self
					mode = Mode.CARRIED
					break
		Mode.CARRIED:
			if not is_instance_valid(holder) or holder.hp <= 0:
				_break()
				return
			# 1 pixel devant pour etre dessine par-dessus le porteur
			position = holder.position + Vector2(0.0, 1.0)
			sprite.position.y = -110.0 - holder.z_pos
		Mode.THROWN:
			position.x += direction * SPEED * delta
			travelled += SPEED * delta
			for player in get_tree().get_nodes_in_group("players"):
				if player != holder and player.hp > 0 and _touches(player):
					player.take_damage(DAMAGE, {"direction": direction, "causes_knockdown": true})
					_break()
					return
			if travelled > 900.0:
				_break()


func _touches(player: Node2D) -> bool:
	var gap := player.global_position - global_position
	return absf(gap.x) <= HIT_RANGE.x and absf(gap.y) <= HIT_RANGE.y


func throw_from(player: Node2D) -> void:
	mode = Mode.THROWN
	direction = player.facing
	player.carried_item = null
	position = player.position + Vector2(direction * 40.0, 0.0)
	sprite.position.y = -45.0 - player.z_pos
	sprite.flip_h = direction < 0
	sprite.play("fly")


func _break() -> void:
	mode = Mode.BROKEN
	if is_instance_valid(holder) and holder.carried_item == self:
		holder.carried_item = null
	sprite.play("break")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)
