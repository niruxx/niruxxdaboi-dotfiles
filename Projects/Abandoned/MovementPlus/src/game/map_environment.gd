class_name MapEnvironment
extends RefCounted
## Sky, sun and fog presets, picked per map by the worldspawn "_sky" key.

const PRESETS := {
	"day": {
		"sky_top": Color(0.18, 0.42, 0.85), "sky_horizon": Color(0.68, 0.8, 0.95),
		"ground": Color(0.32, 0.36, 0.42), "sun": Color(1.0, 0.96, 0.88), "sun_energy": 1.2,
		"sun_rotation": Vector3(-55.0, 35.0, 0.0), "fog": Color(0.7, 0.8, 0.92), "fog_density": 0.0015,
		"ambient": 0.9,
	},
	"sunset": {
		"sky_top": Color(0.2, 0.22, 0.5), "sky_horizon": Color(1.0, 0.55, 0.32),
		"ground": Color(0.3, 0.2, 0.25), "sun": Color(1.0, 0.7, 0.45), "sun_energy": 1.4,
		"sun_rotation": Vector3(-14.0, -60.0, 0.0), "fog": Color(0.95, 0.6, 0.45), "fog_density": 0.002,
		"ambient": 0.8,
	},
	"dusk": {
		"sky_top": Color(0.08, 0.07, 0.25), "sky_horizon": Color(0.62, 0.32, 0.6),
		"ground": Color(0.12, 0.1, 0.18), "sun": Color(0.75, 0.6, 1.0), "sun_energy": 0.9,
		"sun_rotation": Vector3(-22.0, 120.0, 0.0), "fog": Color(0.42, 0.3, 0.55), "fog_density": 0.0025,
		"ambient": 0.75,
	},
	"night": {
		"sky_top": Color(0.01, 0.02, 0.06), "sky_horizon": Color(0.08, 0.12, 0.25),
		"ground": Color(0.03, 0.03, 0.05), "sun": Color(0.55, 0.65, 1.0), "sun_energy": 0.6,
		"sun_rotation": Vector3(-60.0, 200.0, 0.0), "fog": Color(0.06, 0.08, 0.16), "fog_density": 0.003,
		"ambient": 0.6,
	},
}


## A node holding the WorldEnvironment and sun for a preset.
static func build(preset_name: String, shadows := true) -> Node3D:
	var p: Dictionary = PRESETS.get(preset_name, PRESETS.day)
	var root := Node3D.new()
	root.name = "Environment"

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = p.sky_top
	sky_material.sky_horizon_color = p.sky_horizon
	sky_material.ground_bottom_color = p.ground
	sky_material.ground_horizon_color = p.sky_horizon.darkened(0.2)
	sky_material.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = p.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.fog_enabled = true
	env.fog_light_color = p.fog
	env.fog_density = p.fog_density
	env.fog_sky_affect = 0.15
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = p.sun
	sun.light_energy = p.sun_energy
	sun.rotation_degrees = p.sun_rotation
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 250.0
	root.add_child(sun)
	return root
