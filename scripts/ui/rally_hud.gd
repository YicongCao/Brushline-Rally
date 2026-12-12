class_name RallyHUD
extends Control

const INK := Color("081116")
const PAPER := Color("f5faff")
const AMBER := Color("ffae4b")
const STAGE_COLORS := {
	"autumn": Color("ffda76"),
	"coast": Color("64f1d7"),
	"highland": Color("9acaff"),
	"desert": Color("ff9b83"),
}
const MUTED := Color("c2d1d6")
const RED := Color("ff554f")
const GAUGE_RECT := Rect2(994,454,262,242)
const TIMER_RECT := Rect2(994,22,262,58)
const NOTE_BADGE_RECT := Rect2(600,33,41,47)
const SLIP_ICON := preload("res://assets/ui/icons/wheel_slip.svg")
const CLOCK_ICON := preload("res://assets/ui/icons/sector.svg")
const HANDBRAKE_ICON: Texture2D = preload("res://assets/ui/icons/handbrake.svg")
const SHIFT_ICON: Texture2D = preload("res://assets/ui/icons/shift.svg")
const NOTE_TEXT := {"LEFT_1":"左弯 1", "LEFT_2":"左弯 2", "LEFT_3":"左弯 3", "LEFT_4":"左弯 4", "LEFT_5":"左弯 5", "LEFT_6":"左弯 6", "RIGHT_1":"右弯 1", "RIGHT_2":"右弯 2", "RIGHT_3":"右弯 3", "RIGHT_4":"右弯 4", "RIGHT_5":"右弯 5", "RIGHT_6":"右弯 6", "LEFT_MEDIUM":"左弯 3", "RIGHT_MEDIUM":"右弯 3", "LEFT_TIGHT":"左急弯", "RIGHT_TIGHT":"右急弯", "LOGS":"圆木障碍 · 勿切", "ROCKFALL":"前方落石", "CAUTION_NARROW":"注意 · 收窄勿切", "CUT":"弯心平整 · 可小切", "MUD_NARROW":"泥地 · 收窄", "WATER":"积水 · 减速", "ASPHALT":"进入柏油", "GRAVEL":"进入砂石", "CREST_JUMP":"坡顶 · 跳跃", "FINISH":"终点"}
var title_font: Font = RallyFonts.bold()
var number_font: Font = _racing_font()
var text_font: Font = RallyFonts.regular()
var gauge_font: Font = _racing_font()
static func _racing_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font=RallyFonts.DISPLAY
	font.fallbacks=[RallyFonts.bold()]
	font.variation_embolden=.65
	font.set_meta("comic_italic",true)
	font.variation_transform=Transform2D(Vector2(.88,0),Vector2(0,1),Vector2.ZERO)
	return font
var model: Dictionary = {}
var route_map := PackedVector2Array()
var map_min := Vector2.ZERO
var map_origin := Vector2(112,518)
var map_scale: float = 1
var ui_scale: float = 1
var ui_offset := Vector2.ZERO
var acrylic := RallyAcrylicPanels.new()
var hint_alpha: float = 0
var recovery_alpha: float = 0
var recovery_caption: String = ""
var sector_clock: float = 99
var seen_sectors: int = 0
var sector: Dictionary = {}
var aid_hold := {"abs":0.0,"tc":0.0,"esp":0.0}
var dial_shade := GradientTexture2D.new()
var accent := PAPER


func _ready() -> void:
	dial_shade.width = 384
	dial_shade.height = 384
	dial_shade.fill = GradientTexture2D.FILL_RADIAL
	dial_shade.fill_from = Vector2(.5,.5)
	dial_shade.fill_to = Vector2(1,.5)
	dial_shade.gradient = Gradient.new()
	dial_shade.gradient.offsets = PackedFloat32Array([0,.72,.89,1])
	dial_shade.gradient.colors = PackedColorArray([Color(INK,.79),Color(INK,.75),Color(INK,.39),Color(INK,0)])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(acrylic)


static func stage_color(stage: RallyStageDefinition) -> Color:
	return STAGE_COLORS.get(stage.environment_id,PAPER) if stage!=null else PAPER


