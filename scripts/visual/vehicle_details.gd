extends RefCounted

const CARBON := Color("21262b")
const SATIN := Color("494e51")
const STEEL := Color("a4a6a2")
const RUBBER := Color("141619")
const GASKET := Color("101315")
const GLASS := Color("afc6cf")
const CLASSICS := ["F160","R200","A240"]
static var parts: Dictionary = {}
static var occlusion: GradientTexture2D
var trim := RallySampleMeshes.new()
var bright := RallySampleMeshes.new()
var optics := RallySampleMeshes.new()


static func install(parent: Node3D,car: Resource,distance: float) -> void:
	var id: String = car.vehicle_id
	if not parts.has(id):
		var detail := new()
		detail._build(car)
		parts[id] = {
			"UndertrayAndSeals":detail._finish(detail.trim,.12,.52),
			"FastenersAndVents":detail._finish(detail.bright,.74,.28),
			"LensElements":detail._finish(detail.optics,.12,.16)
		}
	for label: String in parts[id]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = parts[id][label]
		mesh.name = label
		mesh.visibility_range_end = distance
		mesh.visibility_range_end_margin = 0
		parent.add_child(mesh)
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		if occlusion==null:
			occlusion = GradientTexture2D.new()
			occlusion.fill = GradientTexture2D.FILL_RADIAL
			occlusion.fill_from = Vector2(.5,.5)
			occlusion.fill_to = Vector2(1,.5)
			occlusion.gradient = Gradient.new()
			occlusion.gradient.offsets = PackedFloat32Array([0,.53,.84,1])
			occlusion.gradient.colors = PackedColorArray([Color(0,0,0,.93),Color(0,0,0,.81),Color(0,0,0,.26),Color.TRANSPARENT])
		var shadow := Decal.new()
		shadow.name = "ChassisOcclusion"
		shadow.texture_albedo = occlusion
		shadow.cull_mask = 32
		shadow.size = Vector3(car.body_size.x*1.74,.98,car.body_size.z*1.44)
		shadow.position.y = -.60
		shadow.lower_fade = .52
		shadow.distance_fade_enabled = true
		shadow.distance_fade_begin = 22
		shadow.distance_fade_length = 13
		parent.add_child(shadow)


func _finish(builder: RallySampleMeshes,metallic: float,roughness: float) -> ArrayMesh:
	var mesh := builder.finish()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if builder==optics:
		material.emission_enabled = true
		material.emission = Color("ffefd9")
		material.emission_energy_multiplier = .65
	mesh.surface_set_material(0,material)
	return mesh


func _build(car: Resource) -> void:
	var id: String = car.vehicle_id
	var half: float = car.body_size.x*.5
	var tail: float = car.body_size.z*.5
	var classic := id in CLASSICS
	var electric := id=="P7"
	var bottom := -.225 if classic else (-.43 if electric else -.38)
	var front := -tail-float({"A240":.25,"R200":.115,"F160":.14}.get(id,.075))
	_cabin(id,half,classic)
	for side: float in [-1,1]:
		var width := half+(.025 if classic else .04)
		for axle: float in [-car.wheelbase*.5,car.wheelbase*.5]:
			_arch(side,width,axle,.445 if electric else .432,classic)
		var sill_length: float = car.wheelbase-.87
		trim.box(Vector3(.13,.046,sill_length),Vector3(side*(width-.044),bottom,0),CARBON)
		bright.box(Vector3(.009,.012,sill_length*.92),Vector3(side*(width+.025),bottom+.01,0),SATIN)
		for index: int in range(5):
			bright.ellipsoid(Vector3(.006,.008,.008),Vector3(side*(width+.026),bottom-.006,(index-2)*sill_length*.21),STEEL)
		if not electric:
			var flap: float = car.track_width*.5
			var rear: float = car.wheelbase*.5+(.42 if classic else .49)
			trim.box(Vector3(.266,.29,.024),Vector3(side*flap,-.42,rear),RUBBER)
			bright.box(Vector3(.26,.024,.008),Vector3(side*flap,-.313,rear+.016),SATIN)
			for offset: float in [-.092,0,.092]:
				bright.ellipsoid(Vector3(.009,.009,.004),Vector3(side*flap+offset,-.313,rear+.022),STEEL)
		var split := Vector3(side*half*.83,bottom,front)
		trim.beam(split,Vector3(side*half,bottom,front+.24),.033,CARBON)
		trim.box(Vector3(.085,.086,.34),Vector3(side*(half-.023),bottom+.03,front+.30),CARBON)
		var plate_edge := tail+(.105 if classic else .079)
		bright.ellipsoid(Vector3(.011,.011,.006),Vector3(side*.322,-.025 if not classic else .015,plate_edge+.008),STEEL)
		if not electric: _rear_cluster(id,side,tail,half)
		if id in ["F160","A240","DELTA"]:
			for offset: float in [.129,.39]:
				var at := Vector3(side*offset,.236,front-.109)
				trim.beam(at,at+Vector3.BACK*.192,.119,CARBON)
				_ring(at,.106,.009,STEEL)
				bright.ellipsoid(Vector3(.097,.097,.032),at,GLASS)
				optics.ellipsoid(Vector3(.079,.079,.022),at+Vector3.FORWARD*.019,Color("fff1ca"))
				for line: int in range(-2,3):
					trim.box(Vector3(.003,.126,.003),at+Vector3(line*.025,0,-.04),SATIN)
		elif id=="R200":
			for offset: float in [.46,.67]:
				optics.ellipsoid(Vector3(.059,.059,.017),Vector3(side*offset,.23,-tail-.087),GLASS)
		else:
			var at := Vector3(side*half*.67,.23,front+.032)
			if electric: at = Vector3(side*.67,.234,-tail+.17)
			optics.box(Vector3(.23,.012,.012),at,GLASS)
	var lip := Vector3(0,bottom,front+.14)
	trim.box(Vector3(half*1.85,.038,.29),lip,CARBON)
	bright.box(Vector3(half*1.82,.009,.008),lip+Vector3.FORWARD*.147,SATIN)
	trim.box(Vector3(half*1.68,.055,.54),Vector3(0,bottom,tail-.19),CARBON,Vector3(-.09,0,0))
	for fin: int in range(-3,4):
		trim.box(Vector3(.014,.093,.39),Vector3(fin*.126,bottom-.028,tail-.105),SATIN,Vector3(-.11,0,0))
	if not electric:
		var outlet := Vector3(.48,-.247 if classic else -.295,tail+.145)
		for index: int in range(2 if id in ["WRX","EVO6","R200"] else 1):
			var pipe := outlet+Vector3.RIGHT*index*.119
			bright.beam(pipe,pipe+Vector3.FORWARD*.29,.065,SATIN)
			trim.beam(pipe+Vector3.BACK*.004,pipe+Vector3.FORWARD*.03,.055,GASKET)
			_ring(pipe,.057,.007,STEEL)
		var hook := Vector3(-.453,bottom-.013,tail+.109)
		trim.box(Vector3(.046,.047,.154),hook+Vector3.FORWARD*.075,CARBON)
		_ring(hook,.051,.012,Color("ed482e"))
		if not classic:
			trim.box(Vector3(half*1.8,.215,.155),Vector3(0,.052,tail-.068),CARBON)
			for index: int in range(5):
				bright.box(Vector3(.53,.008,.015),Vector3(0,.104+index*.022,tail+.018),SATIN)


