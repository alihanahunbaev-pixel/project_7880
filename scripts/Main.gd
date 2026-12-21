extends Node2D
## Главный контроллер игры «Железный прилив».
## Управляет сеткой 12x6, экономикой, строительством, волнами врагов,
## базами, паузой, победой и поражением.

const GRID_COLS: int = 12
const GRID_ROWS: int = 6
const PLAYER_BUILD_COLS: int = 6
const CELL_SIZE: float = 64.0

const COST_FARM: int = 50
const COST_TOWER: int = 75
const COST_BARRACKS: int = 90
const REFUND_DEMOLISH: int = 15

const SAVE_PATH: String = "user://iron_tide_save.cfg"

const DIFFICULTY_PRESETS: Array[Dictionary] = [
	{
		"name": "Лёгкий",
		"key": "easy",
		"gold": 220,
		"player_hp": 380.0,
		"enemy_hp": 400.0,
		"enemy_scale": 0.80,
		"tank_wave": 4,
		"wave_bonus": 25,
	},
	{
		"name": "Средний",
		"key": "medium",
		"gold": 160,
		"player_hp": 300.0,
		"enemy_hp": 500.0,
		"enemy_scale": 1.00,
		"tank_wave": 3,
		"wave_bonus": 20,
	},
	{
		"name": "Сложный",
		"key": "hard",
		"gold": 125,
		"player_hp": 240.0,
		"enemy_hp": 680.0,
		"enemy_scale": 1.28,
		"tank_wave": 2,
		"wave_bonus": 15,
	},
]

const BuildingScript := preload("res://scripts/Building.gd")
const UnitScript := preload("res://scripts/Unit.gd")
const ProjectileScript := preload("res://scripts/Projectile.gd")

enum ToolMode { FARM = 0, TOWER = 1, BARRACKS = 2, DEMOLISH = 3 }

var difficulty_index: int = 1
var player_base_max_hp: float = 300.0
var enemy_base_max_hp: float = 500.0
var gold: int = 160
var player_base_hp: float = 300.0
var enemy_base_hp: float = 500.0
var current_wave: int = 1
var is_in_menu: bool = true
var is_paused: bool = false
var is_game_over: bool = false
var game_speed: float = 1.0
var _best_waves: Dictionary = {"easy": 0, "medium": 0, "hard": 0}

var _selected_tool: ToolMode = ToolMode.FARM
var _hovered_cell: Vector2i = Vector2i(-1, -1)
var _grid_buildings: Dictionary = {} # Vector2i -> Node2D

# Параметры спавна волн
var _wave_countdown: float = 3.5
var _enemies_to_spawn: int = 0
var _tanks_to_spawn: int = 0
var _spawn_timer: float = 0.0
var _wave_in_progress: bool = false

@onready var _board_root: Node2D = $BoardRoot
@onready var _board_drawer: Node2D = $BoardRoot/BoardDrawer
@onready var _buildings_container: Node2D = $BoardRoot/Buildings
@onready var _units_container: Node2D = $BoardRoot/Units
@onready var _projectiles_container: Node2D = $BoardRoot/Projectiles
@onready var _effects_container: Node2D = $BoardRoot/Effects
@onready var _hud: CanvasLayer = $HUD


func _ready() -> void:
	randomize()
	_board_drawer.draw.connect(_draw_board)
	_hud.connect("tool_selected", _on_tool_selected)
	_hud.connect("pause_toggled", _on_pause_toggled)
	_hud.connect("speed_toggled", _on_speed_toggled)
	_hud.connect("restart_requested", _restart_game)
	_hud.connect("start_requested", _on_start_requested)
	_hud.connect("menu_requested", _open_main_menu)
	_hud.connect("difficulty_changed", _on_difficulty_changed)
	get_viewport().size_changed.connect(_update_layout)

	_load_records()
	_update_layout()
	_apply_difficulty_preview(difficulty_index)
	_open_main_menu()


func _process(delta: float) -> void:
	if is_in_menu or is_paused or is_game_over:
		return

	_update_waves(delta)
	_hud.call("update_wave", current_wave, _wave_countdown, _wave_in_progress)