func set_route(route: RallyStageRoute) -> void:
	accent = stage_color(route.definition)
	route_map.clear()
	var minimum := Vector2(INF,INF)
	var maximum := Vector2(-INF,-INF)
	for point: Vector3 in route.points:
		minimum = minimum.min(Vector2(point.x,point.z))
		maximum = maximum.max(Vector2(point.x,point.z))
	map_min = minimum
	map_scale = 120.0/maxf(1.0,(maximum-minimum).length())
	map_origin = Vector2(116,565)-(maximum-minimum)*map_scale*.5
	for i: int in range(0,route.points.size(),8):
		var point := Vector2(route.points[i].x,route.points[i].z)
		route_map.append((point-minimum)*map_scale)


static func data_for(car: RallyVehicle, session: RallyStageSession, paused: bool) -> Dictionary:
	var warning := ""
	var gate := mini(session.next_gate,session.gates.size()-1)
	var target := session.route.position_at(session.gates[gate])
	var local := car.basis.inverse()*(target-car.position)
	if session.phase == RallyStageSession.Phase.RUNNING:
		if session.miss_notice_remaining>0: warning = "漏过检查点 · +5 s" if not session.practice else "漏过检查点"
		elif car.linear_velocity.dot(session.route.tangent_at(session.progress)) < -2: warning = "逆行 · 请掉头"
	return {"speed":car.linear_velocity.length()*3.6,"rpm":car.drivetrain.rpm(),"redline":car.drivetrain.config.redline_rpm,
		"gear":"R" if car.drivetrain.gear<0 else ("N" if car.drivetrain.gear==0 else str(car.drivetrain.gear)),"drive_layout":car.drivetrain.config.drive_layout,
		"abs_on":car.aids.abs_enabled,"abs_active":car.aids.abs_active,"tc_on":car.drivetrain.tc_mode>0,"tc_active":car.drivetrain.tc_active,"esp_on":car.aids.esp_mode>0,"esp_active":car.aids.esp_active,
		"automatic":car.drivetrain.automatic,"throttle":car.command.throttle,"brake":car.command.brake,"handbrake":car.command.handbrake,
		"shift_sync":car.drivetrain.auto_shift_cut,"wheelspin":car.drivetrain.wheelspin > car.drivetrain.config.max_upshift_slip and car.command.throttle > 0.2 and car.drivetrain.gear > 0,
		"time":session.total_time(),"penalty":session.penalty,"progress":session.progress,"length":session.route.length-30,
		"gates":session.next_gate,"total_gates":session.gates.size(),"note":session.current_note if session.note_remaining>0 else "",
		"bend_degrees":note_bend(session),"note_distance":maxf(0,session.note_s-session.progress),"phase":int(session.phase),"countdown":session.countdown,
		"practice":session.practice,"paused":paused,"warning":warning,"surface":car.wheels[0].surface.surface_id,
		"position":Vector2(car.position.x,car.position.z),"heading":Vector2(-car.basis.z.x,-car.basis.z.z),
		"gate_times":session.gate_times.duplicate(),"split_times":session.split_times.duplicate(),"gate_number":gate+1,"gate_distance":car.position.distance_to(target),"gate_direction":Vector2(local.x,local.z).normalized()}


static func note_bend(session: RallyStageSession) -> float:
	if not (session.current_note.begins_with("LEFT") or session.current_note.begins_with("RIGHT")):return 0
	for note: Dictionary in session.route.notes:
		if is_equal_approx(float(note.s),session.note_s) and note.code==session.current_note:
			if note.has("degrees"): return float(note.degrees)
	return float(session.route.bend_profile(session.note_s,session.current_note.begins_with("LEFT")).degrees)


func refresh(value: Dictionary) -> void:
	var times: Array = value.get("split_times",[])
	if times.size()<seen_sectors:
		sector.clear()
		sector_clock = 99
	if times.size()>seen_sectors and not times.is_empty():
		var i := times.size()-1
		sector = {"number":i+1,"seconds":float(times[i])-(float(times[i-1]) if i>0 else 0.0)}
		var best: Array = value.get("best_splits",[])
		if best.size()>i:
			sector["delta"] = sector.seconds-(float(best[i])-(float(best[i-1]) if i>0 else 0.0))
		sector_clock = 0
	seen_sectors = times.size()
	model = value
	queue_redraw()


