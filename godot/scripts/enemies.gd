## Все монстры долины. Монстры далеко от героя «спят», чтобы телефон не тратил силы.
extends Node3D

const Hills := preload("res://scripts/highlands.gd")
const EVOLUTION_INTERVAL := 100
var camps: Array[Dictionary] = []

const ACTIVE_RANGE := 110.0

var hero: Node3D
var loot: Node3D
var list: Array = []
signal boss_killed(e: Node3D)
var _check_t := 0.0

func spawn_all() -> void:
	var script := preload("res://scripts/enemy.gd")
	var population := 0
	for e in WorldGen.props["enemies"]:
		if e[0] == "goblin":
			population += 1
		var en: CharacterBody3D = script.new()
		var x: float = e[1]
		var z: float = e[2]
		en.follows_hero_level = true
		en.setup(e[0], Vector3(x, WorldGen.ground_at(x, z) + 0.3, z), hero, Game.level)
		add_child(en)
		list.append(en)
	# Сначала считаем постоянные места. Выбор не зависит от порядка загрузки или смертей.
	var sites := Hills.patrols()
	population += (sites.size()+Hills.CAVES.size())*Hills.SQUAD.size()
	var quota := floori(float(population)/EVOLUTION_INTERVAL)
	# В первую очередь эволюционируют предводители пещерных отрядов.
	for site in Hills.CAVES + sites:
		camps.append({"center":site, "chosen":camps.size() < quota, "loaded":false})
	_update_active()

func _spawn_camp(camp: Dictionary) -> void:
	var center: Vector2 = camp.center
	var captain: Node3D
	for i in Hills.SQUAD.size():
		var offset: Vector2 = Hills.SQUAD[i]
		if camp.chosen:
			offset = offset.rotated(signf(center.x)*PI/2)
		var p := center + offset
		var en = preload("res://scripts/enemy.gd").new()
		en.follows_hero_level = true
		en.min_level = en.HOBGOBLIN_LEVEL if camp.chosen else 1
		en.can_evolve = camp.chosen and i == 0
		en.setup("goblin",Vector3(p.x,WorldGen.ground_at(p.x,p.y)+0.3,p.y),hero,Game.level)
		if i == 0:
			captain = en
		else:
			en.leader = captain
			en.formation = Vector3(offset.x,0,offset.y)
		add_child(en)
		list.append(en)
	camp.loaded = true

## Монстры подземелья: скелеты/пауки и кобольды — по двое на каждом месте появления
func spawn_dungeon(d: Node3D) -> void:
	var script := preload("res://scripts/enemy.gd")
	var lvl: int = d.def.get("level", 1)
	for sp in d.spawns:
		for k in (1 if d.tower else 2):   # на этажах башни — по одному, зато сильнее
			var en: CharacterBody3D = script.new()
			en.in_dungeon = true
			var off := Vector3(-0.9, 0, 0.5) if k == 0 else Vector3(0.9, 0, -0.5)
			if d.tower:
				off = Vector3.ZERO
			en.setup(sp[0], sp[1] + off + Vector3(0, 0.3, 0), hero, lvl)
			en.dungeon_idx = d.index
			add_child(en)
			list.append(en)
	# Босс стережёт сундук: стоит между сундуком и входом. Побеждённый больше не появляется
	if d.tower and not boss_beaten(d.index):
		# Страж этажа ждёт в своей комнате за воротами
		var g: CharacterBody3D = script.new()
		g.in_dungeon = true
		g.dungeon_idx = d.index
		g.setup(d.def["boss"], d.boss_pos + Vector3(0, 0.3, 0), hero, lvl + 2)
		g.guard_room = d
		add_child(g)
		list.append(g)
	elif d.def.has("boss") and not boss_beaten(d.index):
		var c: Vector3 = d.chest["pos"]
		var to_start: Vector3 = d.start_pos - c
		to_start.y = 0.0
		var b: CharacterBody3D = script.new()
		b.in_dungeon = true
		b.dungeon_idx = d.index
		b.setup(d.def["boss"], c + to_start.normalized() * 3.5 + Vector3(0, 0.3, 0), hero, lvl + 2)
		add_child(b)
		list.append(b)

## Монстры Плато ветров (второй мир)
func spawn_world2(w2: Node3D) -> void:
	var script := preload("res://scripts/enemy.gd")
	for sp in w2.spawns:
		var en: CharacterBody3D = script.new()
		en.world2 = true
		en.setup(sp[0], sp[1], hero, sp[2])
		add_child(en)
		list.append(en)

## Побеждён ли страж этажа
static func boss_beaten(idx: int) -> bool:
	return Game.bosses.has(idx)

## Сколько обычных монстров (без босса) ещё живо в подземелье
func monsters_left(idx: int) -> int:
	var n := 0
	for e in list:
		if e.dungeon_idx == idx and not e.dead and not e.T.get("boss", false):
			n += 1
	return n

## Живой босс подземелья или null
func boss_of(idx: int) -> Node3D:
	for e in list:
		if e.T.get("boss", false) and e.dungeon_idx == idx and not e.dead:
			return e
	return null

func on_boss_killed(e: Node3D) -> void:
	if not Game.bosses.has(e.dungeon_idx):
		Game.bosses.append(e.dungeon_idx)
	Game.save_game()
	boss_killed.emit(e)

func _process(dt: float) -> void:
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 0.5
		_update_active()

func _update_active() -> void:
	if not hero:
		return
	var pos := Vector2(hero.global_position.x,hero.global_position.z)
	for camp in camps:
		if not camp.loaded and pos.distance_to(camp.center) < ACTIVE_RANGE + 25.0 and absf(hero.global_position.y) < 160:
			_spawn_camp(camp)
	for e in list:
		var on: bool = e.global_position.distance_to(hero.global_position) < ACTIVE_RANGE or (e.dead and e.visible)
		if e.dead and not e.visible:
			on = true  # мёртвые ждут своего часа, чтобы вернуться
		if e.follows_hero_level and e.level != maxi(e.min_level,Game.level):
			e.sync_level(Game.level)
		e.set_active(on)


func on_enemy_killed(e: Node3D) -> void:
	if loot:
		# Вся добыча — один расчёт CARDINAL (CardinalLootManager.roll_enemy внутри loot.roll);
		# второй розыгрыш за то же убийство не делаем
		loot.roll(e.type, e.global_position)
	CardinalDirector.on_kill()

## Вернуть живых монстров на свои места (после гибели героя)
func reset_all() -> void:
	for e in list:
		e.reset_home()

func alive_near(pos: Vector3, radius: float) -> Array:
	var out := []
	for e in list:
		if not e.dead and e.global_position.distance_to(pos) < radius:
			out.append(e)
	return out
