class_name CharacterRoster
extends RefCounted

const SHADER_PATH: String = "res://assets/characters/fighter/p2_palette.gdshader"
const FIGHTER1_FRAMES_PATH: String = "res://assets/characters/fighter/fighter_frames.tres"
const FIGHTER2_FRAMES_PATH: String = "res://assets/characters/fighter2/fighter2_frames.tres"
const FIGHTER1_PORTRAIT_PATH: String = "res://assets/characters/fighter/frames/idle/idle_0.png"
const FIGHTER2_PORTRAIT_PATH: String = "res://assets/characters/fighter2/frames/idle/idle_0.png"

static var p1_character_id: String = "ryuji"
static var p2_character_id: String = "hikari"

static var characters: Array[Dictionary] = [
	{
		"id": "ryuji",
		"name": "RYUJI",
		"style": "Karaté de Rue",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": false,
		"hue_shift": 0.0,
		"accent": Color(0.92, 0.28, 0.28, 1.0),
		"power": 80,
		"speed": 75,
		"defense": 74,
	},
	{
		"id": "hikari",
		"name": "HIKARI",
		"style": "Street Kickboxing",
		"frames": FIGHTER2_FRAMES_PATH,
		"portrait": FIGHTER2_PORTRAIT_PATH,
		"use_shader": false,
		"hue_shift": 0.0,
		"accent": Color(0.98, 0.72, 0.24, 1.0),
		"power": 76,
		"speed": 92,
		"defense": 68,
	},
	{
		"id": "kenji",
		"name": "KENJI",
		"style": "Kickboxing Éclair",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": 0.42,
		"accent": Color(0.26, 0.72, 0.96, 1.0),
		"power": 74,
		"speed": 88,
		"defense": 66,
	},
	{
		"id": "raiden",
		"name": "RAIDEN",
		"style": "Kung-Fu Ombre",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": -0.22,
		"accent": Color(0.68, 0.42, 0.96, 1.0),
		"power": 88,
		"speed": 68,
		"defense": 78,
	},
	{
		"id": "kaze",
		"name": "KAZE",
		"style": "Viet Vo Dao",
		"frames": FIGHTER1_FRAMES_PATH,
		"portrait": FIGHTER1_PORTRAIT_PATH,
		"use_shader": true,
		"hue_shift": 0.24,
		"accent": Color(0.28, 0.86, 0.54, 1.0),
		"power": 68,
		"speed": 85,
		"defense": 85,
	},
]


static func get_index_by_id(char_id: String) -> int:
	for i: int in range(characters.size()):
		if String(characters[i]["id"]) == char_id:
			return i
	return 0


static func get_character(char_id: String) -> Dictionary:
	return characters[get_index_by_id(char_id)]


static func get_player_character(player_id: int) -> Dictionary:
	return get_character(p1_character_id if player_id == 1 else p2_character_id)


static func create_material_for(char_id: String) -> ShaderMaterial:
	var data: Dictionary = get_character(char_id)
	if not bool(data["use_shader"]):
		return null
	if not ResourceLoader.exists(SHADER_PATH):
		return null
	var shader_res: Resource = load(SHADER_PATH)
	if not (shader_res is Shader):
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader_res as Shader
	mat.set_shader_parameter("enabled", true)
	mat.set_shader_parameter("hue_shift", float(data["hue_shift"]))
	mat.set_shader_parameter("saturation_mult", 1.05)
	mat.set_shader_parameter("value_mult", 1.0)
	return mat


static func load_frames_for(char_id: String) -> SpriteFrames:
	var data: Dictionary = get_character(char_id)
	var frames_path: String = String(data["frames"])
	if ResourceLoader.exists(frames_path):
		var res: Resource = load(frames_path)
		if res is SpriteFrames:
			return res as SpriteFrames
	return null


static func load_portrait_for(char_id: String) -> Texture2D:
	var data: Dictionary = get_character(char_id)
	var portrait_path: String = String(data.get("portrait", FIGHTER1_PORTRAIT_PATH))
	if ResourceLoader.exists(portrait_path):
		var res: Resource = load(portrait_path)
		if res is Texture2D:
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = res as Texture2D
			atlas.region = Rect2(20, 10, 70, 62)
			return atlas
	return null
