## godot --headless --path godot -s res://tests/slam.gd
extends SceneTree

class Target extends Node3D:
	var dead := false
	var busy := false
	var hits := 0
	var impact := -1.0

	func take_damage(_amount, _pos, enemy, kind):
		assert(kind == "slam")
		hits += 1
		impact = enemy._ap.current_animation_position

func _initialize():
	call_deferred("run")

func run():
	var es = load("res://scripts/enemy.gd")
	var target := Target.new()
	root.add_child(target)
	var count := 0
	for kind in es.TYPES:
		if not es.TYPES[kind].has("slam"):
			continue
		var e = es.new()
		e.setup(kind, Vector3.ZERO, target)
		e.in_dungeon = true
		root.add_child(e)
		target.position = Vector3(0, 0, e.T.reach + 0.1)
		target.hits = 0
		e.st = "chase"
		e._spike_cd = 0.0
		e._physics_process(0.01)
		assert(e.st == "aim" and e._ap.current_animation == "Attack", kind)
		var half: float = e.T.slam.aim * 0.5
		e._ap.advance(half)
		assert(is_equal_approx(e._ap.current_animation_position, 0.55), kind)
		e._physics_process(half)
		assert(target.hits == 0, kind)
		e._physics_process(half)
		assert(target.hits == 1 and is_equal_approx(target.impact, 1.10), kind)
		assert(e.st == "recover" and e._ap.speed_scale == 1.0, kind)
		e._physics_process(0.61)
		assert(e._ap.current_animation == e._stance() and target.hits == 1, kind)
		count += 1
		e.free()
	assert(count > 0)
	print("SLAM OK ", count)
	quit()
