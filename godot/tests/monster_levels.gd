## godot --headless --path godot -s res://tests/monster_levels.gd
extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var es = load("res://scripts/enemy.gd")
	assert(load("res://scripts/hud.gd").can_instantiate())
	for kind in es.TYPES:
		var low = es.scaled(kind, 1)
		var high = es.scaled(kind, 15)
		assert(high.hp > low.hp and high.dmg > low.dmg, kind)
		assert(not high.has("form"))
		assert(es.scaled(kind, 15, true).has("form") == (kind == "goblin"), kind)
		assert(not es.scaled(kind, 14).has("form"), kind)
		assert(not es.TYPES[kind].has("form"))
	var game = root.get_node("Game")
	var hero := Node3D.new()
	root.add_child(hero)
	WorldGen.load_data()
	var group = load("res://scripts/enemies.gd").new()
	root.add_child(group)
	group.hero = hero
	game.level = 14
	group.spawn_all()
	var goblins := 0
	var fighter
	for e in group.list:
		assert(e.level == 14)
		if e.type == "goblin":
			goblins += 1
			fighter = e
	assert(goblins > 0)
	fighter.hp = fighter.T.hp * 0.5
	fighter.st = "chase"
	game.level = 15
	group._update_active()
	assert(fighter.level == 14)
	fighter.st = "idle"
	group._update_active()
	assert(absf(fighter.hp / fighter.T.hp - 0.5) < 0.005)
	for e in group.list:
		assert(e.level == 15 and not e.T.has("form"))
	var hills = load("res://scripts/highlands.gd")
	assert(WorldGen.seg == 480 and WorldGen.step == 2.5)
	var world := Node3D.new()
	root.add_child(world)
	hills.build(world)
	assert(world.get_child_count() == 2)
	var count := 0
	for camp in group.camps:
		goblins += hills.SQUAD.size()
		if not camp.chosen:
			continue
		count += 1
		hero.position = Vector3(camp.center.x, 33, camp.center.y)
		var first: int = group.list.size()
		group._update_active()
		assert(camp.loaded)
		var captain = group.list[first]
		var loaded: int = group.list.size()
		group._update_active()
		assert(group.list.size() == loaded)
		assert(captain.T.name == "Хобгоблин")
		assert(captain._ap.has_animation("Attack"))
		var sk = captain._char.find_children("*","Skeleton3D",true,false)[0]
		assert(sk.get_bone_count()==54)
		for j in range(1,4):
			var guard = group.list[first+j]
			assert(guard.leader == captain and guard.model=="goblin")
		captain.dead = true
		captain.revive()
		assert(captain.T.name == "Хобгоблин")
	assert(count == 2 and goblins == count*100)
	fighter.can_evolve = true
	fighter.sync_level(14)
	fighter.sync_level(15)
	assert(fighter.model == "hobgoblin")
	fighter.sync_level(14)
	assert(fighter.model == "goblin")
	print("Levels OK ", es.TYPES.size(), " goblins ", goblins, " evolved ", count)
	group.free()
	world.free()
	hero.free()
	quit()
