class_name RallyWheelMeshes
extends RefCounted

static var tires: Dictionary = {}
static var rim: ArrayMesh
static var rims: Dictionary = {}

# Local Y is the axle, matching the existing tire deformation/spin transform.
static func tire(radius: float,compound: String = "stock") -> ArrayMesh:
	var key := str(radius)+compound
	if tires.has(key): return tires[key]
	var authored := authored_mesh("wheel_tire")
	if authored!=null and is_equal_approx(radius,.34) and compound=="stock":
		_rubber_finish(authored)
		tires[key]=authored
		return authored
	var b := RallySampleMeshes.new()
	var rubber := Color("29302e")
	var casing := TorusMesh.new()
	casing.inner_radius=radius*.58
	casing.outer_radius=radius-.010
	casing.rings=48
	casing.ring_segments=12
	b.append(casing,Transform3D(Basis.IDENTITY.scaled(Vector3(1,1.7,1)),Vector3.ZERO),rubber)
	# Four staggered rows of actual tread blocks with open drainage channels.
	for row: int in range(0 if compound=="road" else 44):
		for lane: int in range(4):
			var angle: float = (row+(.44 if lane%2 else 0))*TAU/44
			var at := Vector3(cos(angle)*(radius-.007),(lane-1.5)*.049,sin(angle)*(radius-.007))
			var radial := Vector3(cos(angle),0,sin(angle))
			var tangent := Vector3(-sin(angle),0,cos(angle))
			var basis := Basis(tangent,Vector3.UP,-radial)*Basis(Vector3.FORWARD,.22 if lane<2 else -.22)
			var block := BoxMesh.new()
			block.size=Vector3(.044 if compound=="sand" else .033,.036,.024 if compound=="sand" else .014)
			b.append(block,Transform3D(basis,at),Color("38403a").darkened(.035*(row%3)))
	# Sidewall shoulder lugs continue the AT pattern down both sides.
	for side: float in [-1,1]:
		for i: int in range(0 if compound=="road" else 22):
			var angle := i*TAU/22
			b.box(Vector3(.043,.012,.021),Vector3(cos(angle)*radius*.84,side*.105,sin(angle)*radius*.84),Color("353c37"),Vector3(0,-angle,0))
	var mesh := b.finish()
	_rubber_finish(mesh)
	tires[key]=mesh
	return mesh


static func _rubber_finish(mesh: ArrayMesh) -> void:
	var rubber := StandardMaterial3D.new()
	rubber.vertex_color_use_as_albedo = true
	rubber.albedo_color = Color("c1bec0")
	rubber.roughness = .8
	rubber.metallic_specular = .26
	mesh.surface_set_material(0,rubber)

static func five_spoke() -> ArrayMesh:
	if rim!=null: return rim
	rim=authored_mesh("wheel_rim")
	if rim!=null: return rim
	var b := RallySampleMeshes.new()
	var white := Color("ebe8dc")
	var ring := TorusMesh.new()
	ring.inner_radius=.172
	ring.outer_radius=.205
	ring.rings=36
	ring.ring_segments=8
	b.append(ring,Transform3D(Basis.IDENTITY.scaled(Vector3(1,.7,1)),Vector3.ZERO),white)
	b.cone(.051,.048,.043,Vector3.ZERO,white,12)
	for i: int in range(5):
		var angle := i*TAU/5
		b.box(Vector3(.051,.032,.153),Vector3(sin(angle)*.113,0,cos(angle)*.113),white,Vector3(0,angle,0))
		for side: float in [-1,1]:
			b.cone(.007,.007,.004,Vector3(sin(angle)*.031,side*.024,cos(angle)*.031),Color("616c66"),6)
	# Recessed dark brake disc: the five open spaces remain legible from the side.
	b.cone(.163,.163,.008,Vector3(0,-.022,0),Color("59615c"),32)
	rim=b.finish()
	return rim

