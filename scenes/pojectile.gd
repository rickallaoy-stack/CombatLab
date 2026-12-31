extends Node2D

var speed: float = 500.0
var direction: int = 1
var shooter: Node

func _ready() -> void:
	$AnimatedSprite2D.play(&"projectile")
	$AnimatedSprite2D.flip_h = direction < 0
	$Area2D.area_entered.connect(_on_area_entered)
	$Area2D.collision_mask = 4
	$Area2D.monitoring = true

func _process(delta: float) -> void:
	position.x += direction * speed * delta
	if position.x < -100 or position.x > 1400:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	print("Boule touche : ", area.get_parent().name)
	var target := area.get_parent()
	if target != shooter:
		target.take_damage(6) #modifier la valeur des dégats
		queue_free()
