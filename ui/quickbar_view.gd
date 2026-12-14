class_name QuickbarView
extends HFlowContainer
## The quickbar's row of cells (QuickbarSystem holds what is in them).
##
## A cell shows its item's picture, how many are carried, whether it is in use
## and the number key that uses it; a cell whose item is not carried just now
## is greyed and does nothing. A click on a cell is passed on (`activated`,
## `empty_clicked`): the screen that owns the row decides what it does. Cells
## are dragged to reorder, and a cell dragged off the bar (or right-clicked)
## is emptied, so a mouse and a finger do the same. Items are dragged in from
## the inventory's bag: `drag_data` makes what a bag tile hands over. The row
## wraps when it has less room than its cells need.

signal activated(slot: int)  ## a cell whose item is carried was clicked
signal empty_clicked(slot: int)  ## an empty cell was clicked
signal changed  ## the cells were rearranged: every row on screen should refresh

const CELL := 56
const ICON := 34
## What is being dragged: an item, from the bag (`from` -1) or from a cell.
const DRAG_KIND := "mage_quickbar_item"
## How many cells have a key: Shift+1 to Shift+9, then Shift+0.
const KEYED := 10

var game: Game
var icon_for: Callable  ## (item id, size) -> Control: the item's picture
var dim_when_busy := true  ## fades the row while the game does not take actions
var _dragged := -1  ## the cell being dragged from this row, -1 for none


func _init() -> void:
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	size_flags_horizontal = SIZE_EXPAND_FILL


## What a bag tile (`from` -1) or a cell hands over when dragged.
static func drag_data(id: String, from: int = -1) -> Dictionary:
	return {"kind": DRAG_KIND, "id": id, "from": from}


## The key's name on a cell ("1" to "9", then "0"); "" for a cell without one.
static func key_name(slot: int) -> String:
	return str((slot + 1) % 10) if slot >= 0 and slot < KEYED else ""


## The cell a top-row number key stands for, -1 for any other key. Takes the
## physical key, so it is the same one on every keyboard layout.
static func slot_of_key(physical_keycode: int) -> int:
	var slot := -1
	if physical_keycode >= KEY_1 and physical_keycode <= KEY_9:
		slot = physical_keycode - KEY_1
	elif physical_keycode == KEY_0:
		slot = 9
	return slot if slot < QuickbarSystem.SLOTS else -1


## The picture that follows the pointer while an item is dragged: `icon` is
## the item's picture, ICON pixels wide.
static func drag_preview(icon: Control) -> Control:
	var holder := Control.new()
	icon.size = Vector2(ICON, ICON)
	icon.position = -icon.size / 2.0  # the pointer holds its middle
	icon.modulate.a = 0.85
	holder.add_child(icon)
	return holder


## Draws the cells again from the game's state. Changes nothing in the game.
func refresh(for_game: Game, busy: bool = false) -> void:
	game = for_game
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if game == null:
		return
	for slot in QuickbarSystem.SLOTS:
		add_child(_cell(slot))
	modulate.a = 0.45 if busy and dim_when_busy else 1.0


