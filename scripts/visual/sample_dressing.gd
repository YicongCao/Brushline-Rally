class_name RallySampleDressing
extends RefCounted

const ROADSIDE := preload("res://scripts/visual/roadside_details.gd")
const BATCH_LENGTH := 160.0
const GRASS_BATCH_LENGTH := 68.0
const VISIBILITY_SCALE := 1.30
const TREE_SWITCH := 180.0*VISIBILITY_SCALE
const TREE_FADE := 16.0
var biome: String = "autumn"
var land: Node3D
var range_start: float = 430
var range_end: float = 630
var spectator_stations: Array[float] = [503.0]
var rng := RandomNumberGenerator.new()
var batches: Dictionary = {}
var meshes: Dictionary = {}
static var mesh_library: Dictionary = {}
# Retain only the last stage's immutable placement plan, not its scene nodes.
static var placement_cache: Dictionary = {}
var placements: Array[Dictionary] = []
var animated_arms: Array[Node3D] = []


func build(landscape: RallySampleLandscape) -> void:
	build_range(landscape,430,630)


func build_range(landscape: Node3D, start: float, end: float, density: float = 1.0) -> void:
	land = landscape
	range_start = start
	range_end = end
	var multiplier := (end-start)/200.0*density
	rng.seed = 84903
	if mesh_library.has(biome):
		meshes=mesh_library[biome].duplicate()
	else:
		for variant: int in range(3):
			if biome!="desert":
				meshes["pine%d"%variant] = RallySampleMeshes.tree(variant,false,biome)
				meshes["umbrella%d"%variant] = RallySampleMeshes.tree(variant,true,biome)
				meshes["far_pine%d"%variant] = _distant_tree(variant,false)
				meshes["far_umbrella%d"%variant] = _distant_tree(variant,true)
			meshes["rock%d"%variant] = RallySampleMeshes.rock(variant+30)
			meshes["shrub%d"%variant] = RallySampleMeshes.shrub(variant+50)
			meshes["grass%d"%variant] = RallySampleMeshes.grass(variant+70)
		if biome!="autumn":
			for key: String in meshes:
				if key.begins_with("pine") or key.begins_with("umbrella"): continue
				meshes[key] = _biome_mesh(meshes[key],key.trim_prefix("far_"))
		var stone := ShaderMaterial.new()
		stone.shader = preload("res://assets/shaders/painted_mountain.gdshader")
		stone.set_shader_parameter("rock_albedo",preload("res://assets/cinema/rock_face_03_diff.jpg"))
		stone.set_shader_parameter("rock_relief",preload("res://assets/cinema/rock_face_03_nor_gl.jpg"))
		stone.set_shader_parameter("rock_scale",.46)
		if biome=="desert": stone = RallyRedrockScenery.rock_material()
		for variant: int in range(3):
			meshes["rock%d"%variant].surface_set_material(0,stone)
		mesh_library[biome]=meshes.duplicate()
	var plan_key := ""
	if landscape is RallyStageScenery:
		plan_key=RallyTerrainGeometryCache.key_for(landscape.generator.definition,landscape.route.points)+str([start,end,density,biome,spectator_stations])
	if not plan_key.is_empty() and placement_cache.get("key","")==plan_key:
		batches=placement_cache.batches.duplicate()
		placements.assign(placement_cache.placements)
		rng.state=placement_cache.rng_state
		_flush()
		for station: float in spectator_stations: _spectators(station)
		if end-start<250: _road_signs()
		return
	# Desert plants no conifers; its yucca and ocotillo are placed by RallyRedrockScenery.
	var tree_share := 0.0 if biome=="desert" else (0.25 if biome=="coast" else 1.0)
	for i: int in range(int(240*multiplier*tree_share)):
		var s := rng.randf_range(range_start,range_end)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var lateral := side*rng.randf_range(7.0,95.0)
		# Open up a sightline on the valley side; cluster trees instead of wallpaper spacing.
		if side < 0 and s > 470 and s < 540 and absf(lateral) < 35: continue
		var kind := "umbrella" if rng.randf() < (0.55 if biome=="autumn" else 0.03) else "pine"
		place(kind, s,lateral,rng.randf_range(0.72,1.45))
	for i: int in range(int(600*multiplier)):
		var s := rng.randf_range(range_start,range_end)
		var lateral := rng.randf_range(3.8,30)*(-1 if i%2 else 1)
		place("shrub",s,lateral,rng.randf_range(0.5,1.5))
	for i: int in range(int(150*multiplier)):
		var s := rng.randf_range(range_start,range_end)
		var lateral := rng.randf_range(4.1,6.4)*(-1 if i%2 else 1)
		place("rock",s,lateral,rng.randf_range(0.18,0.65))
	for i: int in range(int(60*multiplier)):
		place("rock",rng.randf_range(range_start,range_end),rng.randf_range(8,24)*(-1 if i%2 else 1),rng.randf_range(0.7,2.7))
	for i: int in range(int(6400*multiplier*(.38 if biome=="desert" else 1.0))):
		var s := rng.randf_range(range_start,range_end)
		var lateral := rng.randf_range(4.05,22)*(-1 if i%2 else 1)
		place("grass",s,lateral,rng.randf_range(0.65,1.4))
	if not plan_key.is_empty():
		placement_cache={"key":plan_key,"batches":batches.duplicate(),"placements":placements.duplicate(),"rng_state":rng.state}
	_flush()
	for station: float in spectator_stations: _spectators(station)
	if end-start < 250: _road_signs()


