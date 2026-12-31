extends Node2D

@export var dojo_texture: Texture2D
@export var street_texture: Texture2D

@onready var arena_sprite: Sprite2D = $ArenaSprite
@onready var lantern_glows: Node2D = $LanternGlows
@onready var street_glows: Node2D = $StreetGlows
@onready var dust_motes: CPUParticles2D = $DustMotes


func _ready() -> void:
	apply_stage(StageConfig.selected_stage_id)
	_apply_selected_fighters.call_deferred()


func apply_stage(stage_id: String) -> void:
	var sakura: Node = get_parent().get_node_or_null("ForegroundAmbience/SakuraPetals")
	if stage_id == StageConfig.STAGE_STREET:
		if street_texture != null:
			arena_sprite.texture = street_texture
		lantern_glows.visible = false
		street_glows.visible = true
		dust_motes.color = Color(0.55, 0.85, 1.0, 0.55)
		if sakura is CPUParticles2D:
			(sakura as CPUParticles2D).visible = false
	else:
		if dojo_texture != null:
			arena_sprite.texture = dojo_texture
		lantern_glows.visible = true
		street_glows.visible = false
		dust_motes.color = Color(1.0, 0.88, 0.6, 0.75)
		if sakura is CPUParticles2D:
			(sakura as CPUParticles2D).visible = true


func _apply_selected_fighters() -> void:
	_apply_fighter_visual("Actors/Player1", CharacterRoster.p1_character_id)
	_apply_fighter_visual("Actors/Player2", CharacterRoster.p2_character_id)


func _apply_fighter_visual(player_path: String, char_id: String) -> void:
	var player_node: Node = get_parent().get_node_or_null(player_path)
	if player_node == null:
		return
	var sprite: Node = player_node.get_node_or_null("VisualRoot/AnimatedSprite2D")
	if not (sprite is AnimatedSprite2D):
		return
	var anim_sprite: AnimatedSprite2D = sprite as AnimatedSprite2D
	var frames: SpriteFrames = CharacterRoster.load_frames_for(char_id)
	if frames != null:
		anim_sprite.sprite_frames = frames
		if anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
	anim_sprite.modulate = Color.WHITE
	anim_sprite.material = CharacterRoster.create_material_for(char_id)