func _unhandled_input(event: InputEvent) -> void:
	if is_in_menu or is_game_over:
		return

	if event is InputEventMouseMotion:
		var local_pos: Vector2 = _board_root.to_local((event as InputEventMouseMotion).position)
		_hovered_cell = _pos_to_cell(local_pos)
		_board_drawer.queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var local_click: Vector2 = _board_root.to_local(mb.position)
			var cell: Vector2i = _pos_to_cell(local_click)
			if _is_valid_cell(cell):
				_handle_cell_click(cell)


func _update_layout() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	var board_size: Vector2 = Vector2(float(GRID_COLS) * CELL_SIZE, float(GRID_ROWS) * CELL_SIZE)
	# Адаптивное центрирование поля между верхней и нижней панелями HUD
	var pos_x: float = (view_size.x - board_size.x) * 0.5
	var pos_y: float = (view_size.y - board_size.y) * 0.5 + 8.0
	_board_root.position = Vector2(pos_x, pos_y)
	_board_drawer.queue_redraw()


func _on_difficulty_changed(idx: int) -> void:
	difficulty_index = clampi(idx, 0, DIFFICULTY_PRESETS.size() - 1)
	_apply_difficulty_preview(difficulty_index)


func _apply_difficulty_preview(idx: int) -> void:
	var cfg: Dictionary = DIFFICULTY_PRESETS[idx]
	var key: String = str(cfg["key"])
	var best: int = int(_best_waves.get(key, 0))
	var info: String = "Золото: %d  ·  База: %d HP  ·  Цитадель: %d HP  ·  Враги: %.2fx  ·  Рекорд: в.%d" % [
		int(cfg["gold"]),
		int(cfg["player_hp"]),
		int(cfg["enemy_hp"]),
		float(cfg["enemy_scale"]),
		best,
	]
	_hud.call("set_difficulty_info", str(cfg["name"]), info)


func _on_start_requested(idx: int) -> void:
	difficulty_index = clampi(idx, 0, DIFFICULTY_PRESETS.size() - 1)
	_restart_game()


func _open_main_menu() -> void:
	is_in_menu = true
	is_paused = false
	is_game_over = false
	game_speed = 1.0
	Engine.time_scale = 1.0
	get_tree().paused = false
	_clear_children(_buildings_container)
	_clear_children(_units_container)
	_clear_children(_projectiles_container)
	_clear_children(_effects_container)
	_grid_buildings.clear()
	_apply_difficulty_preview(difficulty_index)
	_hud.call("update_speed_state", 1.0)
	_hud.call("show_menu")
	_board_drawer.queue_redraw()


func _restart_game() -> void:
	var cfg: Dictionary = DIFFICULTY_PRESETS[difficulty_index]
	is_in_menu = false
	is_paused = false
	is_game_over = false
	game_speed = 1.0
	Engine.time_scale = 1.0
	get_tree().paused = false
	gold = int(cfg["gold"])
	player_base_max_hp = float(cfg["player_hp"])
	enemy_base_max_hp = float(cfg["enemy_hp"])
	player_base_hp = player_base_max_hp
	enemy_base_hp = enemy_base_max_hp
	current_wave = 1
	_wave_countdown = 3.5
	_wave_in_progress = false
	_enemies_to_spawn = 0
	_tanks_to_spawn = 0
	_spawn_timer = 0.0
	_grid_buildings.clear()

	_clear_children(_buildings_container)
	_clear_children(_units_container)
	_clear_children(_projectiles_container)
	_clear_children(_effects_container)

	_apply_difficulty_preview(difficulty_index)
	_hud.call("hide_menu")
	_hud.call("hide_end_screen")
	_hud.call("update_pause_state", false, true)
	_hud.call("update_speed_state", game_speed)
	_hud.call("update_gold", gold)
	_hud.call("update_bases_hp", player_base_hp, player_base_max_hp, enemy_base_hp, enemy_base_max_hp)
	_hud.call("update_wave", current_wave, _wave_countdown, _wave_in_progress)
	_board_drawer.queue_redraw()