func place(kind: String, s: float, lateral: float, scale_factor: float) -> void:
	var key := kind+str(rng.randi_range(0,2))
	var chunk := int((s-range_start)/(GRASS_BATCH_LENGTH if kind=="grass" else BATCH_LENGTH))
	var batch_key := "%s_%d" % [key,chunk]
	if not batches.has(batch_key): batches[batch_key] = {"mesh":key,"transforms":[],"colors":[]}
	var point: Vector3 = land.ground_at(s,lateral)
	if land.has_method("allows_decoration") and not land.allows_decoration(point,kind,scale_factor): return
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(scale_factor,scale_factor*rng.randf_range(0.85,1.15),scale_factor))
	batches[batch_key].transforms.append(Transform3D(basis,point))
	batches[batch_key].colors.append(Color.WHITE.darkened(rng.randf_range(0,0.15)))
	placements.append({"kind":kind,"s":s,"lateral":lateral,"scale":scale_factor,"point":point})


func _flush() -> void:
	for key: String in batches:
		var batch: Dictionary = batches[key]
		if batch.transforms.is_empty(): continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = meshes[batch.mesh]
		multimesh.instance_count = batch.transforms.size()
		var center := Vector3.ZERO
		for transform: Transform3D in batch.transforms: center += transform.origin
		center /= batch.transforms.size()
		for i: int in range(multimesh.instance_count):
			var local: Transform3D = batch.transforms[i]
			local.origin -= center
			multimesh.set_instance_transform(i,local)
			multimesh.set_instance_color(i,batch.colors[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = key
		instance.position = center
		instance.multimesh = multimesh
		instance.visibility_range_end = default_visibility(key)
		instance.visibility_range_end_margin = 15*VISIBILITY_SCALE
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var tree := key.begins_with("pine") or key.begins_with("umbrella")
		if key.begins_with("grass") or key.begins_with("shrub"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.dressing.add_child(instance)
		if tree:
			instance.visibility_range_end_margin = TREE_FADE
			var distant := MultiMeshInstance3D.new()
			distant.name = "far_"+key
			distant.position = center
			var distant_mesh := MultiMesh.new()
			distant_mesh.transform_format = MultiMesh.TRANSFORM_3D
			distant_mesh.use_colors = true
			distant_mesh.mesh = meshes["far_"+str(batch.mesh)]
			distant_mesh.instance_count = multimesh.instance_count
			for i: int in range(multimesh.instance_count):
				distant_mesh.set_instance_transform(i,multimesh.get_instance_transform(i))
				distant_mesh.set_instance_color(i,multimesh.get_instance_color(i))
			distant.multimesh = distant_mesh
			distant.visibility_range_begin = TREE_SWITCH
			distant.visibility_range_begin_margin = TREE_FADE
			distant.visibility_range_end = 360*VISIBILITY_SCALE
			distant.visibility_range_end_margin = 24
			distant.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			land.dressing.add_child(distant)


static func default_visibility(key: String) -> float:
	if key.begins_with("far_"): return 360*VISIBILITY_SCALE
	if key.begins_with("pine") or key.begins_with("umbrella"): return 180*VISIBILITY_SCALE
	if key.begins_with("grass"): return 105*VISIBILITY_SCALE
	if key.begins_with("shrub"): return 180*VISIBILITY_SCALE
	if key.begins_with("rock"): return 220*VISIBILITY_SCALE
	return 360*VISIBILITY_SCALE


func _spectators(station: float) -> void:
	var people := Node3D.new()
	people.name = "Spectators"
	land.dressing.add_child(people)
	var platform := PackedVector3Array()
	if biome=="highland" and land is RallyStageScenery and land.generator.definition.mountain_side_at(station)<-.1:
		platform = ROADSIDE.lookout(land,station,people)
	for i: int in range(7):
		var s := station+i*1.7
		var parts := ROADSIDE.spectator((i+int(station))%7)
		var figure := MeshInstance3D.new()
		figure.mesh = parts[0]
		figure.visibility_range_end = 225
		figure.position = platform[i] if not platform.is_empty() else land.ground_at(s,7.5+(i%2)*1.0)
		figure.scale = Vector3.ONE*(.972+.073*sin(s*8.64))
		var facing: Vector3 = -land.route.rights[land.route.index_at(s)]
		figure.rotation.y = atan2(facing.x,facing.z)+.23*sin(s)
		people.add_child(figure)
		var arm := MeshInstance3D.new()
		arm.mesh = parts[1]
		arm.position = Vector3(.221,1.334,0)
		arm.visibility_range_end = 225
		figure.add_child(arm)
		animated_arms.append(arm)
	if not platform.is_empty(): return
	# Visible rope separates the spectator sample from the driving corridor.
	var fence := RallySampleMeshes.new()
	var previous := Vector3.ZERO
	for i: int in range(9):
		var at: Vector3 = land.ground_at(station-4+i*2.2,5.8)
		fence.cone(0.045,0.03,0.95,at+Vector3.UP*0.475,Color("94744c"),6)
		if i > 0: fence.beam(previous,at+Vector3.UP*0.8,0.018,Color("e6c78c"))
		previous = at+Vector3.UP*0.8
	var mesh := MeshInstance3D.new()
	mesh.mesh = fence.finish()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	people.add_child(mesh)


func _road_signs() -> void:
	for station: float in [438,625]:
		var root := Node3D.new()
		root.position = land.ground_at(station,4.7)
		root.basis = land.route.pose_at(station).basis
		land.dressing.add_child(root)
		GrayboxGeometry.box(root,"Post",Vector3(0.07,1.2,0.07),Vector3(0,0.6,0),Color("88724d"))
		GrayboxGeometry.box(root,"Sign",Vector3(1.0,0.5,0.07),Vector3(0,1.25,0),Color("294b43"))
		var text := Label3D.new()
		text.text = "PINE RIDGE\nVISUAL STUDY" if station < 500 else "END OF SAMPLE"
		text.font_size = 40
		text.pixel_size = 0.004
		text.position = Vector3(0,1.25,0.045)
		root.add_child(text)


func _biome_mesh(source: ArrayMesh,kind: String) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var palette := {"pine":Color("354836"),"umbrella":Color("51664b"),"rock":Color("78817a"),"shrub":Color("536041"),"grass":Color("777842")}
	if biome=="coast": palette = {"pine":Color("344b36"),"umbrella":Color("526940"),"rock":Color("9c9079"),"shrub":Color("516441"),"grass":Color("a99d58")}
	if biome=="desert": palette = {"rock":Color("994d30"),"shrub":Color("68653c"),"grass":Color("b49050")}
	var base := Color.WHITE
	for key: String in palette:
		if kind.begins_with(key): base = palette[key].srgb_to_linear()
	for i: int in range(colors.size()):
		var shade := clampf(colors[i].get_luminance()*2.2+.17,.19,1.2)
		colors[i] = Color(base.r*shade,base.g*shade,base.b*shade)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh


static func _distant_tree(variant: int, broadleaf: bool) -> ArrayMesh:
	# The same placement transforms and collision remain; only distant drawing is simplified.
	var builder := RallySampleMeshes.new()
	builder.tool.set_uv(Vector2(-1,0))
	builder.cone(.19,.045,7.4,Vector3(0,3.7,0),Color("685047"),5)
	builder.tool.set_uv(Vector2.ZERO)
	if broadleaf:
		var color: Color = [Color("a45326"),Color("bc8531"),Color("944029")][variant]
		for i: int in range(13):
			var angle := i*2.39996
			var center := Vector3(cos(angle)*1.2,5.5+(i%4)*.44,sin(angle)*1.2)
			var vertices: Array[Vector3] = [center+Vector3.UP*1.4,center+Vector3.DOWN*.9,center+Vector3.LEFT*1.1,center+Vector3.RIGHT*1.1,center+Vector3.FORWARD*1.1,center+Vector3.BACK*1.1]
			for face: Vector3i in [Vector3i(0,2,4),Vector3i(0,4,3),Vector3i(0,3,5),Vector3i(0,5,2),Vector3i(1,4,2),Vector3i(1,3,4),Vector3i(1,5,3),Vector3i(1,2,5)]:
				builder.triangle(vertices[face.x],vertices[face.y],vertices[face.z],color.darkened((i%3)*.035))
	else:
		var color: Color = [Color("405135"),Color("344335"),Color("465538")][variant]
		var height := 10.6+variant*1.2
		for tier: int in range(64):
			var fraction := tier/64.0
			var radial := Vector3.RIGHT.rotated(Vector3.UP,tier*2.4)
			var base := Vector3.UP*lerpf(1.8+variant*.46,height,fraction)
			var reach := (.88+.12*sin(tier*5.1))*2.6*pow(1-fraction,.70)
			var tip := base+radial*reach+Vector3.UP*(fraction*1.51-.66)
			var span := radial.cross(Vector3.UP).rotated(radial,.78 if tier%2 else -.78)
			builder._spray(base,tip,span*(.16+reach*.76),color.lightened((tier%3)*.025))
	var mesh := builder.finish()
	mesh.surface_set_material(0,RallySampleMeshes.foliage_material(false))
	return mesh
