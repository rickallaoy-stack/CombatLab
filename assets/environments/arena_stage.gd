extends Node2D

@export var dojo_texture: Texture2D
@export var street_texture: Texture2D

@onready var arena_sprite: Sprite2D = $ArenaSprite
@onready var lantern_glows: Node2D = $LanternGlows
@onready var dust_motes: CPUParticles2D = $DustMotes


func _ready() -> void:
	apply_stage(StageConfig.selected_stage_id)


func apply_stage(stage_id: String) -> void:
	var sakura: Node = get_parent().get_node_or_null("ForegroundAmbience/SakuraPetals")
	if stage_id == StageConfig.STAGE_STREET:
		if street_texture != null:
			arena_sprite.texture = street_texture
		lantern_glows.visible = false
		dust_motes.color = Color(0.55, 0.85, 1.0, 0.7)
		if sakura is CPUParticles2D:
			(sakura as CPUParticles2D).visible = false
	else:
		if dojo_texture != null:
			arena_sprite.texture = dojo_texture
		lantern_glows.visible = true
		dust_motes.color = Color(1.0, 0.88, 0.6, 0.9)
		if sakura is CPUParticles2D:
			(sakura as CPUParticles2D).visible = true