func _process(dt: float) -> void:
	if model.is_empty() or model.get("paused",false): return
	for key: String in aid_hold:
		aid_hold[key]=.16 if model.get(key+"_active",false) else maxf(0,float(aid_hold[key])-dt)
	sector_clock += dt
	var driving := int(model.get("phase",0))!=RallyStageSession.Phase.FINISHED
	hint_alpha = move_toward(hint_alpha,1.0 if driving and float(model.get("speed",0))<.8 else 0.0,dt/.14)
	var recovering: bool = model.get("recovery_hint",false) and driving
	if recovering: recovery_caption=str(model.get("recovery_reason","车辆受困"))
	recovery_alpha=move_toward(recovery_alpha,1.0 if recovering else 0.0,dt/.2)
	if model.get("reduced_motion",false): recovery_alpha=1.0 if recovering else 0.0
	queue_redraw()


static func speed_text(value: float) -> String:
	return "%02d"%maxf(value,0)


static func time_text(value: float) -> String:
	return "%02d:%06.3f" % [int(value)/60,fmod(value,60)]


static func layout_for(viewport: Vector2) -> Dictionary:
	var factor := minf(viewport.x/1280,viewport.y/720)
	return {"scale":factor,"offset":(viewport-Vector2(1280,720)*factor)*0.5}


func _draw() -> void:
	if model.is_empty(): return
	var layout := layout_for(size)
	ui_scale = layout.scale
	ui_offset = layout.offset
	acrylic.ui_scale = ui_scale
	acrylic.ui_offset = ui_offset
	acrylic.regions.clear()
	acrylic.queue_redraw()
	draw_set_transform(ui_offset,0,Vector2.ONE*ui_scale)
	var auto_label := str(model.get("label",""))
	_draw_timing(not auto_label.is_empty())
	var best_time := float(model.get("best_time",-1))
	_draw_sector()
	if model.get("show_fps",false): text("%d FPS"%Engine.get_frames_per_second(),Vector2(1180,124),13,MUTED,number_font)
	_draw_note()
	_draw_map()
	if int(model.get("camera_mode",0))!=2: _draw_gauge()
	var remaining := float(model.get("reverse_remaining",0))
	if remaining>0:
		panel(Rect2(440,536,400,68))
		center_text("保持制动挂倒挡 · %.1f 秒"%remaining,Vector2(640,563),17,AMBER)
		draw_rect(Rect2(460,579,360,7),Color("40574b"))
		draw_rect(Rect2(460,579,360*clampf(remaining/RallyReverseAssist.HOLD_SECONDS,0,1),7),AMBER)
	elif model.get("returning_forward",false):
		center_text("切回前进挡：正在制动至停稳",Vector2(640,578),17,AMBER)
	elif model.gear=="R" and model.get("reverse_assist",false):
		var hints: Dictionary = model.get("control_hints",control_hints({},false))
		_draw_key(hints.brake,Rect2(462,550,70,32),1)
		text("倒车",Vector2(544,573),16,PAPER)
		_draw_key(hints.forward,Rect2(660,550,70,32),1)
		text("前进",Vector2(742,573),16,PAPER)
	if not model.paused:
		if recovery_alpha>0 and model.phase!=RallyStageSession.Phase.FINISHED:
			_draw_recovery()
		elif not str(model.warning).is_empty():
			panel(Rect2(422,625,435,44),Color(0.15,0.08,0.05,0.94))
			center_text(model.warning,Vector2(640,653),15,AMBER)
		elif hint_alpha>0 and model.phase!=RallyStageSession.Phase.FINISHED:
			_draw_control_hints()

	if model.paused:
		center_text("已暂停",Vector2(640,137),20,AMBER)
	elif model.phase == RallyStageSession.Phase.COUNTDOWN and remaining<=0:
		panel(Rect2(579,270,122,112))
		center_text(str(ceili(model.countdown)),Vector2(640,352),74,AMBER,number_font)
		center_text("踩油即可发车",Vector2(640,410),17,PAPER)
	elif model.phase == RallyStageSession.Phase.ARMED:
		center_text("出发 · 穿过起点开始计时",Vector2(640,168),20,PAPER)
	elif model.phase == RallyStageSession.Phase.FINISHED:
		panel(Rect2(400,205,480,270))
		draw_texture_rect(RallyGateSymbols.texture("finish"),Rect2(617,213,46,46),false,AMBER)
		center_text(str(model.get("stage_title","夕照松岭"))+" · 完赛",Vector2(640,280),17,PAPER)
		center_text(time_text(model.time),Vector2(640,336),42,PAPER,number_font)
		center_text("行驶 %s  + 罚时 %ds  /  检查点 %d/%d"%[time_text(float(model.get("elapsed",model.time-model.penalty))),model.penalty,model.gates,model.total_gates],Vector2(640,374),14,MUTED)
		var result_line := str(model.get("best_label","个人最佳"))
		if best_time>=0: result_line += "  "+time_text(best_time)
		if model.get("new_record",false): result_line = "新纪录  ·  "+result_line
		center_text(result_line,Vector2(640,405),14,AMBER)
		if not auto_label.is_empty(): center_text(auto_label+" 参考驾驶",Vector2(640,429),12,MUTED)
		var hints: Dictionary = model.get("control_hints",control_hints({},false))
		_draw_key(hints.restart,Rect2(464,435,74,30),1)
		text("重跑",Vector2(548,457),15,PAPER)
		_draw_key(hints.pause,Rect2(641,435,74,30),1)
		text("设置",Vector2(725,457),15,PAPER)


