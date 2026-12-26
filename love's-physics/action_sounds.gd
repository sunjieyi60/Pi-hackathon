extends RefCounted
# Edited local foley, see tools/build_action_audio.py and actions/sources.json.
const VARIANTS := {
	"step_stone": [
		"actions/step_stone_0",
		"actions/step_stone_1",
		"actions/step_stone_2"
	],
	"land_stone": [
		"actions/land_stone_0",
		"actions/land_stone_1",
		"actions/land_stone_2"
	],
	"heavy_stone": [
		"actions/heavy_stone_0",
		"actions/heavy_stone_1",
		"actions/heavy_stone_2"
	],
	"step_wood": [
		"actions/step_wood_0",
		"actions/step_wood_1",
		"actions/step_wood_2"
	],
	"land_wood": [
		"actions/land_wood_0",
		"actions/land_wood_1",
		"actions/land_wood_2"
	],
	"heavy_wood": [
		"actions/heavy_wood_0",
		"actions/heavy_wood_1",
		"actions/heavy_wood_2"
	],
	"step_grass": [
		"actions/step_grass_0",
		"actions/step_grass_1",
		"actions/step_grass_2"
	],
	"land_grass": [
		"actions/land_grass_0",
		"actions/land_grass_1",
		"actions/land_grass_2"
	],
	"heavy_grass": [
		"actions/heavy_grass_0",
		"actions/heavy_grass_1",
		"actions/heavy_grass_2"
	],
	"step_snow": [
		"actions/step_snow_0",
		"actions/step_snow_1",
		"actions/step_snow_2"
	],
	"land_snow": [
		"actions/land_snow_0",
		"actions/land_snow_1",
		"actions/land_snow_2"
	],
	"heavy_snow": [
		"actions/heavy_snow_0",
		"actions/heavy_snow_1",
		"actions/heavy_snow_2"
	],
	"step_cloth": [
		"actions/step_cloth_0",
		"actions/step_cloth_1",
		"actions/step_cloth_2"
	],
	"land_cloth": [
		"actions/land_cloth_0",
		"actions/land_cloth_1",
		"actions/land_cloth_2"
	],
	"heavy_cloth": [
		"actions/heavy_cloth_0",
		"actions/heavy_cloth_1",
		"actions/heavy_cloth_2"
	],
	"jump": [
		"actions/jump_0",
		"actions/jump_1",
		"actions/jump_2"
	],
	"head": [
		"actions/head_0",
		"actions/head_1",
		"actions/head_2"
	],
	"lock": [
		"actions/lock_0",
		"actions/lock_1",
		"actions/lock_2"
	],
	"unlock": [
		"actions/unlock_0",
		"actions/unlock_1",
		"actions/unlock_2"
	],
	"wave": [
		"actions/wave_0",
		"actions/wave_1",
		"actions/wave_2"
	],
	"hook": [
		"actions/hook_0",
		"actions/hook_1",
		"actions/hook_2"
	],
	"release": [
		"actions/release_0",
		"actions/release_1",
		"actions/release_2"
	],
	"reel": [
		"actions/reel_0",
		"actions/reel_1",
		"actions/reel_2"
	],
	"hand": [
		"actions/hand_0",
		"actions/hand_1",
		"actions/hand_2"
	],
	"hand_release": [
		"actions/hand_release_0",
		"actions/hand_release_1",
		"actions/hand_release_2"
	],
	"spring": [
		"actions/spring_0",
		"actions/spring_1",
		"actions/spring_2"
	],
	"boost": [
		"actions/boost_0",
		"actions/boost_1",
		"actions/boost_2"
	],
	"pickup": [
		"actions/pickup_0",
		"actions/pickup_1",
		"actions/pickup_2"
	],
	"putdown": [
		"actions/putdown_0",
		"actions/putdown_1",
		"actions/putdown_2"
	],
	"throw": [
		"actions/throw_0",
		"actions/throw_1",
		"actions/throw_2"
	],
	"object_land": [
		"actions/object_land_0",
		"actions/object_land_1",
		"actions/object_land_2"
	],
	"collapse": [
		"actions/collapse_0",
		"actions/collapse_1",
		"actions/collapse_2"
	],
	"board": [
		"actions/board_0",
		"actions/board_1",
		"actions/board_2"
	],
	"death": [
		"actions/death_0",
		"actions/death_1",
		"actions/death_2"
	]
}
