class_name RallyCameraRig
extends RefCounted

const COCKPIT := preload("res://scripts/visual/cockpit_details.gd")

var definition: RallyVehicleDefinition
var appearance_body: Node3D
var dashboard := Node3D.new()
var steering_wheel := Node3D.new()
var display: Label3D
var display_viewport: SubViewport
var racing_display: RallyCockpitDisplay
var shift_lights: Array[StandardMaterial3D] = []
var display_clock: float = 0
var chase_position := Vector3.ZERO
var history_valid: bool = false
var last_mode: int = -1
var elapsed: float = 0
var view_angles := Vector2.ZERO


func build(camera: Camera3D) -> void:
	dashboard.name = "SimplifiedCockpit"
	dashboard.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.add_child(dashboard)
	COCKPIT.dashboard(dashboard,definition.accent if definition!=null else Color("56585f"))
	steering_wheel.position = Vector3(-.206,-.247,-.55)
	dashboard.add_child(steering_wheel)
	COCKPIT.wheel(steering_wheel)
	display = Label3D.new()
	display.position = Vector3(0.20,-0.285,-0.62)
	display.font_size = 28
	display.pixel_size = 0.0010
	display.modulate = Color("f0c37a")
	dashboard.add_child(display)
	display.visible = false
	display_viewport = SubViewport.new()
	display_viewport.size = Vector2i(768,300)
	display_viewport.disable_3d = true
	display_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	dashboard.add_child(display_viewport)
	racing_display = RallyCockpitDisplay.new()
	display_viewport.add_child(racing_display)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.416,.1625)
	screen.mesh = quad
	screen.position = Vector3(.157,-.235,-.620)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var screen_material := StandardMaterial3D.new()
	screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_material.albedo_texture = display_viewport.get_texture()
	screen.material_override = screen_material
	dashboard.add_child(screen)
	for i: int in range(12):
		var led := GrayboxGeometry.box(dashboard,"ShiftLED",Vector3(.021,.009,.009),Vector3(.003+i*.028,-.14,-.621),Color("24332c"))
		var led_material := StandardMaterial3D.new()
		led_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		led.get_child(0).material_override = led_material
		led.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shift_lights.append(led_material)
	dashboard.visible = false


func reset() -> void:
	history_valid = false
	view_angles=Vector2.ZERO


func update(camera: Camera3D,car: RallyVehicle,mode: int,motion: bool,paused: bool,dt: float,look: Vector2 = Vector2.ZERO) -> void:
	if not paused: elapsed += dt
	if mode!=last_mode:
		reset()
		last_mode = mode
	if not paused:
		view_angles.x=wrapf(view_angles.x+look.x*2.1*dt,-PI,PI)
		view_angles.y=clampf(view_angles.y-look.y*1.25*dt,-.20,.65)
	var pose := car.get_global_transform_interpolated()
	if mode==0:
		var forward := Vector3(-pose.basis.z.x,0,-pose.basis.z.z).normalized()
		var right := forward.cross(Vector3.UP)
		var distance := 6.18+maxf(car.config.body_size.z-3.65,0)*.49
		var target := pose.origin-forward*cos(view_angles.x)*distance+right*sin(view_angles.x)*distance+Vector3.UP*(2.05+sin(view_angles.y)*4)
		chase_position = chase_position.lerp(target,1-exp(-9*dt)) if history_valid else target
		camera.position = chase_position
		camera.look_at(pose.origin+forward*(9*(1-smoothstep(0,.9,absf(view_angles.x))))+Vector3.UP*.94)
		history_valid = true
	else:
		var offset := Vector3(0,0.74,-0.80) if mode==2 else Vector3(0,0.72,-1.40)
		if definition!=null:
			offset = definition.cockpit_offset if mode==2 else definition.hood_offset
			if appearance_body!=null: offset=RallyVehicleAppearance.mount(appearance_body,"CameraCockpit" if mode==2 else "CameraHood",offset)
			if mode==2 and definition.vehicle_id=="R200": offset.z -= .25
		if motion: offset.y += sin(elapsed*37)*minf(car.linear_velocity.length()/20,1)*0.005
		camera.position = pose*offset
		var head := pose.basis*Basis(Vector3.UP,-view_angles.x)*Basis(Vector3.RIGHT,view_angles.y)
		camera.look_at(camera.position-head.z*40,head.y)
		# Keep the dashboard attached to the car while the driver's head turns.
		dashboard.global_basis=pose.basis.scaled(Vector3.ONE*.46)
	dashboard.visible = mode==2
	display_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode==2 else SubViewport.UPDATE_DISABLED
	display_clock += dt
	if mode==2 and display_clock>0.05:
		display_clock = 0
		racing_display.refresh(car)
		for i: int in range(shift_lights.size()):
			var lit := car.drivetrain.rpm()/car.drivetrain.config.redline_rpm > 0.30+i*0.055
			shift_lights[i].albedo_color = (RallyHUD.RED if i>9 else (RallyHUD.AMBER if i>6 else racing_display.accent)) if lit else Color("22392f")
	steering_wheel.rotation.z = -car.command.steer*1.4
	var gear := "R" if car.drivetrain.gear<0 else ("N" if car.drivetrain.gear==0 else str(car.drivetrain.gear))
	display.text = "%03d  %s\n%04d RPM"%[car.linear_velocity.length()*3.6,gear,car.drivetrain.rpm()]
