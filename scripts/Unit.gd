extends Node2D
## Юнит: союзный боец или враг (обычный пехотинец / бронированный танк).
## Сам ищет ближайшую цель, движется, атакует и выдаёт награду при гибели.

signal died(unit: Node2D, reward: int, was_enemy: bool)
signal attacked_base(is_enemy_attacker: bool, damage: float)

enum UnitKind { ALLY_SOLDIER, ENEMY_INFANTRY, ENEMY_TANK }

var kind: UnitKind = UnitKind.ENEMY_INFANTRY
var is_enemy: bool = true
var max_hp: float = 55.0
var hp: float = 55.0
var move_speed: float = 62.0
var attack_damage: float = 10.0
var attack_range: float = 28.0
var attack_cooldown: float = 0.9
var gold_reward: int = 12
var radius: float = 12.0
var ally_level: int = 1
var is_dead: bool = false

var _attack_timer: float = 0.0
var _hit_flash: float = 0.0
var _target_base_pos: Vector2 = Vector2.ZERO
var _units_container: Node2D = null
var _buildings_container: Node2D = null


func setup(
	unit_kind: UnitKind,
	start_pos: Vector2,
	target_base_pos: Vector2,
	units_container: Node2D,
	buildings_container: Node2D,
	wave_scale: float = 1.0,
	unit_level: int = 1
) -> void:
	kind = unit_kind
	position = start_pos
	_target_base_pos = target_base_pos
	_units_container = units_container
	_buildings_container = buildings_container
	ally_level = maxi(1, unit_level)
	is_dead = false

	match kind:
		UnitKind.ALLY_SOLDIER:
			is_enemy = false
			var lvl_mult: float = 1.0 + float(ally_level - 1) * 0.42
			max_hp = 68.0 * lvl_mult
			hp = max_hp
			move_speed = 74.0 + float(ally_level - 1) * 8.0
			attack_damage = 14.0 * lvl_mult
			attack_range = 30.0
			attack_cooldown = maxf(0.55, 0.78 - float(ally_level - 1) * 0.08)
			gold_reward = 0
			radius = 11.0 + float(ally_level - 1) * 1.5
		UnitKind.ENEMY_INFANTRY:
			is_enemy = true
			max_hp = 52.0 * wave_scale
			hp = max_hp
			move_speed = 62.0 + minf(26.0, (wave_scale - 1.0) * 10.0)
			attack_damage = 9.0 * (1.0 + (wave_scale - 1.0) * 0.25)
			attack_range = 28.0
			attack_cooldown = 0.95
			gold_reward = 10 + int((wave_scale - 1.0) * 4.0)
			radius = 11.0
		UnitKind.ENEMY_TANK:
			is_enemy = true
			max_hp = 195.0 * wave_scale
			hp = max_hp
			move_speed = 36.0
			attack_damage = 22.0 * (1.0 + (wave_scale - 1.0) * 0.2)
			attack_range = 36.0
			attack_cooldown = 1.25
			gold_reward = 28 + int((wave_scale - 1.0) * 6.0)
			radius = 17.0

	queue_redraw()


func _process(delta: float) -> void:
	if is_dead:
		return

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
		queue_redraw()

	var target: Node2D = _find_nearest_target()
	if target != null and is_instance_valid(target):
		var dist: float = position.distance_to(target.position)
		if dist <= attack_range + _get_target_radius(target):
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				if target.has_method("take_damage"):
					target.call("take_damage", attack_damage)
		else:
			var dir: Vector2 = (target.position - position).normalized()
			position += dir * move_speed * delta
	else:
		# Идём напрямую к вражеской/игровой базе
		var to_base: Vector2 = _target_base_pos - position
		var dist_base: float = to_base.length()
		if dist_base <= attack_range + 28.0:
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				attacked_base.emit(is_enemy, attack_damage)
		else:
			position += (to_base / dist_base) * move_speed * delta

	queue_redraw()


