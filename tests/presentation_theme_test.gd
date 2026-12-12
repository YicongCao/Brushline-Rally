extends "res://tests/test_suite.gd"


func _run() -> void:
	for id: String in RallyContentCatalog.STAGES:
		var scene: Node3D = load("res://scenes/stages/sunset_ridge.tscn").instantiate()
		scene.get_node("Stage").definition = RallyContentCatalog.stage(id)
		scene.vehicle_definition = RallyContentCatalog.vehicle("WRX")
		root.add_child(scene)
		await ticks(2)
		paused = false
		var sun: DirectionalLight3D = scene.get_node("Sun")
		var direction: Vector3 = scene.presentation.atmosphere.sun_direction
		var sky: ShaderMaterial = scene.presentation.environment.sky.sky_material
		check(sun.global_basis.z.is_equal_approx(direction) and sky.get_shader_parameter("sun_direction").is_equal_approx(direction),id+" sky and shadows share the actual light direction")
		check(sky.get_shader_parameter("sky_photo") is Texture2D and sky.get_shader_parameter("sky_calibration").x>0,id+" loads a calibrated HDR panorama")
		check(scene.presentation.atmosphere.near_clouds.is_empty() and scene.presentation.atmosphere.far_clouds.is_empty(),id+" no legacy cloud meshes intersect the panorama")
		check(scene.game_hud.accent==scene.presentation.camera_rig.racing_display.accent,id+" cockpit and HUD share the stage color")
		_check_lighting(scene,id)
		var before: float = sky.get_shader_parameter("cloud_drift")
		scene.presentation.update(.6)
		check(float(sky.get_shader_parameter("cloud_drift"))>before,id+" cloud banks drift in the running scene")
		paused = true
		before = sky.get_shader_parameter("cloud_drift")
		scene.presentation.update(.6)
		check(is_equal_approx(float(sky.get_shader_parameter("cloud_drift")),before),id+" cloud drift pauses with the race")
		paused = false
		if id == "sunset_ridge":
			check(rad_to_deg(asin(direction.y)) > 8 and rad_to_deg(asin(direction.y)) < 16,"Sunset uses low oblique light for long shadows")
			check(sun.light_color.r > sun.light_color.b and scene.presentation.environment.ambient_light_color.b > scene.presentation.environment.ambient_light_color.r,"Sunset combines warm direct light with cooler shade")
		elif id == "sunlit_cape":
			var sea := scene.presentation.scenery.dressing.get_node("CoastalOcean") as MeshInstance3D
			check(sea.material_override.get_shader_parameter("sun_direction").is_equal_approx(direction),"Ocean glints use the actual coastal sun")
			var rails: Array = scene.presentation.scenery.dressing.find_children("Guardrail*","MeshInstance3D",true,false)
			var collisions: StaticBody3D = scene.presentation.scenery.get_node("CombinedGuardrails")
			check(rails.size()>0 and rails.size()<collisions.get_child_count(),"Guardrail details are batched independently from collision shapes")
		elif id=="misty_highlands":
			var environment: Environment = scene.presentation.environment
			check(environment.fog_enabled and environment.fog_height < scene.generator.route.points[0].y,"Morning mist occupies the lower valley")
			check(environment.fog_density <= .0007 and direction.y > 0,"Morning mist retains nearby road visibility and daylight")
			var dressing: Node3D = scene.presentation.scenery.dressing
			check(dressing.find_child("CliffLookout",true,false)!=null and dressing.find_child("CliffDebris*",true,false)!=null,"Highland crowds have raised decks and shoulders carry loose stone")
		scene.free()
		await process_frame
	finish()


func _check_lighting(scene: Node3D,id: String) -> void:
	var environment: Environment = scene.presentation.environment
	var enhanced := RenderingServer.get_current_rendering_method()=="forward_plus"
	var banks: Array = scene.presentation.scenery.dressing.find_children("MistBank*","FogVolume",true,false)
	check((banks.size()>1)==enhanced and environment.volumetric_fog_density>0,id+" local mist follows renderer capabilities")
	if enhanced:
		check(banks[0].material.density_texture is NoiseTexture3D and banks[0].material==banks[1].material,id+" banks share a textured density field")
	scene.preferences.set_value("low_detail",true)
	scene.preferences.set_value("lens_flare",false)
	scene._apply_preferences()
	scene.vehicle.command.brake = .8
	scene.presentation.update(.016)
	var lights: RefCounted = scene.presentation.car_style.brake_lights
	check(not environment.ssao_enabled and not environment.glow_enabled and not environment.volumetric_fog_enabled and not environment.ssr_enabled,id+" low detail disables costly lighting")
	check(not lights.enhanced and lights.material.emission_energy_multiplier>1,id+" low detail retains working brake lenses")
	scene.preferences.set_value("low_detail",false)
	scene._apply_preferences()
	scene.presentation.update(.016)
	check(environment.glow_bloom>0 and environment.glow_enabled==enhanced and environment.ssao_enabled==enhanced and environment.volumetric_fog_enabled==enhanced,id+" restoring detail reactivates supported effects")
	check(lights.lamps[0].visible==enhanced and not lights.spots[0].visible,id+" lens preference leaves reflected light independent")
	scene.preferences.set_value("lens_flare",true)
	scene._apply_preferences()
	scene.presentation.update(.016)
	check(lights.spots[0].visible==enhanced,id+" enabling flare restores rear glare on supported renderers")
	scene.vehicle.command.brake = 0
