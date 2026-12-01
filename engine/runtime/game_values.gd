class_name GameValues
extends RefCounted
## The values the game keeps by itself: content reads them (and sets a few),
## and never declares them. One list for the content check and for a tool
## that offers values to choose from (an editor's value picker).
##
## They come in groups by what they are about. `ANYWHERE` are read in any
## story; the others only mean something at their moment: in a fight, while
## the player is held, while a pregnancy or a child is spoken of, in a hook
## or a rules text that is about one thing.

## Read anywhere: the game, the date, the places, what was picked or checked
## last, the party and the children on record.
const ANYWHERE := ["game.turn", "game.debug", "game.scenario", "game.extended", "extend.turns", "rescue.turn", "places.known", "places.total",
	"picked.creature", "picked.feat", "gift.item", "gift.to", "hunt.name", "smell.thing", "smell.kind", "notes.count",
	"date.year", "date.month", "date.day", "note.year", "note.month", "note.day", "note.number", "infection.creature",
	"storage.item", "storage.item_name", "storage.count", "storage.kinds", "check.roll", "check.total", "use.item", "use.used_up",
	"examined.damage", "part.word", "part.change",
	"shop.item", "shop.item_name", "shop.price", "shop.given", "shop.given_name", "shop.bonus", "shop.keeper",
	"party.size", "party.limit", "party.tamed", "offspring.with_you", "offspring.bunker", "offspring.roaming", "offspring.total"]
## What an enemy's values are besides its state and its numbers (Game.ENEMY_STATE, CombatSystem.ENEMY_NUMBERS).
const ENEMY_MORE := ["scale", "libido", "form", "id", "infectious", "research_bypass"]
## Fights in a row: the one now (from 1), how many were won, how many there are.
const FIGHTS := ["number", "won", "total"]
## A value's own change text ("when raised:"): whose value, by how much, what it is now.
const CHANGE := ["owner", "amount", "value"]
## The last sex record, for `after sex` hooks.
const SEX := ["taker", "giver", "act", "with"]
## The repetition of `play X N times` that is running.
const PLAY := ["index", "count"]


## Whether a value is one the game keeps by itself and reads anywhere.
static func anywhere(path: String) -> bool:
	return path in ANYWHERE


## Every value the game keeps by itself under a fixed name, by group:
## {"anywhere", "place", "fight", "captivity", "pregnancy", "child", "worn",
## "repeat", "change", "sex"} -> [paths]. Values named after content (a
## feat, a level, a character's records) are not listed: they depend on the
## packs loaded.
static func by_group() -> Dictionary:
	var out := {"anywhere": ANYWHERE.duplicate(), "place": [], "fight": [], "captivity": [], "pregnancy": [], "child": [], "worn": [],
		"repeat": [], "change": [], "sex": []}
	for path: String in WorldSystem.PATHS:
		out.place.append(path)
	for key: String in Game.ENEMY_STATE.keys() + CombatSystem.ENEMY_NUMBERS + ENEMY_MORE:
		out.fight.append("enemy." + key)
	for key: String in FIGHTS:
		out.fight.append("fights." + key)
	for key: String in CaptivitySystem.VALUES:
		out.captivity.append("captivity." + key)
	for key: String in PregnancySystem.STORED + PregnancySystem.COMPUTED:
		out.pregnancy.append("pregnancy." + key)
	for key: String in PregnancySystem.CHILD_VALUES + ["age_turns", "age_days", "turn"]:
		out.child.append("child." + key)
	for slot: String in ItemSystem.SLOTS:
		out.worn.append("worn." + slot)
	for key: String in PLAY:
		out.repeat.append("play." + key)
	for key: String in CHANGE:
		out.change.append("change." + key)
	for key: String in SEX:
		out.sex.append("sex." + key)
	return out
