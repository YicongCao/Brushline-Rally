class_name RallyVehicleAppearance
extends Resource

@export var visual_revision: String = "cinema-1"
@export var model_directory: String = "res://assets/screenprint/vehicles"
@export var lod_distances := Vector3(35,85,250)
const HIFI_VEHICLES := ["F160","R200","A240","I20","DELTA","EVO6","WRX","P7"]
const DETAILS := preload("res://scripts/visual/vehicle_details.gd")
static var material_cache: Dictionary = {}


static func build(definition: Resource) -> Node3D:
	var result := Node3D.new()
	result.name = "VehicleAppearance"
	var appearance: Resource = definition.appearance
	for level: int in range(3):
		var path: String = appearance.model_directory+"/"+definition.vehicle_id+"-lod%d.glb"%level
		if not ResourceLoader.exists(path):
			if level==0 and ResourceLoader.exists(definition.model_path):
				result.free()
				return load(definition.model_path).instantiate()
			continue
		var part: Node3D = load(path).instantiate()
		part.name = "LOD%d"%level
		result.add_child(part)
		_style(part,level,appearance.lod_distances)
		if level==0: DETAILS.install(part,definition,appearance.lod_distances.x)
	return result


static func _style(node: Node,level: int,distances: Vector3) -> void:
	if node is MeshInstance3D:
		var item := node as MeshInstance3D
		if str(item.name).begins_with("Outline_"):
			item.free()
			return
		item.visibility_range_begin = 0 if level==0 else distances[level-1]
		item.visibility_range_end = distances[level] if level<2 else 0
		item.visibility_range_begin_margin = 0
		item.visibility_range_end_margin = 0
		var vehicle := distances!=Vector3.ZERO
		for index: int in range(item.mesh.get_surface_count()):
			var original := item.mesh.surface_get_material(index) as StandardMaterial3D
			if original==null: continue
			var label := original.resource_name.to_lower().get_slice(".",0)
			var key := str(vehicle)+label+original.albedo_color.to_html()
			if not material_cache.has(key):
				material_cache[key] = _material(original.albedo_color,label,vehicle)
			item.set_surface_override_material(index,material_cache[key])
			if label=="glass": item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children(): _style(child,level,distances)


static func _material(color: Color,label: String,vehicle: bool) -> Material:
	var material := ShaderMaterial.new()
	if vehicle and label=="glass":
		material.shader = preload("res://assets/shaders/auto_glass.gdshader")
		return material
	var metal := label in ["chrome","metal","satin"]
	var paint := vehicle and label in ["paint","white","accent","navy","blue","plum","scarlet","teal","sun","cyan","ivory","yellow"]
	var lamp := vehicle and label in ["led","lamp","red","orange"]
	material.shader = preload("res://assets/shaders/hifi_vehicle.gdshader")
	material.set_shader_parameter("paint",color)
	material.set_shader_parameter("metal",.87 if metal else (.24 if paint else .0))
	material.set_shader_parameter("gloss",.87 if paint or lamp else .07)
	material.set_shader_parameter("roughness_amount",.21 if paint or metal or lamp else .73)
	material.set_shader_parameter("body_panel",paint)
	if paint: material.set_shader_parameter("grit",preload("res://assets/cinema/gravelly_sand_diff.jpg"))
	if lamp: material.set_shader_parameter("emissive",1.65 if label in ["led","lamp"] else .22)
	return material


static func mount(body: Node3D,name_id: String,fallback: Vector3) -> Vector3:
	var target := body.find_child(name_id,true,false) as Node3D
	if target==null: return fallback
	var point := target.position
	var parent := target.get_parent()
	while parent!=body and parent is Node3D:
		point=(parent as Node3D).transform*point
		parent=parent.get_parent()
	return point
