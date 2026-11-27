class_name FightConditionSystem
extends RefCounted
## Conditions that last fight rounds, on the player or on the creature fought:
## burning, a stun, a rage, a weakened bite.
##
##   == condition burning
##   name: Burning
##   each round:
##       [The enemy] burns.
##       ~ enemy.hp - 5
##
##   == condition stunned
##   name: Stunned
##   skips turn: yes
##   each round:
##       [The enemy] reels, unable to act.
##
##   ~ enemy condition burning for 3 rounds      (in a fight action, say)
##   ~ condition rage for 2 rounds               (on the player)
##   [if enemy has condition burning]
##
## A condition counts its holder's turns: at the start of each of them its
## `each round:` script plays (a fight script, as the creature's), and with
## `skips turn: yes` the holder loses that turn (the creature does not attack;
## the player passes). It ends after its holder's last turn (`ends:` plays), and
## in any case when the fight ends (quietly). `while active:` changes apply
## while it lasts and are undone at its end, as for any condition; they name
## what they change (`~ enemy.damage - 2`, `~ fight.hit_bonus + 3`).
##
## The player's ones live in `state.conditions` (marked `rounds`, so the game's
## turns leave them alone); the creature's in the fight's own `conditions`.

const SKIPS := "skips turn"


## The conditions a side holds in this fight: {id: entry}; {} outside a fight.
static func _held(game, enemy: bool) -> Dictionary:
	var c: Dictionary = game.state.combat
	if enemy:
		if c.is_empty():
			return {}
		if not c.has("conditions"):
			c["conditions"] = {}
		return c.conditions
	var out := {}
	for id: String in game.state.conditions:
		if game.state.conditions[id].get("rounds", false):
			out[id] = game.state.conditions[id]
	return out


## Whether the creature fought has the condition now.
static func enemy_has(game, id: String) -> bool:
	var c: Dictionary = game.state.combat
	return not c.is_empty() and (c.get("conditions", {}) as Dictionary).has(id)


## Starts a condition for `rounds` of its holder's turns (or adds them to one
## already running). Only during a fight.
static func start(game, id: String, rounds: int, enemy: bool, quiet: bool) -> void:
	if not game.in_fight():
		game.warn("'%scondition %s for %d rounds' only works during a fight." % ["enemy " if enemy else "", id, rounds])
		return
	var name: String = game.content.typed_value("condition", id, "name", id)
	var unit := "round" if rounds == 1 else "rounds"
	var who := TextTemplate.plain(game.render(TextTemplate.compile("[The enemy]"))) + ": " if enemy else ""
	if not enemy and game.state.conditions.has(id) and not game.state.conditions[id].get("rounds", false):
		game.warn("Condition %s is already running in turns; it cannot also run in fight rounds." % id)
		return
	var held := _held(game, enemy)
	if held.has(id):
		held[id].remaining = int(held[id].remaining) + rounds
		game.notice("%s%s lasts longer (%d %s left)" % [who, name, held[id].remaining, "round" if int(held[id].remaining) == 1 else "rounds"], quiet)
		return
	var entry := {"remaining": rounds, "undo": game.apply_condition_effects(id), "rounds": true, "counting": false}
	if enemy:
		game.state.combat.conditions[id] = entry
	else:
		game.state.conditions[id] = entry
	game.notice("%s%s (%d %s)" % [who, name, rounds, unit], quiet)


## Ends a condition now: its `while active` changes are undone and, unless
## quiet, its `ends:` plays.
static func end(game, id: String, enemy: bool, quiet: bool) -> void:
	var held := _held(game, enemy)
	if not held.has(id):
		return
	var entry: Dictionary = held[id]
	if enemy:
		game.state.combat.conditions.erase(id)
	else:
		game.state.conditions.erase(id)
	game.undo_condition_effects(entry.get("undo", []))
	if not quiet:
		CombatSystem._play(game, game.content.program("%s#ends" % id, "condition"))


## At the start of a side's turn: each held condition starts counting and its
## `each round:` plays. Returns whether the side loses this turn (`skips turn: yes`).
static func turn_starts(game, enemy: bool) -> bool:
	var c: Dictionary = game.state.combat
	var skip := false
	var ids: Array = _held(game, enemy).keys()
	ids.sort()
	for id: String in ids:
		var held := _held(game, enemy)
		if not held.has(id):
			continue  # ended by an earlier one's script
		held[id].counting = true
		if game.content.typed_value("condition", id, SKIPS, "no") == "yes":
			skip = true
		CombatSystem._play(game, game.content.program("%s#each round" % id, "condition"))
		if str(c.get("result", "")) != "" or CombatSystem._check_end(game):
			return true
	return skip


## At the end of a side's turn: each condition that counted this turn has one
## round fewer, and ends after its last.
static func turn_ends(game, enemy: bool) -> void:
	var c: Dictionary = game.state.combat
	var ids: Array = _held(game, enemy).keys()
	ids.sort()
	for id: String in ids:
		var held := _held(game, enemy)
		if not held.has(id) or not held[id].get("counting", false):
			continue
		held[id].remaining = int(held[id].remaining) - 1
		if int(held[id].remaining) <= 0:
			end(game, id, enemy, false)
			if str(c.get("result", "")) != "" or CombatSystem._check_end(game):
				return


## When the fight is over (or its creature becomes another): every condition
## of the creature, or of both sides, ends quietly.
static func clear(game, player_too: bool) -> void:
	for id: String in _held(game, true).keys():
		end(game, id, true, true)
	if player_too:
		for id: String in _held(game, false).keys():
			end(game, id, false, true)


## For the fight screen: [{name, rounds}] of a side's conditions.
static func shown(game, enemy: bool) -> Array:
	var out: Array = []
	var held := _held(game, enemy)
	var ids: Array = held.keys()
	ids.sort()
	for id: String in ids:
		out.append({"id": id, "name": game.content.typed_value("condition", id, "name", id), "rounds": int(held[id].remaining)})
	return out
