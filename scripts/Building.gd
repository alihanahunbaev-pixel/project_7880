extends Node2D
## Здание на клетке игрока: Ферма, Башня или Барак.
## Поддерживает улучшения до Lv. 3, имеет собственный HP-бар и процедурный _draw().

signal produced_gold(amount: int, world_pos: Vector2)
signal spawn_ally_requested(world_pos: Vector2, ally_level: int)
signal fire_projectile_requested(from_pos: Vector2, target: Node2D, damage: float)
signal destroyed(building: Node2D, grid_cell: Vector2i)

enum BuildingType { FARM, TOWER, BARRACKS }

const MAX_LEVEL: int = 3
const TOWER_BASE_RANGE: float = 230.0

var b_type: BuildingType = BuildingType.FARM
var grid_cell: Vector2i = Vector2i.ZERO
var level: int = 1
var max_hp: float = 120.0
var hp: float = 120.0
var radius: float = 24.0
var is_destroyed: bool = false

var _gold_amount: int = 15
var _tower_damage: float = 22.0
var _tower_range: float = TOWER_BASE_RANGE
var _action_timer: float = 0.0
var _action_interval: float = 4.0
var _turret_angle: float = 0.0
var _hit_flash: float = 0.0
var _units_container: Node2D = null


func setup(
	building_type: BuildingType,
	cell: Vector2i,
	world_pos: Vector2,
	units_container: Node2D
) -> void:
	b_type = building_type
	grid_cell = cell
	position = world_pos
	_units_container = units_container
	level = 1
	is_destroyed = false
	_apply_level_stats()
	hp = max_hp
	_action_timer = _action_interval if b_type == BuildingType.FARM else (0.35 if b_type == BuildingType.TOWER else 1.8)
	queue_redraw()


func _apply_level_stats() -> void:
	match b_type:
		BuildingType.FARM:
			max_hp = 100.0 + float(level - 1) * 40.0
			_gold_amount = 15 if level == 1 else (24 if level == 2 else 36)
			_action_interval = 4.0 if level == 1 else (3.8 if level == 2 else 3.5)
		BuildingType.TOWER:
			max_hp = 140.0 + float(level - 1) * 55.0
			_tower_damage = 22.0 if level == 1 else (34.0 if level == 2 else 48.0)
			_tower_range = TOWER_BASE_RANGE + float(level - 1) * 35.0
			_action_interval = 0.92 if level == 1 else (0.78 if level == 2 else 0.62)
		BuildingType.BARRACKS:
			max_hp = 160.0 + float(level - 1) * 60.0
			_action_interval = 6.0 if level == 1 else (5.2 if level == 2 else 4.4)


func can_upgrade() -> bool:
	return level < MAX_LEVEL and not is_destroyed


func get_upgrade_cost() -> int:
	if not can_upgrade():
		return 0
	match b_type:
		BuildingType.FARM:
			return 45 if level == 1 else 75
		BuildingType.TOWER:
			return 65 if level == 1 else 105
		BuildingType.BARRACKS:
			return 75 if level == 1 else 120
	return 0


func upgrade() -> bool:
	if not can_upgrade():
		return false
	level += 1
	var old_max: float = max_hp
	_apply_level_stats()
	# При улучшении восстанавливаем разницу HP
	hp = minf(max_hp, hp + (max_hp - old_max) + 25.0)
	_hit_flash = 0.9
	queue_redraw()
	return true


func _process(delta: float) -> void:
	if is_destroyed:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		queue_redraw()

	_action_timer -= delta
	match b_type:
		BuildingType.FARM:
			if _action_timer <= 0.0:
				_action_timer = _action_interval
				produced_gold.emit(_gold_amount, position)
		BuildingType.BARRACKS:
			if _action_timer <= 0.0:
				_action_timer = _action_interval
				spawn_ally_requested.emit(position + Vector2(26.0, 0.0), level)
		BuildingType.TOWER:
			var target: Node2D = _find_nearest_enemy()
			if target != null and is_instance_valid(target):
				_turret_angle = (target.position - position).angle()
				queue_redraw()
				if _action_timer <= 0.0:
					_action_timer = _action_interval
					var muzzle: Vector2 = position + Vector2(cos(_turret_angle), sin(_turret_angle)) * 18.0
					fire_projectile_requested.emit(muzzle, target, _tower_damage)


func _find_nearest_enemy() -> Node2D:
	if _units_container == null:
		return null
	var best: Node2D = null
	var best_dist: float = _tower_range
	for child in _units_container.get_children():
		if not is_instance_valid(child):
			continue
		if not bool(child.get("is_enemy")):
			continue
		if bool(child.get("is_dead")):
			continue
		var d: float = position.distance_to(child.position)
		if d <= best_dist:
			best_dist = d
			best = child as Node2D
	return best


