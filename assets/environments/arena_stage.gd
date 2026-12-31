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

	_apply_stage_audio_and_props(stage_id)


func _apply_stage_audio_and_props(stage_id: String) -> void:
	var stage: Dictionary = StageConfig.get_stage(stage_id)

	# 1. Musique de combat propre à chaque map
	var music_node: Node = get_parent().get_node_or_null("BattleMusic")
	if music_node is AudioStreamPlayer:
		var music_player: AudioStreamPlayer = music_node as AudioStreamPlayer
		var music_path: String = String(stage.get("music", ""))
		if not music_path.is_empty() and ResourceLoader.exists(music_path):
			var loaded_music: Resource = load(music_path)
			if loaded_music is AudioStream:
				music_player.volume_db = float(stage.get("music_volume_db", -6.0))
				if music_player.stream != loaded_music:
					music_player.stop()
					music_player.stream = loaded_music as AudioStream
					music_player.play()
				elif not music_player.playing:
					music_player.play()

	# 2. Ambiance sonore subtile propre à chaque map (vent dojo vs néons/nuit ruelle)
	var amb_node: Node = get_parent().get_node_or_null("StageAmbience")
	if amb_node is AudioStreamPlayer:
		var amb_player: AudioStreamPlayer = amb_node as AudioStreamPlayer
		var amb_path: String = String(stage.get("ambience", ""))
		if not amb_path.is_empty() and ResourceLoader.exists(amb_path):
			var loaded_amb: Resource = load(amb_path)
			if loaded_amb is AudioStream:
				amb_player.volume_db = float(stage.get("ambience_volume_db", -18.0))
				amb_player.stop()
				amb_player.stream = loaded_amb as AudioStream
				amb_player.play()

	# 3. Props interactifs (bois au Dojo vs métal/acier dans la Ruelle Nocturne)
	var hit_stream: AudioStream = _load_audio(String(stage.get("prop_hit_sfx", "")))
	var break_stream: AudioStream = _load_audio(String(stage.get("prop_break_sfx", "")))
	var prop_tint: Color = stage.get("prop_tint", Color.WHITE) as Color
	var splinter_color: Color = stage.get("splinter_color", Color(0.76, 0.52, 0.28, 1.0)) as Color

	var actors_node: Node = get_parent().get_node_or_null("Actors")
	if actors_node != null:
		for child: Node in actors_node.get_children():
			if child is BreakableProp:
				(child as BreakableProp).apply_stage_style(hit_stream, break_stream, prop_tint, splinter_color)


func _load_audio(path: String) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	return res as AudioStream if res is AudioStream else null


func _apply_selected_fighters() -> void:
	CharacterRoster.ensure_loaded()
	_apply_fighter_visual("Actors/Player1", CharacterRoster.p1_character_id)
	_apply_fighter_visual("Actors/Player2", CharacterRoster.p2_character_id)


func _apply_fighter_visual(player_path: String, char_id: String) -> void:
	var player_node: Node = get_parent().get_node_or_null(player_path)
	if player_node == null:
		return
	var char_res: CharacterData = CharacterRoster.get_character_resource(char_id)
	if char_res != null and player_node.has_method("apply_character_data"):
		player_node.call("apply_character_data", char_res)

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