func _on_pause_toggled() -> void:
	if is_in_menu or is_game_over:
		return
	is_paused = not is_paused
	get_tree().paused = is_paused
	_hud.call("update_pause_state", is_paused, true)


func _on_speed_toggled() -> void:
	if is_in_menu or is_game_over:
		return
	game_speed = 2.0 if game_speed < 1.5 else 1.0
	Engine.time_scale = game_speed
	_hud.call("update_speed_state", game_speed)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_tool_selected(tool_index: int) -> void:
	_selected_tool = tool_index as ToolMode
	_board_drawer.queue_redraw()


func _handle_cell_click(cell: Vector2i) -> void:
	# Строить и сносить можно только на левой половине поля (колонки 0–5)
	if cell.x >= PLAYER_BUILD_COLS:
		_spawn_floating_text(_cell_center(cell), "Чужая земля!", Color("#FF7B7B"))
		return

	if _selected_tool == ToolMode.DEMOLISH:
		if _grid_buildings.has(cell):
			var b: Node2D = _grid_buildings[cell] as Node2D
			_grid_buildings.erase(cell)
			if is_instance_valid(b):
				b.queue_free()
			gold += REFUND_DEMOLISH
			_hud.call("update_gold", gold)
			_spawn_floating_text(_cell_center(cell), "+%d" % REFUND_DEMOLISH, Color("#F4C95D"))
			_board_drawer.queue_redraw()
		return

	if _grid_buildings.has(cell):
		var existing: Node2D = _grid_buildings[cell] as Node2D
		if is_instance_valid(existing) and bool(existing.call("can_upgrade")):
			var up_cost: int = int(existing.call("get_upgrade_cost"))
			if gold >= up_cost:
				gold -= up_cost
				existing.call("upgrade")
				var new_lvl: int = int(existing.get("level"))
				_hud.call("update_gold", gold)
				_spawn_floating_text(_cell_center(cell), "Уровень %d!" % new_lvl, Color("#56E39F"))
				_board_drawer.queue_redraw()
			else:
				_spawn_floating_text(_cell_center(cell), "Нужно %d" % up_cost, Color("#FF7B7B"))
		else:
			_spawn_floating_text(_cell_center(cell), "Макс. ур.", Color("#FFD166"))
		return

	var cost: int = _get_tool_cost(_selected_tool)
	if gold < cost:
		_spawn_floating_text(_cell_center(cell), "Мало золота", Color("#FF7B7B"))
		return

	gold -= cost
	_hud.call("update_gold", gold)
	_place_building(cell, _selected_tool)
	_board_drawer.queue_redraw()


func _place_building(cell: Vector2i, tool_mode: ToolMode) -> void:
	var b: Node2D = BuildingScript.new()
	var b_type: int = int(tool_mode)
	_buildings_container.add_child(b)
	b.call("setup", b_type, cell, _cell_center(cell), _units_container)
	b.connect("produced_gold", _on_building_produced_gold)
	b.connect("spawn_ally_requested", _on_barracks_spawn_ally)
	b.connect("fire_projectile_requested", _on_tower_fire)
	b.connect("destroyed", _on_building_destroyed)
	_grid_buildings[cell] = b


func _on_building_produced_gold(amount: int, world_pos: Vector2) -> void:
	gold += amount
	_hud.call("update_gold", gold)
	_spawn_floating_text(world_pos + Vector2(0.0, -18.0), "+%d" % amount, Color("#F4C95D"))


func _on_barracks_spawn_ally(world_pos: Vector2, ally_level: int) -> void:
	var ally: Node2D = UnitScript.new()
	var target_base: Vector2 = _get_enemy_base_pos()
	_units_container.add_child(ally)
	ally.call("setup", UnitScript.UnitKind.ALLY_SOLDIER, world_pos, target_base, _units_container, _buildings_container, 1.0, ally_level)
	ally.connect("died", _on_unit_died)
	ally.connect("attacked_base", _on_unit_attacked_base)


