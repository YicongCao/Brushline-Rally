extends RefCounted

const RUBBER := Color("17191b")
const SHELL := Color("292c31")
const ALLOY := Color("535860")
const STEEL := Color("b6bcc1")
const VOID_COLOR := Color("0c0e0f")


static func _install(parent: Node3D,builder: RallySampleMeshes,label: String) -> void:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = builder.finish()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .58
	material.metallic = .16
	material.emission_enabled = true
	material.emission = Color("16191e")
	material.emission_energy_multiplier = .34
	visual.mesh.surface_set_material(0,material)
	parent.add_child(visual)


static func _disc(builder: RallySampleMeshes,center: Vector3,radius: float,depth: float,tint: Color,segments: int = 24) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius*.94
	cylinder.bottom_radius = radius
	cylinder.height = depth
	cylinder.radial_segments = segments
	builder.append(cylinder,Transform3D(Basis(Vector3.RIGHT,PI*.5),center),tint)


static func dashboard(parent: Node3D,accent: Color) -> void:
	var dash := RallySampleMeshes.new()
	dash.box(Vector3(1.84,.32,.28),Vector3(0,-.377,-.803),SHELL)
	dash.box(Vector3(1.86,.039,.24),Vector3(0,-.214,-.80),RUBBER,Vector3(.056,0,0))
	dash.box(Vector3(1.83,.012,.017),Vector3(0,-.258,-.657),ALLOY)
	dash.box(Vector3(1.83,.005,.017),Vector3(0,-.266,-.657),accent.darkened(.38))
	dash.box(Vector3(1.63,.12,.17),Vector3(0,.607,-.925),RUBBER)
	for side: float in [-1,1]:
		var base := Vector3(side*.811,-.273,-.76)
		var top := Vector3(side*.645,.711,-1)
		dash.beam(base,top,.069,RUBBER)
		dash.beam(base-Vector3.RIGHT*side*.072,top-Vector3.RIGHT*side*.07,.022,ALLOY)
		dash.beam(base+Vector3.RIGHT*side*.087,top+Vector3.RIGHT*side*.067,.043,accent.darkened(.46))
		var vent := Vector3(side*.499,-.209,-.767)
		dash.box(Vector3(.233,.017,.089),vent,VOID_COLOR)
		for grille: int in range(13):
			dash.box(Vector3(.006,.01,.088),vent+Vector3((grille-6)*.017,.009,0),SHELL)
		for level: float in [-.305,-.166]:
			_disc(dash,Vector3(.157+side*.219,level,-.617),.006,.008,STEEL,6)
	dash.box(Vector3(.46,.193,.053),Vector3(.157,-.235,-.651),VOID_COLOR)
	dash.box(Vector3(.477,.014,.118),Vector3(.157,-.139,-.683),SHELL)
	dash.box(Vector3(.447,.007,.098),Vector3(.157,-.128,-.686),ALLOY)
	for index: int in range(3):
		var center := Vector3(.436+index*.066,-.232,-.642)
		_disc(dash,center,.033,.047,RUBBER)
		_disc(dash,center+Vector3.BACK*.026,.028,.013,ALLOY)
		_disc(dash,center+Vector3.BACK*.032,.021,.019,Color("d4412f") if index==0 else SHELL)
		dash.box(Vector3(.003,.012,.004),center+Vector3(0,.012,.042),STEEL)
	_install(parent,dash,"CockpitTrim")


static func wheel(parent: Node3D) -> void:
	var builder := RallySampleMeshes.new()
	var grip := TorusMesh.new()
	grip.inner_radius = .119
	grip.outer_radius = .154
	grip.rings = 96
	grip.ring_segments = 14
	builder.append(grip,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO),RUBBER)
	for index: int in range(96):
		var angle := TAU*index/96
		var radial := Vector3(sin(angle),cos(angle),0)
		if index in [0,1,95]:
			builder.box(Vector3(.009,.036,.035),radial*.136,Color("f0ac35"),Vector3(0,0,-angle))
		else:
			builder.box(Vector3(.004,.002,.002),radial*.127+Vector3.BACK*.015,Color("a27a50"),Vector3(0,0,-angle-.42))
	for angle: float in [-1.53,1.53,PI]:
		var radial := Vector3(sin(angle),cos(angle),0)
		var rotation := Vector3(0,0,-angle)
		builder.box(Vector3(.044,.119,.009),radial*.076,SHELL,rotation)
		builder.box(Vector3(.024,.059,.004),radial*.084+Vector3.BACK*.006,VOID_COLOR,rotation)
		if angle!=PI:
			_disc(builder,radial*.086+Vector3.BACK*.009,.011,.005,Color("cf3e2d") if angle<0 else Color("d9a336"))
	_disc(builder,Vector3.ZERO,.056,.029,ALLOY,40)
	_disc(builder,Vector3.BACK*.016,.045,.012,SHELL,40)
	_disc(builder,Vector3.BACK*.024,.022,.011,VOID_COLOR,32)
	for index: int in range(6):
		var radial := Vector3.RIGHT.rotated(Vector3.BACK,TAU*index/6)
		_disc(builder,radial*.034+Vector3.BACK*.023,.004,.004,STEEL,6)
	_install(parent,builder,"RallyWheel")
