extends "res://tests/test_suite.gd"
func _run() -> void:
	for kind: String in ["checkpoint","balloon","helicopter","sailboat","service_station","marshal","spectator"]+RallyWildlifeModel.KINDS:
		var prop: Node3D=load("res://assets/screenprint/props/"+kind+".glb").instantiate()
		root.add_child(prop)
		check(prop.find_children("*","MeshInstance3D",true,false).size()>0,kind+" imports visible authored meshes")
		check(prop.find_children("*","CollisionObject3D",true,false).is_empty(),kind+" presentation does not alter vehicle physics")
		if kind in RallyWildlifeModel.KINDS:
			var expected := 2 if kind in ["kangaroo","ostrich"] else 4
			var connected := true
			for i: int in range(expected):
				var leg := prop.find_child("Leg%d"%i,true,false) as Node3D
				if leg==null or leg.get_child_count()==0: connected=false
				else:
					for part: MeshInstance3D in leg.find_children("*","MeshInstance3D",true,false):
						var bounds: AABB=part.global_transform*part.get_aabb()
						if bounds.get_center().distance_to(leg.global_position)>1.6: connected=false
			check(connected,kind+" authored limbs stay attached in world space")
		if kind in ["marshal","spectator"]:
			var arm := prop.find_child("FlagArm",true,false) as Node3D
			check(arm!=null and arm.get_child_count()>0,kind+" has an animated shoulder and connected hand/flag")
		prop.free()
	for id: String in RallyContentCatalog.VEHICLES:
		var definition := RallyContentCatalog.vehicle(id)
		var car := RallyVehicleAppearance.build(definition)
		root.add_child(car)
		var duplicate := RallyVehicleAppearance.build(definition)
		for label: String in ["UndertrayAndSeals","FastenersAndVents","LensElements"]:
			var part := car.get_node("LOD0/"+label) as MeshInstance3D
			check(part.visibility_range_end==definition.appearance.lod_distances.x and part.mesh==duplicate.get_node("LOD0/"+label).mesh,id+" shares close-up geometry for "+label)
		duplicate.free()
		check(car.find_children("*","CollisionObject3D",true,false).is_empty(),id+" new body details do not introduce collision")
		check(RallyWheelMeshes.aero_rim(id)==RallyWheelMeshes.aero_rim(id),id+" reuses the vehicle's alloy rim mesh")
		var lights := preload("res://scripts/presentation/brake_lights.gd").new()
		lights.mount(car)
		for level: int in range(3):
			var lens := car.get_node("LOD%d"%level).find_child("BrakeLamp*",true,false) as MeshInstance3D
			check(lens!=null and lens.material_override==lights.material,id+" updates the active rear lens at LOD%d"%level)
		check(lights.spots.size()==2 and lights.spots[0].position.x<0 and lights.spots[1].position.x>0,id+" locates both flares on opposite sides")
		lights.update(.15,true)
		var light_brake := lights.material.emission_energy_multiplier
		lights.update(1,true)
		check(lights.material.emission_energy_multiplier>light_brake and lights.spots.all(func(spot: MeshInstance3D): return spot.visible),id+" pedal pressure drives lens intensity and glare")
		lights.update(1,false)
		check(lights.spots.all(func(spot: MeshInstance3D): return not spot.visible) and lights.lamps.all(func(lamp: OmniLight3D): return lamp.visible and lamp.light_cull_mask==32),id+" disabling glare keeps road spill")
		lights.update(0,true)
		check(lights.material.emission_energy_multiplier<1 and not lights.lamps[0].visible and not lights.spots[0].visible,id+" releasing the pedal clears spill and glare")
		car.free()
	for path: String in ["wordmark.svg","icon.svg","banner.png","stage-artbook.png","car-artbook.png","road-wear.png"]:
		check(load("res://assets/brushline/"+path) is Texture2D,path+" imports without external dependencies")
	finish()
