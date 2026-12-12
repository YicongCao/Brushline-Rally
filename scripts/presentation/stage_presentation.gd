class_name RallyStagePresentation
extends RefCounted

static var mist_texture: NoiseTexture3D

var scenery := RallyStageScenery.new()
var atmosphere := RallySampleAtmosphere.new()
var car_style := RallySampleCar.new()
var flare := RallySampleFlare.new()
var environment: Environment
var scene: Node3D
var previous_msaa: int = 0
var previous_screen_aa: int = 0
var elapsed: float = 0
var camera_rig := RallyCameraRig.new()
var checkpoints := RallyCheckpointMarkers.new()
var tire_marks := RallyTireMarks.new()
var sky_life := RallySkyLife.new()
var tail_streaks := RallyTailStreaks.new()
var road_posts := RallyBreakablePosts.new()
var welcome: Array[Node3D]=[]


func build(owner_scene: Node3D) -> void:
	scene = owner_scene
	scene.add_child(scenery)
	scenery.build(scene.generator)
	scene.add_child(road_posts)
	road_posts.build(scenery,scene.vehicle)
	scene.add_child(sky_life)
	sky_life.build(scenery)
	checkpoints.build(scene,scenery.route,scene.session.gates)
	_build_service_and_welcome()
	tire_marks.build(scene)
	scene.vehicle.reset_completed.connect(tire_marks.break_trails)
	atmosphere.sun_direction = Vector3(-.6,.4,-.6).normalized()
	scenery.dressing.add_child(atmosphere.cloud_root)
	car_style.build(scene.vehicle,scene.vehicle_definition)
	if scene.generator.definition.environment_id=="highland":
		for side: float in [-1,1]:
			var lamp := SpotLight3D.new()
			lamp.name="Headlight"+str(side)
			lamp.position=Vector3(side*.65,.15,-scene.vehicle.config.body_size.z*.5-.25)
			lamp.rotation_degrees.x=-5
			lamp.light_color=Color("ffe6ad")
			lamp.light_energy=10.0
			lamp.spot_range=65
			lamp.spot_angle=32
			lamp.spot_attenuation=.6
			lamp.shadow_enabled=side<0
			scene.vehicle.add_child(lamp)
	tail_streaks.build(scene,scene.vehicle.config.body_size,scene.vehicle_definition.vehicle_id if scene.vehicle_definition!=null else "A240",car_style.body)
	scene.vehicle.reset_completed.connect(tail_streaks.clear)
	camera_rig.definition = scene.vehicle_definition
	camera_rig.appearance_body = car_style.body
	camera_rig.build(scene.camera)
	camera_rig.racing_display.accent = RallyHUD.stage_color(scene.generator.definition)
	scene.vehicle.reset_completed.connect(camera_rig.reset)
	scene.controls.view_reset_requested.connect(camera_rig.reset)
	flare.build(scene.camera)
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/sample_sky.gdshader")
	material.set_shader_parameter("painted_banks",true)
	material.set_shader_parameter("cloud_atlas",preload("res://assets/sky/comic/cloud-banks.png"))
	material.set_shader_parameter("cloud_drift",0.0)
	material.set_shader_parameter("sun_direction",atmosphere.sun_direction)
	sky.sky_material = material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b8c5e2")
	environment.ambient_light_energy = 0.52
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.fog_enabled = true
	environment.fog_light_color = Color("b6b8d5")
	environment.fog_light_energy = 0.75
	environment.fog_density = 0.00065
	environment.fog_sky_affect = 0.0
	environment.ssao_radius = 1.25
	environment.ssao_intensity = 2.2
	environment.ssao_power = 1.45
	environment.ssao_detail = .68
	environment.ssao_light_affect = .42
	environment.ssao_sharpness = .92
	environment.tonemap_exposure = .94
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_intensity = .47
	environment.glow_strength = .95
	environment.glow_bloom = .025
	environment.glow_hdr_threshold = 1.16
	environment.glow_hdr_scale = 1.38
	environment.glow_hdr_luminance_cap = 5.8
	environment.fog_sun_scatter = .27
	environment.fog_aerial_perspective = .32
	environment.ssr_max_steps = 40
	environment.ssr_depth_tolerance = .24
	_apply_biome(material)
	_build_mist(scene.generator.definition.environment_id)
	set_quality(false)
	scene.get_node("WorldEnvironment").environment = environment
	var sun: DirectionalLight3D = scene.get_node("Sun")
	sun.directional_shadow_max_distance = 150
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = .55
	sun.shadow_bias = .035
	sun.shadow_blur = 1.3
	scene.camera.far = 6200
	scene.camera.fov = 62
	previous_msaa = scene.get_viewport().msaa_3d
	previous_screen_aa = scene.get_viewport().screen_space_aa
	scene.get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	scene.get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


