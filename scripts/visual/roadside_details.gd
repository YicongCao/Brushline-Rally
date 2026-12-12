extends RefCounted

const RAIL_PROFILE := [
	Vector2(-.03,-.127),Vector2(.035,-.109),Vector2(.064,-.079),
	Vector2(.058,-.048),Vector2(-.012,0),Vector2(.058,.048),
	Vector2(.064,.079),Vector2(.035,.109),Vector2(-.03,.127)
]
const STEEL := Color("a9b1b3")
const POST := Color("687278")
const FRAME := Color("ddd2bc")
const IRON := Color("333c43")
const GLASS := Color("324650")
static var crowd_meshes: Dictionary = {}
var runs: Dictionary = {}


func rail(station: int,start: Vector3,end: Vector3,lateral: float,bend: float) -> void:
	var chunk := floori(station/96.0)
	if not runs.has(chunk): runs[chunk] = RallySampleMeshes.new()
	var builder: RallySampleMeshes = runs[chunk]
	var forward := (end-start).normalized()
	var rotation := Basis.looking_at(forward)
	var inward := -signf(lateral)*rotation.x
	var first := start-forward*.038
	var last := end+forward*.038
	for index: int in range(1,RAIL_PROFILE.size()):
		var previous: Vector2 = RAIL_PROFILE[index-1]
		var current: Vector2 = RAIL_PROFILE[index]
		var lower := inward*previous.x+Vector3.UP*previous.y
		var upper := inward*current.x+Vector3.UP*current.y
		var color := STEEL.darkened(.18 if index in [1,5] else .03)
		builder.triangle(first+lower,last+lower,last+upper,color)
		builder.triangle(first+lower,last+upper,first+upper,color)
	var post := start-inward*.086
	var yaw := Vector3(0,rotation.get_euler().y,0)
	builder.box(Vector3(.109,.91,.07),post-Vector3.UP*.335,POST,yaw)
	builder.box(Vector3(.133,.026,.097),post+Vector3.UP*.115,STEEL,yaw)
	for height: float in [-.078,.078]:
		var bolt := start+inward*.066+Vector3.UP*height
		builder.beam(bolt,bolt+inward*.019,.019,POST)
	if station%12==0:
		builder.box(Vector3(.075,.21,.055),post+Vector3.UP*.21,FRAME,yaw)
		builder.box(Vector3(.068,.121,.012),post+Vector3.UP*.233-forward*.033,Color("ff5329"),yaw)
	if absf(bend)>.095 and station%20==0:
		var sign_center := post-inward*.22+Vector3.UP*.91
		builder.box(Vector3(.066,1.68,.061),sign_center-Vector3.UP*.7,POST,yaw)
		builder.box(Vector3(.64,.80,.044),sign_center,IRON,yaw)
		builder.box(Vector3(.60,.76,.013),sign_center-forward*.029,Color("ffd042"),yaw)
		for direction: float in [-1,1]:
			var point := sign_center-forward*.041+Vector3.UP*direction*.316
			var tip := sign_center-forward*.041+inward*.219
			builder.triangle(point-inward*.231,point-inward*.021,tip,IRON)
			builder.triangle(point-inward*.231,tip,tip-inward*.21,IRON)


func finish_rails(parent: Node3D) -> void:
	var steel := _material(.5,.36)
	for index: int in runs:
		var geometry: RallySampleMeshes = runs[index]
		var section := MeshInstance3D.new()
		section.name = "Guardrail%d"%index
		section.mesh = geometry.finish()
		section.mesh.surface_set_material(0,steel)
		section.visibility_range_end = 390
		section.visibility_range_end_margin = 18
		parent.add_child(section)


