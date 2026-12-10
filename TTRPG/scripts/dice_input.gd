extends Node

const Rules := preload("res://scripts/four_rules.gd")
const HOLD_SECONDS := 0.48
const MOVE_THRESHOLD := 12.0

var ui: Control
var button: Button
var callback: Callable
var origin: Vector2
var held: Button
var timer: Timer
var menu: PopupMenu

func _ready() -> void:
	timer = Timer.new()
	timer.one_shot = true
	timer.timeout.connect(open_menu)
	add_child(timer)
	menu = PopupMenu.new()
	menu.name = "DiceModes"
	menu.theme = ui.theme
	for mode: int in [1, 3, 2, 4]:
		menu.add_item(Rules.ROLLS[mode], mode)
	menu.id_pressed.connect(func(mode: int) -> void:
		if is_instance_valid(held) and callback.is_valid():
			ui.run_dice_action(callback, mode))
	menu.popup_hide.connect(clear_menu.call_deferred)
	add_child(menu)

func bind_button(target: Button, action: Callable) -> void:
	target.gui_input.connect(begin_hold.bind(target, action))
	target.pressed.connect(func() -> void:
		if held != target:
			ui.run_dice_action(action))

func begin_hold(event: InputEvent, target: Button, action: Callable) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if target.disabled or ui.dice_action_active:
		return
	button = target
	callback = action
	origin = target.get_global_mouse_position()
	timer.start(HOLD_SECONDS)

func _input(event: InputEvent) -> void:
	if timer.is_stopped():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		timer.stop()
	elif event is InputEventMouseMotion and event.position.distance_to(origin) >= MOVE_THRESHOLD:
		timer.stop()
	elif event is InputEventScreenTouch and not event.pressed:
		timer.stop()
	elif event is InputEventScreenDrag and event.position.distance_to(origin) >= MOVE_THRESHOLD:
		timer.stop()

func open_menu() -> void:
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		return
	held = button
	menu.reset_size()
	var screen_rect := button.get_screen_transform() * Rect2(Vector2.ZERO, button.size)
	var window := ui.get_window()
	var bounds := Rect2(Vector2(window.position), Vector2(window.size))
	if window.gui_embed_subwindows:
		bounds.position = Vector2.ZERO
		screen_rect = button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	var panel_size := Vector2(maxf(206.0, menu.size.x), maxf(152.0, menu.size.y))
	var top := screen_rect.end.y + 6.0
	if top + panel_size.y > bounds.end.y and screen_rect.position.y - panel_size.y >= bounds.position.y:
		top = screen_rect.position.y - panel_size.y - 6.0
	menu.popup(Rect2i(Vector2(clampf(screen_rect.position.x, bounds.position.x,
		maxf(bounds.position.x, bounds.end.x - panel_size.x)), top), panel_size))

func clear_menu() -> void:
	held = null
	callback = Callable()