func set_quality(low: bool) -> void:
	var enhanced := not low and RenderingServer.get_current_rendering_method()=="forward_plus"
	environment.ssao_enabled = enhanced
	environment.glow_enabled = enhanced
	environment.ssr_enabled = enhanced and scene.generator.definition.environment_id in ["highland","coast"]
	environment.volumetric_fog_enabled = enhanced
	car_style.brake_lights.enhanced = enhanced


func _build_mist(biome: String) -> void:
	var density := float({"autumn":.00073,"coast":.00036,"highland":.0012,"desert":.00064}.get(biome,.00054))
	environment.volumetric_fog_density = density
	environment.volumetric_fog_albedo = environment.fog_light_color.lerp(Color.WHITE,.4)
	environment.volumetric_fog_length = 168 if biome=="highland" else 132
	environment.volumetric_fog_detail_spread = 2.2
	environment.volumetric_fog_anisotropy = .57 if biome=="autumn" else .4
	environment.volumetric_fog_ambient_inject = .44
	environment.volumetric_fog_sky_affect = .26
	environment.volumetric_fog_temporal_reprojection_amount = .74
	if biome=="highland":
		environment.glow_bloom = .045
		environment.glow_hdr_threshold = .92
	if RenderingServer.get_current_rendering_method()!="forward_plus": return
	if mist_texture==null:
		var turbulence := FastNoiseLite.new()
		turbulence.seed = 372
		turbulence.frequency = .081
		turbulence.fractal_octaves = 4
		mist_texture = NoiseTexture3D.new()
		mist_texture.width = 64
		mist_texture.height = 24
		mist_texture.depth = 64
		mist_texture.noise = turbulence
	var haze := FogMaterial.new()
	haze.albedo = environment.volumetric_fog_albedo
	haze.density_texture = mist_texture
	haze.density = density*13.5
	haze.edge_fade = 1.75
	var route := scenery.route
	var stride := 146 if biome=="highland" else 212
	for station: int in range(78,int(route.length),stride):
		var bank := FogVolume.new()
		bank.name = "MistBank%d"%station
		bank.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		bank.size = Vector3(126,32,144) if biome=="highland" else Vector3(97,16,120)
		bank.rotation.y = station*.047
		bank.material = haze
		var side := -1.0 if biome=="coast" else signf(sin(station*.016))
		if biome=="highland" and absf(route.definition.mountain_side_at(station))>.1:
			side = -signf(route.definition.mountain_side_at(station))
		bank.position = route.position_at(station)+route.rights[route.index_at(station)]*side*33
		bank.position.y -= 6.5 if biome=="highland" else 1.8
		scenery.dressing.add_child(bank)


func update(dt: float,drive_camera: bool = true) -> void:
	checkpoints.update(scene.session.next_gate)
	checkpoints.advance(dt,scene.camera.global_position)
	if not scene.get_tree().paused:
		elapsed += dt
		# Slow bank drift; update only twice per second to amortize sky radiance updates.
		if int(elapsed*2)!=int((elapsed-dt)*2):
			environment.sky.sky_material.set_shader_parameter("cloud_drift",elapsed*.00035)
		sky_life.advance(dt,scene.session.progress)
		for i: int in range(welcome.size()):
			for arm_id: String in ["FlagArm","CheerArm"]:
				var arm := welcome[i].find_child(arm_id,true,false) as Node3D
				if arm!=null: arm.rotation.z=sin(elapsed*2.4+i)*.24
		tail_streaks.update(scene.vehicle.get_global_transform_interpolated(),scene.vehicle.linear_velocity.length(),dt,scene.camera)
	if drive_camera: camera_rig.update(scene.camera,scene.vehicle,scene.camera_mode,scene.preferences.values.camera_motion,scene.get_tree().paused,dt,scene.controls.look_vector())
	for i: int in range(scenery.foliage.animated_arms.size()):
		scenery.foliage.animated_arms[i].rotation.z = sin(elapsed*2.4+i)*0.2
	for devil: MeshInstance3D in scenery.dust_devils:
		devil.rotation.y += dt*float(devil.get_meta("spin"))
	for boat: Dictionary in scenery.sailboats:
		boat.node.position = boat.origin+boat.direction*fmod(elapsed*.65,600.0)+Vector3.UP*sin(elapsed*1.2)*.12
	car_style.brake_lights.update(scene.vehicle.command.brake,flare.enabled)
	flare.update(scene.camera,atmosphere.sun_direction,scene.generator.definition.environment_id!="highland",dt)