func _on_tower_fire(from_pos: Vector2, target: Node2D, dmg: float) -> void:
	var proj: Node2D = ProjectileScript.new()
	_projectiles_container.add_child(proj)
	proj.call("setup", from_pos, target, dmg, 410.0)


func _on_building_destroyed(_building: Node2D, cell: Vector2i) -> void:
	if _grid_buildings.has(cell):
		_grid_buildings.erase(cell)
	_board_drawer.queue_redraw()


func _update_waves(delta: float) -> void:
	if not _wave_in_progress:
		_wave_countdown -= delta
		if _wave_countdown <= 0.0:
			_start_next_wave()
		return

	if _enemies_to_spawn > 0 or _tanks_to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_wave_enemy()
			_spawn_timer = maxf(0.55, 1.35 - float(current_wave - 1) * 0.08)
	elif not _has_living_enemies():
		# Волна зачищена — готовим следующую
		current_wave += 1
		_wave_in_progress = false
		_wave_countdown = 4.5
		var w_bonus: int = int(DIFFICULTY_PRESETS[difficulty_index]["wave_bonus"])
		gold += w_bonus
		_hud.call("update_gold", gold)
		_spawn_floating_text(Vector2(float(GRID_COLS) * CELL_SIZE * 0.5, -26.0), "Волна пройдена! +%d" % w_bonus, Color("#56E39F"))


func _start_next_wave() -> void:
	_wave_in_progress = true
	_enemies_to_spawn = 3 + current_wave * 2
	var tw: int = int(DIFFICULTY_PRESETS[difficulty_index]["tank_wave"])
	_tanks_to_spawn = 0 if current_wave < tw else (current_wave - tw + 1)
	_spawn_timer = 0.25


func _spawn_wave_enemy() -> void:
	var spawn_tank: bool = false
	if _tanks_to_spawn > 0 and (_enemies_to_spawn <= 0 or randf() < 0.35):
		spawn_tank = true
		_tanks_to_spawn -= 1
	elif _enemies_to_spawn > 0:
		_enemies_to_spawn -= 1
	else:
		return

	var lane_y: float = (float(randi_range(0, GRID_ROWS - 1)) + 0.5) * CELL_SIZE
	var start_pos: Vector2 = Vector2(float(GRID_COLS) * CELL_SIZE + 26.0, lane_y)
	var diff_scale: float = float(DIFFICULTY_PRESETS[difficulty_index]["enemy_scale"])
	var scale_factor: float = diff_scale * (1.0 + float(current_wave - 1) * 0.16)
	var kind: int = UnitScript.UnitKind.ENEMY_TANK if spawn_tank else UnitScript.UnitKind.ENEMY_INFANTRY

	var enemy: Node2D = UnitScript.new()
	_units_container.add_child(enemy)
	enemy.call("setup", kind, start_pos, _get_player_base_pos(), _units_container, _buildings_container, scale_factor)
	enemy.connect("died", _on_unit_died)
	enemy.connect("attacked_base", _on_unit_attacked_base)


func _has_living_enemies() -> bool:
	for child in _units_container.get_children():
		if is_instance_valid(child) and bool(child.get("is_enemy")) and not bool(child.get("is_dead")):
			return true
	return false


func _on_unit_died(unit: Node2D, reward: int, was_enemy: bool) -> void:
	if was_enemy and reward > 0:
		gold += reward
		_hud.call("update_gold", gold)
		_spawn_floating_text(unit.position + Vector2(0.0, -10.0), "+%d" % reward, Color("#FFD166"))


func _on_unit_attacked_base(is_enemy_attacker: bool, dmg: float) -> void:
	if is_game_over:
		return

	if is_enemy_attacker:
		player_base_hp = maxf(0.0, player_base_hp - dmg)
		_spawn_floating_text(_get_player_base_pos() + Vector2(0.0, -56.0), "-%d" % int(dmg), Color("#FF6B6B"))
	else:
		enemy_base_hp = maxf(0.0, enemy_base_hp - dmg)
		_spawn_floating_text(_get_enemy_base_pos() + Vector2(0.0, -56.0), "-%d" % int(dmg), Color("#56E39F"))

	_hud.call("update_bases_hp", player_base_hp, player_base_max_hp, enemy_base_hp, enemy_base_max_hp)
	_board_drawer.queue_redraw()

	if enemy_base_hp <= 0.0:
		_finish_game(true)
	elif player_base_hp <= 0.0:
		_finish_game(false)


