## godot --headless --path godot -s res://tests/highlands.gd
extends SceneTree

class Target extends Node3D:
	var dead := false
	var busy := true

func _initialize():
	call_deferred("run")

func run():
	var hills = load("res://scripts/highlands.gd")
	WorldGen.load_data()
	var world = load("res://scripts/world.gd").new()
	root.add_child(world)
	world._build_terrain()
	hills.build(world)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	for pt in hills.CAVES:
		var center := Vector3(pt.x,33,pt.y)
		var out := Vector3(-signf(pt.x),0,0)
		var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(center,center+Vector3.UP*24))
		assert(not roof.is_empty() and roof.position.y > 38)
		assert(space.intersect_ray(PhysicsRayQueryParameters3D.create(center,center+out*31)).is_empty())
		assert(not space.intersect_ray(PhysicsRayQueryParameters3D.create(center,center-out*24)).is_empty())
		for i in 155:
			var p := center + out*i
			assert(WorldGen.normal_y_at(p.x,0) > 0.65,str(p))
		var group = load("res://scripts/enemies.gd").new()
		var hero := Target.new()
		root.add_child(hero)
		hero.position = center + out*24
		root.add_child(group)
		group.hero = hero
		group._spawn_camp({"center":pt,"chosen":true})
		var captain = group.list[0]
		assert(captain.level >= 15 and captain.model=="hobgoblin")
		captain._wander_t = 20
		captain._wander = captain.home + out*7
		for i in 300:
			await physics_frame
		assert(captain.position.distance_to(captain.home)>3.0)
		for j in range(1,4):
			var guard = group.list[j]
			assert(guard.position.distance_to(captain.position+guard.formation)<2.0)
		captain._start_attack()
		captain._animate_char()
		assert(captain._ap.current_animation == captain.C.atk[captain._atk][0])
		print("Cave OK ",pt," ",captain.position)
		group.free()
		hero.free()
	world.free()
	quit()
