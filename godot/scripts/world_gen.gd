## Данные мира: высоты рельефа и цвета, запечённые tools/bake_world.mjs,
## плюс расстановка растительности. Всё статическое — доступно из любого скрипта.
class_name WorldGen
extends RefCounted

const WORLD := 1200.0
const HALF := WORLD / 2.0
const WATER := 0.0
const TOWN_Y := 4.0
const TOWN_SCALE := 1.25   # город увеличен в 1,25 раза: стены, улицы, дома, особняк (было 34 м до стены)
const TOWN_WALL := 34.0 * TOWN_SCALE
const TOWN_NAME := "Камнеград"
const FORGE_POS := Vector2(13.8, -25.5) * TOWN_SCALE   # вход в кузницу (модель на месте огорода, дверью к главной улице)
const ALCHEMIST_POS := Vector2(-21.0, 5.4) * TOWN_SCALE   # лавка алхимика в Камнеграде (дверью к поперечной улице)
const ALCHEMIST_YAW := PI

static var seg := 0
static var step := 0.0
static var heights := PackedFloat32Array()
static var colors := PackedByteArray()
static var props := {}
static var sites: Array = []

static func load_data() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://data/world.bin")
	seg = bytes.decode_s32(0)
	var n := (seg + 1) * (seg + 1)
	step = 900.0 / seg
	heights = bytes.slice(4, 4 + n * 4).to_float32_array()
	colors = bytes.slice(4 + n * 4, 4 + n * 4 + n * 3)
	var base := seg
	seg = roundi(WORLD / step)
	_extend(base)
	props = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
	sites = props["sites"]
	_highland_rocks()

static func town_dist(x: float, z: float) -> float:
	return maxf(absf(x), absf(z))

## Высота земли в точке (билинейная интерполяция по сетке)
static func ground_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / step, 0.0, seg - 0.001)
	var fz := clampf((z + HALF) / step, 0.0, seg - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var n := seg + 1
	var k := j * n + i
	return lerpf(lerpf(heights[k], heights[k + 1], tx), lerpf(heights[k + n], heights[k + n + 1], tx), tz)

static func normal_y_at(x: float, z: float) -> float:
	var dx := (ground_at(x + 1.0, z) - ground_at(x - 1.0, z)) / 2.0
	var dz := (ground_at(x, z + 1.0) - ground_at(x, z - 1.0)) / 2.0
	return 1.0 / sqrt(1.0 + dx * dx + dz * dz)

static func hex(h: int) -> Color:
	return Color8((h >> 16) & 255, (h >> 8) & 255, h & 255)

## Сохраняем координаты и шаг запечённой долины, добавляем по 150 м вокруг.
static func _extend(base: int) -> void:
	var old_h := heights
	var old_c := colors
	var pad := (seg-base)/2
	heights = PackedFloat32Array()
	colors = PackedByteArray()
	heights.resize((seg+1)*(seg+1))
	colors.resize(heights.size()*3)
	var noise := FastNoiseLite.new()
	noise.seed = 1924
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	for j in seg+1:
		var z := absf(j*step-HALF)
		for i in seg+1:
			var x := absf(i*step-HALF)
			var k := j*(seg+1)+i
			var orig := clampi(j-pad,0,base)*(base+1)+clampi(i-pad,0,base)
			var edge := maxf(x,z)-450.0
			var h := old_h[orig]
			if edge > 0:
				var ridges := noise.get_noise_2d(i*step,j*step)
				var high := 36.0 + ridges*25.0 + smoothstep(100,150,edge)*52.0
				h = lerpf(h,high,smoothstep(0,47,edge))
				var shade := int(clampf(110 + ridges*52,60,150))
				colors[3*k] = shade
				colors[3*k+1] = shade-4
				colors[3*k+2] = shade-7
			else:
				for c in 3:
					colors[3*k+c] = old_c[3*orig+c]
			# Перевал с востока и запада, плоский пол до задней стены логова.
			if x > 375 and z < 40:
				var path := lerpf(ground_height_edge(old_h,base,pad,j,i),32.0,smoothstep(375,495,x))
				var ridge := smoothstep(510,560,x)*30.0*smoothstep(12,28,z)
				var floor_h := path+ridge+smoothstep(550,580,x)*55.0
				h = lerpf(h,floor_h,smoothstep(375,395,x)*(1-smoothstep(15,40,z)))
			heights[k] = h

static func ground_height_edge(h: PackedFloat32Array, base: int, pad: int, j: int, i: int) -> float:
	var offset := roundi(75.0/step)
	return h[(j-pad)*(base+1)+(offset if i < seg/2 else base-offset)]

static func _highland_rocks() -> void:
	# Освобождаем проходы и пересаживаем объекты вдоль изменившегося склона.
	for key in ["pines","oaks","rocks","tufts"]:
		var items: Array = props[key]
		for i in range(items.size()-1,-1,-1):
			var item: Array = items[i]
			if absf(item[0]) > 375 and absf(item[1]) < 40:
				if absf(item[1]) < 7:
					items.remove_at(i)
				else:
					item[2] = ground_at(item[0],item[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 8124
	var posts := preload("res://scripts/highlands.gd").patrols()
	for i in 800:
		var p := Vector2(rng.randf_range(457,588),rng.randf_range(-590,590))
		if i%2 == 0:
			p = Vector2(p.y,p.x)
		if i%4 < 2:
			p = -p
		if absf(p.y) < 33 or posts.any(func(q): return p.distance_squared_to(q) < 100):
			continue
		var size := rng.randf_range(0.55,3.8)
		props.rocks.append([p.x,p.y,ground_at(p.x,p.y),size,rng.randf_range(0,TAU),0x89786a])