func _cell(slot: int) -> Button:
	var id := QuickbarSystem.item_at(game, slot)
	var key := key_name(slot)
	var carried := QuickbarSystem.carried(game, id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(CELL, CELL)
	b.focus_mode = Control.FOCUS_NONE  # Space and Enter stay with the page
	var in_use := id != "" and (id in game.state.equipped or game.state.wielded == id)
	if id == "":
		b.add_theme_stylebox_override("normal", FsTheme.box(Color(FsTheme.SURFACE_2, 0.4), FsTheme.RADIUS, FsTheme.BORDER, 4))
		b.add_theme_stylebox_override("hover", FsTheme.box(Color(FsTheme.SURFACE_2, 0.4), FsTheme.RADIUS, FsTheme.BORDER, 4))
		b.add_theme_stylebox_override("pressed", FsTheme.box(Color(FsTheme.SURFACE_2, 0.4), FsTheme.RADIUS, FsTheme.BORDER, 4))
		b.tooltip_text = "Empty%s\nDrag an item here from the inventory." % ["  ·  Shift+" + key if key != "" else ""]
	else:
		var edge := FsTheme.ACCENT if in_use else FsTheme.BORDER
		b.add_theme_stylebox_override("normal", FsTheme.box(FsTheme.SURFACE_2, FsTheme.RADIUS, edge, 4))
		b.add_theme_stylebox_override("hover", FsTheme.box(FsTheme.SURFACE_3, FsTheme.RADIUS, FsTheme.ACCENT, 4))
		b.add_theme_stylebox_override("pressed", FsTheme.box(FsTheme.SURFACE_3, FsTheme.RADIUS, FsTheme.ACCENT, 4))
		b.tooltip_text = "%s%s%s\nDrag it off the bar to empty this cell." % [ItemSystem.item_name(game, id).capitalize(),
			"  ·  Shift+" + key if key != "" else "", "" if carried else "\nYou have none just now."]
		var count := ItemSystem.count(game, id)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if count > 1:
			center.offset_bottom = -12  # the picture moves up and left, out of the count's way
			center.offset_right = -10
		center.add_child(icon_for.call(id, ICON))
		if not carried:
			center.modulate.a = 0.3
		b.add_child(center)
		if count > 1:
			var n := FsTheme.label("×%d" % count, 11, FsTheme.TEXT)
			n.autowrap_mode = TextServer.AUTOWRAP_OFF
			n.add_theme_font_override("font", FsTheme.strong_font())
			n.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 3)
			n.grow_horizontal = GROW_DIRECTION_BEGIN
			n.grow_vertical = GROW_DIRECTION_BEGIN
			b.add_child(n)
	if key != "":
		var k := FsTheme.heading(key, 11, FsTheme.ACCENT if in_use else FsTheme.TEXT_FAINT)
		k.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 4)
		b.add_child(k)
	for c in b.get_children():
		_ignore_mouse(c)  # the button alone takes clicks and drags
	b.pressed.connect(func():
		var now := QuickbarSystem.item_at(game, slot)
		if now == "":
			empty_clicked.emit(slot)
		elif QuickbarSystem.carried(game, now):
			activated.emit(slot))
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			QuickbarSystem.clear(game, slot)
			changed.emit())
	b.set_drag_forwarding(_drag.bind(b, slot), _can_drop.bind(slot), _drop.bind(slot))
	return b


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)


func _drag(_at: Vector2, cell: Control, slot: int) -> Variant:
	var id := QuickbarSystem.item_at(game, slot)
	if id == "":
		return null
	cell.set_drag_preview(drag_preview(icon_for.call(id, ICON)))
	_dragged = slot
	return drag_data(id, slot)


## A cell let go anywhere that does not take it is emptied.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragged >= 0:
		var slot := _dragged
		_dragged = -1
		if game != null and not get_viewport().gui_is_drag_successful():
			QuickbarSystem.clear(game, slot)
			changed.emit.call_deferred()


## A cell takes a cell being moved (the two trade places), or an item from the
## bag when it is empty.
func _can_drop(_at: Vector2, data: Variant, slot: int) -> bool:
	if not (data is Dictionary and data.get("kind", "") == DRAG_KIND):
		return false
	var from := int(data.get("from", -1))
	if from >= 0:
		return true  # also its own cell: put back where it was, it stays
	return QuickbarSystem.item_at(game, slot) == "" and QuickbarSystem.carried(game, str(data.get("id", "")))


func _drop(_at: Vector2, data: Variant, slot: int) -> void:
	var from := int(data.get("from", -1))
	if from >= 0:
		QuickbarSystem.move(game, from, slot)  # nothing when it is its own cell
	else:
		QuickbarSystem.assign(game, slot, str(data.get("id", "")))
	changed.emit()
