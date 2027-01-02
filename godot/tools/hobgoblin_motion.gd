## Run with godot --headless -s res://tools/hobgoblin_motion.gd
extends SceneTree

func _initialize():
	var src = load("res://models/goblin.glb").instantiate()
	var dst = load("res://models/hobgoblin.glb").instantiate()
	var a: Skeleton3D = src.find_children("*","Skeleton3D",true,false)[0]
	var b: Skeleton3D = dst.find_children("*","Skeleton3D",true,false)[0]
	var player: AnimationPlayer = src.find_children("*","AnimationPlayer",true,false)[0]
	var lib := AnimationLibrary.new()
	for clip in player.get_animation_list():
		var anim := player.get_animation(clip).duplicate() as Animation
		for i in range(anim.get_track_count()-1,-1,-1):
			var bone := anim.track_get_path(i).get_concatenated_subnames()
			var j := a.find_bone(bone)
			var k := b.find_bone(bone)
			var rot := anim.track_get_type(i) == Animation.TYPE_ROTATION_3D
			if j < 0 or k < 0 or ("Hand" in bone and not bone.ends_with("Hand")) or (not rot and k != 0):
				anim.remove_track(i)
				continue
			anim.track_set_path(i, NodePath(str(dst.get_path_to(b))+":"+bone))
			var ar := a.get_bone_global_rest(j).basis.get_rotation_quaternion()
			var br := b.get_bone_global_rest(k).basis.get_rotation_quaternion()
			var pre := b.get_bone_rest(k).basis.get_rotation_quaternion()*br.inverse()*ar*a.get_bone_rest(j).basis.get_rotation_quaternion().inverse()
			for t in anim.track_get_key_count(i):
				var v = anim.track_get_key_value(i,t)
				if rot:
					anim.track_set_key_value(i,t,(pre*v*ar.inverse()*br).normalized())
				elif anim.track_get_type(i)==Animation.TYPE_POSITION_3D:
					anim.track_set_key_value(i,t,b.get_bone_rest(k).origin+(v-a.get_bone_rest(j).origin)*1.21)
		lib.add_animation(clip,anim)
	print(dst.get_path_to(b),lib.get_animation_list())
	var err := ResourceSaver.save(lib,"res://models/hobgoblin_motion.res",ResourceSaver.FLAG_COMPRESS)
	src.free()
	dst.free()
	quit(err)