func _draw_timing(automatic: bool) -> void:
	_strip(Rect2(24,22,252,58),false)
	var fraction := clampf(float(model.progress)/maxf(1,model.length),0,1)
	text(str(model.get("stage_title","")),Vector2(40,53),19,PAPER,title_font)
	if automatic: text("AUTO",Vector2(135,52),13,AMBER,number_font)
	center_text("%d%%"%roundi(fraction*100),Vector2(232,53),19,accent,number_font)
	draw_line(Vector2(41,67),Vector2(256,67),Color(INK,.42),4.5,true)
	draw_line(Vector2(41,67),Vector2(256,67),Color(PAPER,.35),2.5,true)
	draw_line(Vector2(41,67),Vector2(41+215*fraction,67),accent,3,true)
	for sector_index: int in range(1,3):
		var offset := 41+sector_index*215.0/3
		draw_line(Vector2(offset,63),Vector2(offset,71),Color(PAPER,.84),1.5,true)
	draw_circle(Vector2(41+215*fraction,67),3.1,PAPER,true,-1,true)
	_strip(TIMER_RECT,true)
	_strip_icon(CLOCK_ICON,Rect2(1014,37,26,26),accent)
	var clock := time_text(model.time)
	var whole := clock.get_slice(".",0)
	var width := number_font.get_string_size(whole,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x
	text(whole,Vector2(1172-width,64),36,PAPER,number_font)
	text("."+clock.get_slice(".",1),Vector2(1174,63),23,accent,number_font)
	if model.penalty>0: text("+%d s"%model.penalty,Vector2(1195,102),16,AMBER,number_font)


func _strip(rect: Rect2,reverse: bool) -> void:
	var start := rect.position
	var end := rect.end
	var cut := 10.0
	var shape := PackedVector2Array([start,Vector2(end.x-cut,start.y),Vector2(end.x,start.y+cut),end,Vector2(start.x+cut,end.y),Vector2(start.x,end.y-cut)])
	var heavy := Color(INK,.38)
	var soft := Color(INK,.10)
	if reverse:
		shape = PackedVector2Array([start+Vector2(cut,0),Vector2(end.x,start.y),end-Vector2(0,cut),end-Vector2(cut,0),Vector2(start.x,end.y),start+Vector2(0,cut)])
	var left := soft if reverse else heavy
	var right := heavy if reverse else soft
	draw_polygon(shape,PackedColorArray([left,right,right,right,left,left]))
	var edge := end.x if reverse else start.x
	draw_line(Vector2(edge,start.y),Vector2(edge,end.y-cut),Color(accent,.76),2,true)


func _strip_icon(icon: Texture2D,rect: Rect2,color: Color) -> void:
	draw_texture_rect(icon,Rect2(rect.position+Vector2.DOWN*1.3,rect.size),false,Color(INK,.76))
	draw_texture_rect(icon,rect,false,color)


static func pacenote_arrow(code: String,at: Vector2 = Vector2.ZERO) -> Dictionary:
	var side := -1.0 if code.begins_with("LEFT") else 1.0
	var tight := code.ends_with("TIGHT")
	var bend := at+Vector2(0,-10) if tight else at
	var end := bend+Vector2(side*19,0) if tight else at+Vector2(side*16,-16)
	var forward := (end-bend).normalized()
	var across := Vector2(-forward.y,forward.x)
	# Derive the pointed tip and its symmetric base from the same final segment.
	# Screen Y points down: a medium right turn ends up-right, not down-right.
	var tip := end+forward*10
	var base := tip-forward*17
	return {"path":PackedVector2Array([at+Vector2(0,25),bend,end]),
		"head":PackedVector2Array([tip,base+across*8,base-across*8])}


func _draw_note() -> void:
	var code := str(model.note)
	if code.is_empty(): return
	var at := Vector2(559,57)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK,.56)
	box.set_corner_radius_all(10)
	box.border_color = Color(PAPER,.14)
	box.set_border_width_all(1)
	box.shadow_size = 5
	box.shadow_color = Color(INK,.18)
	draw_style_box(box,Rect2(520,22,240,70))
	if code.begins_with("LEFT") or code.begins_with("RIGHT"):
		var turn := RallyComicHUDArt.turn(code,float(model.get("bend_degrees",-1)))
		_draw_turn(at,turn)
		var badge := NOTE_BADGE_RECT
		var frame := StyleBoxFlat.new()
		frame.bg_color=turn.color
		frame.set_corner_radius_all(5)
		draw_style_box(frame,badge)
		center_text(str(turn.grade),Vector2(617,69),33,INK,number_font)
		center_text(("右" if turn.right else "左")+("急弯" if turn.grade==1 else "弯"),Vector2(695,48),14,turn.color,title_font)
	else:
		if code == "FINISH":
			draw_texture_rect(RallyGateSymbols.texture("finish"),Rect2(at-Vector2(25,25),Vector2(50,50)),false)
		elif code == "CREST_JUMP":
			draw_polyline(PackedVector2Array([at+Vector2(-24,14),at+Vector2(-8,-3),at+Vector2(7,-3),at+Vector2(25,14)]),AMBER,4,true)
		elif code == "LOGS":
			for row: int in range(3):
				for col: int in range(3-row):
					var center := at+Vector2((col-(2-row)*.5)*15,12-row*13)
					draw_circle(center,6.5,AMBER,false,2,true)
					draw_circle(center,2.8,PAPER,false,1,true)
			draw_line(at+Vector2(-24,24),at+Vector2(24,-24),RED,3,true)
		elif code == "CUT":
			draw_polyline(PackedVector2Array([at+Vector2(-20,22),at+Vector2(12,-18),at+Vector2(22,-18)]),Color("9fc9c5"),4,true)
			draw_arc(at+Vector2(19,20),35,PI,PI*1.5,12,PAPER,2,true)
		elif code == "WATER":
			for y: int in range(3): draw_polyline(PackedVector2Array([at+Vector2(-22,y*9-9),at+Vector2(-8,y*9-14),at+Vector2(6,y*9-9),at+Vector2(20,y*9-14)]),Color("9fc9c5"),3,true)
		elif code == "ROCKFALL":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-18,-12),at+Vector2(-4,-23),at+Vector2(15,-16),at+Vector2(22,5),at+Vector2(8,19),at+Vector2(-15,15)]),AMBER)
			draw_polyline(PackedVector2Array([at+Vector2(-25,-24),at+Vector2(-16,-15),at+Vector2(-20,-7)]),PAPER,2,true)
			draw_polyline(PackedVector2Array([at+Vector2(21,-28),at+Vector2(14,-19),at+Vector2(21,-12)]),PAPER,2,true)
		else:
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-23),at+Vector2(24,20),at+Vector2(-24,20)]),AMBER)
			center_text("!",at+Vector2(0,13),27,INK,title_font)
		var short_labels := {"LOGS":"勿切","ROCKFALL":"落石","CAUTION_NARROW":"收窄","CUT":"可切","MUD_NARROW":"泥地","WATER":"积水","ASPHALT":"柏油","GRAVEL":"砂石","CREST_JUMP":"飞坡","FINISH":"终点"}
		center_text(short_labels.get(code,"注意"),Vector2(695,48),14,PAPER,title_font)
		draw_line(Vector2(621,38),Vector2(621,76),Color(AMBER,.6),2,true)
	center_text("%d m"%model.note_distance,Vector2(693,76),24,PAPER,gauge_font)


