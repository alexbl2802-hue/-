## Две кости с фиксированной длиной. Ключи строятся один раз на модель.
extends RefCounted

static var cache := {}

static func key(a: Animation, path: NodePath, type: int, t: float, value: Variant) -> void:
	var track := a.find_track(path, type)
	if track < 0:
		track = a.add_track(type)
		a.track_set_path(track, path)
	a.track_insert_key(track, t, value)

static func rotate(a: Animation, sk: Skeleton3D, b: int, t: float, q: Quaternion) -> void:
	var path := NodePath(str(sk.get_parent().get_parent().get_path_to(sk)) + ":" + sk.get_bone_name(b))
	key(a, path, Animation.TYPE_ROTATION_3D, t, q.normalized())

static func reach(a: Animation, sk: Skeleton3D, tip: int, target: Vector3, pole: Vector3, t: float) -> void:
	var mid := sk.get_bone_parent(tip)
	var start := sk.get_bone_parent(mid)
	var p := sk.get_bone_global_pose(start).origin
	var u := sk.get_bone_global_pose(mid).origin - p
	var v := sk.get_bone_global_pose(tip).origin - p - u
	var dir := (target - p).normalized()
	var d := clampf(target.distance_to(p), absf(u.length() - v.length()) + 0.001, u.length() + v.length() - 0.001)
	var x := (u.length_squared() - v.length_squared() + d*d) / (2*d)
	var elbow := dir*x + pole.slide(dir).normalized()*sqrt(maxf(0, u.length_squared() - x*x))
	var upper := Quaternion(u.normalized(), elbow.normalized())
	var lower := Quaternion(v.normalized(), (dir*d - elbow).normalized())
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(start)).basis.get_rotation_quaternion()
	var first := upper * sk.get_bone_global_pose(start).basis.get_rotation_quaternion()
	rotate(a, sk, start, t, parent.inverse() * first)
	rotate(a, sk, mid, t, first.inverse() * lower * sk.get_bone_global_pose(mid).basis.get_rotation_quaternion())

const FEET := ["Bone_014", "Bone_019", "Bone_024", "Bone_029", "Bone_034", "Bone_039"]
const STRIDE := {"Spider_Walk": 0.84, "Spider_Chase": 1.16}

static func is_head(sk: Skeleton3D, b: int) -> bool:
	while b >= 0:
		if sk.get_bone_name(b) == "Bone_011":
			return true
		b = sk.get_bone_parent(b)
	return false

static func spider(ap: AnimationPlayer, sk: Skeleton3D) -> void:
	for foot in FEET:
		if sk.find_bone(foot) < 0:
			return
	var lib := ap.get_animation_library("")
	for clip in STRIDE:
		if not lib.has_animation(clip) or lib.get_animation(clip).has_meta("planted"):
			continue
		var a := lib.get_animation(clip).duplicate() as Animation
		# Сохраняем движение головы и челюстей, фиксируем основание лап.
		for i in range(a.get_track_count()-1, -1, -1):
			var b := sk.find_bone(a.track_get_path(i).get_concatenated_subnames())
			if b >= 0 and not is_head(sk, b):
				a.remove_track(i)
		for b in sk.get_bone_count():
			if is_head(sk, b):
				continue
			rotate(a, sk, b, 0, sk.get_bone_pose_rotation(b))
			var path := NodePath(str(sk.get_parent().get_parent().get_path_to(sk)) + ":" + sk.get_bone_name(b))
			key(a, path, Animation.TYPE_POSITION_3D, 0, sk.get_bone_pose_position(b))
		for j in FEET.size():
			var tip := sk.find_bone(FEET[j])
			var rest := sk.get_bone_global_pose(tip).origin
			for i in 25:
				var phase := fmod(i/24.0 + (j%2)*0.5, 1.0)
				var lift := maxf(0.0, -sin(TAU*phase))
				var z := 0.25 - phase if phase <= 0.5 else -0.25 + 0.5*smoothstep(0.5, 1.0, phase)
				reach(a, sk, tip, rest + Vector3(0, 0.18*lift, z*STRIDE[clip]), Vector3.UP, a.length*i/24.0)
		a.set_meta("planted", true)
		lib.remove_animation(clip)
		lib.add_animation(clip, a)

