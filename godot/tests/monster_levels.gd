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
		assert(high.has("form") == (kind == "goblin"), kind)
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
		assert(e.level == 15)
		if e.type == "goblin":
			assert(e.T.name == "Хобгоблин" and e._pauldrons.size() == 2)
			assert(e._model.scale.x > 1 and e._ap.has_animation("Attack"))
		else:
			assert(not e.T.has("form"))
	fighter.dead = true
	game.level = 16
	fighter.revive()
	assert(fighter.level == 16 and fighter.hp == fighter.T.hp)
	assert(fighter._pauldrons.size() == 2 and fighter._model.scale.x > 1)
	var fresh = es.new()
	fresh.setup("goblin", Vector3.ZERO, hero, 16)
	root.add_child(fresh)
	assert(fresh.T == fighter.T and fresh._model.scale == fighter._model.scale)
	game.level = 1
	group._update_active()
	assert(fighter.T.name == "Гоблин" and not fighter._pauldrons[0].visible)
	assert(fresh.level == 16)
	print("Levels OK ", es.TYPES.size(), " valley ", group.list.size(), " evolved ", goblins)
	fresh.free()
	group.free()
	hero.free()
	quit()