func _draw_turn(at: Vector2,turn: Dictionary) -> void:
	var side := 1.0 if turn.right else -1.0
	var angle := deg_to_rad(clampf(float(turn.degrees),18,170))
	var radius := lerpf(19,13,smoothstep(1.4,2.9,angle))
	var origin := at+Vector2(-side*radius*.68,3)
	var path := PackedVector2Array([origin+Vector2.DOWN*19])
	for sample: int in range(15):
		var phase := sample*angle/14
		path.append(origin+Vector2(side*(1-cos(phase)),-sin(phase))*radius)
	var tangent := Vector2(side*sin(angle),-cos(angle))
	var across := tangent.orthogonal()
	var end := path[-1]+tangent*(5 if angle>1.2 else 9)
	path.append(end)
	draw_polyline(path,turn.color,6,true)
	draw_colored_polygon(PackedVector2Array([end+tangent*12,end-tangent*3+across*9,end-tangent*3-across*9]),turn.color)


func _draw_map() -> void:
	var center := Vector2(116,565)
	_halo(center,92,.30)
	draw_arc(center,78,0,TAU,90,Color(PAPER,.16),1,true)
	for index: int in range(4):
		var tick := Vector2.from_angle(index*PI*.5)
		draw_line(center+tick*73,center+tick*81,Color(PAPER,.50),1.5,true)
	if route_map.size()>1:
		var points := PackedVector2Array()
		for point: Vector2 in route_map: points.append(map_origin+point)
		draw_polyline(points,Color(INK,.86),7,true)
		draw_polyline(points,Color(PAPER,.90),3.4,true)
		var completed := clampi(int((points.size()-1)*model.progress/model.length),1,points.size()-1)
		draw_polyline(points.slice(0,completed+1),accent,3.4,true)
		draw_circle(points[-1],4,PAPER,true,-1,true)
		if model.has("ghost_position"):
			var ghost_at: Vector2 = map_origin+(model.ghost_position-map_min)*map_scale
			draw_arc(ghost_at,5,0,TAU,16,Color("85dcdf"),2,true)
			var ghost_end := clampi(int((points.size()-1)*float(model.ghost_progress)/float(model.length)),1,points.size()-1)
			for n: int in range(0,ghost_end,3): draw_line(points[n],points[mini(n+1,ghost_end)],Color(.52,.86,.87,.7),1,true)
		var position: Vector2 = map_origin+(model.position-map_min)*map_scale
		var forward: Vector2 = model.heading.normalized()
		var side := Vector2(-forward.y,forward.x)
		draw_circle(position,10,INK,true,-1,true)
		draw_colored_polygon(PackedVector2Array([position+forward*10,position-forward*7+side*7,position-forward*4,position-forward*7-side*7]),AMBER)
	_strip(Rect2(34,653,164,39),false)
	_strip_icon(RallyGateSymbols.texture("checkpoint"),Rect2(43,660,24,24),PAPER)
	text("%02d"%model.get("gate_number",1),Vector2(74,679),18,accent,number_font)
	draw_line(Vector2(108,663),Vector2(108,681),Color(PAPER,.3),1,true)
	center_text("%d m"%model.get("gate_distance",0),Vector2(149,679),17,PAPER,gauge_font)


