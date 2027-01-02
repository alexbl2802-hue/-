## Каменный пояс. Входы смотрят к центру долины, местная ось +Z — выход.
extends RefCounted

const CAVES := [Vector2(-535, 0), Vector2(535, 0)]
const FLOOR_Y := 32.0
const SQUAD := [Vector2.ZERO, Vector2(-2.8, 2.4), Vector2(2.8, 2.4), Vector2(0, 4.2)]

static func patrols() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for side in [-1, 1]:
		for i in 10:
			var along := (i - 4.5) * 98.0
			var across: float = side * (490.0 + (i*37 % 66))
			out.append(Vector2(across, along))
			out.append(Vector2(along, across))
	return out

static func build(world: Node3D) -> void:
	for p in CAVES:
		var cave := StaticBody3D.new()
		cave.name = "WestDen" if p.x < 0 else "EastDen"
		cave.position = Vector3(p.x, FLOOR_Y, p.y)
		cave.rotation.y = -signf(p.x)*PI/2
		world.add_child(cave)
		_vault(cave)
		for side in [-1,1]:
			var light := OmniLight3D.new()
			light.position = Vector3(side*5, 3.4, 3 if side == 1 else -6)
			light.light_color = Color("ffa051")
			light.light_energy = 3.5
			light.omni_range = 12
			light.distance_fade_enabled = true
			light.distance_fade_begin = 55
			cave.add_child(light)
			var crystal := MeshInstance3D.new()
			var gem := PrismMesh.new()
			gem.size = Vector3(0.7,1.9,0.8)
			crystal.mesh = gem
			crystal.material_override = Mats.lp(0xff9a34,0.5,0,0xff6822,2)
			crystal.position = Vector3(side*6.6,0.84,light.position.z)
			cave.add_child(crystal)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a,b,c,a,c,d]:
		st.add_vertex(v)

static func _vault(cave: StaticBody3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var prev: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 431
	for j in 9:
		var ring: Array[Vector3] = []
		var z := 13.0 - j*3.5
		for outer in [false,true]:
			for i in 13:
				var a := PI*i/12.0
				var w := 8.5 + minf(j,3)*0.7 if not outer else 19.0+j*1.6
				var h := 10.0 if not outer else 15.0+j*3.7
				var r := rng.randf_range(0.88,1.1)
				ring.append(Vector3(cos(a)*w*r, sin(a)*h*r-0.8, z+rng.randf_range(-1,1)))
		for i in 12:
			if j == 0:
				_quad(st,ring[i],ring[i+1],ring[i+14],ring[i+13])
			else:
				for k in [i,i+13]:
					_quad(st,prev[k],prev[k+1],ring[k+1],ring[k])
			if j == 8:
				st.add_vertex(ring[i+13])
				st.add_vertex(ring[i+14])
				st.add_vertex(Vector3(0,-1,z-1))
		prev = ring
	st.generate_normals()
	var rock := MeshInstance3D.new()
	rock.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("645957")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.96
	rock.material_override = mat
	cave.add_child(rock)
	var collision := CollisionShape3D.new()
	var shape := rock.mesh.create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	cave.add_child(collision)
