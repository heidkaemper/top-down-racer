class_name WorldLook
extends RefCounted
## Diorama lighting, one mood per world.

const SUN_POS := Vector3(-34, 20, 8)

const MOODS := {
	"track": {"sun": Color("#ffd7a8"), "energy": 1.9, "ambient": Color("#b4c4ff"), "ambient_energy": 0.5,
		"bg": Color("#ffd3a8"), "exposure": 1.0, "saturation": 1.15, "contrast": 1.03},
	"desert": {"sun": Color("#ffe6b8"), "energy": 2.0, "ambient": Color("#ffcf96"), "ambient_energy": 0.45,
		"bg": Color("#ffdca8"), "exposure": 0.88, "saturation": 1.2, "contrast": 1.1},
	"volcano": {"sun": Color("#ffcdb0"), "energy": 1.6, "ambient": Color("#7d7aa0"), "ambient_energy": 0.5,
		"bg": Color("#6a3a40"), "exposure": 1.0, "saturation": 1.05, "contrast": 1.06, "sky_top": Color("#2a1c26")},
	"forest": {"sun": Color("#e3ecff"), "energy": 1.2, "ambient": Color("#7fa3c4"), "ambient_energy": 0.45,
		"bg": Color("#9fb9b4"), "exposure": 0.9, "saturation": 0.95, "contrast": 1.02},
}


static func create(world := "track") -> Node3D:
	var mood: Dictionary = MOODS.get(world, MOODS["track"])
	var root := Node3D.new()
	root.name = "WorldLook"
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = mood["sun"]
	sun.light_energy = mood["energy"]
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_blur = 1.5
	root.add_child(sun)
	sun.look_at_from_position(SUN_POS, Vector3.ZERO, Vector3.UP)
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = environment(world)
	root.add_child(we)
	return root


## top-down view, plain background
static func environment(world := "track") -> Environment:
	var mood: Dictionary = MOODS.get(world, MOODS["track"])
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = mood["bg"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = mood["ambient"]
	env.ambient_light_energy = mood["ambient_energy"]
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = mood["exposure"]
	env.adjustment_enabled = true
	env.adjustment_saturation = mood["saturation"]
	env.adjustment_contrast = mood["contrast"]
	return env


## chase camera only: sky gradient and horizon fog
static func chase_environment(world := "track") -> Environment:
	var env := environment(world)
	var mood: Dictionary = MOODS.get(world, MOODS["track"])
	_add_sky_and_fog(env, mood["bg"], mood.get("sky_top", mood["bg"].lerp(Color("#6fa8ff"), 0.5)))
	return env


const FOG_BEGIN := 70.0
const FOG_END := 220.0


static func _add_sky_and_fog(env: Environment, horizon: Color, top: Color) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_horizon_color = horizon
	sky_mat.sky_top_color = top
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = horizon.darkened(0.3)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = horizon
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_sky_affect = 0.0
