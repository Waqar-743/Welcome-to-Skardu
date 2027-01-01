class_name GameSky extends Node3D
## Local solar time, with separate latitudes and seasons for the two stages.

signal night_changed(amount: float)

const LAT := 0.6160
const DECL := -0.2007          ## 20 October

var sun := DirectionalLight3D.new()
var env := Environment.new()
var _mat := ShaderMaterial.new()
var _applied := -99.0


func _ready() -> void:
	sun.shadow_bias = 0.10
	sun.shadow_normal_bias = 1.6
	add_child(sun)
	_mat.shader = load("res://world/sky.gdshader")
	_mat.set_shader_parameter("detail_tex", load(World.data_path("detail.png")))
	if World.deosai and ResourceLoader.exists(World.data_path("cumulus.webp")):
		_mat.set_shader_parameter("cloud_bank", load(World.data_path("cumulus.webp")))
		_mat.set_shader_parameter("alpine", true)
	var sky := Sky.new()
	sky.sky_material = _mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	# Compatibility clamps the scene target before the AgX post pass.
	# Stretch its shoulder without scaling the road and shaded midtones.
	env.tonemap_exposure = 1.49
	env.adjustment_enabled = true
	env.adjustment_saturation = Settings.COLOUR
	var curve := Gradient.new()
	curve.offsets = PackedFloat32Array([0., .23, .46, .62, .73, .81, 1.])
	curve.colors = PackedColorArray([
		# Slightly cool shadows and warm highlights, as in evening photographs.
		Color.BLACK, Color(.176,.180,.190), Color(.436,.432,.426), Color(.656,.648,.632),
		Color(.850,.838,.812), Color(.975,.966,.945), Color.WHITE
	])
	var correction := GradientTexture1D.new()
	correction.gradient = curve
	env.adjustment_color_correction = correction
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	World.quality_changed.connect(_quality)
	Weather.changed.connect(func(_mode: StringName) -> void: _apply())
	_quality(World.quality)
	_apply()


func _quality(q: int) -> void:
	# Browser: always the same single shadow layer. A second one draws the town again, and switching the kind of
	# shadow makes the browser prepare every shader again (a freeze of two to four seconds).
	var web := OS.has_feature("web")
	sun.shadow_enabled = q > 0 or web
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if web else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [28.0, 70.0, 130.0][q] if web else [50.0, 110.0, 220.0][q]


## Direction towards the sun on the map, for shaders that shade slopes themselves.
static func sun_flat(hour: float) -> Vector2:
	var l := solar_vector(hour)
	return Vector2(l.x, l.z).normalized()


static func solar_vector(hour: float) -> Vector3:
	var ha := (hour - 12.0) * PI / 12.0
	var lat := deg_to_rad(float(World.map_data.latitude)) if World.deosai else LAT
	var decl := Settings.DEOSAI_DECLINATION if World.deosai else DECL
	var up := sin(lat) * sin(decl) + cos(lat) * cos(decl) * cos(ha)
	var east := -cos(decl) * sin(ha)
	var south := sin(lat) * cos(decl) * cos(ha) - cos(lat) * sin(decl)
	return Vector3(east, up, south)


func _process(dt: float) -> void:
	if World.day_length_minutes > 0.0:
		World.time_of_day = fposmod(World.time_of_day + dt * 24.0 / (World.day_length_minutes * 60.0), 24.0)
	if absf(World.time_of_day - _applied) > 0.02:
		_apply()


func _apply() -> void:
	_applied = World.time_of_day
	var direction := solar_vector(_applied)
	var up := direction.y
	var east := direction.x
	var south := direction.z
	var day := smoothstep(-0.10, 0.12, up)
	var low := 1.0 - smoothstep(0.02, 0.38, up)
	var dusk := low * day
	var moon := up < -0.05
	var l := Vector3(-0.4, 0.75, 0.5) if moon else Vector3(east, maxf(up, 0.03), south)
	sun.look_at_from_position(Vector3.ZERO, -l.normalized(), Vector3.UP)
	sun.light_color = Color(0.55, 0.68, 1.0) if moon else Color(1.0, 0.925, 0.806).lerp(Color(1.0, 0.606, 0.294), low)
	sun.light_energy = 0.30 * smoothstep(0.05, 0.16, -up) if moon else lerpf(Settings.SUN_ENERGY, 2.32, Weather.wetness + Weather.snow) * smoothstep(-0.05, 0.16, up)
	var zen := Color(0.012, 0.022, 0.055).lerp(Color(0.19, 0.38, 0.65), day)
	var hor := Color(0.03, 0.05, 0.10).lerp(Color(0.74, 0.81, 0.90), day).lerp(Color(0.96, 0.60, 0.38), dusk * 0.29)
	_mat.set_shader_parameter("zenith", zen)
	_mat.set_shader_parameter("horizon_col", hor)
	_mat.set_shader_parameter("sun_col", Color.BLACK if moon else sun.light_color)
	_mat.set_shader_parameter("cloud_col", Color(0.05, 0.06, 0.09).lerp(Color(0.97, 0.97, 0.98), day).lerp(Color(1.0, 0.70, 0.52), dusk * 0.7))
	_mat.set_shader_parameter("stars", 1.0 - day)
	env.fog_light_color = hor.lerp(zen, 0.36)
	env.ambient_light_color = Color(0.20, 0.27, 0.45).lerp(Color(0.743, 0.839, 0.982), day)
	var storm := Weather.wetness
	var cloud := storm + Weather.snow
	_mat.set_shader_parameter("wetness", storm)
	_mat.set_shader_parameter("snow_cover", Weather.snow)
	env.fog_density = lerpf(Settings.HAZE, .000118, cloud) + .000001 * Weather.snow
	env.fog_sun_scatter = Settings.SUN_SCATTER * (1.0 - cloud) * day
	env.fog_light_color = env.fog_light_color.lerp(Color(.421,.47,.526), storm).lerp(Color(.67,.71,.76), Weather.snow)
	sun.light_energy *= 1.0 - cloud * .82
	sun.light_color = sun.light_color.lerp(Color(.91,.94,1), cloud)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(.9,.92,.94), cloud)
	env.ambient_light_energy = lerpf(Settings.SKY_FILL, 1.18, cloud) - .12 * storm + .01 * Weather.snow
	if World.deosai:
		env.fog_density = lerpf(Settings.DEOSAI_HAZE, Settings.DEOSAI_STORM_HAZE, cloud)
		env.fog_light_color = Color(.54,.674,.825).lerp(Color(.465,.515,.56),storm).lerp(Color(.69,.74,.8),Weather.snow)
		env.fog_sun_scatter *= .41
		sun.light_color = sun.light_color.lerp(Color(.997,.97,.92), (1.-cloud)*day)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(.718,.829,1.),(1.-cloud)*day)
	night_changed.emit(1.0 - smoothstep(-0.02, 0.10, up))