func dispose() -> void:
	if is_instance_valid(scene) and scene.is_inside_tree():
		scene.get_viewport().msaa_3d = previous_msaa
		scene.get_viewport().screen_space_aa = previous_screen_aa


func _apply_biome(sky: ShaderMaterial) -> void:
	var biome: String = scene.generator.definition.environment_id
	var sun: DirectionalLight3D = scene.get_node("Sun")
	var palette: Array[Color]
	var cloud_light := Color("fff3d9")
	var cloud_shadow := Color("bdc9cd")
	if biome=="autumn":
		sky.set_shader_parameter("sky_photo",load("res://assets/cinema/qwantani_sunset_puresky.hdr"))
		sky.set_shader_parameter("sky_calibration",Vector3(.5996,6.15,1.0))
		sky.set_shader_parameter("sky_gain",Vector3(.38,.224,.15))
		sky.set_shader_parameter("ground_bounce",Vector3(.09,.064,.044))
		palette = [Color("ffca86"),Color("ed9aa9"),Color("487dc4")]
		var forward: Vector3 = scene.generator.route.tangent_at(430)
		forward.y = 0
		var horizontal: Vector3 = forward.normalized().rotated(Vector3.UP,deg_to_rad(-65))
		atmosphere.sun_direction = horizontal*cos(deg_to_rad(12.5))+Vector3.UP*sin(deg_to_rad(12.5))
		sun.light_color = Color("ffd59d")
		sun.light_energy = 1.92
		environment.ambient_light_color = Color("a7bedb")
		environment.ambient_light_energy = .64
		environment.fog_light_color = Color("f0c4a3")
		environment.fog_density = .0014
		cloud_light = Color("ffe6ac")
		cloud_shadow = Color("a18abd")
	elif biome=="desert":
		sky.set_shader_parameter("sky_photo",load("res://assets/cinema/qwantani_late_afternoon_puresky.hdr"))
		sky.set_shader_parameter("sky_calibration",Vector3(.6001,19.16,1.0))
		sky.set_shader_parameter("sky_gain",Vector3(.78,.68,.6))
		sky.set_shader_parameter("ground_bounce",Vector3(.23,.125,.064))
		palette = [Color("ffb36b"),Color("8fd0dc"),Color("2c7cc9")]
		var forward: Vector3 = scene.generator.route.tangent_at(minf(600,scene.generator.route.length*.5))
		forward.y = 0
		var horizontal: Vector3 = forward.normalized().rotated(Vector3.UP,deg_to_rad(115))
		atmosphere.sun_direction=horizontal*cos(deg_to_rad(17))+Vector3.UP*sin(deg_to_rad(17))
		sun.light_color=Color("ffdeaf")
		sun.light_energy=1.6
		environment.ambient_light_color=Color("c3cadf")
		environment.ambient_light_energy=.55
		environment.fog_light_color=Color("f3c497")
		environment.fog_density=.00112
		cloud_light=Color("ffe2b4")
		cloud_shadow=Color("c99a8c")
	elif biome=="coast":
		sky.set_shader_parameter("sky_photo",load("res://assets/cinema/kloofendal_48d_partly_cloudy_puresky.hdr"))
		sky.set_shader_parameter("sky_calibration",Vector3(.5947,48,.28))
		sky.set_shader_parameter("sky_gain",Vector3(.62,.73,.9))
		sky.set_shader_parameter("ground_bounce",Vector3(.085,.12,.13))
		palette = [Color("ffe8b0"),Color("8ddadf"),Color("278dca")]
		sun.light_color = Color("fff3d9")
		sun.light_energy = 1.55
		environment.ambient_light_color = Color("c9dce5")
		environment.fog_light_color = Color("d0e1dd")
		environment.fog_density = .00105
		atmosphere.sun_direction = Vector3(-.4,.78,-.48).normalized()
		var sea := scenery.dressing.get_node("CoastalOcean") as MeshInstance3D
		sea.material_override.set_shader_parameter("sun_direction",atmosphere.sun_direction)
	else:
		sky.set_shader_parameter("sky_photo",load("res://assets/cinema/qwantani_dusk_1_puresky.hdr"))
		sky.set_shader_parameter("sky_calibration",Vector3(.5942,4,0))
		sky.set_shader_parameter("sky_gain",Vector3(.25,.29,.36))
		sky.set_shader_parameter("ground_bounce",Vector3(.035,.05,.068))
		palette = [Color("f2754f"),Color("57477f"),Color("1b234c")]
		sun.light_color = Color("ffe5bb")
		sun.light_energy = .48
		sun.shadow_enabled=false
		environment.ambient_light_color = Color("b1c6e2")
		environment.ambient_light_energy = .5
		environment.fog_light_color = Color("b4cee2")
		environment.fog_light_energy = .57
		environment.fog_density = .00065
		environment.fog_height = scene.generator.route.points[0].y-12
		environment.fog_height_density = .005
		var morning := Vector3(.35,0,-.85).normalized()
		atmosphere.sun_direction = morning*cos(deg_to_rad(4))+Vector3.UP*sin(deg_to_rad(4))
		cloud_light = Color("ef946b")
		cloud_shadow = Color("544878")
	for backdrop: Node in scenery.dressing.get_children():
		if backdrop is MeshInstance3D and str(backdrop.name).begins_with("MountainLayer"):
			var painted := ShaderMaterial.new()
			painted.shader = preload("res://assets/shaders/anime_mountain.gdshader")
			painted.set_shader_parameter("rock_albedo",preload("res://assets/cinema/rock_face_03_diff.jpg"))
			painted.set_shader_parameter("rock_scale",.012)
			painted.set_shader_parameter("rock_strength",.48)
			painted.set_shader_parameter("sun_direction",atmosphere.sun_direction)
			painted.set_shader_parameter("layer",float(str(backdrop.name).trim_prefix("MountainLayer")))
			painted.set_shader_parameter("shade_color",Color("566273"))
			painted.set_shader_parameter("lit_color",Color("c7a380"))
			if biome=="highland":
				painted.set_shader_parameter("shade_color",Color("45546a"))
				painted.set_shader_parameter("lit_color",Color("97999c"))
			if biome=="coast":
				painted.set_shader_parameter("shade_color",Color("629ba4"))
				painted.set_shader_parameter("lit_color",Color("ede1bf"))
			backdrop.material_override = painted
	sun.basis = Basis.looking_at(-atmosphere.sun_direction,Vector3.UP)
	sky.set_shader_parameter("cloud_atlas_warmth",{"autumn":1.0,"desert":.55}.get(biome,.10))
	sky.set_shader_parameter("cloud_light",cloud_light)
	sky.set_shader_parameter("cloud_shadow",cloud_shadow)
	sky.set_shader_parameter("cloud_mid",cloud_light.lerp(cloud_shadow,.45))
	sky.set_shader_parameter("sun_direction",atmosphere.sun_direction)
	for i: int in range(3):
		var key: String = ["horizon_sun","horizon_away","zenith_color"][i]
		sky.set_shader_parameter(key,palette[i])
	for cloud: MeshInstance3D in atmosphere.near_clouds+atmosphere.far_clouds:
		var material := cloud.mesh.surface_get_material(0) as ShaderMaterial
		if material == null: continue
		material = material.duplicate()
		for i: int in range(3): material.set_shader_parameter(["horizon_sun","horizon_away","zenith_color"][i],palette[i])
		material.set_shader_parameter("cloud_shadow",cloud_shadow)
		material.set_shader_parameter("cloud_light",cloud_light)
		material.set_shader_parameter("sun_direction",atmosphere.sun_direction)
		cloud.mesh.surface_set_material(0,material)


func _build_service_and_welcome() -> void:
	var station := 1400.0 if scenery.generator.definition.environment_id=="highland" else scenery.route.length*.51
	var service := RallyScreenprintProps.add(scenery.dressing,"service_station",scenery.ground_at(station,-14))
	if service!=null: service.rotation.y=scenery.route.pose_at(station).basis.get_euler().y
	for i: int in range(13):
		var s := scenery.route.length-8-(i/2)*2.1
		var side := -1.0 if i%2==0 else 1.0
		var at := scenery.ground_at(s,side*(scenery.route.width_at(s)*.5+3.2))
		var person := RallyScreenprintProps.add(scenery.dressing,"marshal" if i==0 else "spectator",at)
		if person==null: continue
		person.rotation.y=scenery.route.pose_at(s).basis.get_euler().y+side*.65
		welcome.append(person)
