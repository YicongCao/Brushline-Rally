extends RefCounted

var material := StandardMaterial3D.new()
var glare := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var spots: Array[MeshInstance3D] = []
var enhanced := true


func mount(body: Node3D) -> void:
	for spot: MeshInstance3D in spots:
		if is_instance_valid(spot): spot.free()
	for light: OmniLight3D in lamps:
		if is_instance_valid(light): light.free()
	spots.clear()
	lamps.clear()
	var lenses := body.find_children("BrakeLamp*","MeshInstance3D",true,false)
	if lenses.is_empty(): return
	material.albedo_color = Color("800d13")
	material.roughness = .18
	material.clearcoat_enabled = true
	material.clearcoat = .83
	material.emission_enabled = true
	material.emission = Color("ff110a")
	material.emission_energy_multiplier = .23
	for lens_mesh: MeshInstance3D in lenses: lens_mesh.material_override = material
	var lamp := lenses[0] as MeshInstance3D
	var transform := lamp.transform
	var parent := lamp.get_parent()
	while parent!=body and parent is Node3D:
		transform = parent.transform*transform
		parent = parent.get_parent()
	var bounds := transform*lamp.get_aabb()
	var strip := is_zero_approx(transform.origin.x)
	var lateral := bounds.size.x*.385 if strip else absf(transform.origin.x)
	var height := bounds.end.y-.023 if strip else bounds.get_center().y
	var lens := QuadMesh.new()
	lens.size = Vector2(1.88,.94)
	glare.shader = preload("res://assets/shaders/brake_glare.gdshader")
	for side: int in [-1,1]:
		var spot := MeshInstance3D.new()
		spot.name = "BrakeGlareLeft" if side<0 else "BrakeGlareRight"
		spot.mesh = lens
		spot.material_override = glare
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spot.position = Vector3(side*lateral,height,bounds.end.z+.049)
		spot.visible = false
		body.add_child(spot)
		spots.append(spot)
		var spill := OmniLight3D.new()
		spill.name = "BrakeReflectionLeft" if side<0 else "BrakeReflectionRight"
		spill.position = spot.position+Vector3(0,-.15,.32)
		spill.omni_range = 1.82
		spill.omni_attenuation = 1.28
		spill.light_color = Color("ff2516")
		spill.light_cull_mask = 32
		spill.light_volumetric_fog_energy = .35
		spill.visible = false
		body.add_child(spill)
		lamps.append(spill)


func update(pressure: float,allow_flare: bool) -> void:
	var strength := smoothstep(.025,.15,pressure)*lerpf(.68,1,pressure)
	var lit := strength>.001
	material.emission_energy_multiplier = .23+strength*4.3
	for light: OmniLight3D in lamps:
		light.visible = lit and enhanced
		light.light_energy = strength*.36
	for spot: MeshInstance3D in spots: spot.visible = lit and allow_flare and enhanced
	glare.set_shader_parameter("intensity",strength)
