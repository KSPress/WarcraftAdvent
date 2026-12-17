extends Node

const MOVE_THRESHOLD = 7.0
const HOLD_TIME = 0.35
const DOUBLE_TAP_MS = 350

var ui: Control
var targets := {}
var equipment := {}
var worn_slot := ""
var tabs := {}
var source := -1
var finger := -1
var touch_active := false
var armed := false
var dragging := false
var press := Vector2.ZERO
var press_serial := 0
var hover_serial := 0
var last_tap_ms := -DOUBLE_TAP_MS
var last_tap_slot := -1
var last_tap_point := Vector2.ZERO
var pressed_slot := -1
var pressed_at := 0
var tooltip: PanelContainer
var ghost: PanelContainer
var reward_target: Button
var reward_finger := -1
var reward_point := Vector2.ZERO
var reward_held := false
var reward_serial := 0

func reset() -> void:
	cancel_reward()
	clear_press()
	targets.clear()
	equipment.clear()
	tabs.clear()
	hide_tooltip()

func register_slot(button: Button, index: int, address: int) -> void:
	button.set_meta("own_pointer_drag", true)
	if address >= 0:
		targets[address] = button
	if index < 0:
		return
	button.gui_input.connect(capture_start.bind(button, index, address))
	button.mouse_entered.connect(delay_hover.bind(button, index))
	button.mouse_exited.connect(hide_tooltip)

func register_equipment(button: Button, slot: String) -> void:
	equipment[slot] = button
	register_worn_hover(button,slot)
	button.set_meta("own_pointer_drag",true)
	button.gui_input.connect(func(event):
		if source>=0 or not ui.book.hero().equip.has(slot): return
		if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==1 and event.pressed:
			worn_slot = slot
			press_from(0,button.get_global_transform_with_canvas()*event.position,-1)
		elif event is InputEventScreenTouch and event.pressed:
			worn_slot = slot
			press_from(0,button.get_global_transform_with_canvas()*event.position,event.index))

func register_container(button: Button, index: int) -> void:
	tabs[index] = button
	if index>0: register_worn_hover(button,ui.book.BAG_KEYS[index-1])

func register_worn_hover(button: Button, slot: String) -> void:
	if ui.book.hero().equip.get(slot,"")=="": return
	button.tooltip_text = ""
	button.mouse_entered.connect(delay_hover.bind(button,-1,slot))
	button.mouse_exited.connect(hide_tooltip)

func capture_start(event: InputEvent, button: Button, index: int, address: int) -> void:
	if source >= 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		hide_tooltip()
		button.accept_event()
		ui.open_bag_actions.call_deferred(index, ui.get_viewport().get_mouse_position())
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press_from(index, button.get_global_transform_with_canvas()*event.position, -1)
	elif event is InputEventScreenTouch and event.pressed:
		pressed_slot = address if address >= 0 else -index - 2
		pressed_at = Time.get_ticks_msec()
		press_from(index, button.get_global_transform_with_canvas() * event.position, event.index)

func press_from(index: int, point: Vector2, id: int) -> void:
	source = index
	pressed_at = Time.get_ticks_msec()
	touch_active = id >= 0
	finger = id
	press = point
	armed = not touch_active or worn_slot!="" or (not equipment.is_empty() and ui.book.container_size(ui.book.hero(),ui.backpack_index)<=16)
	press_serial += 1
	var token := press_serial
	if touch_active and worn_slot=="":
		get_tree().create_timer(HOLD_TIME).timeout.connect(func() -> void:
			if source >= 0 and token == press_serial:
				armed = true
				show_tooltip(source, press))