static func part(parent: Node3D, size: Vector3, pos: Vector3, color: Color, round_part := false) -> void:
	var m := MeshInstance3D.new()
	if round_part:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = size.x/2
		cylinder.bottom_radius = size.z/2
		cylinder.height = size.y
		cylinder.radial_segments = 16
		m.mesh = cylinder
	else:
		var box := BoxMesh.new()
		box.size = size
		m.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	m.position = pos
	parent.add_child(m)

static func workshop(n: Node3D, ap: AnimationPlayer, sk: Skeleton3D, smith: bool) -> String:
	var clip := "Forge" if smith else "MixPotion"
	var hand := sk.find_bone("mixamorig_RightHand")
	if hand < 0 or not ap.has_animation("Idle"):
		return "Idle"
	var tool := Node3D.new()
	tool.name = "WorkTool"
	n.add_child(tool)
	var iron := Color("485365")
	var wood := Color("805338")
	var base := Vector3(-0.15, 0, 0.48)
	part(n, Vector3(0.31, 0.87, 0.31), base + Vector3.UP*0.435, wood, true)
	if smith:
		part(n, Vector3(0.48, 0.12, 0.22), base + Vector3.UP*0.93, iron)
		part(n, Vector3(0.23, 0.03, 0.08), base + Vector3.UP*1.005, Color("f58232"))
		part(tool, Vector3(0.035, 0.035, 0.38), Vector3(0,0,0.10), wood)
		part(tool, Vector3(0.10, 0.16, 0.09), Vector3(0,0,0.27), iron)
	else:
		part(n, Vector3(0.34, 0.18, 0.22), base + Vector3.UP*0.96, iron, true)
		part(n, Vector3(0.30, 0.01, 0.30), base + Vector3.UP*1.05, Color("49d8a1"), true)
		part(tool, Vector3(0.025, 0.33, 0.025), Vector3(0,-0.06,0), wood, true)
	if not cache.has(clip):
		ap.play("Idle")
		ap.seek(0, true)
		var a := Animation.new()
		# У каждой копии жителя одна и та же исходная поза, включая плечи.
		for b in sk.get_bone_count():
			var path := NodePath(str(n.get_path_to(sk)) + ":" + sk.get_bone_name(b))
			key(a, path, Animation.TYPE_POSITION_3D, 0, sk.get_bone_pose_position(b))
			rotate(a, sk, b, 0, sk.get_bone_pose_rotation(b))
		var left := sk.find_bone("mixamorig_LeftHand")
		if left >= 0:
			reach(a, sk, left, Vector3(0.13, 1.18, 0.23), Vector3(1,-1,0), 0)
		a.length = 1.65 if smith else 2.4
		a.loop_mode = Animation.LOOP_LINEAR
		for i in 41:
			var u := i/40.0
			var lift := smoothstep(0.1, 0.62, u) - smoothstep(0.62, 0.82, u)
			var pos := Vector3(-0.15, 1.10 + 0.44*lift, 0.21 - 0.06*lift)
			if not smith:
				pos = Vector3(-0.13 + 0.07*cos(TAU*u), 1.22, 0.32 + 0.045*sin(TAU*u))
			var t := a.length*u
			reach(a, sk, hand, pos, Vector3(-1,-1,0), t)
			key(a, ^"WorkTool", Animation.TYPE_POSITION_3D, t, pos)
			key(a, ^"WorkTool", Animation.TYPE_ROTATION_3D, t, Quaternion(Vector3.RIGHT, -lift if smith else -0.65))
		cache[clip] = a
	if not ap.has_animation(clip):
		ap.get_animation_library("").add_animation(clip, cache[clip])
	return clip
