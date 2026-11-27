class_name Effect
extends RefCounted
## Compiles effects (`~ ...` lines) into Dictionaries the runtime applies.
##
## Every effect has "op" and "quiet" (true when the line ends in `quietly`).
## Amounts are compiled with amount(): a number, a range (`25 to 40`), a
## percentage (`10%`) or arithmetic (`player.thirst / 3`), with an optional
## limit (`up to 0`, `down to 5`).

const SURVIVAL := ["drink", "eat", "heal", "hurt"]
const PLAYER_STATS := ["xp", "score", "hp", "hunger", "thirst",
	"strength", "dexterity", "stamina", "charisma", "intelligence", "perception"]

static var _cache: Dictionary = {}
## Guards the cache: content may be compiled from several threads at once
## (a loader or a check on one thread while another draws).
static var _cache_lock := Mutex.new()


## Forgets the compiled actions kept for reuse (see ContentDB.forget_compiled()).
static func forget() -> void:
	_cache_lock.lock()
	_cache.clear()
	_cache_lock.unlock()
static var _rules: Array = [
	["cancel_use", RegEx.create_from_string("^cancel use$")],
	# In a creature's encounter: the meeting ends without a fight (the original's combat abort).
	["no_fight", RegEx.create_from_string("^no fight$")],
	# In the combat rules' `before aftermath`: the beaten creature's `defeated` scene is left out.
	["no_aftermath", RegEx.create_from_string("^no aftermath$")],
	# In a hook `on: hunting`: "~ hunt may meet black_wasp", "~ hunt may meet mental_mouse (100 - player.humanity) / 25 times"
	# puts a creature into the draw of the hunt going on (HuntSystem).
	["hunt_extra", RegEx.create_from_string("^hunt may meet (\\w+)(?: (.+?) times?)?$")],
	# In a hook `on: random meeting`: "~ meeting may meet mental_mouse 2 times" puts a creature
	# into the draw of the random meeting going on, wherever it lives (CombatSystem.draw).
	["meeting_extra", RegEx.create_from_string("^meeting may meet (\\w+)(?: (.+?) times?)?$")],
	["resolve", RegEx.create_from_string("^resolve(?: (\\w+))?$")],
	# "~ unresolve other_event": it can be found again (the original's "now X is unresolved").
	["unresolve", RegEx.create_from_string("^unresolve (\\w+)$")],
	["end_pregnancy", RegEx.create_from_string("^end pregnancy$")],
	# Vore (VoreSystem): "~ vore enemy", "~ unbirth enemy", and what the vore scripts do.
	["vore", RegEx.create_from_string("^(vore|unbirth) enemy$")],
	# A story's unbirth pregnancy of a named creature or form (the original's "now ubpreg is X;
	# now pregtype is 1" with the child's parts set to it).
	["unbirth_of", RegEx.create_from_string("^unbirth pregnancy (?:of|with) (\\w+)$")],
	["vore_step", RegEx.create_from_string("^(absorb enemy stat|infect enemy|unbirth pregnancy)$")],
	# Pregnancy (PregnancySystem): "~ impregnation chance", "~ impregnate female by wolf with eggs".
	# "by larissa.strain": the creature or form a value holds.
	["impregnate", RegEx.create_from_string("^(impregnation chance|impregnate)(?: (female|male|self))?(?: by (random creature|[a-z0-9_]+(?:\\.[a-z0-9_]+)*))?( with eggs?)?$")],
	["pregnancy_step", RegEx.create_from_string("^(accept pregnancy|give birth|record child)$")],
	["each_child", RegEx.create_from_string("^for each child(?: at (\\w+))? play (\\w[\\w.]*)$")],
	# A story child: "~ new child" clears the last child's values; "~ child.gender = random" and
	# "~ child.personality = random" draw them as a birth does (the pregnancy rules' lists).
	["new_child", RegEx.create_from_string("^new child$")],
	["child_random", RegEx.create_from_string("^child\\.(gender|personality) = random$")],
	# Lists (a value declared `list`): "~ add 1 to x.list", "~ add 1, 2 to x.list if absent",
	# "~ remove 3 from x.list", "~ remove entry 1 from x.list", "~ clear x.list",
	# "~ sort x.list", "~ sort x.list in random order" (or "in reverse order").
	["list_add", RegEx.create_from_string("^add (.+) to ([a-z0-9_]+\\.[a-z0-9_.]+)(,? if absent)?$")],
	["list_remove_entry", RegEx.create_from_string("^remove entry (.+) from ([a-z0-9_]+\\.[a-z0-9_.]+)$")],
	["list_remove", RegEx.create_from_string("^remove (.+) from ([a-z0-9_]+\\.[a-z0-9_.]+)$")],
	["list_clear", RegEx.create_from_string("^clear ([a-z0-9_]+\\.[a-z0-9_.]+)$")],
	# One entry replaced: "~ entry 2 of x.list = 5" (the original's "now entry 2 of L is 5").
	["list_set", RegEx.create_from_string("^entry (.+?) of ([a-z0-9_]+\\.[a-z0-9_.]+) = (.+)$")],
	["list_sort", RegEx.create_from_string("^sort ([a-z0-9_]+\\.[a-z0-9_.]+)(?: in (random|reverse) order)?$")],
	# Doors locked or unlocked in play (saved): "~ unlock cell_door", "~ lock cell_door".
	["lock", RegEx.create_from_string("^(lock|unlock) (\\w+)$")],
	["end_heat", RegEx.create_from_string("^end heat$")],
	["reset_heat", RegEx.create_from_string("^reset heat$")],
	["continue_moving", RegEx.create_from_string("^continue moving$")],
	["end_captivity", RegEx.create_from_string("^(end|escape) captivity$")],
	["drive_heat", RegEx.create_from_string("^drive heat( now)?$")],
	["set_level", RegEx.create_from_string("^level (\\w+) = (\\w+)$")],
	["reset_human", RegEx.create_from_string("^reset to human$")],
	["outcome_of", RegEx.create_from_string("^outcome (\\w+) of (\\w+)$")],
	["outcome", RegEx.create_from_string("^outcome (\\w+)$")],
	["activate", RegEx.create_from_string("^(activate|deactivate) (\\w+)$")],
	["quest", RegEx.create_from_string("^quest (\\w+) = (\\w+)$")],
	["feat", RegEx.create_from_string("^feat ([+-]) (\\w+)$")],
	["trait", RegEx.create_from_string("^(\\w+) trait ([+-]) (\\w+)$")],
	["companion", RegEx.create_from_string("^companion ([+-]) (\\w+)$")],
	# Companions (CompanionSystem): "~ tame korvin", "~ summon korvin", "~ dismiss korvin",
	# "~ cancel summon" in a summon text, "~ level up korvin", "~ send children from with_you to bunker".
	["tame", RegEx.create_from_string("^(tame|untame) (\\w+)$")],
	# Every character that can follow the player can be summoned from now on.
	["tame_all", RegEx.create_from_string("^tame all companions$")],
	# A script played once for each companion in the party, about it (companion.*).
	["each_companion", RegEx.create_from_string("^for each companion play (\\w[\\w.]*)$")],
	["summon", RegEx.create_from_string("^(summon|dismiss) (\\w+)$")],
	["cancel_companion", RegEx.create_from_string("^cancel (summon|dismiss)$")],
	["check_level", RegEx.create_from_string("^check level$")],
	["choose_feat", RegEx.create_from_string("^choose feat (\\w+)$")],
	# Typed text into a value: "~ ask child.name: Please name your child".
	# A typed number: "~ ask x.n as number from 0 to 13: How long?" (asked again until it fits).
	# A carried item chosen by tag: "~ ask x.drink as item tagged milky: Which milk?" (nothing chosen: empty).
	["ask_item", RegEx.create_from_string("^ask ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+) as (?:an? )?item tagged (\\w+):\\s*(.+)$")],
	["ask_number", RegEx.create_from_string("^ask ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+) as (?:a )?number(?: from (.+?) to (.+?))?:\\s*(.+)$")],
	["ask", RegEx.create_from_string("^ask ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+)(?: up to (\\d+) letters)?:\\s*(.+)$")],
	["companion_level", RegEx.create_from_string("^level up (\\w+)$")],
	["send_children", RegEx.create_from_string("^send children from (\\w+) to (\\w+)$")],
	# "~ moment masturbating": the hooks `on: masturbating` play here (a moment of the game's own).
	["moment", RegEx.create_from_string("^moment ([a-z0-9_]+(?: [a-z0-9_]+)*)$")],
	# "~ condition rested for 8 hours", "~ condition rage for 3 rounds" (fight rounds: ends with
	# the fight at the latest), "~ enemy condition burning for 3 rounds" (on the creature fought).
	["condition", RegEx.create_from_string("^(enemy )?condition (\\w+) for (\\d+) (hours?|turns?|rounds?)$")],
	# "~ end condition well_rested": the condition ends now (its `while active` undone, its `ends:` said unless quietly).
	["end_condition", RegEx.create_from_string("^end (enemy )?condition (\\w+)$")],
	["spend", RegEx.create_from_string("^spend (\\d+) turns?$")],
	["schedule", RegEx.create_from_string("^schedule ([a-z0-9_.]+) after (\\d+) actions?$")],
	# The loot of a random creature (the original's random row of the Table of Random Critters):
	# "~ give loot of random creature", or "~ x.prize = loot of random creature" ("" when it has none);
	# "loot of picked creature": of the creature `~ pick random creature` chose.
	["random_loot", RegEx.create_from_string("^(?:give loot|([a-z0-9_]+\\.[a-z0-9_.]+) = loot) of (random|picked) creature$")],
	["give_one", RegEx.create_from_string("^give one of ([a-z0-9_, ]+)$")],
	["give", RegEx.create_from_string("^give ([a-z0-9_]+(?:\\.[a-z0-9_.]+)?)(?: (.+))?$")],
	# "~ remove whatever is worn on neck": takes off what is worn in that slot (not cursed gear).
	["remove_slot", RegEx.create_from_string("^remove whatever is worn on (head|hair|eyes|face|neck|back|body|chest|breast|stomach|arms|hands|legs|waist|crotch|feet)$")],
	["gear", RegEx.create_from_string("^(wear|remove|wield) (\\w+)$")],
	["unwield", RegEx.create_from_string("^unwield$")],
	["resize", RegEx.create_from_string("^resize to ([1-5])$")],
	["meter", RegEx.create_from_string("^meter (\\w+) ([+-]) (.+)$")],
	# Fights (CombatSystem): the creature's blows and the end of a fight, from its scripts.
	["enemy_attack", RegEx.create_from_string("^enemy attack(?: (\\d+)%)?$")],
	["enemy_strike", RegEx.create_from_string("^enemy strike(?: (\\d+)%| for (.+?))?(?: (ignoring armor|through half armor|without shield))?$")],
	["fight_result", RegEx.create_from_string("^(lose|win) fight(?: by (lust|injury|submitting|seduction|fighting))?$")],
	# The player's own moves from a fight's scene (a pepper spray: spray, then attack twice or flee).
	["player_move", RegEx.create_from_string("^(attack enemy|try to flee)$")],
	# Collections (CollectionSystem): "~ collect wolf in samples", "~ collect 2 of x.pick in samples",
	# "~ discard wolf from samples", "~ discard all of wolf from samples", "~ discard everything from samples".
	["collect", RegEx.create_from_string("^collect (?:(.+?) of )?(\"[^\"]*\"|[a-z0-9_.]+) in (\\w+)$")],
	["discard_everything", RegEx.create_from_string("^discard everything from (\\w+)$")],
	["discard", RegEx.create_from_string("^discard (?:(.+?) of )?(\"[^\"]*\"|[a-z0-9_.]+) from (\\w+)$")],
	# Items lying in a place, and an item's infection, changed during play.
	["put", RegEx.create_from_string("^put (\\w+)(?: (\\d+))? in (\\w+)$")],
	["remove_from", RegEx.create_from_string("^remove (\\w+)(?: (\\d+))? from (\\w+)$")],
	["item_strain", RegEx.create_from_string("^item (\\w+) infects as (\\w+)$")],
	["creature_number", RegEx.create_from_string("^creature (\\w+) (damage|level|hp|libido|hit bonus|dodge bonus|scale|strength|dexterity|stamina|perception|intelligence|charisma) ([+=-]) (.+)$")],
	["take_all", RegEx.create_from_string("^take all (\\w+)$")],
	["take", RegEx.create_from_string("^take ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)*)(?: (.+))?$")],
	["move", RegEx.create_from_string("^move (\\w+) to (\\w+)$")],
	# A creature's zones or infection change in play: "creature centaur found in plains",
	# "creature centaur found in nowhere", "creature centaur infectious yes", "creature rabbit gender female".
	["grow", RegEx.create_from_string("^grow (cock|balls|breasts) by (.+)$")],
	# The infection's sex or breast change run again ("follow the sex change rule"), toward
	# the strain met or infected with last, or a named creature or form.
	# "keeping cock": a cock that appears keeps the strain the player's cock had (the original's skipcockchange).
	["sex_change", RegEx.create_from_string("^(sex|breast) change(?: toward (\\w+))?( keeping cock)?$")],
	# A form's genital and breast targets changed in play ("now Cock Length entry is 10").
	["form_number", RegEx.create_from_string("^form (\\w+) (cock count|cock length|ball size|cunt count|cunt depth|cunt tightness|breast size|male breast size|nipple count) = (.+)$")],
	# The map changed in play: "~ change north exit of park_trail to picnic_area" (or "to nothing").
	["change_exit", RegEx.create_from_string("^change (\\w+) exit of (\\w+) to (\\w+)$")],
	["form_sex", RegEx.create_from_string("^form (\\w+) sex (male|female|herm|neuter|unchanged)$")],
	["creature_change", RegEx.create_from_string("^creature (\\w+) (found in|infectious|gender|variant|loot|special|image|title|strike with|name known|unique) ([a-z0-9_,% ]+)$")],
	# A character's portrait changed in play: "~ character jay image jay_rubber" (the original's
	# "now the icon of Jay is Figure of X"); "default" goes back to its own `image:`.
	["character_image", RegEx.create_from_string("^character (\\w+) image (\\w+)$")],
	["character_pronouns", RegEx.create_from_string("^character (\\w+) pronouns (he|she|they|it|by body|default)$")],
	["lives_at", RegEx.create_from_string("^(\\w+) lives at (\\w+)$")],
	["discover", RegEx.create_from_string("^discover (\\w+)$")],
	["forget", RegEx.create_from_string("^forget (\\w+)$")],
	["use_item", RegEx.create_from_string("^use (\\w+)$")],
	["go", RegEx.create_from_string("^go to (\\w+)$")],
	["infect_part", RegEx.create_from_string("^infect with player (head|torso|body|skin|tail|cock|cunt|face)$")],
	["infect_picked", RegEx.create_from_string("^infect picked creature( keeping sex)?$")],
	["pick", RegEx.create_from_string("^pick random (infectious )?creature(?: tagged (\\w+))?(?: (nearby or outside|nearby|anywhere|in \\w+))?(?: favoring ([a-z0-9_, ]+))?( as a meeting)?$")],
	# "~ infect collection.entry": the creature or form a value holds.
	["infect", RegEx.create_from_string("^infect ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)*)(?: (.+?) times?)?( keeping sex)?( even if not infectious)?$")],
	["transform", RegEx.create_from_string("^transform into (\\w+)$")],
	["transform_part", RegEx.create_from_string("^transform (head|face|torso|body|back|arms|legs|ass|tail|cock|cunt|skin) into ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)*)$")],
	["sex", RegEx.create_from_string("^sex (\\w+) receives (\\w+) from (\\w+)$")],
	["infects_as", RegEx.create_from_string("^this fight infects as (\\w+)$")],
	# The strain one of the player's parts has (the original's setmonster "[FaceName of Player]").
	["infects_as_part", RegEx.create_from_string("^this fight infects as player (head|face|torso|body|skin|tail|cock|cunt)$")],
	["no_infection", RegEx.create_from_string("^this fight does not infect$")],
	["ending", RegEx.create_from_string("^ending (\\w+)$")],
	# Endings (EndingSystem): mark one, what happened to the player, details for later endings.
	["trigger_ending", RegEx.create_from_string("^trigger ending (\\w+)$")],
	["end_state", RegEx.create_from_string("^player (dies|is imprisoned|leaves)$")],
	["ending_reason", RegEx.create_from_string("^ending reason (.+)$")],
	["ending_flag", RegEx.create_from_string("^ending flag (\\w+)$")],
	["exclude_endings", RegEx.create_from_string("^exclude (\\w+) endings$")],
	["pregnancy_faster", RegEx.create_from_string("^pregnancy faster by (\\d+)$")],
	["extend_heat", RegEx.create_from_string("^extend heat by (\\d+) turns?$")],
	["survival", RegEx.create_from_string("^(drink|eat|heal|hurt) (.+)$")],
	# "~ hunger + 5", "~ humanity - 3": a player value by its short name (any the engine or a pack declares).
	["stat", RegEx.create_from_string("^([a-z_]+) ([+-]) (.+)$")],
	["extend_game", RegEx.create_from_string("^extend game by (.+?) turns?$")],
	# A time value moved: "~ leonard.last_sex earlier by 2 turns" (the original's "increase lastfuck of X by 2").
	["shift_time", RegEx.create_from_string("^([a-z0-9_]+\\.[a-z0-9_.]+) (earlier|later) by (.+?) turns?$")],
	["set", RegEx.create_from_string("^([a-z0-9_]+\\.[a-z0-9_.]+) = (.+)$")],
	["change", RegEx.create_from_string("^([a-z0-9_]+\\.[a-z0-9_.]+) ([+-]) (.+)$")],
	# The child carried now (LooksSystem): "~ unborn child looks like snake",
	# "~ unborn child head, torso look like \"Seal Toy\"" (the original's "now HeadName of Child is ...").
	["unborn_looks", RegEx.create_from_string("^unborn child(?: ([a-z, ]+?))? looks? like (.+)$")],
	# Weapons and armor (GearSystem): "~ ask x.pick as weapon or armor: Which one?",
	# "~ item x.pick armor + 5 up to 100" (also damage, hit bonus, effectiveness; an item ID or a value;
	# the original's "increase weapon damage of X by 1": "~ item abyssal_edge damage + 1").
	["ask_gear", RegEx.create_from_string("^ask ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+) as (?:an? )?(weapon or armor|armor or weapon|weapon|armor):\\s*(.+)$")],
	["gear_number", RegEx.create_from_string("^item ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)*) (damage|hit bonus|armor|effectiveness) ([+=-]) (.+)$")],
	# Fights and creatures changed in play (FightControlSystem): "~ end fight" (no winner),
	# "~ no second fight", "~ cancel blow", "~ this fight counts as won by seduction",
	# "~ enemy becomes dragon_two", "~ creature wolf tag + no_vore", "~ form husky tag - bipedal",
	# "~ creature husky attack -> hunter_bite" (or "-> default"), "~ creature reindeer loot chance + 3 to 10".
	["fight:end", RegEx.create_from_string("^end fight$")],
	["fight:no_second", RegEx.create_from_string("^no second fight$")],
	["fight:cancel_blow", RegEx.create_from_string("^cancel blow$")],
	["fight:counts_as", RegEx.create_from_string("^this fight counts as (won by fighting|won by seduction|lost by injury|lost by lust|lost by submitting)$")],
	["fight:becomes", RegEx.create_from_string("^enemy becomes (\\w+)$")],
	["fight:tag", RegEx.create_from_string("^(creature|form) (\\w+) tags? ([+-]) ([a-z0-9_]+(?:\\s*,\\s*[a-z0-9_]+)*)$")],
	["fight:script", RegEx.create_from_string("^creature (\\w+) (attack|miss|before attack|after attack|each round) -> ([a-z0-9_.]+)$")],
	["fight:loot", RegEx.create_from_string("^creature (\\w+) loot chance ([+=-]) (.+)$")],
	# StorySystem: "~ rest" (the Rest action's healing and sleep from a scene, no time passing);
	# "~ pick random event tagged dream" (then `play picked event`); "~ discover every place
	# flagged city_map"; "~ resolve every event tagged city_map"; "~ for each tamed companion
	# play X" and "~ for all companions play X" (every character that can follow the player).
	["rest", RegEx.create_from_string("^rest$")],
	["pick_event", RegEx.create_from_string("^pick random event tagged (\\w+)$")],
	["discover_flagged", RegEx.create_from_string("^discover every place flagged ([a-z][a-z0-9_ ]*?)(?: but not ([a-z][a-z0-9_ ]*))?$")],
	["resolve_tagged", RegEx.create_from_string("^resolve every event tagged (\\w+)$")],
	["each_companion_of", RegEx.create_from_string("^for (each tamed companion|all companions) play (\\w[\\w.]*)$")],
	# "~ for each creature by level play terminal_line" (StorySystem): every creature found somewhere.
	["each_creature", RegEx.create_from_string("^for each creature by level play (\\w[\\w.]*)$")],
	# WorldSystem: "~ event scopaesthesia found in red" (or "nowhere"), "~ event scopaesthesia
	# level = 9" (also + and -); "~ cancel pick up" (in a `before picking up` hook); "~ shift
	# into x.critter" (the original's shift: every part with its change text); "~ transform
	# into x.critter" (a value holding a creature or form); "~ ask x.critter as creature met:
	# Which one?"; "~ character doctor_matt name \"Left Behind Recording\"" (or "default"),
	# "~ character doctor_matt presence -> matt_recorder" (also description; "-> default").
	["world:event_zones", RegEx.create_from_string("^event (\\w+) found in ([a-z0-9_, ]+)$")],
	["world:event_level", RegEx.create_from_string("^event (\\w+) level ([+=-]) (.+)$")],
	["world:cancel_pick_up", RegEx.create_from_string("^cancel pick up$")],
	["world:shift", RegEx.create_from_string("^shift into ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)*)$")],
	["world:transform_held", RegEx.create_from_string("^transform into ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+)$")],
	["world:ask_creature", RegEx.create_from_string("^ask ([a-z_][a-z0-9_]*(?:\\.[a-z0-9_]+)+) as (?:a )?creature met:\\s*(.+)$")],
	["world:character_name", RegEx.create_from_string("^character (\\w+) name (\"[^\"]*\"|default)$")],
	["world:character_text", RegEx.create_from_string("^character (\\w+) (presence|description) -> ([a-z0-9_.]+)$")],
]
## The rules worth trying for an effect, by its first word: the rules whose
## sentence starts with that word ("give one of ..." -> "give") and the rules
## that start with a pattern, still in the order above. "" holds the rules for
## any other first word.
static var _rules_by_word: Dictionary = _index_rules(_rules)
static var _limit_re := RegEx.create_from_string("^(.*?) (up to|down to) (-?\\d+)$")
static var _range_re := RegEx.create_from_string("^(-?\\d+) to (-?\\d+)$")
static var _percent_re := RegEx.create_from_string("^(\\d+)%$")


