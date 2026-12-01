class_name LaunchOptions
extends RefCounted
## What the game is asked to do on the command line (after `--`).
##
##   --seed N          fix the random seed
##   --packs DIR       also load packs from this folder, or the one pack
##                     whose folder this is (can be repeated)
##   --only-packs      load packs from the --packs folders only
##   --data DIR        keep saves and remembered settings in this folder
##                     instead of the player's own
##   --scenario ID     skip the title screen and start this scenario
##   --start ID        skip the title screen and start at this location
##   --play ID         then play a story: a scene's ID, `event:<id>`, or a
##                     story inside content as `<type>:<id>#<field>`
##                     (`character:adam#talk`)
##   --set PATH=VALUE  set a value before the story plays (can be repeated):
##                     a number, yes or no, or words
##   --do LINE         do an action before the story plays, as a story would
##                     (can be repeated): `--do "transform into wolf"`
##   --trace FILE      keep writing there which passages the stories play, as
##                     JSON: {"count", "played": [{"story", "path", "line",
##                     "text"}]}, the newest last, for a tool that shows where
##                     the game is
##   --debug [N]       debug mode: `game.debug` reads N (1 when no number
##                     follows) instead of 0, for content's debug lines
##   --check-only DIR  check only this pack's scripts as the game loads (can
##                     be repeated): for a tool that has checked the other
##                     packs itself and tries one pack again and again
##   --content FILE    play this built content file (a `content.mage`)
##                     instead of the one beside the program
##   --build FILE      do not play: build the packs of the --packs folders
##                     into this content file (GameBuilder), then quit
##   --build-report FILE  write the build's result there as JSON, for the
##                     tool that asked for the build
##   --build-progress FILE  while building, keep writing there how far the
##                     build has come, as JSON: {"step", "pack", "done", "total"}
##
## Together they let a pack be tried without touching the player's saves,
## and let a tool build a game with the engine alone.

var seed := 0
var packs: Array = []
var only_packs := false
var data := ""
var scenario := ""
var start := ""
var play := ""
var values: Dictionary = {}
var debug := 0
var content := ""
var build := ""
var build_report := ""
var build_progress := ""
var check_only: Array = []
var actions: Array = []
var trace := ""


static func parse(args: PackedStringArray) -> LaunchOptions:
	var options := LaunchOptions.new()
	var i := 0
	while i < args.size():
		var value := args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--only-packs":
				options.only_packs = true
				i -= 1
			"--debug":
				options.debug = int(value) if value.is_valid_int() else 1
				if not value.is_valid_int():
					i -= 1  # a switch without a number
			"--seed":
				options.seed = int(value)
			"--packs":
				options.packs.append(value)
			"--data":
				options.data = value
			"--content":
				options.content = value
			"--build":
				options.build = value
			"--build-report":
				options.build_report = value
			"--build-progress":
				options.build_progress = value
			"--check-only":
				options.check_only.append(value)
			"--do":
				options.actions.append(value)
			"--trace":
				options.trace = value
			"--scenario":
				options.scenario = value
			"--start":
				options.start = value
			"--play":
				options.play = value
			"--set":
				var at := value.find("=")
				if at > 0:
					options.values[value.left(at).strip_edges()] = read_value(value.substr(at + 1).strip_edges())
			_:
				i -= 1
		i += 2
	return options


## "3" is a number, "yes" and "no" are flags, anything else is words.
static func read_value(text: String) -> Variant:
	if text.is_valid_int():
		return int(text)
	if text in ["yes", "true"]:
		return true
	if text in ["no", "false"]:
		return false
	return text.trim_prefix("\"").trim_suffix("\"")


## Whether the game should skip the title screen.
func starts_game() -> bool:
	return scenario != "" or start != ""


## The folders packs are loaded from: the --packs folders first, then the
## game's usual ones unless --only-packs was given.
func content_folders(usual: Array) -> Array:
	var folders: Array = packs.duplicate()
	if not only_packs:
		folders.append_array(usual)
	return folders


## Where a file or folder of the player's data goes: under --data when
## given, else where it usually is ("user://saves").
func data_path(usual: String) -> String:
	return usual if data == "" else data.path_join(usual.trim_prefix("user://"))


## Starts the game as asked: the scenario or location, then the values, then
## the story. Returns false when neither a scenario nor a location was given.
func begin(game: Game) -> bool:
	game.debug = debug
	if scenario != "":
		if not game.start_scenario(scenario):
			return false
	elif start != "":
		game.start(start)
	else:
		return false
	for path in values:
		game.set_value(path, values[path])
	for line: String in actions:
		var effect := Effect.compile(line.strip_edges().trim_prefix("~").strip_edges())
		if effect.has("error"):
			game.warn("The action '%s' cannot be done: %s" % [line, effect.error])
		else:
			game.apply(effect)
	game.tracing = trace != ""
	if play.begins_with("event:"):
		var event := play.trim_prefix("event:")
		if not game.content.has(event, "event"):
			game.warn("There is no event '%s' to play." % event)
		elif game.runner.status == "idle":
			game.runner.start_event(event)
	elif play != "":
		if not game.content.menus.has(play) and game.content.program(play) == null:
			game.warn("There is no story '%s' to play." % play)
		else:
			game.runner.play_now(play)
	return true