func _input(event: InputEvent) -> void:
	if is_instance_valid(reward_target):
		if event is InputEventScreenDrag and event.index == reward_finger and event.position.distance_to(reward_point) > MOVE_THRESHOLD:
			cancel_reward()
		elif event is InputEventScreenTouch and event.index == reward_finger and not event.pressed:
			reward_serial += 1
			reward_finger = -1
	if source < 0:
		if event is InputEventScreenTouch and event.pressed:
			hide_tooltip_now()
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if touch_active:
		if event is InputEventScreenDrag and event.index == finger:
			move_pointer(event.position)
		elif event is InputEventScreenTouch and event.index == finger and not event.pressed:
			finish_drag(event.position, event.canceled)
	else:
		if event is InputEventMouseMotion:
			move_pointer(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			finish_drag(event.position, false)

func move_pointer(point: Vector2) -> void:
	if not armed and touch_active and point.distance_to(press) > MOVE_THRESHOLD:
		clear_press()
		return
	if not dragging and armed and point.distance_to(press) > MOVE_THRESHOLD:
		var actor: Dictionary = ui.book.hero()
		if worn_slot=="" and source >= actor.bag.size():
			clear_press()
			return
		dragging = true
		hide_tooltip_now()
		ghost = PanelContainer.new()
		ghost.z_index = 14
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.add_theme_stylebox_override("panel", ui.box(Color("#21140deb"), ui.GOLD, 6, 2, 4))
		ui.add_child(ghost)
		var item: Dictionary = ui.book.items[actor.bag[source].id if worn_slot=="" else actor.equip[worn_slot]]
		ui.picture(ghost, ui.icon_path(item.icon), Vector2(42, 42))
	if dragging:
		ghost.position = point + Vector2(13, 12)
		get_viewport().set_input_as_handled()

func finish_drag(point: Vector2, canceled: bool) -> void:
	var from_slot := worn_slot
	var index := source
	var moving := dragging
	var now := Time.get_ticks_msec()
	if from_slot!="" and not moving:
		clear_press()
		return
	if not moving and not canceled and now - pressed_at >= 600 and point.distance_to(press) <= MOVE_THRESHOLD and index < ui.book.hero().bag.size():
		clear_press()
		hide_tooltip_now()
		get_viewport().set_input_as_handled()
		ui.panes.assign.call_deferred("item:" + str(ui.book.hero().bag[index].id))
		return
	if touch_active and not moving and not canceled and now - pressed_at < int(HOLD_TIME * 1000.0) and point.distance_to(press) <= MOVE_THRESHOLD:
		if pressed_slot == last_tap_slot and now - last_tap_ms <= DOUBLE_TAP_MS and point.distance_to(last_tap_point) <= 30.0:
			last_tap_slot = -1
			get_viewport().set_input_as_handled()
			clear_press()
			hide_tooltip_now()
			ui.open_bag_actions.call_deferred(index, point)
			return
		last_tap_slot = pressed_slot
		last_tap_ms = now
		last_tap_point = point
	elif touch_active:
		last_tap_slot = -1
	if moving:
		get_viewport().set_input_as_handled()
	clear_press()
	if not moving or canceled:
		return
	hide_tooltip_now()
	if from_slot=="":
		for slot in equipment:
			if equipment[slot].get_global_rect().has_point(point):
				ui.book.notice = ""
				if not ui.book.equip(index,slot) and ui.book.notice=="":
					ui.book.notice = "That item doesn't fit this slot."
				ui.selected_stack = -1
				ui.refresh()
				return
	for address: int in targets:
		if targets[address].get_global_rect().has_point(point):
			var parent = targets[address].get_parent()
			while parent and not parent is ScrollContainer: parent = parent.get_parent()
			if parent and not parent.get_global_rect().has_point(point): continue
			if from_slot!="":
				ui.book.drop_equipment(from_slot,address)
				ui.selected_stack = -1
				ui.refresh()
				return
			ui.drop_bag_stack(index, address)
			return
	if from_slot!="": return
	for container: int in tabs:
		if tabs[container].get_global_rect().has_point(point):
			ui.drop_on_bag_tab(index, container)
			return

func clear_press() -> void:
	press_serial += 1
	source = -1
	worn_slot = ""
	armed = false
	dragging = false
	touch_active = false
	if is_instance_valid(ghost):
		ghost.queue_free()
		ghost = null

func delay_hover(button: Button, index: int, slot: String = "") -> void:
	hover_serial += 1
	var token := hover_serial
	var reference: WeakRef = weakref(button)
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		var target := reference.get_ref() as Button
		if token == hover_serial and not dragging and is_instance_valid(target):
			var anchor := target.get_global_rect().end
			if slot.is_empty():
				show_tooltip(index, anchor)
			else:
				var id: String = ui.book.hero().equip.get(slot,"")
				show_item_tooltip(ui.book.items.get(id,{}), anchor))

func show_tooltip(index: int, anchor: Vector2) -> void:
	var actor: Dictionary = ui.book.hero()
	if actor.is_empty() or index < 0 or index >= actor.bag.size():
		return
	var item: Dictionary = ui.book.items.get(actor.bag[index].id, {})
	show_item_tooltip(item, anchor)

func register_reward(button: Button, item: Dictionary, tap: Callable) -> void:
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and event.pressed:
			cancel_reward()
			reward_target = button
			reward_finger = event.index
			reward_point = button.get_global_transform_with_canvas() * event.position
			var token := reward_serial
			get_tree().create_timer(HOLD_TIME).timeout.connect(func() -> void:
				if token == reward_serial and reward_finger >= 0 and is_instance_valid(reward_target):
					reward_held = true
					show_item_tooltip(item, reward_point))
		elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
			cancel_reward())
	button.pressed.connect(func() -> void:
		if reward_target == button and reward_held:
			cancel_reward()
			return
		tap.call())

func cancel_reward() -> void:
	reward_serial += 1
	reward_target = null
	reward_finger = -1
	reward_held = false

func show_item_tooltip(item: Dictionary, anchor: Vector2) -> void:
	hide_tooltip_now()
	if item.is_empty():
		return
	tooltip = PanelContainer.new()
	tooltip.name = "ItemDetailsTooltip"
	tooltip.z_index = 15
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.add_theme_stylebox_override("panel", ui.box(Color("#26180efa"), ui.item_color(item, true), 6, 2, 12))
	tooltip.custom_minimum_size.x = minf(320, ui.size.x - 24)
	ui.add_child(tooltip)
	var body: VBoxContainer = ui.column(tooltip, 5)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: Label = ui.text(body, item.name, 20, ui.item_color(item, true), true)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.show_item_art(body,item)
	var details: Label = ui.text(body, "\n".join(ui.item_tooltip(item).split("\n").slice(1)), 14, ui.CREAM)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip := tooltip
	tip.position = Vector2(clampf(anchor.x + 8, 8, maxf(8, ui.size.x - tip.custom_minimum_size.x - 8)), anchor.y + 5)
	tip.resized.connect(func() -> void:
		tip.position.y = clampf(anchor.y + 7 if anchor.y + 7 + tip.size.y < ui.size.y - 12 else anchor.y - tip.size.y - 22, 10, maxf(10, ui.size.y - tip.size.y - 10)))

func hide_tooltip() -> void:
	hover_serial += 1
	if not touch_active:
		hide_tooltip_now()

func hide_tooltip_now() -> void:
	if is_instance_valid(tooltip):
		tooltip.queue_free()
		tooltip = null
