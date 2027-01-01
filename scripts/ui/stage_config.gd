class_name StageConfig
extends RefCounted

const STAGE_DOJO: String = "dojo_sunset"
const STAGE_STREET: String = "street_night"

static var selected_stage_id: String = STAGE_DOJO

static var stages: Array[Dictionary] = [
	{
		"id": STAGE_DOJO,
		"label": "Dojo Crépuscule",
		"texture": "res://assets/environments/arena_dojo_sunset.png",
		"music": "res://assets/music/before_the_final_strike.mp3",
		"music_volume_db": -6.0,
		"ambience": "res://assets/sounds/ambience_dojo.wav",
		"ambience_volume_db": -17.0,
		"prop_hit_sfx": "res://assets/sounds/prop_hit.wav",
		"prop_break_sfx": "res://assets/sounds/prop_break.wav",
		"prop_tint": Color(1.0, 1.0, 1.0, 1.0),
		"splinter_color": Color(0.76, 0.52, 0.28, 1.0),
	},
	{
		"id": STAGE_STREET,
		"label": "Ruelle Nocturne",
		"texture": "res://assets/environments/arena_street_night.png",
		"music": "res://assets/music/street_night_battle.mp3",
		"music_volume_db": -8.0,
		"ambience": "res://assets/sounds/ambience_street_night.wav",
		"ambience_volume_db": -19.0,
		"prop_hit_sfx": "res://assets/sounds/prop_metal_hit.wav",
		"prop_break_sfx": "res://assets/sounds/prop_metal_break.wav",
		"prop_tint": Color(0.62, 0.74, 0.88, 1.0),
		"splinter_color": Color(0.72, 0.84, 0.96, 1.0),
	},
]


static func get_stage_index(stage_id: String) -> int:
	for i: int in range(stages.size()):
		if String(stages[i]["id"]) == stage_id:
			return i
	return 0


static func get_stage(stage_id: String) -> Dictionary:
	return stages[get_stage_index(stage_id)]


static func get_selected_stage() -> Dictionary:
	return stages[get_stage_index(selected_stage_id)]