func _draw_gauge() -> void:
	var center := Vector2(1137,577)
	_halo(center,120)
	var rpm_ratio := clampf(float(model.rpm)/maxf(float(model.redline),1),0,1)
	var start := deg_to_rad(147)
	var sweep := deg_to_rad(246)
	var highlight := RED if rpm_ratio>.92 else accent
	draw_arc(center,103,start,start+sweep,96,Color(INK,.69),13,true)
	draw_arc(center,92,start,start+sweep,96,Color(PAPER,.35),1,true)
	for index: int in range(60):
		var tick := Vector2.from_angle(start+sweep*index/59)
		var hot := index>=52
		var lit := index<rpm_ratio*60
		var pigment := RED if hot else (AMBER if index>=46 else accent)
		if not lit: pigment = Color(RED,.55) if hot else Color(PAPER,.28)
		draw_line(center+tick*(95 if index%5==0 else 99),center+tick*108,pigment,4,true)
	var pointer := Vector2.from_angle(start+sweep*rpm_ratio)
	draw_line(center+pointer*88,center+pointer*112,PAPER,2.8,true)
	var gear_box := StyleBoxFlat.new()
	gear_box.bg_color = highlight
	gear_box.set_corner_radius_all(5)
	draw_style_box(gear_box,Rect2(1114,501,46,40))
	center_text(str(model.gear),Vector2(1134,532),30,INK,gauge_font)
	center_text(speed_text(model.speed),Vector2(1132,605),69,PAPER,gauge_font)
	center_text("KM/H",Vector2(1136,626),13,MUTED,gauge_font)
	var states := [model.get("wheelspin",false),model.handbrake>.1,model.get("shift_sync",false)]
	for index: int in range(3):
		if not states[index]: continue
		var icon: Texture2D = [SLIP_ICON,HANDBRAKE_ICON,SHIFT_ICON][index]
		var location := Vector2(989,540+index*34)
		draw_circle(location,15,Color(INK,.87),true,-1,true)
		draw_texture_rect(icon,Rect2(location-Vector2.ONE*11,Vector2.ONE*22),false,RED if index==1 else AMBER)
	for aid_index: int in range(3):
		var key: String=["abs","tc","esp"][aid_index]
		var on: bool=model.get(key+"_on",false)
		var active: bool=(model.get(key+"_active",false) or float(aid_hold[key])>0) and on
		var center_x := 1089+aid_index*48
		var ink := AMBER if active else Color(PAPER,.77 if on else .49)
		draw_style_box(_aid_frame(ink,active),Rect2(center_x-20,653,40,18))
		center_text(key.to_upper(),Vector2(center_x-1,667),12,INK if active else ink,gauge_font)
		if not on: draw_line(Vector2(center_x-18,671),Vector2(center_x+18,653),ink,1.5,true)
	draw_rect(Rect2(1071,638,132,5),Color(PAPER,.26))
	draw_rect(Rect2(1071,638,132*model.throttle,5),accent)
	draw_rect(Rect2(1203-132*model.brake,638,132*model.brake,5),RED)