static func _material(metal: float,roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = metal
	material.roughness = roughness
	return material


static func lookout(land: RallyStageScenery,station: float,parent: Node3D) -> PackedVector3Array:
	var builder := RallySampleMeshes.new()
	var positions := PackedVector3Array()
	var previous := PackedVector3Array()
	var wood := Color("996644")
	for index: int in range(8):
		var along := station+(index-.5)*1.7
		var edge := land.ground_at(along,4.9)
		var row := PackedVector3Array()
		for lateral: float in [6.32,9.68]:
			var foot := land.ground_at(along,lateral)
			var top := Vector3(foot.x,edge.y+.14,foot.z)
			var rail := top+Vector3.UP*1.05
			row.append(top)
			builder.beam(foot-Vector3.UP*.48,top,.112,IRON)
			builder.beam(top,rail,.047,POST)
			if index==0: continue
			var start := previous[row.size()-1]
			builder.beam(start-Vector3.UP*.11,top-Vector3.UP*.11,.129,IRON)
			builder.beam(start+Vector3.UP*1.05,rail,.036,STEEL)
			builder.beam(start+Vector3.UP*.57,top+Vector3.UP*.57,.019,POST)
			builder.beam(start+Vector3.UP*.90,top+Vector3.UP*.90,.049,Color("ef812e") if index%2 else FRAME)
		builder.beam(row[0]-Vector3.UP*.12,row[1]-Vector3.UP*.12,.105,IRON)
		builder.beam(row[0]-Vector3.UP*.14,land.ground_at(along,9.68)-Vector3.UP*.2,.069,POST)
		if index==0 or index==7:
			for level: float in [.56,1.05]:
				builder.beam(row[0]+Vector3.UP*level,row[1]+Vector3.UP*level,.036,STEEL)
			builder.beam(row[0],row[1]+Vector3.UP*1.05,.036,POST)
			builder.beam(row[1],row[0]+Vector3.UP*1.05,.036,POST)
		if index>0:
			for plank: int in range(10):
				var front := previous[0].lerp(row[0],plank*.1)
				var back := previous[1].lerp(row[1],plank*.1)
				var next := previous[0].lerp(row[0],plank*.1+.098)
				var end := previous[1].lerp(row[1],plank*.1+.098)
				var color := wood.darkened((plank%3)*.062)
				builder.triangle(front,back,next,color)
				builder.triangle(next,back,end,color)
			positions.append(previous[0].lerp(row[0],.5).lerp(previous[1].lerp(row[1],.5),.31+(index%2)*.26))
		previous = row
	var deck := MeshInstance3D.new()
	deck.name = "CliffLookout"
	deck.mesh = builder.finish()
	deck.material_override = _material(.18,.63)
	deck.visibility_range_end = 280
	parent.add_child(deck)
	return positions


static func spectator(index: int) -> Array:
	if crowd_meshes.has(index): return crowd_meshes[index]
	var jacket: Color = [Color("bc4827"),Color("216669"),Color("c1bba1"),Color("533546"),
		Color("e69c36"),Color("384459"),Color("a32c27")][index]
	var cloth := Color("242a34")
	var skin: Color = [Color("bf8467"),Color("e6b492"),Color("995e43")][index%3]
	var figure := RallySampleMeshes.new()
	figure.ellipsoid(Vector3(.218,.18,.139),Vector3.UP*.86,cloth)
	figure.cone(.228,.246,.494,Vector3.UP*1.107,jacket,14)
	figure.ellipsoid(Vector3(.252,.138,.217),Vector3.UP*1.336,jacket)
	figure.cone(.164,.151,.114,Vector3.UP*1.43,jacket.darkened(.25),12)
	figure.box(Vector3(.016,.49,.012),Vector3(0,1.108,.239),cloth)
	figure.ellipsoid(Vector3(.127,.171,.129),Vector3.UP*1.597,skin)
	figure.ellipsoid(Vector3(.138,.103,.141),Vector3.UP*1.715,cloth)
	figure.ellipsoid(Vector3(.132,.037,.097),Vector3(0,1.625,.065),Color("261e1d"))
	figure.ellipsoid(Vector3(.032,.036,.035),Vector3(0,1.586,.121),skin)
	if index%2==0: figure.ellipsoid(Vector3(.141,.018,.099),Vector3(0,1.687,.122),cloth)
	else: figure.cone(.141,.131,.052,Vector3.UP*1.697,jacket.lightened(.2),12)
	for side: float in [-1,1]:
		var hip := Vector3(side*.112,.855,0)
		var knee := Vector3(side*.141,.493,.044)
		var foot := Vector3(side*.162,.108,.017*side)
		figure.beam(hip,knee,.113,cloth)
		figure.beam(knee,foot,.089,cloth)
		figure.ellipsoid(Vector3(.087,.084,.149),foot+Vector3(0,-.018,.048),Color("161719"))
		figure.box(Vector3(.154,.033,.265),foot+Vector3(0,-.086,.045),Color("6b6b65"))
		figure.box(Vector3(.118,.09,.024),Vector3(side*.117,1.017,.191),jacket.darkened(.21),Vector3(0,side*.6,0))
	figure.beam(Vector3(-.221,1.334,0),Vector3(-.33,1.087,.023),.093,jacket)
	figure.beam(Vector3(-.33,1.087,.023),Vector3(-.229,.978,.167),.077,jacket)
	figure.ellipsoid(Vector3(.052,.071,.06),Vector3(-.218,.968,.179),cloth)
	var wave := RallySampleMeshes.new()
	var elbow := Vector3(.231,.14,.076)
	var hand := Vector3(.28,.397,.112)
	wave.beam(Vector3.ZERO,elbow,.097,jacket)
	wave.beam(elbow,hand,.078,jacket)
	wave.ellipsoid(Vector3(.057,.097,.043),hand+Vector3.UP*.05,cloth)
	var fabric := _material(0,.86)
	var parts := [figure.finish(),wave.finish()]
	for part: ArrayMesh in parts: part.surface_set_material(0,fabric)
	crowd_meshes[index] = parts
	return parts


static func landmark(parent: Node3D,tower: bool) -> void:
	var builder := RallySampleMeshes.new()
	if tower: _gallery(builder)
	else: _timber(builder)
	var detail := MeshInstance3D.new()
	detail.name = "LanternGallery" if tower else "TimberCladding"
	detail.mesh = builder.finish()
	detail.mesh.surface_set_material(0,_material(.23 if tower else 0,.66))
	detail.visibility_range_end = 370
	parent.add_child(detail)


static func _gallery(builder: RallySampleMeshes) -> void:
	builder.cone(3.33,3.32,.15,Vector3.UP*20.21,IRON,48)
	builder.cone(2.36,3.22,.78,Vector3.UP*19.42,FRAME,48)
	builder.cone(3.32,3.14,.91,Vector3.UP*.04,POST,48)
	for index: int in range(24):
		var radial := Vector3.BACK.rotated(Vector3.UP,index*TAU/24)
		var next := radial.rotated(Vector3.UP,TAU/24)
		for height: float in [20.56,21.05]:
			builder.beam(radial*3.03+Vector3.UP*height,next*3.03+Vector3.UP*height,.046,IRON)
		if index%2==0:
			builder.beam(radial*2.13+Vector3.UP*18.4,radial*3.09+Vector3.UP*19.84,.098,IRON)
			builder.beam(radial*2.96+Vector3.UP*23.02,Vector3.UP*25.06,.045,IRON)
	for level: int in range(5):
		var height := 4.6+level*3.09
		var angle := level*1.86
		var frame := Vector3(0,angle,0)
		var radial := Vector3.BACK.rotated(Vector3.UP,angle)
		var sill := radial*(3.03-height*.045)+Vector3.UP*height
		builder.box(Vector3(.75,1.46,.23),sill,FRAME,frame)
		builder.box(Vector3(.56,1.26,.048),sill+radial*.127,GLASS,frame)
		builder.box(Vector3(.84,.097,.39),sill-Vector3.UP*.718,IRON,frame)
		builder.box(Vector3(.58,.048,.045),sill+radial*.16,FRAME,frame)
	builder.cone(.093,.045,1.85,Vector3.UP*25.67,IRON,12)
	builder.ellipsoid(Vector3.ONE*.129,Vector3.UP*26.55,Color("be3628"))


static func _timber(builder: RallySampleMeshes) -> void:
	builder.box(Vector3(8.19,1.22,6.19),Vector3.DOWN*.46,POST)
	for side: float in [-1,1]:
		for row: int in range(36):
			var height := .18+row*.205
			var width := minf(8.0,(7.49-height)*2.69)
			var wood := Color("a24a32").darkened(.05*(row%4))
			builder.box(Vector3(width,.195,.049),Vector3(0,height,3.019*side),wood,Vector3(-side*.089,0,0))
			if height<5:
				builder.box(Vector3(.052,.195,6.02),Vector3(side*4.017,height,0),wood,Vector3(0,0,side*.088))
		for edge: float in [-1,1]:
			builder.box(Vector3(.171,5.02,.171),Vector3(4*side,2.51,edge*3),FRAME)
			builder.box(Vector3(5.12,.17,.126),Vector3(side*2,5.99,edge*3.52),FRAME,Vector3(0,0,-side*.65))
		for rafter: int in range(15):
			builder.box(Vector3(5.13,.053,.043),Vector3(side*2.08,6.102,rafter*.48-3.36),POST,Vector3(0,0,-side*.65))
		builder.box(Vector3(1.85,.115,.36),Vector3(side*2.4,1.918,3.146),FRAME)
		builder.box(Vector3(.13,2.88,.164),Vector3(side*.844,1.44,3.124),FRAME)
		for shutter: float in [-1,1]:
			var offset := side*2.4+shutter*1.083
			builder.box(Vector3(.55,1.61,.112),Vector3(offset,2.8,3.109),IRON)
			for slat: int in range(9):
				builder.box(Vector3(.47,.093,.048),Vector3(offset,2.127+slat*.17,3.183),POST,Vector3(-.25,0,0))
		builder.box(Vector3(.125,2.81,.124),Vector3(side*1.14,1.405,4.14),FRAME)
		builder.beam(Vector3(side*1.14,2.19,4.14),Vector3(side*1.14,2.95,3.37),.067,FRAME)
	builder.box(Vector3(3.14,.171,1.75),Vector3(0,2.98,3.767),IRON,Vector3(.22,0,0))
	builder.box(Vector3(1.55,2.81,.067),Vector3(0,1.405,3.159),Color("38484a"))
	builder.box(Vector3(.91,.88,.067),Vector3(0,2.011,3.204),GLASS)
	builder.ellipsoid(Vector3.ONE*.072,Vector3(.58,1.239,3.243),Color("bf9655"))
	builder.box(Vector3(1.19,.214,1.19),Vector3(2,7.84,-1),IRON)
	builder.cone(.26,.26,.6,Vector3(2,8.2,-1),POST,16)
	for step: int in range(3):
		builder.box(Vector3(2.65,.27,.63),Vector3(0,.137-step*.18,3.54+step*.59),Color("776354"))