static func aero_rim(vehicle_id: String = "P7") -> ArrayMesh:
	if rims.has(vehicle_id): return rims[vehicle_id]
	var builder := RallySampleMeshes.new()
	var alloy := Color("e4e0d8")
	if vehicle_id=="WRX": alloy = Color("efbe63")
	if vehicle_id in ["P7","I20"]: alloy = Color("a5afb7")
	var iron := Color("45494c")
	var finish := Color("d5d8da")
	var profile := [Vector2(.235,-.046),Vector2(.233,-.017),Vector2(.225,-.006),
		Vector2(.211,-.006),Vector2(.203,-.017),Vector2(.201,-.104)]
	for segment: int in range(64):
		var axis := Vector3.RIGHT.rotated(Vector3.UP,segment*TAU/64)
		var next := axis.rotated(Vector3.UP,TAU/64)
		for band: int in range(1,profile.size()):
			var previous: Vector2 = profile[band-1]
			var current: Vector2 = profile[band]
			var color := iron if band==5 else (finish if band==2 else alloy)
			var start := axis*previous.x+Vector3.UP*previous.y
			var middle := next*previous.x+Vector3.UP*previous.y
			var end := next*current.x+Vector3.UP*current.y
			builder.triangle(start,middle,end,color)
			builder.triangle(start,end,axis*current.x+Vector3.UP*current.y,color)
	var paired := vehicle_id in ["I20","P7","EVO6"]
	var count := int({"F160":8,"R200":12,"A240":15,"WRX":7,"I20":6,"DELTA":6}.get(vehicle_id,5))
	for spoke: int in range(count):
		for blade: int in range(2 if paired else 1):
			var prior := PackedVector3Array()
			for step: int in range(6):
				var fraction := step/5.0
				var angle := TAU*spoke/count+(.19*fraction if vehicle_id=="P7" else 0.0)
				if paired: angle += (-1 if blade==0 else 1)*lerpf(.18,.115,fraction)
				var radial := Vector3.RIGHT.rotated(Vector3.UP,angle)
				var across := radial.cross(Vector3.UP)
				var width := (.012 if paired else minf(.032,.193/count))*lerpf(1.05,.83,fraction)
				var height := -.029+.017*sin(fraction*2.62)
				var center := radial*lerpf(.053,.208,fraction)+Vector3.UP*height
				var row := PackedVector3Array([center-across*width-Vector3.UP*.018,center-across*width*.79,
					center+Vector3.UP*.004,center+across*width*.79,center+across*width-Vector3.UP*.018])
				if step>0:
					for index: int in range(4):
						var tint := alloy.darkened(.22) if index in [0,3] else alloy
						builder.triangle(prior[index],prior[index+1],row[index+1],tint)
						builder.triangle(prior[index],row[index+1],row[index],tint)
				prior = row
	builder.cone(.175,.175,.014,Vector3.DOWN*.077,Color("888b8d"),48)
	builder.cone(.105,.096,.026,Vector3.DOWN*.064,iron,32)
	builder.cone(.076,.058,.046,Vector3.DOWN*.038,alloy,32)
	builder.cone(.027,.025,.009,Vector3.DOWN*.011,iron,20)
	for index: int in range(5):
		var bolt := Vector3.RIGHT.rotated(Vector3.UP,index*TAU/5)*.044
		builder.cone(.011,.011,.004,bolt-Vector3.UP*.014,iron,12)
		builder.cone(.0075,.0075,.009,bolt-Vector3.UP*.009,finish,6)
	for index: int in range(24):
		var radial := Vector3.RIGHT.rotated(Vector3.UP,index*TAU/24)
		var center := radial*.143-Vector3.UP*.069
		var offset := radial.rotated(Vector3.UP,.48)*.022
		var width := radial.cross(Vector3.UP)*.002
		builder.triangle(center-offset-width,center+offset,center-offset+width,iron)
	var mesh := builder.finish()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.metallic=.66
	material.roughness=.285
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,material)
	rims[vehicle_id] = mesh
	return mesh


static func install_hubs(pivot: Node3D) -> void:
	for index: int in [1,2]:
		var hub: Node3D=pivot.get_child(index)
		for child: Node in hub.get_children(): child.visible=false
		var visual := MeshInstance3D.new()
		visual.name="WhiteFiveSpoke"
		visual.mesh=five_spoke()
		visual.rotation.z=-signf(hub.position.x)*PI*.5
		hub.add_child(visual)


static func authored_mesh(kind: String) -> ArrayMesh:
	var path := "res://assets/screenprint/props/"+kind+".glb"
	if not ResourceLoader.exists(path): return null
	var source: Node3D=load(path).instantiate()
	var builder := RallySampleMeshes.new()
	_append_authored(source,Transform3D.IDENTITY,builder)
	source.free()
	return builder.finish()

static func _append_authored(node: Node3D,parent_pose: Transform3D,builder: RallySampleMeshes) -> void:
	var pose := parent_pose*node.transform
	if node is MeshInstance3D:
		for surface: int in range(node.mesh.get_surface_count()):
			var data: Array=node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
			var material := node.mesh.surface_get_material(surface) as StandardMaterial3D
			builder.tool.set_color((material.albedo_color if material!=null else Color.WHITE).srgb_to_linear())
			for index: int in indices: builder.tool.add_vertex(pose*vertices[index])
	for child: Node in node.get_children():
		if child is Node3D: _append_authored(child,pose,builder)