func _halo(center: Vector2,radius: float,opacity: float=1.0) -> void:
	var extent := Vector2.ONE*radius*1.06
	draw_texture_rect(dial_shade,Rect2(center-extent,extent*2),false,Color(Color.WHITE,opacity))


func panel(rect: Rect2, color: Color = Color(0.035,0.09,0.075,0.90)) -> void:
	var p := rect.position
	var e := rect.end
	var polygon := PackedVector2Array([p+Vector2(14,0),Vector2(e.x,p.y),e-Vector2(14,0),Vector2(p.x,e.y)])
	var tint := Color(.016,.018,.022,.84)
	if color.r > color.g: tint = Color(color,.82)
	var opacity := clampf(color.a/.90,0,1)
	tint.a *= opacity
	acrylic.regions.append({"shape":polygon,"tint":tint})
	var border := polygon.duplicate()
	border.append(polygon[0])
	draw_polyline(border,Color(.9,.86,.77,.16*opacity),1,true)
	draw_line(p+Vector2(14,0),p+Vector2(minf(50,rect.size.x*.20),0),Color(accent,opacity),3,true)


func text(value: String, at: Vector2, font_size: int, color: Color = PAPER, font: Font = null) -> void:
	var face := text_font if font==null else font
	var baseline := at
	if face.has_meta("comic_italic"):
		# Shear the canvas in screen coordinates: tops move right, baseline stays
		# level. FontVariation shear also distorts advances on some font backends.
		var canvas := Transform2D(Vector2(ui_scale,0),Vector2(0,ui_scale),ui_offset)
		draw_set_transform_matrix(canvas*Transform2D(Vector2(1,0),Vector2(-.135,1),at))
		baseline=Vector2.ZERO
	if font_size<=36 and color.get_luminance()>.35:
		draw_string_outline(face,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,1,Color(INK,.54*color.a))
	draw_string(face,baseline+Vector2(0,1.3),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(0.015,.025,.03,.72*color.a))
	draw_string(face,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
	if face.has_meta("comic_italic"):draw_set_transform(ui_offset,0,Vector2.ONE*ui_scale)


func center_text(value: String, at: Vector2, font_size: int, color: Color = PAPER, font: Font = null) -> void:
	var selected := text_font if font==null else font
	text(value,at-Vector2(selected.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*0.5,0),font_size,color,selected)


func _draw_sector() -> void:
	if sector.is_empty() or sector_clock>3.3: return
	# Two short flashes, then a steady readable hold and a crisp 200 ms fade.
	if (sector_clock>.12 and sector_clock<.24) or (sector_clock>.36 and sector_clock<.48): return
	var opacity := 1-smoothstep(3.1,3.3,sector_clock)
	panel(Rect2(465,126,350,77 if sector.has("delta") else 54),Color(.035,.09,.075,.41*opacity))
	draw_texture_rect(preload("res://assets/ui/icons/sector.svg"),Rect2(481,141,25,25),false,Color(accent,opacity))
	text("%02d  %s"%[sector.number,time_text(sector.seconds)],Vector2(526,159),20,Color(PAPER,opacity),number_font)
	if sector.has("delta"):
		text("%+.2f s"%sector.delta,Vector2(526,190),19,Color(Color("91d5b2") if sector.delta<=0 else RED,opacity),number_font)


func _aid_frame(ink: Color,active: bool) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color=ink if active else Color(INK,.12)
	frame.border_color=ink if active else Color(ink,ink.a*.45)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(3)
	return frame


static func control_hints(bindings: Dictionary,gamepad: bool) -> Dictionary:
	var result := {"gamepad":gamepad}
	for entry: Array in [["reset",KEY_R],["pause",KEY_ESCAPE],["camera",KEY_C],["debug",KEY_T],["auto",KEY_F10],["restart",KEY_F5],["forward",KEY_W],["brake",KEY_S]]:
		var code := int(bindings.get(str(entry[1]),entry[1]))
		result[entry[0]]=OS.get_keycode_string(code).replace("Escape","Esc")
	if gamepad:
		result.merge({"reset":"Y","pause":"Start","camera":"X","restart":"Back","forward":"RT","brake":"LT"},true)
	return result


func _draw_key(caption: String,rect: Rect2,opacity: float,highlight: bool=false) -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color=Color(AMBER,opacity) if highlight else Color(PAPER,.08*opacity)
	frame.border_color=Color(PAPER,opacity) if highlight else Color(PAPER,.65*opacity)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(4)
	draw_style_box(frame,rect)
	var px := 16
	while px>8 and text_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>rect.size.x-10: px-=1
	center_text(caption,rect.get_center()+Vector2(0,px*.36),px,Color(INK if highlight else PAPER,opacity))


func _draw_recovery() -> void:
	var opacity := recovery_alpha
	var hints: Dictionary = model.get("control_hints",control_hints({},false))
	panel(Rect2(416,604,448,78),Color(.15,.08,.05,.90*opacity))
	draw_texture_rect(preload("res://assets/ui/icons/reset.svg"),Rect2(437,625,28,28),false,Color(AMBER,opacity))
	text(recovery_caption,Vector2(480,633),20,Color(PAPER,opacity),title_font)
	text("恢复至安全位置 / 罚时 5 秒" if model.get("recovery_penalty",0)>0 else "恢复至安全位置",Vector2(480,660),13,Color(MUTED,opacity))
	_draw_key(hints.reset,Rect2(704,619,90,36),opacity,true)
	text("复位",Vector2(806,644),16,Color(AMBER,opacity))


func _draw_control_hints() -> void:
	var hints: Dictionary = model.get("control_hints",control_hints({},false))
	var entries: Array = [["pause","设置"],["camera","视角"],["reset","复位"]]
	if not hints.gamepad: entries.append_array([["debug","遥测"],["auto","自动驾驶"]])
	var width := entries.size()*130.0+24
	var x := 640-width*.5
	panel(Rect2(x,648,width,46),Color(.035,.09,.075,.32*hint_alpha))
	for entry: Array in entries:
		_draw_key(hints[entry[0]],Rect2(x+12,656,60,30),hint_alpha,entry[0]=="reset")
		text(entry[1],Vector2(x+80,677),13,Color(AMBER if entry[0]=="reset" else PAPER,hint_alpha))
		x+=130
