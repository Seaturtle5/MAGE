class_name QuickbarSystem
extends RefCounted
## The quickbar: cells that point at carried items, for using them quickly.
##
## A cell holds an item's ID and nothing else, so its name, picture, count and
## what using it does always come from the inventory. A cell whose item is no
## longer carried empties itself (`prune`). The cells are saved with the game
## (`GameState.quickbar`) and numbered from 0; the first ten answer to
## Shift+1 to Shift+9 and Shift+0.

## How many cells the bar has. Any number works; only the first ten have a key.
const SLOTS := 10
const KEYED := 10


## An item the player carries and the content knows.
static func carried(game, id: String) -> bool:
	return id != "" and game.content.has(id, "item") and ItemSystem.count(game, id) > 0


## Brings the saved cells to the bar's size (an older save has none).
static func _fit(game) -> Array:
	var bar: Array = game.state.quickbar
	while bar.size() < SLOTS:
		bar.append("")
	bar.resize(SLOTS)
	return bar


## The item in a cell, "" when it is empty.
static func item_at(game, slot: int) -> String:
	if slot < 0 or slot >= SLOTS:
		return ""
	return str(_fit(game)[slot])


## Empties the cells whose item is gone. Returns whether any changed.
static func prune(game) -> bool:
	var bar := _fit(game)
	var changed := false
	for i in SLOTS:
		var id := str(bar[i])
		if id != "" and not carried(game, id):
			bar[i] = ""
			changed = true
	return changed


## Puts a carried item into a cell. An item sits in one cell only, so one
## that is on the bar already moves.
static func assign(game, slot: int, id: String) -> bool:
	if slot < 0 or slot >= SLOTS or not carried(game, id):
		return false
	var bar := _fit(game)
	for i in SLOTS:
		if str(bar[i]) == id:
			bar[i] = ""
	bar[slot] = id
	return true


static func clear(game, slot: int) -> void:
	if slot >= 0 and slot < SLOTS:
		_fit(game)[slot] = ""


## Reorders: two cells trade places, so an empty cell takes the item over.
static func move(game, from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or from >= SLOTS or to >= SLOTS:
		return false
	var bar := _fit(game)
	var held: Variant = bar[from]
	bar[from] = bar[to]
	bar[to] = held
	return true


## What a cell does with its item: the first button the inventory offers for it
## (Use; else Wear or Take off; else Wield or Put away). "" when there is none.
static func action_for(game, id: String) -> String:
	if not carried(game, id):
		return ""
	var d: FscParser.Definition = game.content.get_def("item", id)
	var usable: bool = d != null and (d.fields.has("use") or d.fields.has("use action"))
	if usable and not ItemSystem.worn_by_use(game, id):
		return "use"
	if ItemSystem.is_wearable(game, id):
		return "remove" if id in game.state.equipped else "wear"
	if ItemSystem.is_weapon(game, id):
		return "unwield" if game.state.wielded == id else "wield"
	return ""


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
	return slot if slot < SLOTS else -1