func take_damage(amount: float) -> void:
	if is_destroyed:
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash = 1.0
	queue_redraw()
	if hp <= 0.0:
		is_destroyed = true
		destroyed.emit(self, grid_cell)
		queue_free()


func _draw() -> void:
	# Фундамент здания
	var base_rect: Rect2 = Rect2(-26.0, -26.0, 52.0, 52.0)
	draw_rect(Rect2(-24.0, -22.0, 52.0, 52.0), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(base_rect, Color("#3B4D59"))
	var rim_col: Color = Color("#F4C95D") if level == 3 else (Color("#8CD2FF") if level == 2 else Color("#1E2830"))
	draw_rect(base_rect, rim_col, false, 2.5 if level >= 2 else 2.0)

	match b_type:
		BuildingType.FARM:
			# Золотое поле и крыша фермы
			var col: Color = Color("#F4C95D") if _hit_flash <= 0.05 else Color.WHITE
			draw_rect(Rect2(-20.0, -20.0, 40.0, 40.0), Color("#6C8E47"))
			for i in range(-14, 18, 8):
				draw_line(Vector2(-18.0, float(i)), Vector2(18.0, float(i)), col, 3.0)
			var roof: PackedVector2Array = PackedVector2Array([
				Vector2(-14.0, -2.0),
				Vector2(0.0, -16.0),
				Vector2(14.0, -2.0),
			])
			draw_colored_polygon(roof, Color("#C97B36"))
			draw_rect(Rect2(-10.0, -2.0, 20.0, 14.0), Color("#E3A857"))
		BuildingType.TOWER:
			# Лёгкий круг дальности
			draw_arc(Vector2.ZERO, _tower_range, 0.0, TAU, 48, Color(0.24, 0.65, 1.0, 0.14), 1.5)
			var turret_col: Color = Color("#3EA6FF") if _hit_flash <= 0.05 else Color.WHITE
			draw_circle(Vector2.ZERO, 17.0, Color("#243440"))
			draw_circle(Vector2.ZERO, 13.0, turret_col)
			var dir: Vector2 = Vector2(cos(_turret_angle), sin(_turret_angle))
			draw_line(Vector2.ZERO, dir * (24.0 + float(level - 1) * 2.0), Color("#14232E"), 7.0)
			draw_line(Vector2.ZERO, dir * (22.0 + float(level - 1) * 2.0), Color("#D8F3FF"), 3.0)
		BuildingType.BARRACKS:
			var wall_col: Color = Color("#4B7B9D") if _hit_flash <= 0.05 else Color.WHITE
			draw_rect(Rect2(-20.0, -18.0, 40.0, 36.0), wall_col)
			draw_rect(Rect2(-20.0, -18.0, 40.0, 12.0), Color("#2C5370"))
			draw_rect(Rect2(-7.0, 4.0, 14.0, 14.0), Color("#1A2630"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-6.0, -13.0),
				Vector2(6.0, -13.0),
				Vector2(6.0, -5.0),
				Vector2(0.0, 0.0),
				Vector2(-6.0, -5.0),
			]), Color("#FFD166"))

	# Золотые точки уровня здания (Lv. 1–3)
	for i in range(level):
		var px: float = 18.0 - float(i) * 8.0
		draw_circle(Vector2(px, -19.0), 3.0, Color("#FFD166"))
		draw_arc(Vector2(px, -19.0), 3.0, 0.0, TAU, 10, Color("#5A3E0A"), 1.0)

	# Полоска прогресса для фермы и барака
	if b_type != BuildingType.TOWER and _action_interval > 0.0:
		var prog: float = clampf(1.0 - (_action_timer / _action_interval), 0.0, 1.0)
		draw_rect(Rect2(-22.0, 21.0, 44.0, 3.0), Color(0.1, 0.1, 0.1, 0.7))
		var p_col: Color = Color("#F4C95D") if b_type == BuildingType.FARM else Color("#5BC0FF")
		draw_rect(Rect2(-22.0, 21.0, 44.0 * prog, 3.0), p_col)

	# HP-бар (рисуется, если здание повреждено)
	if hp < max_hp:
		var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-22.0, -32.0, 44.0, 5.0), Color(0.08, 0.08, 0.08, 0.85))
		draw_rect(Rect2(-22.0, -32.0, 44.0 * ratio, 5.0), Color("#4CE07A"))
