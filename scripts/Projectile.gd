extends Node2D
## Снаряд башни с самонаведением на выбранную цель.

signal hit_target(target: Node2D, damage: float)

var target: Node2D = null
var speed: float = 380.0
var damage: float = 20.0
var color: Color = Color("#FFD166")
var _last_target_pos: Vector2 = Vector2.ZERO
var _alive: bool = true


func setup(start_pos: Vector2, target_node: Node2D, dmg: float, proj_speed: float = 380.0) -> void:
	position = start_pos
	target = target_node
	damage = dmg
	speed = proj_speed
	if target != null and is_instance_valid(target):
		_last_target_pos = target.position
	queue_redraw()


func _process(delta: float) -> void:
	if not _alive:
		return

	# Если цель жива — обновляем её последнюю позицию для самонаведения
	if target != null and is_instance_valid(target) and not bool(target.get("is_dead")):
		_last_target_pos = target.position
	else:
		# Цель уничтожена раньше попадания — снаряд исчезает
		_alive = false
		queue_free()
		return

	var to_target: Vector2 = _last_target_pos - position
	var dist: float = to_target.length()
	var step: float = speed * delta

	if dist <= maxf(10.0, step):
		_alive = false
		hit_target.emit(target, damage)
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.call("take_damage", damage)
		queue_free()
		return

	var dir: Vector2 = to_target / dist
	position += dir * step
	rotation = dir.angle()


func _draw() -> void:
	# Хвостовой след снаряда
	draw_line(Vector2(-10.0, 0.0), Vector2(0.0, 0.0), Color(color.r, color.g, color.b, 0.45), 3.0, true)
	# Основное ядро
	draw_circle(Vector2.ZERO, 4.5, color)
	draw_circle(Vector2(1.0, 0.0), 2.0, Color.WHITE)