func _find_nearest_target() -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF

	# Сначала ищем ближайшего враждебного юнита
	if _units_container != null:
		for child in _units_container.get_children():
			if child == self or not is_instance_valid(child):
				continue
			if bool(child.get("is_dead")):
				continue
			if bool(child.get("is_enemy")) == is_enemy:
				continue
			var d: float = position.distance_to(child.position)
			if d < best_dist:
				best_dist = d
				best = child as Node2D

	# Враги также могут атаковать ближайшие здания игрока, если те рядом
	if is_enemy and _buildings_container != null:
		for b in _buildings_container.get_children():
			if not is_instance_valid(b):
				continue
			if bool(b.get("is_destroyed")):
				continue
			var d_b: float = position.distance_to(b.position)
			if d_b < best_dist and d_b <= 115.0:
				best_dist = d_b
				best = b as Node2D

	return best


func _get_target_radius(target: Node2D) -> float:
	if target.get("radius") != null:
		return float(target.get("radius"))
	return 20.0


func take_damage(amount: float) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash = 1.0
	queue_redraw()
	if hp <= 0.0:
		is_dead = true
		died.emit(self, gold_reward, is_enemy)
		queue_free()


func _draw() -> void:
	# Мягкая тень под юнитом
	draw_circle(Vector2(0.0, 4.0), radius * 0.95, Color(0.0, 0.0, 0.0, 0.25))

	var body_color: Color
	var outline_color: Color
	match kind:
		UnitKind.ALLY_SOLDIER:
			body_color = Color("#3EA6FF")
			outline_color = Color("#184E77")
		UnitKind.ENEMY_INFANTRY:
			body_color = Color("#E05252")
			outline_color = Color("#5C1A1A")
		UnitKind.ENEMY_TANK:
			body_color = Color("#7A2828")
			outline_color = Color("#2B1111")

	if _hit_flash > 0.05:
		body_color = body_color.lerp(Color.WHITE, _hit_flash * 0.65)

	if kind == UnitKind.ENEMY_TANK:
		# Корпус тяжёлого танка
		var hull: Rect2 = Rect2(-18.0, -13.0, 36.0, 26.0)
		draw_rect(Rect2(-19.0, -16.0, 38.0, 6.0), Color("#262626"))
		draw_rect(Rect2(-19.0, 10.0, 38.0, 6.0), Color("#262626"))
		draw_rect(hull, body_color)
		draw_rect(hull, outline_color, false, 2.0)
		# Башня и дуло смотрят влево
		draw_line(Vector2(-2.0, 0.0), Vector2(-24.0, 0.0), Color("#3D1E1E"), 5.0)
		draw_circle(Vector2(2.0, 0.0), 8.5, Color("#B04141"))
		draw_arc(Vector2(2.0, 0.0), 8.5, 0.0, TAU, 16, outline_color, 1.8)
	elif kind == UnitKind.ALLY_SOLDIER:
		# Союзный боец (круг + щит/направление вправо; золотая обводка для Lv.2+)
		draw_circle(Vector2.ZERO, radius, body_color)
		var rim: Color = Color("#F4C95D") if ally_level >= 2 else outline_color
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 16, rim, 2.4 if ally_level >= 2 else 2.0)
		draw_line(Vector2(2.0, 0.0), Vector2(radius + 4.0, 0.0), Color("#D8F3FF"), 3.0)
		if ally_level >= 2:
			draw_circle(Vector2(0.0, 0.0), 3.0 + float(ally_level - 2), Color("#FFD166"))
	else:
		# Вражеский пехотинец (ромб/шестиугольник, смотрит влево)
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(-radius - 2.0, 0.0),
			Vector2(0.0, -radius),
			Vector2(radius, -radius * 0.55),
			Vector2(radius, radius * 0.55),
			Vector2(0.0, radius),
		])
		draw_colored_polygon(pts, body_color)
		draw_polyline(pts + PackedVector2Array([pts[0]]), outline_color, 2.0, true)

	# Полоска здоровья (рисуется, если юнит ранен или это танк)
	if hp < max_hp or kind == UnitKind.ENEMY_TANK:
		var bw: float = 34.0 if kind == UnitKind.ENEMY_TANK else 24.0
		var bh: float = 4.0
		var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
		var bar_pos: Vector2 = Vector2(-bw * 0.5, -radius - 10.0)
		draw_rect(Rect2(bar_pos, Vector2(bw, bh)), Color(0.1, 0.1, 0.1, 0.8))
		var hp_col: Color = Color("#4CE07A") if not is_enemy else Color("#FF6B6B")
		draw_rect(Rect2(bar_pos, Vector2(bw * ratio, bh)), hp_col)