## Compiles one effect line (without the leading `~`).
static func compile(text: String) -> Dictionary:
	var key := text.strip_edges()
	_cache_lock.lock()
	var known: Variant = _cache.get(key)
	_cache_lock.unlock()
	if known != null:
		return known
	var s := key
	var quiet := false
	if s.ends_with(" quietly"):
		quiet = true
		s = s.substr(0, s.length() - 8).strip_edges()
	var node := _match(s)
	node["quiet"] = quiet
	_cache_lock.lock()
	_cache[key] = node
	_cache_lock.unlock()
	return node


static func _index_rules(rules: Array) -> Dictionary:
	var words: Array = [""]
	for rule: Array in rules:
		var w := _first_word((rule[1] as RegEx).get_pattern())
		if w not in words:
			words.append(w)
	var out := {}
	for w: String in words:
		out[w] = rules.filter(func(rule: Array) -> bool:
			var own := _first_word((rule[1] as RegEx).get_pattern())
			return own == "" or own == w)
	return out


## The word a rule's sentence must start with: the plain letters after "^" up
## to a space ("^give one of (...)" -> "give"), or "" when the pattern starts
## differently, the word is optional or the pattern has a choice outside brackets.
static func _first_word(pattern: String) -> String:
	if not pattern.begins_with("^"):
		return ""
	var depth := 0
	var k := 0
	while k < pattern.length():
		var c := pattern[k]
		if c == "\\":
			k += 1
		elif c == "(":
			depth += 1
		elif c == ")":
			depth -= 1
		elif c == "|" and depth == 0:
			return ""
		elif c == "[":
			while k < pattern.length() and pattern[k] != "]":
				k += 2 if pattern[k] == "\\" else 1
		k += 1
	var end := 1
	while end < pattern.length() and "abcdefghijklmnopqrstuvwxyz0123456789_".contains(pattern[end]):
		end += 1
	if end == 1 or end + 1 >= pattern.length() or pattern[end] != " " or "?*+{".contains(pattern[end + 1]):
		return ""
	return pattern.substr(1, end - 1)


