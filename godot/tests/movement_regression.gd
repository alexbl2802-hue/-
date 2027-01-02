## godot --headless --path godot -s res://tests/movement_regression.gd
extends SceneTree

const Limbs := preload("res://scripts/anim/limb_clips.gd")

class Target extends Node3D:
	var dead := false
	var busy := false
	var hits := 0

	func take_damage(_amount, _pos, enemy):
		assert(is_equal_approx(enemy._ap.current_animation_position, enemy.C.atk[enemy._atk][1]))
		hits += 1

func _initialize():
	call_deferred("run")

func run():
	var stage := Node3D.new()
	root.add_child(stage)
	var target := Target.new()
	stage.add_child(target)
	var es = load("res://scripts/enemy.gd")
	for kind in es.TYPES:
		var e = es.new()
		e.setup(kind, Vector3.ZERO, target)
		e.in_dungeon = true
		stage.add_child(e)
		assert(e._ap != null, kind)
		if e.model in ["spider", "spider_queen"]:
			check_feet(e)
		if kind == "kobold":
			target.position = Vector3(0,0,1)
			e.facing = 0
			e._start_attack()
			e._animate_char()
			assert(e._wind_len >= 0.12)
			e._physics_process(e._wind_len/2)
			assert(target.hits == 0)
			e._physics_process(e._wind_len/2)
			assert(target.hits == 1)
		e.free()
	# Проверяем также повторную загрузку клипов из кеша.
	for i in 2:
		for path in [HouseModel.NPC_BLACKSMITH, HouseModel.NPC_ALCHEMIST]:
			var n := HouseModel.npc(stage, path, Vector3.ZERO, 0)
			var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var sk := n.find_child("Skeleton3D", true, false) as Skeleton3D
			assert(ap.current_animation == ("Forge" if path == HouseModel.NPC_BLACKSMITH else "MixPotion"))
			for j in 81:
				ap.seek(ap.current_animation_length*j/81, true)
				var hand := sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand")).origin
				assert(hand.distance_to(n.get_node("WorkTool").position) < 0.005)
	print("Movement OK ", es.TYPES.size())
	quit()

func check_feet(e):
	var sk: Skeleton3D = e._char.find_children("*", "Skeleton3D", true, false)[0]
	e._moving = true
	for speed in [1.5, 5.0]:
		e._speed_now = speed
		e._animate_char()
		var ap: AnimationPlayer = e._ap
		var clip := "Spider_Walk" if speed < 2 else "Spider_Chase"
		assert(ap.current_animation == clip)
		ap.advance(0.3)
		for j in Limbs.FEET.size():
			var foot := sk.find_bone(Limbs.FEET[j])
			ap.seek(ap.current_animation_length*(j%2)*0.5, true)
			var start := sk.get_bone_global_pose(foot).origin
			ap.seek(ap.current_animation_length*((j%2)*0.5 + 0.375), true)
			var end := sk.get_bone_global_pose(foot).origin
			assert(absf(start.y - end.y) < 0.005)
			var travel: float = speed*ap.current_animation_length*0.375/ap.speed_scale
			assert(absf((start.z - end.z)*e._char.scale.x - travel) < 0.005)
