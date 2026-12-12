extends SceneTree

const SHOTS := {
	"sunset_ridge": ["F160", 430, 1256, 382],
	"sunlit_cape": ["R200", 1390, 355, 1342],
	"misty_highlands": ["WRX", 1580, 928, 1532],
	"redrock_canyon": ["A240", 465, 2670, 450],
}
const EXTRA_CARS := {"sunset_ridge":"DELTA","sunlit_cape":"P7","misty_highlands":"EVO6","redrock_canyon":"I20"}
var output := "res://logs/cinema/"
var app: RallyGameApp
var overview: Image
var overview_index := 0
var drive_frame := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var options := OS.get_cmdline_user_args()
	var resolution := Vector2i(1920,1080) if "--1080" in options else Vector2i(1280,720)
	var fleet := "--fleet" in options
	var single := ""
	if "--single" in options:
		var stage_index := options.find("--single")+1
		if stage_index>=options.size() or not SHOTS.has(options[stage_index]):
			push_error("Expected a stage ID after --single")
			quit(1)
			return
		single = options[stage_index]
	if fleet: output += "fleet/"
	if "--drive" in options:
		output += "drive/"
		if not single.is_empty(): output += single+"/"
	elif single.is_empty(): overview = Image.create_empty(1920,1080,false,Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = resolution
	DisplayServer.window_set_size(resolution)
	AudioServer.set_bus_mute(0,true)
	app = load("res://scenes/game/game.tscn").instantiate()
	app.test_mode = true
	app.profile.path = "user://cinema-%d/profile.json"%OS.get_process_id()
	root.add_child(app)
	app.profile.data = RallyProfileStore.fresh()
	app.profile.data.plate = "沪A12345678"
	app.practice = true
	for stage: String in SHOTS:
		if not single.is_empty() and stage!=single: continue
		var shot: Array = SHOTS[stage]
		app.chosen_stage = stage
		app.chosen_vehicle = EXTRA_CARS[stage] if fleet else shot[0]
		await app.start_race()
		var race: Node3D = app.race
		for signal_name: String in ["safety_pause_requested","pause_requested","focus_returned"]:
			for connection: Dictionary in race.controls.get_signal_connection_list(signal_name):
				race.controls.disconnect(signal_name,connection.callable)
		race.controls.set_process_input(false)
		race.controls.set_process_unhandled_input(false)
		race.controls.resume()
		race.pause_menu.hide()
		paused = false
		var route: RallyStageRoute = race.generator.route
		if "--drive" in options:
			await drive(race,stage,shot[3])
			await app.leave_race()
			await process_frame
			continue
		race.set_physics_process(false)
		race.set_process(false)
		for station: int in [shot[1],shot[2]]:
			race.vehicle.freeze = false
			race.vehicle.request_reset(route.pose_at(station))
			race.vehicle.command.brake = 1
			for tick: int in range(90): await physics_frame
			race.vehicle.freeze = true
			var pose: Transform3D = race.vehicle.global_transform
			race.session.phase = RallyStageSession.Phase.RUNNING
			race.session.progress = station
			race.session.next_gate = 1
			while race.session.gates[race.session.next_gate]<station: race.session.next_gate+=1
			race.vehicle.command.brake = 0
			race.presentation.camera_rig.reset()
			race.presentation.update(.016)
			var model := RallyHUD.data_for(race.vehicle,race.session,false)
			if station==shot[1] and "--stopped" in options:
				model.stage_title = race.challenge.stage.title
				race.game_hud.refresh(model)
				await snap(stage+"-stopped")
			model.merge({"speed":118,"rpm":5800,"gear":"4","throttle":.68,"time":station/21.0,
				"stage_title":race.challenge.stage.title,"note":"RIGHT_3","bend_degrees":90,"note_distance":63,
				"surface":race.generator.definition.surface_id(station)},true)
			race.game_hud.refresh(model)
			race.game_hud.visible = station==shot[1]
			await snap(stage+("-hud" if race.game_hud.visible else "-road"))
			if station==shot[1] and "--braking" in options:
				race.vehicle.command.brake = .88
				model.brake = .88
				model.throttle = 0
				race.game_hud.refresh(model)
				race.presentation.update(.016)
				await snap(stage+"-braking")
				race.vehicle.command.brake = 0
				race.presentation.update(.016)
				model.brake = 0
			if station==shot[1] and "--cockpit" in options:
				race.camera_mode = 2
				model.camera_mode = 2
				race.game_hud.refresh(model)
				race.presentation.update(.12)
				await snap(stage+"-cockpit")
				race.camera_mode = 0
				race.presentation.update(.12)
			race.game_hud.hide()
			race.camera.position = pose*Vector3(-3.25,1.1,4.6 if station==shot[1] else -4.6)
			race.camera.look_at(pose.origin+Vector3.UP*.12)
			race.camera.fov = 38
			await snap(stage+("-rear" if station==shot[1] else "-front"))
			race.camera.fov = 62
		await app.leave_race()
		await process_frame
	if overview!=null and overview_index==4:
		if overview.save_jpg(output+"stages.jpg",.94)!=OK: push_error("Could not save stage grid")
	app.audio.stop_all()
	await create_timer(.12,true,false,true).timeout
	app.queue_free()
	await process_frame
	await process_frame
	quit()


func drive(race: Node3D,stage: String,start: float) -> void:
	var route: RallyStageRoute = race.generator.route
	var pose := route.pose_at(start)
	race.session.projection_hint = route.index_at(start)
	race.session.previous = pose.origin
	race.session.progress = start
	while race.session.gates[race.session.next_gate]<start: race.session.next_gate += 1
	race.session.phase = RallyStageSession.Phase.RUNNING
	race.vehicle.request_reset(pose)
	race._set_autopilot_mode_name("vgamepad")
	race.auto_driver.reset_navigation(route,pose.origin)
	race.camera_snap = true
	for tick: int in range(420): await physics_frame
	var begin: float = race.session.total_time()
	race.vehicle.command_source = func(speed: float,dt: float) -> DriverCommand:
		var command: DriverCommand = race._driver_command(speed,dt)
		var elapsed: float = race.session.total_time()-begin
		if elapsed>1.9 and elapsed<2.72:
			command.throttle = 0
			command.brake = .76
		return command
	for frame: int in range(120):
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_jpg(output+"%04d.jpg"%drive_frame,.96)!=OK:
			push_error("Could not save drive frame %d"%drive_frame)
			quit(1)
			return
		drive_frame += 1
		if frame%30==0: print(stage," ",frame," ",race.session.progress," m ",race.vehicle.linear_velocity.length()*3.6," km/h ",race.vehicle.command.brake," brake")
	race.vehicle.command_source = race._driver_command
	var duration: float = race.session.total_time()
	race.trajectory.capture(duration,race.vehicle,true)
	race.session.phase = RallyStageSession.Phase.FINISHED
	app.show_results({"elapsed":duration,"penalty":0,"total_time":duration,"splits":[],"outcome":{"eligible":false}})
	app._set_immersive(true)
	race.replay.playing = false
	race.replay.set_camera(2)
	race.replay.seek(begin+2.32)
	await snap(stage+"-replay")


func snap(label: String) -> void:
	for frame: int in range(8): await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	var path := output+label+"-%d.jpg"%pixels.get_height()
	if pixels.save_jpg(path,.96)!=OK:
		push_error(path)
		quit(1)
	if overview!=null and label.ends_with("-hud"):
		pixels.convert(Image.FORMAT_RGB8)
		pixels.resize(960,540,Image.INTERPOLATE_LANCZOS)
		overview.blit_rect(pixels,Rect2i(0,0,960,540),Vector2i(overview_index%2*960,overview_index/2*540))
		overview_index+=1
	print("Saved ",path)