static func _match(s: String) -> Dictionary:
	for rule in _rules_by_word.get(s.get_slice(" ", 0), _rules_by_word[""]):
		var m: RegExMatch = rule[1].search(s)
		if m == null:
			continue
		match rule[0]:
			"resolve":
				# "resolve" ends this event; "resolve other_event" ends another one.
				return {"op": "resolve", "event": m.get_string(1)}
			"unresolve":
				return {"op": "unresolve", "event": m.get_string(1)}
			"cancel_use", "no_fight", "no_aftermath", "end_pregnancy", "end_heat", "reset_heat", "reset_human", "continue_moving":
				return {"op": rule[0]}
			"hunt_extra", "meeting_extra":
				var extra_times := amount(m.get_string(2)) if m.get_string(2) != "" else {"value": {"op": "num", "v": 1}}
				if extra_times.has("error"):
					return {"error": extra_times.error}
				return {"op": rule[0], "creature": m.get_string(1), "times": extra_times}
			"impregnate":
				return {"op": "impregnate", "sure": m.get_string(1) == "impregnate", "kind": m.get_string(2),
					"father": m.get_string(3).replace("random creature", "random"), "eggs": m.get_string(4) != ""}
			"pregnancy_step":
				return {"op": m.get_string(1).replace(" ", "_")}
			"each_child":
				return {"op": "each_child", "home": m.get_string(1), "scene": m.get_string(2)}
			"new_child":
				return {"op": "new_child"}
			"child_random":
				return {"op": "child_random", "what": m.get_string(1)}
			"list_add", "list_remove", "list_remove_entry":
				var items: Array = []
				for part in _split_top(m.get_string(1)):
					var item := Expr.parse(part)
					if item.has("error"):
						return {"error": "cannot read '%s': %s" % [part, item.error]}
					items.append(item)
				if rule[0] == "list_remove_entry" and items.size() != 1:
					return {"error": "Remove one entry at a time: ~ remove entry 1 from x.list"}
				var node := {"op": rule[0], "path": m.get_string(2), "items": items}
				if rule[0] == "list_add":
					node["if_absent"] = m.get_string(3) != ""
				return node
			"list_set":
				# items: the place (from 1) and the new entry.
				var at := Expr.parse(m.get_string(1))
				var to := Expr.parse(m.get_string(3))
				if at.has("error") or to.has("error"):
					return {"error": "cannot read '%s': %s" % [s, at.get("error", to.get("error", ""))]}
				return {"op": "list_set", "path": m.get_string(2), "items": [at, to]}
			"list_clear":
				return {"op": "list_clear", "path": m.get_string(1)}
			"list_sort":
				return {"op": "list_sort", "path": m.get_string(1), "order": m.get_string(2)}
			"lock":
				return {"op": "lock", "door": m.get_string(2), "locked": m.get_string(1) == "lock"}
			"ask_number":
				var prompt := TextTemplate.compile(m.get_string(4))
				if prompt.has("error"):
					return {"error": prompt.error}
				var node := {"op": "ask", "path": m.get_string(1), "prompt": prompt, "max": 12, "number": true}
				for k in [["low", 2], ["high", 3]]:
					if m.get_string(k[1]) != "":
						var bound := Expr.parse(m.get_string(k[1]))
						if bound.has("error"):
							return {"error": "cannot read the number '%s': %s" % [m.get_string(k[1]), bound.error]}
						node[k[0]] = bound
				return node
			"vore":
				return {"op": "vore", "kind": m.get_string(1)}
			"unbirth_of":
				return {"op": "unbirth_pregnancy", "creature": m.get_string(1)}
			"vore_step":
				return {"op": m.get_string(1).replace(" ", "_")}
			"outcome":
				return {"op": "outcome", "outcome": m.get_string(1)}
			"outcome_of":
				# Another event's outcome ("~ outcome defeated of dullahan_knight").
				return {"op": "outcome", "outcome": m.get_string(1), "event": m.get_string(2)}
			"activate":
				return {"op": m.get_string(1), "event": m.get_string(2)}
			"quest":
				return {"op": "quest", "quest": m.get_string(1), "stage": m.get_string(2)}
			"feat":
				return {"op": "feat", "add": m.get_string(1) == "+", "feat": m.get_string(2)}
			"trait":
				return {"op": "trait", "who": m.get_string(1), "add": m.get_string(2) == "+", "trait": m.get_string(3)}
			"companion":
				return {"op": "companion", "add": m.get_string(1) == "+", "who": m.get_string(2)}
			"tame":
				return {"op": "tame", "yes": m.get_string(1) == "tame", "who": m.get_string(2)}
			"summon":
				return {"op": m.get_string(1), "who": m.get_string(2)}
			"cancel_companion":
				return {"op": "cancel_companion", "what": m.get_string(1)}
			"check_level":
				return {"op": "check_level"}
			"choose_feat":
				return {"op": "choose_feat", "group": m.get_string(1)}
			"ask_item":
				var item_prompt := TextTemplate.compile(m.get_string(3))
				if item_prompt.has("error"):
					return {"error": item_prompt.error}
				return {"op": "ask_item", "path": m.get_string(1), "tag": m.get_string(2), "prompt": item_prompt}
			"ask":
				var prompt := TextTemplate.compile(m.get_string(3))
				if prompt.has("error"):
					return {"error": prompt.error}
				return {"op": "ask", "path": m.get_string(1), "prompt": prompt,
					"max": int(m.get_string(2)) if m.get_string(2) != "" else 40}
			"companion_level":
				return {"op": "companion_level", "who": m.get_string(1)}
			"tame_all":
				return {"op": "tame_all"}
			"each_companion":
				return {"op": "each_companion", "scene": m.get_string(1)}
			"send_children":
				return {"op": "send_children", "from": m.get_string(1), "to": m.get_string(2)}
			"moment":
				return {"op": "moment", "moment": m.get_string(1)}
			"end_condition":
				return {"op": "end_condition", "condition": m.get_string(2), "enemy": m.get_string(1) != ""}
			"condition":
				var n := int(m.get_string(3))
				var unit := m.get_string(4)
				var enemy := m.get_string(1) != ""
				if enemy and not unit.begins_with("round"):
					return {"error": "A condition on the enemy lasts fight rounds: 'enemy condition %s for %d rounds'." % [m.get_string(2), n]}
				if n < 1:
					return {"error": "A condition needs to last at least 1 %s." % unit.trim_suffix("s")}
				var turns := n if unit.begins_with("turn") or unit.begins_with("round") else int(ceil(n / 3.0))
				return {"op": "condition", "condition": m.get_string(2), "turns": turns, "rounds": unit.begins_with("round"), "enemy": enemy}
			"spend":
				return {"op": "spend", "turns": int(m.get_string(1))}
			"schedule":
				if int(m.get_string(2)) < 1:
					return {"error": "Schedule delay must be at least 1 action."}
				return {"op": "schedule", "scene": m.get_string(1), "actions": int(m.get_string(2))}
			"give", "take":
				var amt := amount(m.get_string(2)) if m.get_string(2) != "" else {"value": {"op": "num", "v": 1}}
				if amt.has("error"):
					return {"error": amt.error}
				# "give food" names an item; "give event.item" gives the item a value holds.
				var item := m.get_string(1)
				if "." in item:
					return {"op": rule[0], "item": "", "item_path": item, "amount": amt}
				return {"op": rule[0], "item": item, "amount": amt}
			"remove_slot":
				return {"op": "remove_slot", "slot": m.get_string(1)}
			"take_all":
				return {"op": "take_all", "item": m.get_string(1)}
			"random_loot":
				return {"op": "random_loot", "path": m.get_string(1), "picked": m.get_string(2) == "picked"}
			"give_one":
				var items: Array = []
				for it in m.get_string(1).split(","):
					if it.strip_edges() != "":
						items.append(it.strip_edges())
				return {"op": "give_one", "items": items}
			"gear":
				return {"op": m.get_string(1), "item": m.get_string(2)}
			"unwield":
				return {"op": "unwield"}
			"resize":
				return {"op": "resize", "to": int(m.get_string(1))}
			"meter":
				var amt := amount(m.get_string(3))
				if amt.has("error"):
					return {"error": amt.error}
				return {"op": "meter", "meter": m.get_string(1), "sign": 1 if m.get_string(2) == "+" else -1, "amount": amt}
			"move":
				return {"op": "move", "who": m.get_string(1), "place": m.get_string(2)}
			"enemy_attack":
				return {"op": "enemy_attack", "percent": int(m.get_string(1)) if m.get_string(1) != "" else 100}
			"enemy_strike":
				var out := {"op": "enemy_strike", "percent": int(m.get_string(1)) if m.get_string(1) != "" else 100,
					"armor": {"ignoring armor": "no armor", "through half armor": "area", "without shield": "no shield"}.get(m.get_string(3), "normal")}
				if m.get_string(2) != "":
					var amt := amount(m.get_string(2))
					if amt.has("error"):
						return {"error": amt.error}
					out["amount"] = amt
				return out
			"player_move":
				return {"op": "player_move", "move": "attack" if m.get_string(1) == "attack enemy" else "flee"}
			"fight_result":
				var how := m.get_string(2)
				var result := "lost" if m.get_string(1) == "lose" else "won"
				if how != "":
					if (result == "lost") != (how in ["lust", "injury", "submitting"]):
						return {"error": "A fight is lost by lust, injury or submitting, and won by seduction or fighting."}
					# Won by fighting and lost by injury are the plain results ("won", "lost").
					result += "" if how in ["fighting", "injury"] else " by " + how
				return {"op": "fight_result", "result": result}
			"collect", "discard":
				var key_text := m.get_string(2)
				var key := {"text": key_text.substr(1, key_text.length() - 2)} if key_text.begins_with("\"") else ({"path": key_text} if "." in key_text else {"text": key_text})
				var how_many := m.get_string(1)
				var amt := {}
				if how_many != "" and how_many != "all":
					amt = amount(how_many)
					if amt.has("error"):
						return {"error": amt.error}
				return {"op": rule[0], "collection": m.get_string(3), "key": key, "amount": amt, "all": how_many == "all"}
			"discard_everything":
				return {"op": "discard", "collection": m.get_string(1), "everything": true, "key": {}, "amount": {}}
			"put":
				return {"op": "put", "item": m.get_string(1), "count": int(m.get_string(2)) if m.get_string(2) != "" else 1, "place": m.get_string(3)}
			"remove_from":
				# "~ remove gem from market" clears them all; "~ remove gem 1 from market" takes that many.
				return {"op": "remove_from", "item": m.get_string(1), "place": m.get_string(3),
					"count": int(m.get_string(2)) if m.get_string(2) != "" else -1}
			"item_strain":
				return {"op": "item_strain", "item": m.get_string(1), "form": m.get_string(2)}
			"creature_number":
				var amt := amount(m.get_string(4))
				if amt.has("error"):
					return {"error": amt.error}
				return {"op": "creature_number", "creature": m.get_string(1), "field": m.get_string(2), "how": m.get_string(3), "amount": amt}
			"creature_change":
				return {"op": "creature_change", "creature": m.get_string(1), "field": m.get_string(2), "value": m.get_string(3).strip_edges()}
			"character_image":
				return {"op": "character_image", "who": m.get_string(1), "image": m.get_string(2)}
			"character_pronouns":
				return {"op": "character_pronouns", "who": m.get_string(1), "pronouns": m.get_string(2)}
			"lives_at":
				return {"op": "lives_at", "who": m.get_string(1), "place": m.get_string(2)}
			"discover":
				return {"op": "discover", "place": m.get_string(1)}
			"forget":
				return {"op": "forget", "place": m.get_string(1)}
			"use_item":
				return {"op": "use_item", "item": m.get_string(1)}
			"go":
				return {"op": "go", "place": m.get_string(1)}
			"infect_part":
				# The strain the player's part already has (the original's "infect BodyName of Player").
				return {"op": "infect", "part": {"body": "torso", "face": "head"}.get(m.get_string(1), m.get_string(1)), "form": "", "times": {"value": {"op": "num", "v": 1}}, "keep_sex": false}
			"infect_picked":
				return {"op": "infect", "form": "@picked", "times": {"value": {"op": "num", "v": 1}}, "keep_sex": m.get_string(1) != ""}
			"pick":
				var favored: Array = []
				var fav_text := m.get_string(4)
				# "... as a meeting": picked as a random meeting is (level limit, time of day, the combat rules' kindred).
				var meeting := m.get_string(5) != "" or fav_text.ends_with(" as a meeting")
				for c in fav_text.trim_suffix(" as a meeting").split(",", false):
					favored.append(c.strip_edges())
				var where := m.get_string(3)
				# "pick random infectious creature": none with `infectious: no` (the original's
				# loops that skip non-infectious rows).
				return {"op": "pick", "tag": m.get_string(2), "zone": "" if where.begins_with("nearby") else where.trim_prefix("in "),
					"with_outside": where == "nearby or outside", "favoring": favored, "meeting": meeting,
					"infectious": m.get_string(1) != ""}
			"infect":
				var times := amount(m.get_string(2)) if m.get_string(2) != "" else {"value": {"op": "num", "v": 1}}
				if times.has("error"):
					return {"error": times.error}
				# "even if not infectious": the original's "now non-infectious entry is false; infect; now
				# non-infectious entry is true" around a creature that does not infect otherwise.
				var anyway := m.get_string(4) != ""
				if "." in m.get_string(1):
					return {"op": "infect", "form": "", "form_path": m.get_string(1), "times": times, "keep_sex": m.get_string(3) != "", "anyway": anyway}
				return {"op": "infect", "form": m.get_string(1), "times": times, "keep_sex": m.get_string(3) != "", "anyway": anyway}
			"transform":
				return {"op": "transform", "form": m.get_string(1)}
			"transform_part":
				# One part takes the form, quietly (the original's "now SkinName of Player is X").
				# "into wereraptor.oldhead": the form a value holds (a part's form kept earlier from player.body.head).
				var part: String = BodySystem.ALIASES.get(m.get_string(1), m.get_string(1))
				if "." in m.get_string(2):
					return {"op": "transform", "form": "", "form_path": m.get_string(2), "part": part}
				return {"op": "transform", "form": m.get_string(2), "part": part}
			"sex":
				return {"op": "sex", "taker": m.get_string(1), "act": m.get_string(2), "giver": m.get_string(3)}
			"infects_as":
				return {"op": "infects_as", "creature": m.get_string(1)}
			"infects_as_part":
				return {"op": "infects_as", "creature": "", "part": {"body": "torso", "face": "head"}.get(m.get_string(1), m.get_string(1))}
			"no_infection":
				return {"op": "infects_as", "creature": ""}
			"ending":
				return {"op": "ending", "ending": m.get_string(1)}
			"trigger_ending":
				return {"op": "trigger_ending", "ending": m.get_string(1)}
			"end_state":
				return {"op": "end_state", "state": {"dies": "dead", "is imprisoned": "imprisoned", "leaves": "left"}[m.get_string(1)]}
			"ending_reason":
				return {"op": "ending_reason", "reason": m.get_string(1)}
			"ending_flag":
				return {"op": "ending_flag", "flag": m.get_string(1)}
			"exclude_endings":
				return {"op": "exclude_endings", "type": m.get_string(1)}
			"pregnancy_faster":
				return {"op": "pregnancy_faster", "by": int(m.get_string(1))}
			"set_level":
				return {"op": "set_level", "level": m.get_string(1), "option": m.get_string(2)}
			"end_captivity":
				return {"op": "end_captivity", "escape": m.get_string(1) == "escape"}
			"grow":
				var by := amount(m.get_string(2))
				if by.has("error"):
					return {"error": by.error}
				return {"op": "grow", "part": m.get_string(1), "amount": by}
			"sex_change":
				if m.get_string(3) != "" and m.get_string(1) != "sex":
					return {"error": "Only a sex change can keep the cock's strain: ~ sex change keeping cock"}
				return {"op": "sex_change", "what": m.get_string(1), "form": m.get_string(2), "keep_cock": m.get_string(3) != ""}
			"unborn_looks", "ask_gear", "gear_number":
				return LooksSystem.compile(rule[0], m)
			"form_number":
				var to := Expr.parse(m.get_string(3))
				if to.has("error"):
					return {"error": "cannot read the number in '%s': %s" % [m.get_string(3), to.error]}
				var pair: Array = BodySystem.FORM_NUMBERS[m.get_string(2)]
				return {"op": "form_number", "form": m.get_string(1), "part": pair[0], "key": pair[1], "value": to}
			"change_exit":
				return {"op": "change_exit", "direction": m.get_string(1), "place": m.get_string(2),
					"to": "" if m.get_string(3) == "nothing" else m.get_string(3)}
			"form_sex":
				return {"op": "form_sex", "form": m.get_string(1), "sex": "" if m.get_string(2) == "unchanged" else m.get_string(2)}
			"drive_heat":
				return {"op": "drive_heat", "now": m.get_string(1) != ""}
			"extend_heat":
				return {"op": "extend_heat", "turns": int(m.get_string(1))}
			"survival":
				var amt := amount(m.get_string(2))
				if amt.has("error"):
					return {"error": amt.error}
				return {"op": "survival", "kind": m.get_string(1), "amount": amt}
			"stat":
				var amt := amount(m.get_string(3))
				if amt.has("error"):
					return {"error": amt.error}
				return {"op": "change", "path": "player." + m.get_string(1), "sign": 1 if m.get_string(2) == "+" else -1, "amount": amt}
			"extend_game":
				var by := Expr.parse(m.get_string(1))
				if by.has("error"):
					return {"error": "cannot read the turns in '%s': %s" % [m.get_string(1), by.error]}
				return {"op": "extend_game", "by": by}
			"shift_time":
				var shift := Expr.parse(m.get_string(3))
				if shift.has("error"):
					return {"error": "cannot read the turns in '%s': %s" % [m.get_string(3), shift.error]}
				return {"op": "shift_time", "path": m.get_string(1), "by": shift, "sign": -1 if m.get_string(2) == "earlier" else 1}
			"set":
				# A time value: "~ x.last_sex = 8 turns ago" or "= in 8 turns" (plain "= now" also works).
				var shifted := RegEx.create_from_string("^(?:(.+) turns? ago|in (.+) turns?)$").search(m.get_string(2))
				if shifted != null:
					var by := Expr.parse(shifted.get_string(1) if shifted.get_string(1) != "" else shifted.get_string(2))
					if by.has("error"):
						return {"error": "cannot read the turns in '%s': %s" % [m.get_string(2), by.error]}
					return {"op": "set_time", "path": m.get_string(1), "by": by, "sign": -1 if shifted.get_string(1) != "" else 1}
				# "~ x = 6 to 16" or "~ x = 1 to player.charisma" picks a whole number in the range.
				var bounds := m.get_string(2).split(" to ")
				if bounds.size() == 2:
					var low := Expr.parse(bounds[0])
					var high := Expr.parse(bounds[1])
					if not low.has("error") and not high.has("error"):
						return {"op": "set", "path": m.get_string(1), "value": {"op": "num", "v": 0}, "range": [low, high]}
					# Otherwise the "to" belongs to an expression such as "10 + (random 1 to 50)".
				var value := Expr.parse(m.get_string(2))
				if value.has("error"):
					return {"error": "cannot read value '%s': %s" % [m.get_string(2), value.error]}
				return {"op": "set", "path": m.get_string(1), "value": value}
			"change":
				var amt := amount(m.get_string(3))
				if amt.has("error"):
					return {"error": amt.error}
				return {"op": "change", "path": m.get_string(1), "sign": 1 if m.get_string(2) == "+" else -1, "amount": amt}
			"rest":
				return {"op": "rest"}
			"pick_event":
				return {"op": "pick_event", "tag": m.get_string(1)}
			"discover_flagged":
				return {"op": "discover_flagged", "flag": m.get_string(1).strip_edges(), "but_not": m.get_string(2).strip_edges()}
			"resolve_tagged":
				return {"op": "resolve_tagged", "tag": m.get_string(1)}
			"each_creature":
				return {"op": "each_creature", "scene": m.get_string(1)}
			"each_companion_of":
				return {"op": "each_companion_of", "scope": "tamed" if m.get_string(1).begins_with("each") else "all", "scene": m.get_string(2)}
			_ when str(rule[0]).begins_with("fight:"):
				return FightControlSystem.compile_effect(rule[0], m)
			_ when str(rule[0]).begins_with("world:"):
				return WorldSystem.compile_effect(rule[0], m)
	return {"error": "unknown effect '%s'" % s}