func _cabin(id: String,half: float,classic: bool) -> void:
	var roof := float({"F160":1.01,"A240":.94,"R200":.88,"I20":.83,"P7":.815}.get(id,.91))
	var depth := .11 if classic else .24
	var rear := .64 if classic else .67
	trim.box(Vector3(half*1.65,.022,1.26),Vector3(0,.386 if classic else .345,.12),GASKET)
	for side: float in [-1,1]:
		var center := Vector3(side*.308,roof-.226,depth)
		trim.ellipsoid(Vector3(.19,.189,.13),center+Vector3(0,-.206,.015),CARBON)
		trim.ellipsoid(Vector3(.122,.135,.144),center,Color("545962"))
		trim.ellipsoid(Vector3(.117,.06,.107),center+Vector3(0,.006,-.06),GASKET)
		trim.ellipsoid(Vector3(.103,.052,.083),center+Vector3(0,-.062,-.071),SATIN)
		for offset: float in [-.087,.087]:
			var belt := center+Vector3(offset,-.116,-.08)
			trim.beam(belt,belt+Vector3(0,-.21,-.055),.022,Color("ab3425"))
		if not classic and id!="P7":
			var top := Vector3(side*(half-.24),roof-.086,rear)
			bright.beam(top,Vector3(side*(half-.18),.316,rear),.025,SATIN)
			bright.beam(top,Vector3(-side*(half-.18),.316,rear+.045),.021,STEEL)


func _arch(side: float,width: float,axle: float,radius: float,classic: bool) -> void:
	var center := Vector3(side*width,-.34,axle)
	var last := PackedVector3Array()
	for step: int in range(33):
		var angle := step*PI/32
		var radial := Vector3(0,sin(angle),cos(angle))
		var edge := center+radial*radius
		var row := PackedVector3Array([edge-Vector3.RIGHT*side*.174,edge-Vector3.RIGHT*side*.021,
			edge+radial*.016,edge+radial*.031+Vector3.RIGHT*side*.004])
		if not last.is_empty():
			for band: int in range(3):
				var shade := RUBBER if band==0 else (SATIN if band==1 else CARBON)
				trim.triangle(last[band],row[band],row[band+1],shade)
				trim.triangle(last[band],row[band+1],last[band+1],shade)
		if step%4==0 and step>0 and step<32:
			var screw := row[3]+radial*(.024 if classic else .015)
			bright.ellipsoid(Vector3(.008,.009,.009),screw,STEEL)
		last = row


func _rear_cluster(id: String,side: float,tail: float,half: float) -> void:
	var classic := id in CLASSICS
	var vertical := id=="DELTA"
	var size := Vector2(.21,.31) if vertical else Vector2(.38,.12)
	var center := Vector3(side*(.69 if vertical else .64),.12 if vertical else .23,tail+.031)
	if classic:
		size = Vector2(.371,.139)
		center = Vector3(side*(half-.238),.184,tail+.099)
	trim.box(Vector3(size.x+.025,size.y+.028,.021),center-Vector3.BACK*.026,GASKET)
	for index: int in range(1,7):
		var offset := (index/7.0-.5)*size.x
		trim.box(Vector3(.005,size.y*.86,.005),center+Vector3(offset,0,.0),Color("581510"))
	bright.box(Vector3(size.x*.94,.007,.006),center+Vector3.UP*size.y*.46,STEEL)
	bright.box(Vector3(size.x*.24,.026,.006),center+Vector3(-side*size.x*.34,-size.y*.28,.002),GLASS)


func _ring(center: Vector3,radius: float,thickness: float,color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius-thickness
	ring.outer_radius = radius+thickness
	ring.rings = 32
	ring.ring_segments = 8
	bright.append(ring,Transform3D(Basis(Vector3.RIGHT,PI*.5),center),color)
