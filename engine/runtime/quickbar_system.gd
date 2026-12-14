class_name QuickbarSystem
extends RefCounted
## The quickbar: cells that point at items, for using them quickly.
##
## A cell holds an item's ID and nothing else, so its name, picture, count and
## what using it does always come from the inventory. A cell keeps its item
## when the last one is used up or put away: it waits, doing nothing, until
## the player carries the item again. The cells are saved with the game
## (`GameState.quickbar`) and numbered from 0.

## How many cells the bar has.
const SLOTS := 10


## Whether the game has a use for the bar at all: a game without items has none.
static func available(game) -> bool:
	return not game.content.all_of("item").is_empty()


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


## The item in a cell, "" when it is empty. An item the content no longer has
## (its pack was taken out) counts as none.
static func item_at(game, slot: int) -> String:
	if slot < 0 or slot >= SLOTS:
		return ""
	var id := str(_fit(game)[slot])
	return id if game.content.has(id, "item") else ""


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
## (Use; else Wear or Take off; else Wield or Put away). "" when there is
## nothing to do: the item is not carried, has no such button, or is cursed
## gear that cannot come off and has no `cursed text:` to say so (the button
## the inventory greys out).
static func action_for(game, id: String) -> String:
	if not carried(game, id):
		return ""
	if ItemSystem.usable(game, id) and not ItemSystem.worn_by_use(game, id):
		return "use"
	if ItemSystem.is_wearable(game, id):
		if id not in game.state.equipped:
			return "wear"
		var stuck: bool = WorldSystem.cursed(game, id) and not WorldSystem.has_cursed_text(game, id) \
			and not ItemSystem.worn_by_use(game, id)
		return "" if stuck else "remove"
	if ItemSystem.is_weapon(game, id):
		return "unwield" if game.state.wielded == id else "wield"
	return ""
