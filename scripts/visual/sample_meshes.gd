class_name RallySampleMeshes
extends RefCounted

var tool := SurfaceTool.new()


func _init() -> void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func append(mesh: Mesh, transform: Transform3D, color: Color) -> void:
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for index: int in indices:
		tool.set_color(color.srgb_to_linear())
		tool.set_smooth_group(-1)
		tool.add_vertex(transform*vertices[index])


func box(size: Vector3, position: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	append(mesh,Transform3D(Basis.from_euler(rotation),position),color)


func cone(bottom: float, top: float, height: float, position: Vector3, color: Color, segments: int = 8) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = segments
	append(mesh,Transform3D(Basis.IDENTITY,position),color)


func ellipsoid(size: Vector3, position: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1
	mesh.height = 2
	mesh.radial_segments = 8
	mesh.rings = 3
	append(mesh,Transform3D(Basis.from_euler(rotation).scaled(size),position),color)


func beam(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius*0.65
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	var up := (b-a).normalized()
	var right := up.cross(Vector3.FORWARD).normalized()
	if right.length_squared() < 0.01: right = Vector3.RIGHT
	append(mesh,Transform3D(Basis(right,up,right.cross(up)),(a+b)*0.5),color)


func finish() -> ArrayMesh:
	tool.generate_normals()
	var mesh := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/screenprint_environment.gdshader")
	mesh.surface_set_material(0,material)
	return mesh


static func tree(variant: int, umbrella: bool, biome: String) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = variant*39+37
	var builder := RallySampleMeshes.new()
	var bark := Color("786958") if umbrella else Color("645246")
	var height := 7.5 if umbrella else 10.6+variant*1.2
	builder.tool.set_uv(Vector2(-1,0))
	builder.cone(.216,.022,height+.3,Vector3.UP*(height*.5-.15),bark,10)
	for root_index: int in range(5):
		var root := Vector3.RIGHT.rotated(Vector3.UP,root_index*TAU/5)
		builder.beam(Vector3.UP*.38,root*.48-Vector3.UP*.08,.092,bark)
	if umbrella:
		var palette := [Color("b56028"),Color("ce9438"),Color("98432a")]
		var crown: Color = palette[variant] if biome=="autumn" else Color("5a713c")
		for branch: int in range(19):
			var fraction := branch/19.0
			var radial := Vector3.RIGHT.rotated(Vector3.UP,branch*2.39996)
			var extent := rng.randf_range(1.5,2.0)*(1.0-.85*pow(fraction,3))
			var base := Vector3.UP*(2.0+4.6*fraction)
			var elbow := base+radial*extent*.55+Vector3.UP*rng.randf_range(.38,.84)
			var end := radial*extent+Vector3.UP*(4.2+fraction*3.9)
			builder.tool.set_uv(Vector2(-1,0))
			builder.beam(base,elbow,.079,bark)
			builder.beam(elbow,end,.05,bark)
			for fork: int in range(6):
				var axis := radial.rotated(Vector3.UP,fork*2.4)
				var tip := end+axis*rng.randf_range(.26,.74)+Vector3.UP*rng.randf_range(-.43,.65)
				builder.tool.set_uv(Vector2(-1,0))
				builder._branch(end.lerp(elbow,.31),tip,.023,bark)
				builder.tool.set_uv(Vector2.ZERO)
				for index: int in range(20):
					var direction := Vector3.RIGHT.rotated(Vector3.UP,index*2.4+fraction)
					var point := tip+direction*rng.randf_range(.06,.5)+Vector3.UP*rng.randf_range(-.3,.33)
					var across := direction.cross(Vector3.UP)*rng.randf_range(.085,.19)
					var lift := Vector3.UP*rng.randf_range(-.16,.23)
					var tone := crown.lerp(Color("d4a943"),rng.randf_range(0,.26)).darkened(rng.randf_range(0,.28))
					builder.leaf(point,across,direction*.19+lift,tone)
	else:
		var needles: Color = [Color("3f5635"),Color("354832"),Color("53613b")][variant]
		for branch: int in range(125):
			var fraction := branch/125.0
			var start := Vector3.UP*lerpf(1.7+variant*.46,height,fraction)
			var radial := Vector3.RIGHT.rotated(Vector3.UP,branch*2.4+rng.randf_range(-.2,.2))
			var across := radial.cross(Vector3.UP)
			var reach := rng.randf_range(1.6,2.48)*pow(1.0-fraction,.68)+.12
			var end := start+radial*reach+Vector3.UP*(fraction*.92-.57)
			var color := needles.lightened(rng.randf_range(.0,.08)).darkened(rng.randf_range(.0,.31))
			builder.tool.set_uv(Vector2(-1,0))
			builder._branch(start,end,.031,bark)
			for index: int in range(5):
				var side := -1.0 if index%2==0 else 1.0
				var origin := start.lerp(end,index*.16)
				var tip := origin+(radial+across*side*.63)*reach*.49+Vector3.UP*rng.randf_range(-.38,.23)
				builder._spray(origin,tip,across.rotated(radial,side*.71)*reach*.31,color)
			builder._spray(start.lerp(end,.40),end+Vector3.UP*.25,across*reach*.36,color)
	var mesh := builder.finish()
	mesh.surface_set_material(0,foliage_material(false))
	return mesh


func _branch(start: Vector3,tip: Vector3,radius: float,color: Color) -> void:
	var axis := (tip-start).normalized()
	var lateral := axis.cross(Vector3.UP).normalized()*radius
	for section: int in range(4):
		var next := lateral.rotated(axis,PI*.5)
		triangle(start+lateral,start+next,tip,color)
		lateral = next


func triangle(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	tool.set_color(color.srgb_to_linear())
	tool.set_smooth_group(-1)
	for point: Vector3 in [a,b,c]: tool.add_vertex(point)


func leaf(center: Vector3,across: Vector3,up: Vector3,color: Color) -> void:
	triangle(center-up,center-across,center+up,color)
	triangle(center-up,center+up,center+across,color.lightened(0.04))


func _spray(origin: Vector3,tip: Vector3,across: Vector3,color: Color) -> void:
	var corners := [origin-across,origin+across,tip+across,tip-across]
	var atlas := [Vector2(.29,.783),Vector2(.663,.783),Vector2(.663,.395),Vector2(.29,.395)]
	for corner: int in [0,1,2,0,2,3]:
		tool.set_color(color.srgb_to_linear().darkened(.46 if corner<2 else .0))
		tool.set_uv(atlas[corner])
		tool.add_vertex(corners[corner])


static func foliage_material(grass_blades: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/autumn_foliage.gdshader")
	material.set_shader_parameter("grass_blades",grass_blades)
	material.set_shader_parameter("needles",preload("res://assets/cinema/fir_tree_01_twig_alpha.jpg"))
	material.set_shader_parameter("bark",preload("res://assets/cinema/fir_tree_01_bark_diff.jpg"))
	return material


static func rock(seed_value: int) -> ArrayMesh:
	var builder := RallySampleMeshes.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 13
	shape.rings = 7
	var arrays := shape.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.frequency = 2.5
	noise.seed = seed_value
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		var point := points[index]*2
		var face := point.clamp(Vector3(-.81,-.69,-.76),Vector3(.85,.65,.72))
		var rough := face*(1+noise.get_noise_3dv(point)*.32)
		rough.y += rough.x*.22+.34
		builder.tool.set_color(Color("766e63").srgb_to_linear())
		builder.tool.add_vertex(rough)
	return builder.finish()


static func shrub(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var builder := RallySampleMeshes.new()
	var palette: Array[Color] = [Color("823c23"),Color("94813a"),Color("505c38")]
	var color := palette[posmod(seed_value,3)]
	for leaf_index: int in range(136):
		var angle := rng.randf()*TAU
		var direction := Vector3(cos(angle),0,sin(angle))
		var at := direction*rng.randf_range(.04,.47)+Vector3.UP*rng.randf_range(.06,.63)
		builder.leaf(at,direction.cross(Vector3.UP)*.055,direction*.08+Vector3.UP*.10,color.darkened(rng.randf_range(0,.32)))
	var mesh := builder.finish()
	mesh.surface_set_material(0,foliage_material(false))
	return mesh


static func grass(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var builder := RallySampleMeshes.new()
	for blade_index: int in range(44):
		var angle := rng.randf()*TAU
		var base := Vector3(cos(angle),0,sin(angle))*rng.randf_range(0.02,0.82)
		var across := Vector3(-sin(angle),0,cos(angle))*rng.randf_range(.005,.015)
		var tip := base+Vector3(cos(angle)*.23,rng.randf_range(.15,.59),sin(angle)*.23)
		var middle := base.lerp(tip,0.6)+Vector3.UP*0.04
		var shade := rng.randf_range(0,0.13)
		for vertex: Vector3 in [base-across,middle+across,middle-across,base-across,base+across,middle+across,middle-across,middle+across,tip]:
			var color := Color("513516").lerp(Color("cda354"),clampf(vertex.y/.46,0,1)).darkened(shade)
			builder.tool.set_color(color.srgb_to_linear())
			builder.tool.add_vertex(vertex)
	var mesh := builder.finish()
	mesh.surface_set_material(0,foliage_material(true))
	return mesh
