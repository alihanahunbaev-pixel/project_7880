extends CanvasLayer
## Верхняя панель HUD, нижняя панель выбора зданий, главное меню,
## меню паузы и экран победы/поражения.
## Горячие клавиши: 1, 2, 3, 4, F (скорость 1x/2x), Space (пауза).

signal tool_selected(tool_index: int)
signal pause_toggled()
signal speed_toggled()
signal restart_requested()
signal start_requested(difficulty_index: int)
signal menu_requested()
signal difficulty_changed(difficulty_index: int)

@onready var _gold_label: Label = $Root/TopBar/HBox/GoldLabel
@onready var _diff_label: Label = $Root/TopBar/HBox/DiffLabel
@onready var _wave_label: Label = $Root/TopBar/HBox/WaveLabel
@onready var _player_hp_label: Label = $Root/TopBar/HBox/PlayerHpLabel
@onready var _enemy_hp_label: Label = $Root/TopBar/HBox/EnemyHpLabel
@onready var _speed_button: Button = $Root/TopBar/HBox/SpeedButton
@onready var _pause_button: Button = $Root/TopBar/HBox/PauseButton

@onready var _btn_farm: Button = $Root/BottomBar/HBox/FarmButton
@onready var _btn_tower: Button = $Root/BottomBar/HBox/TowerButton
@onready var _btn_barracks: Button = $Root/BottomBar/HBox/BarracksButton
@onready var _btn_demolish: Button = $Root/BottomBar/HBox/DemolishButton

@onready var _menu_overlay: ColorRect = $Root/MenuOverlay
@onready var _btn_easy: Button = $Root/MenuOverlay/Center/Panel/VBox/DiffRow/EasyButton
@onready var _btn_medium: Button = $Root/MenuOverlay/Center/Panel/VBox/DiffRow/MediumButton
@onready var _btn_hard: Button = $Root/MenuOverlay/Center/Panel/VBox/DiffRow/HardButton
@onready var _diff_info_label: Label = $Root/MenuOverlay/Center/Panel/VBox/DiffInfoLabel
@onready var _start_button: Button = $Root/MenuOverlay/Center/Panel/VBox/StartButton

@onready var _pause_overlay: ColorRect = $Root/PauseOverlay
@onready var _resume_button: Button = $Root/PauseOverlay/Center/Panel/VBox/ResumeButton
@onready var _pause_restart_button: Button = $Root/PauseOverlay/Center/Panel/VBox/PauseRestartButton
@onready var _pause_menu_button: Button = $Root/PauseOverlay/Center/Panel/VBox/PauseMenuButton

@onready var _overlay: ColorRect = $Root/EndOverlay
@onready var _end_title: Label = $Root/EndOverlay/Center/Panel/VBox/TitleLabel
@onready var _end_details: Label = $Root/EndOverlay/Center/Panel/VBox/DetailsLabel
@onready var _restart_button: Button = $Root/EndOverlay/Center/Panel/VBox/EndButtons/RestartButton
@onready var _end_menu_button: Button = $Root/EndOverlay/Center/Panel/VBox/EndButtons/EndMenuButton

var _tool_buttons: Array[Button] = []
var _diff_buttons: Array[Button] = []
var _selected_tool: int = 0
var _selected_difficulty: int = 1


func _ready() -> void:
	_tool_buttons = [_btn_farm, _btn_tower, _btn_barracks, _btn_demolish]
	_diff_buttons = [_btn_easy, _btn_medium, _btn_hard]

	_btn_farm.pressed.connect(func() -> void: select_tool(0))
	_btn_tower.pressed.connect(func() -> void: select_tool(1))
	_btn_barracks.pressed.connect(func() -> void: select_tool(2))
	_btn_demolish.pressed.connect(func() -> void: select_tool(3))

	_speed_button.pressed.connect(func() -> void: speed_toggled.emit())
	_pause_button.pressed.connect(func() -> void: pause_toggled.emit())

	_btn_easy.pressed.connect(func() -> void: select_difficulty(0))
	_btn_medium.pressed.connect(func() -> void: select_difficulty(1))
	_btn_hard.pressed.connect(func() -> void: select_difficulty(2))
	_start_button.pressed.connect(func() -> void: start_requested.emit(_selected_difficulty))

	_resume_button.pressed.connect(func() -> void: pause_toggled.emit())
	_pause_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	_pause_menu_button.pressed.connect(func() -> void: menu_requested.emit())

	_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	_end_menu_button.pressed.connect(func() -> void: menu_requested.emit())

	select_tool(0)
	select_difficulty(1)
	show_menu()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if _menu_overlay.visible:
		return

	match key_event.keycode:
		KEY_1:
			select_tool(0)
		KEY_2:
			select_tool(1)
		KEY_3:
			select_tool(2)
		KEY_4:
			select_tool(3)
		KEY_SPACE:
			pause_toggled.emit()
		KEY_F:
			speed_toggled.emit()