func _finish_game(victory: bool) -> void:
	is_game_over = true
	is_paused = true
	get_tree().paused = true
	var cfg: Dictionary = DIFFICULTY_PRESETS[difficulty_index]
	var key: String = str(cfg["key"])
	var best: int = maxi(int(_best_waves.get(key, 0)), current_wave)
	_best_waves[key] = best
	_save_records()
	_hud.call("show_end_screen", victory, str(cfg["name"]), current_wave, best, gold)


func _load_records() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for preset in DIFFICULTY_PRESETS:
			var k: String = str(preset["key"])
			_best_waves[k] = int(cfg.get_value("records", k, 0))


func _save_records() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for preset in DIFFICULTY_PRESETS:
		var k: String = str(preset["key"])
		cfg.set_value("records", k, int(_best_waves.get(k, 0)))
	cfg.save(SAVE_PATH)


func _spawn_floating_text(local_pos: Vector2, text_value: String, color: Color) -> void:
	var lbl: Label = Label.new()
	lbl.text = text_value
	lbl.position = local_pos - Vector2(56.0, 14.0)
	lbl.custom_minimum_size = Vector2(112.0, 24.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	_effects_container.add_child(lbl)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.72)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.72).set_delay(0.22)
	tween.chain().tween_callback(lbl.queue_free)