## Splits "1, min(a, b), \"x, y\"" at the commas outside brackets and quotes.
static func _split_top(text: String) -> Array:
	var out: Array = []
	var depth := 0
	var quoted := false
	var start := 0
	for i in text.length():
		var c := text[i]
		if c == "\"":
			quoted = not quoted
		elif not quoted and c == "(":
			depth += 1
		elif not quoted and c == ")":
			depth -= 1
		elif not quoted and depth == 0 and c == ",":
			out.append(text.substr(start, i - start).strip_edges())
			start = i + 1
	out.append(text.substr(start).strip_edges())
	return out


## Compiles an amount: {"value": expr} | {"min": a, "max": b} | {"percent": n},
## each with optional "limit" ("up"/"down") and "limit_value".
static func amount(text: String) -> Dictionary:
	var s := text.strip_edges()
	var out := {}
	var lm := _limit_re.search(s)
	if lm != null:
		s = lm.get_string(1).strip_edges()
		out["limit"] = "up" if lm.get_string(2) == "up to" else "down"
		out["limit_value"] = int(lm.get_string(3))
	var rm := _range_re.search(s)
	if rm != null:
		out["min"] = int(rm.get_string(1))
		out["max"] = int(rm.get_string(2))
		return out
	var pm := _percent_re.search(s)
	if pm != null:
		out["percent"] = int(pm.get_string(1))
		return out
	var e := Expr.parse(s)
	if e.has("error"):
		return {"error": "cannot read amount '%s': %s" % [text, e.error]}
	out["value"] = e
	return out


## Resolves an amount to a number. `base` is the current value (for percent).
static func resolve_amount(a: Dictionary, ctx, base: int = 0) -> int:
	if a.has("min"):
		return ctx.rng.range_int(a.min, a.max)
	if a.has("percent"):
		return int(abs(base) * a.percent / 100)
	return Expr._num(Expr.evaluate(a.value, ctx))