func select_tool(index: int) -> void:
	_selected_tool = clampi(index, 0, _tool_buttons.size() - 1)
	for i in range(_tool_buttons.size()):
		var btn: Button = _tool_buttons[i]
		if i == _selected_tool:
			btn.modulate = Color(1.0, 0.94, 0.65, 1.0)
		else:
			btn.modulate = Color(1.0, 1.0, 1.0, 0.9)
	tool_selected.emit(_selected_tool)


func select_difficulty(index: int) -> void:
	_selected_difficulty = clampi(index, 0, _diff_buttons.size() - 1)
	for i in range(_diff_buttons.size()):
		var btn: Button = _diff_buttons[i]
		if i == _selected_difficulty:
			btn.modulate = Color(1.0, 0.9, 0.45, 1.0)
		else:
			btn.modulate = Color(0.85, 0.9, 0.95, 0.85)
	difficulty_changed.emit(_selected_difficulty)


func set_difficulty_info(diff_name: String, info_text: String) -> void:
	_diff_label.text = diff_name
	_diff_info_label.text = info_text


func update_gold(gold: int) -> void:
	_gold_label.text = "Золото: %d" % gold


func update_wave(wave: int, countdown: float, spawning: bool) -> void:
	if spawning:
		_wave_label.text = "Волна: %d (идёт)" % wave
	elif countdown > 0.0:
		_wave_label.text = "Волна: %d (через %.0f с)" % [wave, ceilf(countdown)]
	else:
		_wave_label.text = "Волна: %d" % wave


func update_bases_hp(player_hp: float, player_max: float, enemy_hp: float, enemy_max: float) -> void:
	_player_hp_label.text = "База: %d/%d" % [int(ceilf(player_hp)), int(player_max)]
	_enemy_hp_label.text = "Цитадель: %d/%d" % [int(ceilf(enemy_hp)), int(enemy_max)]


func update_pause_state(is_paused: bool, in_game: bool = true) -> void:
	_pause_button.text = "Продолжить [Space]" if is_paused else "Пауза [Space]"
	_pause_overlay.visible = is_paused and in_game and not _overlay.visible and not _menu_overlay.visible


func update_speed_state(speed_mult: float) -> void:
	if speed_mult >= 1.5:
		_speed_button.text = "2x [F]"
		_speed_button.modulate = Color(1.0, 0.92, 0.55, 1.0)
	else:
		_speed_button.text = "1x [F]"
		_speed_button.modulate = Color(1.0, 1.0, 1.0, 1.0)


func show_menu() -> void:
	_menu_overlay.visible = true
	_pause_overlay.visible = false
	_overlay.visible = false


func hide_menu() -> void:
	_menu_overlay.visible = false


func show_end_screen(victory: bool, diff_name: String, wave_reached: int, best_wave: int, gold_left: int) -> void:
	_menu_overlay.visible = false
	_pause_overlay.visible = false
	_overlay.visible = true
	if victory:
		_end_title.text = "Победа!"
		_end_title.add_theme_color_override("font_color", Color("#56E39F"))
		_end_details.text = "Сложность: %s\nЦитадель разрушена на волне %d (рекорд: %d).\nОстаток золота: %d" % [diff_name, wave_reached, best_wave, gold_left]
	else:
		_end_title.text = "Поражение"
		_end_title.add_theme_color_override("font_color", Color("#FF6B6B"))
		_end_details.text = "Сложность: %s\nБаза пала на волне %d (рекорд: %d).\nОстаток золота: %d" % [diff_name, wave_reached, best_wave, gold_left]


func hide_end_screen() -> void:
	_overlay.visible = false