func _draw_board() -> void:
	var total_w: float = float(GRID_COLS) * CELL_SIZE
	var total_h: float = float(GRID_ROWS) * CELL_SIZE

	# Рисуем клетки 12x6
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var rect: Rect2 = Rect2(float(c) * CELL_SIZE, float(r) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
			var is_even: bool = ((r + c) % 2) == 0
			var tile_col: Color
			if c < PLAYER_BUILD_COLS:
				tile_col = Color("#2B3B46") if is_even else Color("#31434F")
			else:
				tile_col = Color("#3A3337") if is_even else Color("#423A3E")
			_board_drawer.draw_rect(rect, tile_col)
			_board_drawer.draw_rect(rect, Color(0.09, 0.12, 0.16, 0.45), false, 1.0)

	# Линия границы между зоной строительства игрока и территорией врага
	var border_x: float = float(PLAYER_BUILD_COLS) * CELL_SIZE
	_board_drawer.draw_line(
		Vector2(border_x, 0.0),
		Vector2(border_x, total_h),
		Color(0.95, 0.82, 0.35, 0.65),
		3.0
	)

	# Внешняя рамка поля
	_board_drawer.draw_rect(Rect2(0.0, 0.0, total_w, total_h), Color("#5B7080"), false, 3.0)

	# Подсветка клетки под курсором
	if _is_valid_cell(_hovered_cell) and not is_game_over:
		var h_rect: Rect2 = Rect2(
			float(_hovered_cell.x) * CELL_SIZE + 2.0,
			float(_hovered_cell.y) * CELL_SIZE + 2.0,
			CELL_SIZE - 4.0,
			CELL_SIZE - 4.0
		)
		var highlight: Color = Color(0.32, 0.9, 0.55, 0.28)
		if _hovered_cell.x >= PLAYER_BUILD_COLS:
			highlight = Color(0.95, 0.3, 0.3, 0.24)
		elif _selected_tool == ToolMode.DEMOLISH:
			highlight = Color(0.98, 0.72, 0.24, 0.32) if _grid_buildings.has(_hovered_cell) else Color(0.6, 0.6, 0.6, 0.18)
		elif _grid_buildings.has(_hovered_cell):
			var hb: Node2D = _grid_buildings[_hovered_cell] as Node2D
			if is_instance_valid(hb) and bool(hb.call("can_upgrade")) and gold >= int(hb.call("get_upgrade_cost")):
				highlight = Color(0.35, 0.78, 1.0, 0.30)
			else:
				highlight = Color(0.95, 0.65, 0.25, 0.24)
		elif gold < _get_tool_cost(_selected_tool):
			highlight = Color(0.95, 0.3, 0.3, 0.26)
		_board_drawer.draw_rect(h_rect, highlight)
		_board_drawer.draw_rect(h_rect, Color(highlight.r, highlight.g, highlight.b, 0.85), false, 2.0)

		# Круг радиуса действия при строительстве башни
		if _selected_tool == ToolMode.TOWER and _hovered_cell.x < PLAYER_BUILD_COLS and not _grid_buildings.has(_hovered_cell):
			var center: Vector2 = _cell_center(_hovered_cell)
			var r_preview: float = BuildingScript.TOWER_BASE_RANGE
			var c_ok: bool = gold >= COST_TOWER
			var ring_col: Color = Color(0.24, 0.72, 1.0, 0.75) if c_ok else Color(0.95, 0.35, 0.35, 0.65)
			var fill_col: Color = Color(0.24, 0.72, 1.0, 0.11) if c_ok else Color(0.95, 0.35, 0.35, 0.08)
			_board_drawer.draw_circle(center, r_preview, fill_col)
			_board_drawer.draw_arc(center, r_preview, 0.0, TAU, 56, ring_col, 2.0, true)

	# База игрока (слева) и Цитадель врага (справа)
	_draw_base_structure(_get_player_base_pos(), player_base_hp, player_base_max_hp, Color("#3EA6FF"), Color("#184E77"), "БАЗА")
	_draw_base_structure(_get_enemy_base_pos(), enemy_base_hp, enemy_base_max_hp, Color("#E05252"), Color("#5C1A1A"), "ЦИТАДЕЛЬ")


func _draw_base_structure(pos: Vector2, hp: float, max_hp: float, main_col: Color, border_col: Color, _label_text: String) -> void:
	var half_w: float = 42.0
	var half_h: float = 132.0
	var rect: Rect2 = Rect2(pos.x - half_w, pos.y - half_h, half_w * 2.0, half_h * 2.0)
	_board_drawer.draw_rect(Rect2(rect.position + Vector2(5.0, 6.0), rect.size), Color(0.0, 0.0, 0.0, 0.35))
	_board_drawer.draw_rect(rect, main_col.darkened(0.45))
	_board_drawer.draw_rect(Rect2(pos.x - half_w + 8.0, pos.y - half_h + 12.0, half_w * 2.0 - 16.0, half_h * 2.0 - 24.0), main_col)
	_board_drawer.draw_rect(rect, border_col, false, 4.0)

	# Полоска HP базы
	var bar_w: float = 84.0
	var bar_h: float = 10.0
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	var bar_pos: Vector2 = Vector2(pos.x - bar_w * 0.5, pos.y - half_h - 22.0)
	_board_drawer.draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.08, 0.1, 0.12, 0.9))
	_board_drawer.draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), main_col.lightened(0.18))
	_board_drawer.draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color.WHITE, false, 1.0)


func _get_tool_cost(tool_mode: ToolMode) -> int:
	match tool_mode:
		ToolMode.FARM:
			return COST_FARM
		ToolMode.TOWER:
			return COST_TOWER
		ToolMode.BARRACKS:
			return COST_BARRACKS
	return 0


func _get_player_base_pos() -> Vector2:
	return Vector2(-68.0, float(GRID_ROWS) * CELL_SIZE * 0.5)


func _get_enemy_base_pos() -> Vector2:
	return Vector2(float(GRID_COLS) * CELL_SIZE + 68.0, float(GRID_ROWS) * CELL_SIZE * 0.5)


func _pos_to_cell(local_pos: Vector2) -> Vector2i:
	return Vector2i(int(floorf(local_pos.x / CELL_SIZE)), int(floorf(local_pos.y / CELL_SIZE)))


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * CELL_SIZE, (float(cell.y) + 0.5) * CELL_SIZE)


func _is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()
