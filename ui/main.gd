extends Control
## The main game screen.
##
## The center "stage" always shows the current moment, never a growing log:
##   - location mode: a banner image, the place's description, the people
##     here as cards and items on the ground;
##   - scene mode: the current page of a scene (talk, event, result of an
##     action) with its speaker, and choices as cards. A new page replaces
##     the old one.
## Navigation (compass, fast travel, map) and actions (explore, rest ...) are
## separate panels on the right; they dim while a scene needs attention.
## Everything shown is also kept in a history, opened with the Log button.
##
## The screen only draws the game's output events and sends input back.
##
## The game opens on the title screen (ui/title_screen.gd); a game is
## created when the player starts a new one or loads a save.
##
## Command line (after `--`): `--seed N`, `--start ID` (skip the title and
## start at a location) and the other options of LaunchOptions for trying
## out a pack (`--only-packs`, `--data DIR`, `--scenario ID`, `--play ID`,
## `--set PATH=VALUE`, `--debug [N]`), and for automated screenshots
## `--steps "new bunker_start;go up"` with `--shot path.png` (also `answer TEXT`, `reveal`,
## `open areas`, `open map <area>`).

const MapView := preload("res://ui/map_view.gd")
## The content settings chosen for the last new game, offered again next time.
const CONTENT_PREFS := "user://content_settings.json"
## The player's own packs folder, where pictures added in play go (PlayerArt).
const PLAYER_PACKS := "user://packs"
const CHECK_RECORD := "user://content_check.json"  ## the last clean check of the packs (ContentDB.check_record)
const WEB_CONTENT := "/tmp/content.mage"  ## where a browser game keeps the content file it fetched
## A content file inside the program itself (an Android app), under either name.
## The second is for an app made with Godot's own export: Godot compresses every
## file it puts into an Android app except a few kinds, and then cannot open
## the compressed file where it lies in the app (the game reads nothing and
## says it is not a content file); a ".pck" is a kind Godot stores as it is.
const INSIDE_CONTENT: Array[String] = ["res://content.mage", "res://content.mage.pck"]
## Display preferences, kept outside saves.
const PREFS := "user://preferences.cfg"
const REPORT_LABEL := "Report a bug / Feedback"
const UI_SCALES := [0.9, 1.0, 1.1, 1.25]
const BACKDROP := "res://ui/art/backdrop_texture.png"
const PORTRAIT_MASK := preload("res://ui/portrait.gdshader")
## Left edge of headings and story text on the stage.
const READING_SIDE := 40
## Width of the framed picture beside a scene's text.
const PLATE_WIDTH := 290.0
## The least height the scene's picture plate asks of the stage.
const PLATE_MIN_HEIGHT := 150.0
## The share of the stage's height the choices under a scene may take before they scroll.
const CHOICES_SHARE := 0.62
## Equipment slots shown in the inventory, empty or not.
const SLOT_ORDER := ["head", "eyes", "face", "neck", "chest", "back", "arms", "hands", "crotch", "legs", "feet"]
const INVENTORY_TABS := [["all", "All"], ["equipment", "Wearables"], ["armaments", "Weapons"],
	["consumables", "Consumables"], ["other", "Other"]]
const BAG_COLUMNS := 6
const BAG_TILE := 92
const SHEET_TAG := 82  ## width of the small labels in the character sheet's right column
const EXIT_ORDER := ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest",
	"up", "down", "inside", "outside"]
const ACTION_INFO := {
	"explore": ["Explore", "Search the area for places, people and trouble.", "1 turn"],
	"rest": ["Rest", "Sleep and recover your health.", "2 turns"],
	"wait": ["Wait", "Let time pass.", "1 turn"],
	"observe": ["Observe", "Stay out of sight and watch what happens.", ""],
	"scavenge": ["Scavenge", "Look for food and water.", "1 turn"],
	"hunt": ["Hunt", "Look for a particular creature.", "1 turn"],
	"actions": ["Actions", "Things you can do here.", ""],
	"shop": ["Shop", "Buy, sell and trade.", ""],
	"smell_place": ["Smell", "Take in the scents around you.", ""],
	"storage": ["Storage", "Stash your things here and take them back later.", ""],
}

var game: Game
var location_view: Dictionary = {}
var history: Array = []  ## [{"kind", "text"}] for the log

# Stage
var stage: PanelContainer
var stage_box: VBoxContainer
var mode := ""  ## "location", "scene" or "moment"
var page_box: VBoxContainer
var page_new := true
var choices_box: VBoxContainer
var choices_scroll: ScrollContainer  ## around the choices, for when they outgrow their share of the stage
var page_scroll: ScrollContainer  ## around a scene page's text
var more_hint: Button  ## "More below", shown while the page's text goes on under its window
var scene_title := ""
var scene_image := ""
var scene_character := ""
var scene_creature := ""  ## the creature a scene shows (an encounter), for "Add image"
var scene_art: TextureRect
var scene_frame: Control  ## the mat around the scene's picture
var scene_links: HBoxContainer  ## "Add image" / "Change image" under the scene's picture
var scene_plate: Control  ## the framed picture beside a scene's text
var scene_credit: Label
var scene_caption: Control  ## the credit and the links, under the scene's picture
var pictures := PictureCache.new()  ## the content pictures shown lately, shrunk to the screen
var web_content: WebContent  ## in a browser: fetches the content file's start, then each picture when it is shown
var icon_cache: Dictionary = {}

# Panels
var nav_panel: VBoxContainer
var nav_extra: VBoxContainer  ## one row per exit
var nav_links: HBoxContainer  ## fast travel and the map
var actions_panel: VBoxContainer
var actions_box: VBoxContainer
var sidebar_scroll: ScrollContainer
var status_place: Label
var status_time: Label
var status_sleep: Label
var meters: Dictionary = {}
var meters_row: HBoxContainer
var meters_keys: Array = []  ## the status bar's meters as last built
var money_box: Control
var level_label: Label
var status_shows: Label
var money_label: Label
var mini_map: Control
var activity_label: Label
var quest_label: Label
var overlay: Control
var toast_box: VBoxContainer
var choice_count := 0
var shot_path := ""
var shot_steps: Array = []
var db: ContentDB
var seed_value := 0  ## from --seed; 0 means a new seed for each game
var store := SaveStore.new()
## The options given on the command line; `--data DIR` moves the three files below.
var launch := LaunchOptions.new()
var content_prefs_path := CONTENT_PREFS
var player_packs_path := PLAYER_PACKS
var prefs_path := PREFS
var prefs := ConfigFile.new()
var title: TitleScreen
var game_root: Control  ## the in-game screen, hidden while the title shows
var last_autosave_turn := -1
var new_game: NewGameScreen  ## the new-game screen while it is open
var keyboard: KeyboardRoom  ## on a phone: the interface keeps its size while the on-screen keyboard is open
var overlay_scroll: ScrollContainer
var overlay_footer: HBoxContainer  ## buttons below an overlay's scrolling content
var inv_selected := ""  ## the item shown in the inventory's detail pane
var sheet_scroll: ScrollContainer  ## the character sheet's right column, for screenshots
var inv_filter := "all"  ## the inventory tab
var inv_bag_scroll: ScrollContainer
var quickbars: Array = []  ## the quickbar rows alive: the one on the screen and the one in the inventory
var quickbar_band: Control  ## the band on the screen that holds the quickbar
var help_selected := ""  ## the topic the Help screen shows
var report_button: Button  ## Report a bug / Feedback, in the middle of the tool bar
var debug_button: Button  ## Debug, on the tool bar while debug tools are on
var pending_import := ""  ## export files to import once the new game's opening has played (ImportView)


func _ready() -> void:
	var screen := _largest_screen()
	if screen.x > 0 and screen.y > 0:
		pictures.box = screen
	var args := OS.get_cmdline_user_args()
	launch = LaunchOptions.parse(args)
	if launch.build != "":
		_build_content()
		return
	if OS.has_feature("web") and launch.content == "":
		await _fetch_web_content()
	var content_problem := _use_built_content()
	if launch.data != "":
		# A try-out keeps its saves and remembered settings away from the player's own.
		store = SaveStore.new(launch.data_path("user://saves"))
		content_prefs_path = launch.data_path(CONTENT_PREFS)
		player_packs_path = launch.data_path(PLAYER_PACKS)
		prefs_path = launch.data_path(PREFS)
	var start := ""
	var test_content := false
	for i in args.size():
		match args[i]:
			"--test-content":
				test_content = true
			"--seed":
				seed_value = int(args[i + 1])
			"--start":
				start = args[i + 1]
			"--shot":
				shot_path = args[i + 1]
			"--steps":
				shot_steps = Array(args[i + 1].split(";"))
			"--light":
				prefs.set_value("display", "light", true)  # screenshots of the light theme
	# Automated screenshots use default preferences and their own save folder.
	if shot_path == "":
		prefs.load(prefs_path)
		_apply_display_prefs()
	else:
		store = SaveStore.new("user://screenshot_saves")
	FsTheme.use_palette(bool(prefs.get_value("display", "light", false)))
	theme = FsTheme.build()
	TouchScroll.watch(get_tree())  # a finger drag scrolls lists, also from a button
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		_watch_keyboard()
	_build()
	db = ContentDB.new()
	db.check_only = launch.check_only
	if not test_content and shot_path == "":
		# A clean check of these very files is remembered: the next start is not checked again.
		db.check_record = launch.data_path(CHECK_RECORD)
	if content_problem != "":
		db.error(_content_file(), 0, content_problem)
		_show_errors(db.errors())
		return
	var usual := _content_folders([])
	usual[-1] = player_packs_path
	var folders: Array = ["res://tests/packs"] if test_content else launch.content_folders(usual)
	if ContentFiles.built() != null and not test_content:
		folders.push_front(ContentFiles.ROOT)  # a built game's packs, before any pack lying beside it
	if shot_path == "" and not launch.starts_game() and not test_content:
		_load_with_loading_screen(folders)  # a player starting the game: show something while the packs load
		return
	db.load_folders(folders)
	_after_load(start, test_content)


## Loads the packs on a thread while the game pack's loading animation plays.
func _load_with_loading_screen(folders: Array) -> void:
	var info := ContentDB.peek_loading(folders)
	var sheet: Texture2D = null
	if info.has("image"):
		var img := ContentFiles.image(str(info.image))  # also from a built game's content file
		if img != null:
			sheet = ImageTexture.create_from_image(img)
	var screen := LoadingScreen.new()
	add_child(screen)
	screen.setup(sheet, int(info.get("frames", 1)))
	if OS.has_feature("nothreads"):
		# A browser page has one thread: the screen shows, then stands still while the packs load.
		screen.show_progress({"step": "Loading packs", "pack": "", "done": 0, "total": 0})
		await get_tree().process_frame
		await get_tree().process_frame
		db.load_folders(folders)
	else:
		var loader := Thread.new()
		loader.start(db.load_folders.bind(folders))
		while loader.is_alive():
			screen.show_progress(db.progress())
			await get_tree().process_frame
		loader.wait_to_finish()
	screen.queue_free()
	_after_load("", false)


func _after_load(start: String, test_content: bool) -> void:
	if not db.errors().is_empty():
		_show_errors(db.errors())
		return
	var title := str(db.branding().get("title", ""))
	if title != "":
		get_window().title = title  # the game's name, not the engine's
	_use_game_icon()
	report_button.tooltip_text = _report_tip()
	if shot_path == "":
		_load_art_prefs()
	if shot_path == "":
		store.import_legacy()
	if launch.starts_game() or test_content:
		_reset_game()
		if not launch.begin(game):
			game.start("shelter")
		_drain()
	else:
		_show_title()
		if shot_path == "":
			_show_start_notice()  # every start; screenshots show it only when asked ("open notice")
	if shot_path != "":
		_take_screenshot.call_deferred()


## The game's own icon on its window (the game pack's `icon:`), in place of the engine's.
func _use_game_icon() -> void:
	var icon := str(db.branding().get("icon", ""))
	if icon == "" or DisplayServer.get_name() == "headless" or not DisplayServer.has_feature(DisplayServer.FEATURE_ICON):
		return  # no icon named, or a system whose windows have none (a phone)
	var file := db.image_file(icon)
	var image := ContentFiles.image(file) if file != "" else null
	if image == null:
		return
	# A window's icon is small: a large picture is brought down first.
	var largest := maxi(image.get_width(), image.get_height())
	if largest > 256:
		image.resize(maxi(1, image.get_width() * 256 / largest), maxi(1, image.get_height() * 256 / largest), Image.INTERPOLATE_LANCZOS)
	DisplayServer.set_icon(image)


## A tool asked for a game's content file instead of a game (`--build FILE`):
## builds it from the --packs folders, says how it went and quits. With
## `--build-progress FILE` the build runs on a thread and the file says how
## far it has come.
func _build_content() -> void:
	var result: Dictionary = {}
	if launch.build_progress != "" and not OS.has_feature("nothreads"):
		var progress := GameBuilder.Progress.new()
		var worker := Thread.new()
		worker.start(GameBuilder.build.bind(launch.packs, launch.build, progress))
		var last := ""
		while worker.is_alive():
			var now := JSON.stringify(progress.now())
			if now != last:
				last = now
				var note := FileAccess.open(launch.build_progress, FileAccess.WRITE)
				if note != null:
					note.store_string(now)
					note.close()
			await get_tree().create_timer(0.1).timeout
		result = worker.wait_to_finish()
	else:
		result = GameBuilder.build(launch.packs, launch.build)
	if launch.build_report != "":
		var file := FileAccess.open(launch.build_report, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result, "\t"))
	print(GameBuilder.summary(result))
	get_tree().quit(0 if result.ok else 1)


## In a browser no file lies beside the program: the game fetches its
## `content.mage` from where its page is, before anything else. A host that
## gives parts of a file is asked for the start's part only (the text and the
## first pictures), and for each other picture when it is first shown; from
## any other host the whole file is fetched and kept in memory for this visit.
func _fetch_web_content() -> void:
	var page := str(JavaScriptBridge.eval("window.location.href.split('#')[0].split('?')[0]"))
	var note := Label.new()
	note.text = "Loading the game…"
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(note)
	web_content = WebContent.new()
	add_child(web_content)
	var got: Array = []
	_start_web_content(page.left(page.rfind("/") + 1) + "content.mage", got)
	while got.is_empty():
		note.text = "Loading the game… %.1f MB" % (web_content.received / 1048576.0)
		await get_tree().process_frame
	note.queue_free()


func _start_web_content(url: String, got: Array) -> void:
	var fetched := await web_content.start(url)
	if fetched.has("file"):
		ContentFiles.use_file(fetched.file)
		pictures.fetch = web_content.picture
		pictures.arrived.connect(_picture_arrived)
	elif fetched.has("whole"):
		var file := FileAccess.open(WEB_CONTENT, FileAccess.WRITE)
		if file != null:
			file.store_buffer(fetched.whole)
			file.close()
			launch.content = WEB_CONTENT
	got.append(true)


## A fetched picture is on the screen now: what was laid out by its size is laid out again.
func _picture_arrived(_key: String) -> void:
	_fit_scene_art()


## A built game's content file: the one named with `--content`, else a
## `content.mage` beside the program, else one inside the program ("" when
## there is none). A try-out of packs alone (`--only-packs`) uses none unless
## it names one.
func _content_file() -> String:
	if launch.content != "":
		return launch.content
	if OS.has_feature("editor") or launch.only_packs:
		return ""
	var beside := OS.get_executable_path().get_base_dir()
	# A macOS app keeps it inside the bundle, where its packs would be.
	var file := beside.path_join("../Resources/content.mage").simplify_path() if OS.get_name() == "macOS" else beside.path_join("content.mage")
	if FileAccess.file_exists(file):
		return file
	# An Android app has no folder: its content file is among the app's own files.
	return inside_content(FileAccess.file_exists)


## The content file inside the program, by the first of its names that `exists`
## knows; "" when there is none.
static func inside_content(exists: Callable) -> String:
	for inside: String in INSIDE_CONTENT:
		if exists.call(inside):
			return inside
	return ""


## Takes the built content into use, when the game has one. A built game keeps
## its saves and settings in a folder of its own, so two games made with the
## same engine never share them. Returns why the file cannot be read, or nothing.
func _use_built_content() -> String:
	if web_content == null or web_content.file == null:  # a browser's content file opened in parts is in use already
		var file := _content_file()
		if file == "":
			return ""
		var problem := ContentFiles.use(file)
		if problem != "":
			return problem
	var game: Dictionary = ContentFiles.built().info.get("game", {})
	var id := str(game.get("id", "")).validate_filename()
	if launch.data == "" and id != "":
		launch.data = "user://games".path_join(id)
	return ""


## Where content packs are looked for: folders given with `--packs DIR`,
## the `packs` folder inside the game, a `packs` folder next to the game's
## program, and the player's own `user://packs`.
static func _content_folders(extra: Array) -> Array:
	var folders: Array = extra.duplicate()
	folders.append("res://packs")
	if not OS.has_feature("editor"):
		if OS.get_name() == "macOS":
			# A macOS app keeps its packs inside the bundle (Contents/Resources/packs, beside Contents/MacOS
			# where the program is), covered by its signature.
			folders.append(OS.get_executable_path().get_base_dir().path_join("../Resources/packs").simplify_path())
		else:
			folders.append(OS.get_executable_path().get_base_dir().path_join("packs"))
	folders.append("user://packs")
	return folders


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave_now()


func _exit_tree() -> void:
	if game != null:
		game.dispose()


# --- Layout -----------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FsTheme.BG
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists(BACKDROP) and not FsTheme.light:  # a dark grain: on paper it would only muddy
		var grain := TextureRect.new()
		grain.texture = load(BACKDROP) as Texture2D
		grain.stretch_mode = TextureRect.STRETCH_TILE
		grain.modulate.a = 0.5
		grain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(grain)
	# Status band on top, the tool bar at the bottom, both flush with the
	# window; the three columns sit between them.
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	game_root = root
	root.add_child(_status_bar())
	var middle := _padded(18, 16)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(middle)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	middle.add_child(body)
	body.add_child(_left_column())
	stage = PanelContainer.new()
	stage.add_theme_stylebox_override("panel", FsTheme.box(FsTheme.SURFACE, FsTheme.RADIUS, Color.TRANSPARENT, 0))
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.clip_contents = true
	body.add_child(stage)
	body.add_child(_right_column())
	root.add_child(_quickbar_band())
	root.add_child(_nav_bar())


## The quickbar on the screen, between the columns and the tool bar.
func _quickbar_band() -> Control:
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", FsTheme.band(FsTheme.SURFACE, true))
	var pad := _padded(22, 6)
	band.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	pad.add_child(row)
	var tag := HBoxContainer.new()
	tag.add_theme_constant_override("separation", 8)
	tag.size_flags_vertical = SIZE_SHRINK_CENTER
	tag.add_child(FsTheme.heading("Quickbar", 12, FsTheme.TEXT_FAINT))
	tag.add_child(FsTheme.keycap("Shift+1–0"))
	row.add_child(tag)
	row.add_child(_new_quickbar(false))
	quickbar_band = band
	band.visible = _quickbar_shown()
	return band


## Whether the quickbar is on screen: the game has items, and the player has
## not hidden the bar in Settings.
func _quickbar_shown() -> bool:
	return game != null and QuickbarSystem.available(game) and bool(prefs.get_value("display", "quickbar", true))


## A quickbar row, in the inventory or on the screen. Rows are kept to refresh together.
func _new_quickbar(in_overlay: bool) -> QuickbarView:
	var view := QuickbarView.new()
	view.icon_for = _item_icon
	view.dim_when_busy = not in_overlay
	view.activated.connect(func(slot: int): _quickbar_clicked(slot, in_overlay))
	if in_overlay:
		# In the inventory an empty cell takes the item that is shown (the way in without dragging).
		view.empty_clicked.connect(func(slot: int):
			if QuickbarSystem.assign(game, slot, inv_selected):
				_refresh_quickbars())
	view.changed.connect(_refresh_quickbars)
	quickbars = quickbars.filter(func(q): return is_instance_valid(q))
	quickbars.append(view)
	view.refresh(game, game != null and game.runner.status != "idle")
	return view


func _refresh_quickbars() -> void:
	quickbars = quickbars.filter(func(q): return is_instance_valid(q))
	var busy: bool = game != null and game.runner.status != "idle"
	if quickbar_band != null:
		quickbar_band.visible = _quickbar_shown()
	for q: QuickbarView in quickbars:
		q.refresh(game, busy)


## A click on a cell with a carried item: in the inventory it shows the item, on the screen it uses it.
func _quickbar_clicked(slot: int, in_overlay: bool) -> void:
	var id := QuickbarSystem.item_at(game, slot)
	if id == "":
		return
	if in_overlay:
		_select_item(id)
	else:
		_quickbar_use(slot)


## Does with a cell's item what the inventory's first button does (use, wear or wield, or take off).
func _quickbar_use(slot: int) -> void:
	if game == null or game.runner.status != "idle" or not _quickbar_shown():
		return
	var id := QuickbarSystem.item_at(game, slot)
	var action := QuickbarSystem.action_for(game, id) if id != "" else ""
	if action == "":
		return
	_act(action, id)  # draws the panels again, and the bar with them


func _status_bar() -> Control:
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", FsTheme.band(FsTheme.SURFACE))
	var pad := _padded(22, 12)
	band.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	pad.add_child(row)
	var place := VBoxContainer.new()
	place.add_theme_constant_override("separation", 1)
	place.custom_minimum_size = Vector2(300, 0)
	status_place = FsTheme.title("", 21)
	place.add_child(status_place)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	status_time = _plain_label("", 14, FsTheme.TEXT_DIM)
	line.add_child(status_time)
	status_sleep = FsTheme.heading("", 12, FsTheme.GOOD)
	status_sleep.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(status_sleep)
	# The game's own readings (`shows:` of its status bar): the time to the rescue, the score.
	status_shows = _plain_label("", 14, FsTheme.TEXT_DIM)
	line.add_child(status_shows)
	place.add_child(line)
	row.add_child(place)
	# The meters come from the game's status bar (Game.status_bar), built on the first refresh.
	meters_row = HBoxContainer.new()
	meters_row.add_theme_constant_override("separation", 26)
	row.add_child(meters_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	level_label = _plain_label("", 15, FsTheme.TEXT_DIM)
	money_label = _plain_label("", 15, FsTheme.ACCENT)
	row.add_child(_with_icon("xp", level_label, FsTheme.METER.xp))
	money_box = _with_icon("currency", money_label, FsTheme.ACCENT)
	row.add_child(money_box)
	return band


func _plain_label(text: String, size: int, color: Color) -> Label:
	var l := FsTheme.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _meter(key: String, label: String = "") -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.custom_minimum_size = Vector2(124, 0)
	box.size_flags_vertical = SIZE_SHRINK_CENTER
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	var colour: Color = FsTheme.METER.get(key, FsTheme.ACCENT)
	var icon_name := "health" if key == "hp" else key
	top.add_child(_icon_view(icon_name if _icon(icon_name) != null else "other", 14, colour))
	var name := FsTheme.heading(label if label != "" else {"hp": "Health"}.get(key, key.capitalize()), 12, FsTheme.TEXT_DIM)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	var num := _plain_label("", 14, FsTheme.TEXT)
	num.add_theme_font_override("font", FsTheme.strong_font())
	top.add_child(name)
	top.add_child(num)
	box.add_child(top)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 4)
	bar.add_theme_stylebox_override("fill", FsTheme.box(colour, 2, Color.TRANSPARENT, 0))
	box.add_child(bar)
	meters[key] = {"bar": bar, "num": num}
	return box


func _left_column() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(290, 0)
	col.add_theme_constant_override("separation", 10)
	col.add_child(FsTheme.section("Area"))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", FsTheme.box(FsTheme.SURFACE, FsTheme.RADIUS, Color.TRANSPARENT, 0))
	# The map shrinks first when the window is short.
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	mini_map = MapView.new()
	mini_map.custom_minimum_size = Vector2(260, 140)
	mini_map.compact = true
	mini_map.place_clicked.connect(_on_map_place)
	frame.add_child(mini_map)
	col.add_child(frame)
	col.add_child(_gap(10))
	col.add_child(FsTheme.section("Now"))
	activity_label = FsTheme.label("", 17, FsTheme.TEXT)
	col.add_child(activity_label)
	col.add_child(_gap(10))
	col.add_child(FsTheme.section("Quest"))
	quest_label = FsTheme.label("", 15, FsTheme.TEXT_DIM)
	col.add_child(quest_label)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	toast_box = VBoxContainer.new()
	toast_box.add_theme_constant_override("separation", 8)
	col.add_child(toast_box)
	return col


func _gap(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


func _right_column() -> Control:
	sidebar_scroll = ScrollContainer.new()
	sidebar_scroll.custom_minimum_size = Vector2(350, 0)
	sidebar_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_scroll.follow_focus = true
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(336, 0)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	sidebar_scroll.add_child(col)
	nav_panel = VBoxContainer.new()
	nav_panel.add_theme_constant_override("separation", 10)
	nav_panel.add_child(FsTheme.section("Exits"))
	nav_extra = VBoxContainer.new()
	nav_extra.add_theme_constant_override("separation", 4)
	nav_panel.add_child(nav_extra)
	nav_links = HBoxContainer.new()
	nav_links.add_theme_constant_override("separation", 4)
	nav_panel.add_child(nav_links)
	col.add_child(nav_panel)
	col.add_child(_gap(10))
	actions_panel = VBoxContainer.new()
	actions_panel.add_theme_constant_override("separation", 10)
	actions_panel.add_child(FsTheme.section("Actions"))
	actions_box = VBoxContainer.new()
	actions_box.add_theme_constant_override("separation", 4)
	actions_panel.add_child(actions_box)
	col.add_child(actions_panel)
	return sidebar_scroll


func _nav_bar() -> Control:
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", FsTheme.band(FsTheme.SURFACE, true))
	var pad := _padded(12, 6)
	band.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	pad.add_child(row)
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)
	for spec in [["Inventory", "I", _open_inventory], ["Journal", "J", _open_journal], ["Map", "M", _open_map],
			["Character", "C", _open_character], ["Log", "L", _open_log]]:
		_bar_button(left, spec[0], str(spec[0]).to_lower(), spec[1], spec[2])
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	row.add_child(right)
	# For authors, while Debug tools are switched on in Settings.
	debug_button = _bar_button(right, "Debug", "debug", "F3", _open_debug)
	debug_button.tooltip_text = "Run commands and actions, look up and change the game's values."
	(debug_button.get_parent() as Control).visible = _debug_tools()
	_bar_button(right, "Help", "help", "H", _open_help)
	_bar_button(right, "Settings", "settings", "", _open_settings)
	_bar_button(right, "Save", "save", "F5", func(): _open_saves(true))
	_bar_button(right, "Load", "load", "", func(): _open_saves(false))
	_bar_button(right, "Menu", "", "Esc", _open_pause)
	# Report a bug / Feedback, centred on the bar (over the space between the two groups).
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	band.add_child(middle)
	var face := HBoxContainer.new()
	face.add_theme_constant_override("separation", 6)
	face.add_child(_icon_view("bug", 16, FsTheme.ACCENT))
	var words := _plain_label(REPORT_LABEL, 15, FsTheme.ACCENT)
	face.add_child(words)
	report_button = _face_button(middle, face, _open_report, false, 10, 8)
	report_button.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT, FsTheme.RADIUS, Color(FsTheme.ACCENT, 0.35), 0))
	report_button.tooltip_text = _report_tip()
	# Too little room between the groups: the shorter label, then the icon alone.
	var fit := func() -> void:
		var room := minf(row.size.x / 2.0 - left.size.x, row.size.x / 2.0 - right.size.x) - 12.0  # half the button's width fits here
		for label in [REPORT_LABEL, "Feedback", ""]:
			words.text = label
			words.visible = label != ""
			if face.get_combined_minimum_size().x / 2.0 + 10.0 <= room:
				break
	row.resized.connect(fit)
	return band


## The Report button's tooltip: what it is for, or that reports cannot be sent yet.
func _report_tip() -> String:
	var problem := FeedbackReport.sending_problem(str(db.branding().get("feedback webhook", "")), str(db.branding().get("feedback receiver", ""))) if db != null else ""
	return problem if problem != "" else "Tell us about a bug, or anything else about the game."


## A quiet tool-bar button: icon, name and its key.
func _bar_button(parent: Control, text: String, icon: String, key: String, pressed: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if icon != "":
		row.add_child(_icon_view(icon, 18, FsTheme.TEXT_DIM))
	row.add_child(_plain_label(text, 16, FsTheme.TEXT))
	if key != "":
		row.add_child(FsTheme.keycap(key))
	var b := _face_button(parent, row, pressed, false, 14, 8)
	var quiet := FsTheme.box(Color.TRANSPARENT)
	b.add_theme_stylebox_override("normal", quiet)
	return b


## A button whose face is laid out from controls. `content` sits on top of
## the button and lets clicks through; the holder sizes both to fit the
## content. Disabled buttons fade their content.
func _face_button(parent: Control, content: Control, pressed: Callable, disabled: bool = false,
		h_pad: int = 14, v_pad: int = 10) -> Button:
	var holder := MarginContainer.new()
	var b := Button.new()
	b.disabled = disabled
	b.pressed.connect(pressed)
	holder.add_child(b)
	var pad := _padded(h_pad, v_pad)
	pad.add_child(content)
	_pass_clicks(pad)
	if disabled:
		pad.modulate.a = 0.4
	holder.add_child(pad)
	parent.add_child(holder)
	return b


func _pass_clicks(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_pass_clicks(c)


# --- Game output ------------------------------------------------------------

## For a tool that tries a pack (`--trace FILE`): writes down which passages
## the stories played, when there are new ones.
var _trace_written := -1

func _write_trace() -> void:
	if launch.trace == "" or game == null or game.played_count == _trace_written:
		return
	_trace_written = game.played_count
	var file := FileAccess.open(launch.trace, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"count": game.played_count, "played": game.played}))


func _drain() -> void:
	_write_trace()
	var waiting := false
	for e in game.take_output():
		match e.type:
			"title":
				scene_creature = str(e.get("creature", ""))
				_begin_scene(e.text, e.get("character", ""), e.get("image", ""))
			"paragraph":
				_page_text(_bbcode(e.spans), TextTemplate.plain(e.spans))
			"notice":
				# In a scene the note belongs on the page; outside one it is a toast.
				if mode == "location" and game.runner.status == "idle":
					_toast(e.text)
					_log("note", e.text)
				else:
					_page_note(e.text, FsTheme.GOOD)
			"roll":
				_page_note(e.text, FsTheme.INFO)
			"combat":
				_show_combat(e)
				waiting = true
			"image":
				_ensure_page()
				_set_scene_image(str(e.image))
			"choices":
				_page_choices(e)
				waiting = true
			"input":
				_page_input(e)
				waiting = true
			"page_break":
				_page_continue(func(): _continue())
				waiting = true
			"location":
				location_view = e
			"scene_end":
				pass
			"ending":
				# A sentence saying why the game ended ("You survived until the rescue came.");
				# an ending's ID says nothing itself: its epilogue follows.
				var ending: String = str(e.ending)
				if " " in ending:
					_page_text(_esc(ending), ending)
			"game_over":
				_page_text("[b]Game over[/b]", "Game over")
				_page_continue(func(): _show_title())
				waiting = true
	if game.runner.status == "idle":
		if pending_import != "" and not waiting:
			_import_now()
			return
		if mode in ["scene", "moment"] and not page_new and not waiting:
			# Text produced outside a scene (exploring, travelling, resting):
			# show it as a moment the player acknowledges, then the location.
			mode = "moment"
			_page_continue(_finish_moment)
		elif mode != "moment" or page_new:
			_show_location()
	# Outside a titled scene, "Now" names where the player is.
	if mode != "scene" and game.state.location != "":
		activity_label.text = "At %s" % game.save_summary().location
	_refresh_panels()
	_refresh_status()
	_maybe_autosave()


## Brings in the original game's export files chosen on the new-game screen,
## keeps a copy of the report beside the saves and shows it.
func _import_now() -> void:
	var folder := pending_import
	pending_import = ""
	var report := ImportSystem.run(game, folder)
	var file := FileAccess.open(launch.data_path("user://import-report.txt"), FileAccess.WRITE)
	if file != null:
		file.store_string(ImportSystem.report_text(report))
		file.close()
	game.runner.show_location()
	_drain()
	var view := get_viewport_rect().size
	ImportView.fill_report(_open_overlay("Earlier progress", true, Vector2(minf(1100, view.x - 60), minf(760, view.y - 60))), report)


func _esc(text: String) -> String:
	return text.replace("[", "[lb]")


func _bbcode(spans: Array) -> String:
	var out := ""
	for s in spans:
		var t := _esc(s.text)
		if s.bold:
			t = "[b]%s[/b]" % t
		if s.italic:
			t = "[i]%s[/i]" % t
		if s["class"] == "roll":
			t = "[color=#%s]%s[/color]" % [FsTheme.INFO.to_html(false), t]
		elif s["class"] == "warning":
			t = "[color=#%s]%s[/color]" % [FsTheme.BAD.to_html(false), t]
		out += t
	return out


func _clear_stage() -> void:
	for c in stage.get_children():
		c.queue_free()
	stage_box = VBoxContainer.new()
	stage_box.add_theme_constant_override("separation", 0)
	stage.add_child(stage_box)


# Location mode --------------------------------------------------------------

func _show_location() -> void:
	mode = "location"
	page_new = true
	_clear_stage()
	var e := location_view
	if e.is_empty():
		return
	var area: String = game.status_snapshot().region
	var banner := _banner(e.image, e.name, "%s  ·  %s" % [area, _time_text()] if area != "" else _time_text())
	# A soft plate keeps the links readable over any picture.
	var plate := PanelContainer.new()
	var plate_box := FsTheme.box(Color(FsTheme.SURFACE, 0.8), FsTheme.RADIUS, Color.TRANSPARENT, 10)
	plate_box.content_margin_top = 4
	plate_box.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", plate_box)
	plate.anchor_left = 1.0
	plate.anchor_right = 1.0
	plate.offset_left = -16
	plate.offset_right = -16
	plate.offset_top = 12
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 12)
	_image_links(links, "location", str(e.id), _has_picture(str(e.image)))
	plate.add_child(links)
	banner.add_child(plate)
	stage_box.add_child(banner)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stage_box.add_child(scroll)
	var pad := _reading_pad(scroll, 28)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_child(body)
	for p in e.description:
		body.add_child(_rich(_bbcode(p)))
		_log("text", TextTemplate.plain(p))
	if not e.people.is_empty():
		body.add_child(_gap(4))
		body.add_child(FsTheme.section("People here"))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 12)
		for p in e.people:
			row.add_child(_person_card(p))
		body.add_child(row)
	if not e.items.is_empty():
		body.add_child(_gap(4))
		body.add_child(FsTheme.section("On the ground"))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 12)
		for it in e.items:
			row.add_child(_item_card(it))
		var total := 0
		for it in e.items:
			total += int(it.get("count", 1))
		if total > 1:
			var all := Button.new()
			all.text = "Take all"
			_button_icon(all, "take")
			all.pressed.connect(func(): _act("take_all", ""))
			row.add_child(all)
		body.add_child(row)
	activity_label.text = "At %s" % e.name


func _banner(image_id: String, heading: String, subtitle: String) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 250)
	holder.clip_contents = true
	var tex := TextureRect.new()
	tex.texture = _image_or_placeholder(image_id, heading)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.add_child(tex)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(FsTheme.SURFACE, 0.0))
	g.set_color(1, Color(FsTheme.SURFACE, 1.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0.35)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holder.add_child(shade)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	text.offset_left = READING_SIDE
	text.offset_top = -84
	text.offset_bottom = -12
	text.add_child(FsTheme.heading(subtitle, 13, FsTheme.ACCENT))
	text.add_child(FsTheme.title(heading, 36))
	holder.add_child(text)
	var artist := game.content.get_def("image", image_id) if game != null and image_id != "" else null
	if artist != null and artist.fields.has("artist"):
		var credit := _plain_label("Art: " + artist.fields["artist"].value, 13, Color(FsTheme.TEXT, 0.5))
		credit.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		credit.offset_left = -400
		credit.offset_top = -34
		credit.offset_right = -20
		credit.offset_bottom = -12
		credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		credit.clip_text = true
		credit.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		holder.add_child(credit)
	return holder


func _person_card(p: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	row.add_child(_avatar(p.name, 52, p.get("image", "")))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(FsTheme.title(p.name, 18))
	var buttons := HBoxContainer.new()
	var id: String = p.id
	# Talk, then the character's other doings: its actions menu, giving an item, sex, scent and look.
	for spec in [["talk", "Talk", "talk"], ["actions", "Actions", "use"], ["give", "Give", "inventory"], ["sex", "Sex", "libido"],
			["smell", "Smell", "smell"], ["look", "Look", "character"]]:
		if not p.get(spec[0], false):
			continue
		var b := Button.new()
		b.text = spec[1]
		_button_icon(b, spec[2])
		var act: String = spec[0]
		b.pressed.connect(func(): _act(act, id))
		buttons.add_child(b)
	if p.get("companion", false) or p.get("tamed", false):
		# A companion following the player can be sent away; a tamed one asked along.
		var following: bool = p.get("companion", false)
		var b := Button.new()
		b.text = "Dismiss" if following else "Summon"
		_button_icon(b, "travel" if following else "character")
		var action := "dismiss" if following else "summon"
		b.pressed.connect(func(): _act(action, id))
		buttons.add_child(b)
	v.add_child(buttons)
	row.add_child(v)
	return card


func _item_card(it: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	row.add_child(_item_icon(str(it.id), 32))
	var count := int(it.get("count", 1))
	row.add_child(_plain_label(it.name.capitalize() + ("  ×%d" % count if count > 1 else ""), 17, FsTheme.TEXT))
	var b := Button.new()
	b.text = "Take"
	_button_icon(b, "take")
	var id: String = it.id
	b.pressed.connect(func(): _act("take", id))
	row.add_child(b)
	return card


## An item's picture, or a line icon when it has none: clothing by the slot it is
## worn on, weapons by type, anything else by category.
func _item_icon(id: String, size: int) -> Control:
	var tex := _pack_image(game.content.image_of("item", id))
	if tex == null:
		var category := game.content.typed_value("item", id, "category", "other").to_lower()
		var name := category
		var chosen := game.content.typed_value("item", id, "icon")
		if chosen != "" and _icon(chosen) != null:
			name = chosen  # the item names one of the interface's icons ("icon: milk")
		elif category == "clothing" and _icon("clothing_" + ItemSystem.gear(game, id, "slot")) != null:
			name = "clothing_" + ItemSystem.gear(game, id, "slot")
		elif category == "weapon":
			name = "weapon_" + ItemSystem.arm(game, id, "type", "melee")
		return _icon_view(name if _icon(name) != null else "other", size, FsTheme.TEXT_DIM)
	var view := TextureRect.new()
	view.texture = tex
	view.custom_minimum_size = Vector2(size, size)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.size_flags_vertical = SIZE_SHRINK_CENTER
	return view


func _avatar(name: String, size: int, image_id: String = "") -> Control:
	var texture := _pack_image(image_id)
	if texture != null:
		var portrait := TextureRect.new()
		portrait.texture = texture
		portrait.custom_minimum_size = Vector2(size, size)
		portrait.size_flags_vertical = SIZE_SHRINK_CENTER
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var mask := ShaderMaterial.new()
		mask.shader = PORTRAIT_MASK
		portrait.material = mask
		portrait.tooltip_text = name
		var credit := game.content.typed_value("image", image_id, "artist")
		if credit != "":
			portrait.tooltip_text += "\nArt: " + credit
		return portrait
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(size, size)
	panel.size_flags_vertical = SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", FsTheme.box(FsTheme.SURFACE_3, FsTheme.RADIUS, Color.TRANSPARENT, 0))
	panel.tooltip_text = name
	var figure := _icon_view("character", int(size * 0.5), FsTheme.TEXT_FAINT)
	figure.size_flags_horizontal = SIZE_SHRINK_CENTER
	panel.add_child(figure)
	return panel


# Scene mode -----------------------------------------------------------------

func _begin_scene(heading: String, character: String = "", image: String = "") -> void:
	mode = "scene"
	scene_title = heading
	scene_image = image
	scene_character = character
	_log("title", heading)
	activity_label.text = heading
	_new_page()


func _new_page() -> void:
	_clear_stage()
	page_new = false
	var header := _padded(READING_SIDE, 22)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 18)
	header.add_child(hrow)
	var title: String = scene_title if scene_title != "" else location_view.get("name", "")
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_vertical = SIZE_SHRINK_CENTER
	tv.add_child(FsTheme.heading(location_view.get("name", ""), 13, FsTheme.ACCENT))
	tv.add_child(FsTheme.title(title, 29))
	hrow.add_child(tv)
	stage_box.add_child(header)
	stage_box.add_child(FsTheme.rule())
	var content := HBoxContainer.new()
	content.size_flags_vertical = SIZE_EXPAND_FILL
	stage_box.add_child(content)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var pad := _reading_pad(scroll, 26)
	page_box = VBoxContainer.new()
	page_box.add_theme_constant_override("separation", 16)
	page_box.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_child(page_box)
	content.add_child(_scene_plate())
	_set_scene_image(scene_image)
	# A page longer than its window says so, and one click (or Space) reads on.
	page_scroll = scroll
	more_hint = Button.new()
	more_hint.text = "More below  ▾"
	more_hint.tooltip_text = "This page goes on: scroll down, click here or press Space"
	more_hint.visible = false
	more_hint.focus_mode = FOCUS_NONE
	more_hint.add_theme_font_size_override("font_size", 14)
	more_hint.add_theme_color_override("font_color", FsTheme.ACCENT)
	more_hint.add_theme_stylebox_override("normal", FsTheme.box(FsTheme.recede(FsTheme.ACCENT_DIM, 0.55), 0, Color.TRANSPARENT, 5))
	more_hint.pressed.connect(_page_down)
	stage_box.add_child(more_hint)
	scroll.get_v_scroll_bar().changed.connect(_update_more_hint)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: _update_more_hint())
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 6)
	var cpad := _padded(READING_SIDE, 20)
	cpad.size_flags_horizontal = SIZE_EXPAND_FILL
	cpad.add_child(choices_box)
	# The choices take the height they need, up to a share of the stage; beyond it they scroll.
	choices_scroll = ScrollContainer.new()
	choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	choices_scroll.add_child(cpad)
	stage_box.add_child(choices_scroll)
	cpad.minimum_size_changed.connect(_fit_choices)
	if not stage.resized.is_connected(_fit_choices):
		stage.resized.connect(_fit_choices)
	page_box.modulate.a = 0.0
	create_tween().tween_property(page_box, "modulate:a", 1.0, 0.25)


## Whether the page's text goes on below what its window shows.
func _more_below() -> bool:
	if page_scroll == null or not is_instance_valid(page_scroll):
		return false
	var bar := page_scroll.get_v_scroll_bar()
	return bar.max_value - bar.page - bar.value > 8.0


func _update_more_hint() -> void:
	if more_hint != null and is_instance_valid(more_hint):
		more_hint.visible = _more_below()


## Reads on: the page moves down by most of its window.
func _page_down() -> void:
	if page_scroll == null or not is_instance_valid(page_scroll):
		return
	var bar := page_scroll.get_v_scroll_bar()
	var target := minf(bar.value + bar.page * 0.85, bar.max_value - bar.page)
	create_tween().tween_property(page_scroll, "scroll_vertical", int(target), 0.18)


## Gives the choices under a scene the height they need, up to CHOICES_SHARE of the stage.
func _fit_choices() -> void:
	if choices_scroll == null or not is_instance_valid(choices_scroll) or choices_scroll.get_child_count() == 0:
		return
	var wanted: float = (choices_scroll.get_child(0) as Control).get_combined_minimum_size().y
	choices_scroll.custom_minimum_size.y = minf(wanted, stage.size.y * CHOICES_SHARE)


## The scene's picture, mounted like a print: a dark mat with a hairline
## edge and a soft shadow, top-aligned with the text, the artist below.
func _scene_plate() -> Control:
	var col := MarginContainer.new()
	col.add_theme_constant_override("margin_top", 28)
	col.add_theme_constant_override("margin_right", 32)
	col.add_theme_constant_override("margin_bottom", 16)
	# The picture takes the height the stage has left, never more: the plate
	# asks for little itself, and the frame is sized inside it to show the
	# whole picture (_fit_scene_art), so a tall picture cannot push the
	# choices below it off the screen.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(PLATE_WIDTH + 14, PLATE_MIN_HEIGHT)
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	holder.resized.connect(_fit_scene_art)
	col.add_child(holder)
	var frame := PanelContainer.new()
	var mat := FsTheme.box(FsTheme.BG, 3, FsTheme.BORDER, 7)
	mat.content_margin_top = 7
	mat.content_margin_bottom = 7
	mat.shadow_color = Color(0, 0, 0, 0.18 if FsTheme.light else 0.45)
	mat.shadow_size = 14
	mat.shadow_offset = Vector2(0, 4)
	frame.add_theme_stylebox_override("panel", mat)
	holder.add_child(frame)
	scene_frame = frame
	scene_art = TextureRect.new()
	scene_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scene_art.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	scene_art.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_open_picture(scene_art.texture, scene_credit.text))
	frame.add_child(scene_art)
	var caption := VBoxContainer.new()
	caption.add_theme_constant_override("separation", 8)
	holder.add_child(caption)
	scene_caption = caption
	scene_credit = FsTheme.heading("", 12, FsTheme.TEXT_FAINT)
	caption.add_child(scene_credit)
	scene_links = HBoxContainer.new()
	scene_links.add_theme_constant_override("separation", 12)
	caption.add_child(scene_links)
	scene_plate = col
	return col


## Sizes the scene's picture to what the plate has room for: the whole
## picture, as wide as the plate or as tall as the room left above the credit
## and the links, whichever comes first; the credit and links sit under it.
func _fit_scene_art() -> void:
	if scene_frame == null or not is_instance_valid(scene_frame) or not is_instance_valid(scene_caption):
		return
	var holder := scene_frame.get_parent() as Control
	var caption_size := scene_caption.get_combined_minimum_size()
	var texture := scene_art.texture
	var top := 0.0
	if texture != null and scene_frame.visible:
		var ratio := float(texture.get_height()) / maxf(1.0, float(texture.get_width()))
		var room := maxf(60.0, holder.size.y - 14.0 - caption_size.y - 8.0)
		var height := minf(PLATE_WIDTH * ratio, room)
		var width := minf(PLATE_WIDTH, height / ratio)
		scene_frame.size = Vector2(width + 14.0, height + 14.0)
		scene_frame.position = Vector2((holder.size.x - scene_frame.size.x) / 2.0, 0)
		top = scene_frame.size.y + 8.0
	# The credit and the links start under the picture's left edge.
	var left := scene_frame.position.x if texture != null and scene_frame.visible else 0.0
	scene_caption.position = Vector2(maxf(0.0, minf(left, holder.size.x - caption_size.x)), top)
	scene_caption.size = caption_size


func _set_scene_image(id: String) -> void:
	scene_image = id
	var texture := _pack_image(id)
	scene_art.texture = texture
	# Who the picture shows: the character talked to, or the creature met.
	var subject: Array = (["character", scene_character] if scene_character != "" and game.content.has(scene_character, "character")
		else ["creature", scene_creature] if scene_creature != "" else [])
	for child in scene_links.get_children():
		scene_links.remove_child(child)
		child.queue_free()
	if not subject.is_empty():
		_image_links(scene_links, subject[0], subject[1], texture != null)
	scene_plate.visible = texture != null or not subject.is_empty()
	scene_frame.visible = texture != null
	var artist := game.content.typed_value("image", id, "artist") if texture != null else ""
	scene_credit.text = ("Art  ·  " + artist).to_upper() if artist != "" else ""
	scene_art.tooltip_text = ("Art: %s. " % artist if artist != "" else "") + "Click to see the picture large."
	scene_credit.visible = artist != ""
	_fit_scene_art()


## A picture shown large over the game, whole, until it is clicked or Esc is pressed.
func _open_picture(texture: Texture2D, credit: String = "") -> void:
	if texture == null:
		return
	var view := get_viewport_rect().size
	var box := _open_overlay("Picture", true, Vector2(minf(1100, view.x - 60), view.y - 60))
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_vertical = SIZE_EXPAND_FILL
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = SIZE_EXPAND_FILL
	picture.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	picture.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_overlay())
	box.add_child(picture)
	if credit != "":
		overlay_footer.add_child(FsTheme.heading(credit, 12, FsTheme.TEXT_FAINT))


func _ensure_page() -> void:
	if mode == "location" or page_new or page_box == null or not is_instance_valid(page_box):
		if mode == "location":
			mode = "moment"
			scene_title = ""
			scene_image = ""
			scene_character = ""
		_new_page()


func _page_text(bb: String, plain: String) -> void:
	_ensure_page()
	page_box.add_child(_rich(bb))
	_log("text", plain)


func _page_note(text: String, color: Color) -> void:
	_ensure_page()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var tick := ColorRect.new()
	tick.color = color
	tick.custom_minimum_size = Vector2(3, 18)
	tick.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(tick)
	var l := FsTheme.label(text, 16, color)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	page_box.add_child(row)
	_log("note", text)


func _page_choices(e: Dictionary) -> void:
	_ensure_page()
	if e.get("title", "") != "":
		page_box.add_child(_plain_label(e.title, 16, FsTheme.TEXT_DIM))
	for c in choices_box.get_children():
		c.queue_free()
	var n := 0
	# A long list is set tighter, so more of it fits before it has to scroll.
	var many: bool = (e.options as Array).size() > 5
	choices_box.add_theme_constant_override("separation", 3 if many else 6)
	for o in e.options:
		n += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var key := FsTheme.keycap(str(n)) if n <= 9 else Control.new()
		key.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(key)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0 if many else 1)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(FsTheme.label(o.text, 16 if many else 17))
		if str(o.get("description", "")) != "":
			text.add_child(FsTheme.label(str(o.description), 13 if many else 14, FsTheme.TEXT_DIM))
		row.add_child(text)
		var index := n - 1
		_face_button(choices_box, row, func(): _choose(index), not o.enabled, 14, 5 if many else 11)
	choice_count = n
	page_new = true


## A typed answer (`~ ask`): a text box and OK; Enter also answers.
func _page_input(e: Dictionary) -> void:
	_ensure_page()
	if str(e.prompt) != "":
		page_box.add_child(_plain_label(e.prompt, 16, FsTheme.TEXT_DIM))
	for c in choices_box.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var field := LineEdit.new()
	var spin: SpinBox = null
	if e.get("number", false):
		# A number question: a number field within its bounds (the engine checks the answer too).
		spin = SpinBox.new()
		spin.step = 1
		spin.rounded = true
		spin.min_value = float(e.low) if e.get("low") != null else -1000000.0
		spin.max_value = float(e.high) if e.get("high") != null else 1000000.0
		spin.value = spin.min_value if e.get("low") != null else 0.0
		spin.custom_minimum_size = Vector2(200, 44)
		field = spin.get_line_edit()
		row.add_child(spin)
	else:
		field.text = str(e.get("value", ""))
		field.max_length = int(e.get("max", 40))
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		field.custom_minimum_size = Vector2(0, 44)
		row.add_child(field)
	field.add_theme_font_size_override("font_size", 17)
	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(110, 44)
	ok.add_theme_font_override("font", FsTheme.strong_font())
	ok.add_theme_font_size_override("font_size", 17)
	row.add_child(ok)
	choices_box.add_child(row)
	var submit := func(_t = ""):
		if spin != null:
			spin.apply()  # the typed number, kept within the bounds
		if game.runner.enter_text(str(int(spin.value)) if spin != null else field.text):
			_drain()
	field.text_submitted.connect(submit)
	ok.pressed.connect(submit)
	field.grab_focus.call_deferred()
	page_new = true


func _page_continue(callback: Callable) -> void:
	_ensure_page()
	for c in choices_box.get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(FsTheme.title("Continue", 17))
	row.add_child(FsTheme.keycap("Space"))
	# With the keyboard, Continue first reads on while the page has more below; a click always continues.
	var go := func() -> void:
		if _more_below() and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)):
			_page_down()
		else:
			callback.call()
	var b := _face_button(choices_box, row, go, false, 14, 12)
	b.add_theme_stylebox_override("normal", FsTheme.box(FsTheme.recede(FsTheme.ACCENT_DIM, 0.25)))
	b.add_theme_stylebox_override("hover", FsTheme.edged(FsTheme.ACCENT_DIM, FsTheme.ACCENT))
	b.grab_focus.call_deferred()
	page_new = true


func _rich(bb: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = true
	r.add_theme_constant_override("line_separation", 3)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.text = bb
	return r


## Padding for story text, with its left edge in line with the heading.
## The text takes the stage's full width; a scene picture sits beside it.
func _reading_pad(scroll: ScrollContainer, v: int) -> MarginContainer:
	var pad := _padded(READING_SIDE, v)
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(pad)
	return pad


func _padded(h: int, v: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", v)
	m.add_theme_constant_override("margin_bottom", v)
	return m


# Panels ---------------------------------------------------------------------

func _refresh_panels() -> void:
	var busy := game.runner.status != "idle" or mode == "moment"
	for box in [nav_extra, nav_links, actions_box]:
		for c in box.get_children():
			c.queue_free()
	var e := location_view
	var exits := {}
	for x in e.get("exits", []):
		exits[x.direction] = x
	# Exits in compass order, then the vertical and in/out ones.
	var order: Array = EXIT_ORDER.filter(func(d): return exits.has(d))
	order.append_array(exits.keys().filter(func(d): return d not in EXIT_ORDER))
	for dir: String in order:
		_exit_row(dir, exits[dir], busy)
	if exits.is_empty():
		nav_extra.add_child(FsTheme.label("No way out from here.", 15, FsTheme.TEXT_FAINT))
	var travel := game.travel_destinations()
	if not travel.is_empty():
		var t := _link_button(nav_links, "Fast travel", "travel", str(travel.size()), _open_travel, busy)
		t.tooltip_text = "Travel to a place you have found (%d)." % travel.size()
	_link_button(nav_links, "Map", "map", "M", _open_map, false)
	for a in e.get("actions", []):
		_action_tile(a.id, busy, str(a.get("label", "")), str(a.get("arg", "")), str(a.get("description", "")))
		if a.id == "wait" and e.get("smell", false):
			_action_tile("smell_place", busy)  # the place's scents, after Wait
	if e.get("actions", []).is_empty():
		actions_box.add_child(FsTheme.label("Nothing to do here right now.", 15, FsTheme.TEXT_FAINT))
	nav_panel.modulate.a = 0.45 if busy else 1.0
	actions_panel.modulate.a = 0.45 if busy else 1.0
	_refresh_quickbars()


## One exit: its direction as a tag, then where it leads.
func _exit_row(dir: String, exit: Dictionary, busy: bool) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var tag := FsTheme.heading(_dir_short(dir), 14, FsTheme.ACCENT)
	tag.custom_minimum_size = Vector2(44, 0)
	row.add_child(tag)
	var name := _plain_label(("%s (explore)" % exit.name) if exit.get("explore", false) else exit.name, 17, FsTheme.TEXT)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	row.add_child(name)
	var b := _face_button(nav_extra, row, func(): _act("go", dir), busy or not exit.get("enabled", true), 14, 9)
	b.tooltip_text = "%s to %s" % [dir.capitalize(), exit.name]
	return b


## A small secondary button below the exits.
func _link_button(parent: Control, text: String, icon: String, hint: String, pressed: Callable, disabled: bool) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_icon_view(icon, 16, FsTheme.TEXT_DIM))
	row.add_child(_plain_label(text, 15, FsTheme.TEXT_DIM))
	if hint != "":
		row.add_child(FsTheme.keycap(hint))
	var b := _face_button(parent, row, pressed, disabled, 10, 7)
	(b.get_parent() as Control).size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT, FsTheme.RADIUS, FsTheme.BORDER))
	return b


func _dir_short(dir: String) -> String:
	return {"north": "N", "south": "S", "east": "E", "west": "W", "northeast": "NE", "northwest": "NW",
		"southeast": "SE", "southwest": "SW", "up": "Up", "down": "Down", "inside": "In",
		"outside": "Out"}.get(dir, dir.capitalize())


func _action_tile(id: String, busy: bool, label: String = "", arg: String = "", description: String = "") -> Button:
	var info: Array = ACTION_INFO.get(id, [id.capitalize(), "", ""]).duplicate()
	if id in ["actions", "shop", "command", "storage"] and label != "":
		info[0] = label  # the menu's own title, or the command's name
	if id == "command":
		info[1] = description
	if id == "hunt" and HuntSystem.by_name(game):
		info[1] = "Look for a creature, a place or an event by name."
	var icon_name := id if _icon(id) != null else ("smell" if id == "smell_place" else ("inventory" if id == "storage" else "use"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var icon := _icon_view(icon_name, 22, FsTheme.ACCENT)
	icon.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 1)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.title(info[0], 17))
	if info[1] != "":
		text.add_child(FsTheme.label(info[1], 14, FsTheme.TEXT_DIM))
	row.add_child(text)
	if info[2] != "":
		var cost := FsTheme.heading(info[2], 12, FsTheme.TEXT_FAINT)
		cost.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(cost)
	var pressed: Callable = _open_hunt if id == "hunt" else (_open_storage.bind(arg) if id == "storage" else func(): _act(id, arg))
	return _face_button(actions_box, row, pressed, busy, 14, 11)


func _time_text() -> String:
	var s := game.status_snapshot()
	return "Day %d, %s" % [s.day, s.time]


func _refresh_status() -> void:
	var s := game.status_snapshot()
	status_place.text = s.location
	status_time.text = "%s  ·  %s" % [s.region, _time_text()] if str(s.region) != "" else _time_text()
	status_sleep.text = s.sleep
	status_sleep.visible = s.sleep != ""
	var st: Dictionary = s.stats
	var bar := game.status_bar()
	var keys: Array = bar.meters.map(func(m): return m.key)
	if keys != meters_keys:
		for c in meters_row.get_children():
			c.queue_free()
		meters.clear()
		for m in bar.meters:
			meters_row.add_child(_meter(m.key, m.label))
		meters_keys = keys
	for m in bar.meters:
		_set_meter(m.key, int(m.value), int(m.max))
	# Experience against what the next level needs, as the original's status line ("XP: 3/10").
	level_label.text = "Level %d  ·  XP %d/%d" % [int(st.level), int(st.xp), int(bar.xp_needed)] if int(bar.xp_needed) > 0 \
		else "Level %d  ·  XP %d" % [int(st.level), int(st.xp)]
	status_shows.text = "  ·  ".join(PackedStringArray(bar.shows.map(func(r): return "%s %s" % [r.label, r.text])))
	status_shows.visible = not bar.shows.is_empty()
	money_box.visible = bar.currency != ""
	money_label.text = "%d %s" % [int(bar.money), bar.currency]
	var tracked := ""
	for q in game.quest_list():
		if not q.done:
			tracked = "%s\n%s" % [q.name, q.journal]
			break
	quest_label.text = tracked if tracked != "" else "No open quests."
	mini_map.data = game.map_data()
	mini_map.background = _pack_image(str(mini_map.data.image), true, true) if str(mini_map.data.image) != "" else null
	mini_map.queue_redraw()


func _set_meter(key: String, v: int, maxv: int) -> void:
	meters[key].bar.max_value = maxv
	meters[key].bar.value = v
	meters[key].num.text = "%d/%d" % [v, maxv] if key == "hp" else str(v)


## A content picture by its image ID (null if none). The game's pictures follow the
## Display settings: Pictures hidden, or an artist hidden, shows none (the original's
## graphics setting and artist blocking); `art: false` for the menu's own branding.
## `cover` for a picture that fills the window behind something (a map, the menu):
## it is kept large enough to cover the screen.
func _pack_image(id: String, art: bool = true, cover: bool = false) -> Texture2D:
	if art and not _picture_allowed(id):
		return null
	if pictures.has(id, cover):
		return pictures.texture(id, "", cover)
	return pictures.texture(id, db.image_file(id) if db != null else "", cover)


## Whether a picture would be shown for this image ID, without loading it.
func _has_picture(id: String) -> bool:
	return id != "" and db != null and _picture_allowed(id) and db.image_file(id) != ""


## The pixels of the largest screen: no view can show a picture larger than that.
func _largest_screen() -> Vector2i:
	var largest := Vector2i.ZERO
	for i in DisplayServer.get_screen_count():
		var screen := DisplayServer.screen_get_size(i)
		largest = Vector2i(maxi(largest.x, screen.x), maxi(largest.y, screen.y))
	return largest


## Whether a picture may be shown: pictures are on and its artist is not hidden.
func _picture_allowed(id: String) -> bool:
	if not bool(prefs.get_value("display", "pictures", true)):
		return false
	if db == null or id == "":
		return true
	var artist := db.typed_value("image", id, "artist")
	return artist == "" or artist not in Array(prefs.get_value("display", "hidden_artists", []))


## The artists of the game's pictures, sorted without regard to case.
func _artists() -> Array:
	var seen := {}
	for a: Dictionary in db.credits().art:
		seen[str(a.artist)] = true
	var names: Array = seen.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	return names


## Settings' list of artists: switched off, an artist's pictures are not shown.
func _open_artists() -> void:
	var box := _open_overlay("Artists")
	box.add_child(FsTheme.label("Switch an artist off to hide their pictures. Remembered for every game.", 15, FsTheme.TEXT_DIM))
	var back := Button.new()
	back.text = "Back to Settings"
	back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	back.pressed.connect(_open_settings)
	box.add_child(back)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	box.add_child(grid)
	for artist: String in _artists():
		var toggle := CheckButton.new()
		toggle.text = artist
		toggle.button_pressed = artist not in Array(prefs.get_value("display", "hidden_artists", []))
		toggle.toggled.connect(func(on: bool):
			var hidden: Array = Array(prefs.get_value("display", "hidden_artists", [])).duplicate()
			if on:
				hidden.erase(artist)
			elif artist not in hidden:
				hidden.append(artist)
			prefs.set_value("display", "hidden_artists", hidden)
			if shot_path == "":
				prefs.save(prefs_path)
			_refresh_pictures(false))
		grid.add_child(toggle)


## Small links under a picture: "Add image" (or "Change image") to use a
## picture of the player's own, and "Remove my image" while theirs is shown.
func _image_links(row: HBoxContainer, type: String, id: String, has_picture: bool) -> void:
	var mine := PlayerArt.has_image(db, type, id) and PlayerArt.PACK_ID not in db.art_off
	row.add_child(_small_link("Change image" if has_picture else "Add image", func(): _choose_picture(type, id)))
	if mine:
		row.add_child(_small_link("Remove my image", func():
			PlayerArt.remove(db, player_packs_path, type, id)
			_refresh_pictures()))


func _small_link(text: String, pressed: Callable) -> LinkButton:
	var link := LinkButton.new()
	link.text = text
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.add_theme_font_size_override("font_size", 13)
	link.add_theme_color_override("font_color", FsTheme.TEXT_DIM)
	link.add_theme_color_override("font_hover_color", FsTheme.ACCENT)
	link.pressed.connect(pressed)
	return link


## A file chooser for a picture of the player's own; it is copied into their
## own art pack and shown at once.
func _choose_picture(type: String, id: String) -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	dialog.title = "Choose a picture"
	dialog.use_native_dialog = true
	add_child(dialog)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		var problem := PlayerArt.add(db, player_packs_path, type, id, path)
		if problem != "":
			_toast(problem)
			return
		if PlayerArt.PACK_ID in db.art_off:
			db.art_off.erase(PlayerArt.PACK_ID)  # adding a picture switches the player's own pack back on
			_save_art_prefs()
		_refresh_pictures())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)


## Shows changed pictures at once (a picture added or removed, an art pack switched).
func _refresh_pictures(reopen_inventory: bool = true) -> void:
	pictures.clear()
	if game == null:
		return
	if reopen_inventory and overlay != null and inv_selected != "":
		_open_inventory()
	if mode == "location" and not location_view.is_empty():
		location_view.image = game.content.image_of("location", game.state.location)
		_show_location()
	elif mode in ["scene", "moment"] and scene_art != null and is_instance_valid(scene_art):
		if scene_character != "" and game.content.has(scene_character, "character"):
			_set_scene_image(game.character_image(scene_character))
		elif scene_creature != "":
			_set_scene_image(game.creature_field(scene_creature, "image"))
		else:
			_set_scene_image(scene_image)
	if mini_map != null:
		_refresh_status()


func _image_or_placeholder(id: String, name: String) -> Texture2D:
	var texture := _pack_image(id, true, true)  # a banner fills its box with the picture
	if texture != null:
		return texture
	# A soft gradient derived from the name, until real art exists.
	var h := float(abs(hash(name)) % 360) / 360.0
	var g := Gradient.new()
	if FsTheme.light:  # pale washes on paper
		g.set_color(0, Color.from_hsv(h, 0.22, 0.86))
		g.set_color(1, Color.from_hsv(fmod(h + 0.12, 1.0), 0.30, 0.70))
	else:
		g.set_color(0, Color.from_hsv(h, 0.45, 0.34))
		g.set_color(1, Color.from_hsv(fmod(h + 0.12, 1.0), 0.55, 0.12))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(1, 1)
	t.width = 1200
	t.height = 300
	return t


func _icon(name: String) -> Texture2D:
	if icon_cache.has(name):
		return icon_cache[name]
	for ext in ["png", "svg"]:
		var path := "res://ui/icons/%s.%s" % [name, ext]
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			icon_cache[name] = texture
			return texture
	return null


func _button_icon(button: Button, name: String, size: int = 20) -> void:
	button.icon = _icon(name)
	button.add_theme_constant_override("icon_max_width", size)
	button.add_theme_constant_override("h_separation", 8)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var tint: Color = {"normal": FsTheme.TEXT_DIM, "disabled": FsTheme.TEXT_FAINT}.get(state, FsTheme.ACCENT)
		button.add_theme_color_override("icon_" + state + "_color", tint)


func _icon_view(name: String, size: int, tint: Color) -> TextureRect:
	var view := TextureRect.new()
	view.texture = _icon(name)
	view.custom_minimum_size = Vector2(size, size)
	view.size_flags_vertical = SIZE_SHRINK_CENTER
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.modulate = tint
	return view


func _with_icon(name: String, label: Label, tint: Color = FsTheme.ACCENT) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon_view(name, 18, tint))
	row.add_child(label)
	return row


func _toast(text: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FsTheme.edged(FsTheme.SURFACE_3, FsTheme.ACCENT))
	card.add_child(FsTheme.label(text, 15, FsTheme.TEXT))
	toast_box.add_child(card)
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(card, "modulate:a", 0.0, 0.6)
	tw.tween_callback(card.queue_free)


func _log(kind: String, text: String) -> void:
	history.append({"kind": kind, "text": text})
	if history.size() > 2000:
		history = history.slice(history.size() - 2000)


func _show_errors(errors: Array) -> void:
	_clear_stage()
	var pad := _padded(32, 24)
	var box := VBoxContainer.new()
	pad.add_child(box)
	stage_box.add_child(pad)
	box.add_child(FsTheme.label("The content has errors and cannot be played:", 20, FsTheme.BAD))
	for d in errors:
		box.add_child(FsTheme.label("%s:%d  %s" % [str(d.path).get_file(), d.line, d.message], 15, FsTheme.TEXT_DIM))


# --- Input ------------------------------------------------------------------

func _choose(index: int) -> void:
	if game.runner.choose(index):
		_drain()


func _continue() -> void:
	if game.runner.proceed():
		_drain()


func _finish_moment() -> void:
	_show_location()
	_refresh_panels()


func _act(action: String, arg: String) -> void:
	if game.runner.status != "idle":
		return
	game.runner.act(action, arg)
	_drain() # A failed attempt can still produce notices or scheduled scenes.


func _on_map_place(id: String) -> void:
	_act("travel", id)


func _unhandled_input(event: InputEvent) -> void:
	if db == null or not (event is InputEventKey and event.pressed and not event.echo):
		return  # no key does anything before the interface is built (a browser game fetches its content first)
	var key: int = event.keycode
	if overlay != null:
		if key == KEY_ESCAPE:
			_close_overlay()
		elif new_game != null and is_instance_valid(new_game) and new_game.is_visible_in_tree():
			if new_game.handle_key(key):
				get_viewport().set_input_as_handled()
		return
	if game == null or (title != null and title.visible):
		return
	var slot := QuickbarView.slot_of_key((event as InputEventKey).physical_keycode) if _shift_only(event) else -1
	if slot >= 0:  # Shift+1 to Shift+0 use the quickbar's cells
		_quickbar_use(slot)
		get_viewport().set_input_as_handled()
		return
	if key == KEY_ESCAPE:
		_open_pause()
	elif key == KEY_F5:
		_quicksave()
	elif key == KEY_F9:
		_load_save(SaveStore.QUICKSAVE)
	elif key >= KEY_1 and key <= KEY_9 and game.runner.status == "choice":
		_choose(key - KEY_1)
	elif key == KEY_SPACE or key == KEY_ENTER:
		if _more_below() and mode in ["scene", "moment"]:
			_page_down()
		elif game.runner.status == "continue":
			_continue()
		elif mode == "moment":
			_finish_moment()
	elif key == KEY_I:
		_open_inventory()
	elif key == KEY_J:
		_open_journal()
	elif key == KEY_M:
		_open_map()
	elif key == KEY_C:
		_open_character()
	elif key == KEY_L:
		_open_log()
	elif key == KEY_H:
		_open_help()
	elif key == KEY_F3 and _debug_tools():
		_open_debug()


func _shift_only(event: InputEvent) -> bool:
	var k := event as InputEventKey
	return k != null and k.shift_pressed and not (k.ctrl_pressed or k.alt_pressed or k.meta_pressed)


# --- Overlays ---------------------------------------------------------------

## A window over the game. A touch or click beside it closes it, unless
## `outside_closes` is false (a window holding what the player has typed or chosen).
func _open_overlay(heading: String, closable: bool = true, size: Vector2 = Vector2(900, 600),
		outside_closes: bool = true) -> VBoxContainer:
	_close_overlay()
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(FsTheme.BG, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if outside_closes:
		dim.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: _close_overlay())
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FsTheme.box(FsTheme.SURFACE, FsTheme.RADIUS, FsTheme.BORDER, 28))
	card.custom_minimum_size = size
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)
	var head := HBoxContainer.new()
	var t := FsTheme.title(heading, 27)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(t)
	if closable:
		var row := HBoxContainer.new()
		row.add_child(_plain_label("Close", 15, FsTheme.TEXT_DIM))
		row.add_child(FsTheme.keycap("Esc"))
		var close := _face_button(head, row, _close_overlay, false, 10, 6)
		close.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT))
	box.add_child(head)
	box.add_child(FsTheme.rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	overlay_scroll = scroll
	overlay_footer = HBoxContainer.new()
	overlay_footer.add_theme_constant_override("separation", 10)
	box.add_child(overlay_footer)
	return content


func _close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


## The inventory: what is equipped on the left, the bag as a grid of
## slots in the middle, and the selected item with its actions on the right.
func _open_inventory() -> void:
	var view := get_viewport_rect().size
	var box := _open_overlay("Inventory", true, Vector2(minf(1240, view.x - 60), minf(780, view.y - 60)))
	var items := game.inventory_list()
	if items.filter(func(it): return it.id == inv_selected).is_empty():
		inv_selected = str(items[0].id) if not items.is_empty() else ""
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.custom_minimum_size = Vector2(0, minf(600, view.y - 300))
	box.add_child(body)
	body.add_child(_equipment_column(items))
	body.add_child(FsTheme.rule_v())
	body.add_child(_bag_column(items))
	body.add_child(FsTheme.rule_v())
	body.add_child(_item_details(items))
	# The quickbar sits in the footer, outside the scrolling part, so a tile can always be dragged to it.
	if _quickbar_shown():
		var tag := FsTheme.heading("Quickbar", 12, FsTheme.TEXT_FAINT)
		tag.size_flags_vertical = SIZE_SHRINK_CENTER
		overlay_footer.add_child(tag)
		overlay_footer.add_child(_new_quickbar(true))
	else:
		var spacer := Control.new()
		spacer.size_flags_horizontal = SIZE_EXPAND_FILL
		overlay_footer.add_child(spacer)
	if not items.is_empty():
		var everything := Button.new()
		everything.text = "Drop everything"
		everything.tooltip_text = "Drop all but your journal and the gear you are using."
		everything.disabled = game.runner.status != "idle"
		everything.pressed.connect(func():
			if everything.text == "Drop everything":
				everything.text = "Confirm: drop everything"
				return
			_inventory_act("drop_everything", ""))
		everything.size_flags_vertical = SIZE_SHRINK_CENTER
		overlay_footer.add_child(everything)


func _select_item(id: String) -> void:
	inv_selected = id
	var scroll := inv_bag_scroll.scroll_vertical if is_instance_valid(inv_bag_scroll) else 0
	_open_inventory()
	_restore_scroll.call_deferred(inv_bag_scroll, scroll)


func _restore_scroll(scroll: ScrollContainer, value: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = value


func _equipment_column(items: Array) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(250, 0)
	col.add_theme_constant_override("separation", 3)
	col.add_child(FsTheme.section("Equipped"))
	col.add_child(_gap(4))
	var gear := game.gear_summary()
	var wielded: Array = items.filter(func(it): return it.wielded)
	_slot_row(col, "Weapon", wielded[0] if not wielded.is_empty() else {})
	var worn := {}
	for it: Dictionary in items:
		if it.worn:
			var slot: String = it.slot if it.slot not in ["", "none"] else "other"
			if not worn.has(slot):
				worn[slot] = []
			worn[slot].append(it)
	var slots: Array = SLOT_ORDER.duplicate()
	slots.append_array(worn.keys().filter(func(s): return s not in SLOT_ORDER))
	for slot: String in slots:
		if not worn.has(slot):
			_slot_row(col, slot, {})
		for it: Dictionary in worn.get(slot, []):
			_slot_row(col, slot, it)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(FsTheme.section("Load", FsTheme.BAD if gear.overburdened else FsTheme.TEXT_FAINT))
	var load_row := HBoxContainer.new()
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.max_value = maxi(1, int(gear.capacity))
	bar.value = mini(int(gear.weight), int(gear.capacity))
	bar.add_theme_stylebox_override("fill", FsTheme.box(FsTheme.BAD if gear.overburdened else FsTheme.ACCENT, 2, Color.TRANSPARENT, 0))
	load_row.add_child(bar)
	var weight := _plain_label("%d / %d lbs" % [gear.weight, gear.capacity], 14, FsTheme.BAD if gear.overburdened else FsTheme.TEXT)
	weight.add_theme_font_override("font", FsTheme.strong_font())
	load_row.add_child(weight)
	col.add_child(load_row)
	if gear.overburdened:
		col.add_child(FsTheme.label("Overburdened: you can't walk anywhere until you drop something.", 13, FsTheme.BAD))
	return col


## One equipment slot: its name, then what fills it or a dash.
func _slot_row(parent: Control, slot: String, it: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var tag := FsTheme.heading(slot, 12, FsTheme.TEXT_FAINT)
	tag.custom_minimum_size = Vector2(62, 0)
	row.add_child(tag)
	if it.is_empty():
		row.add_child(_plain_label("—", 15, FsTheme.TEXT_FAINT))
		var empty := _padded(12, 5)
		empty.add_child(row)
		parent.add_child(empty)
		return
	row.add_child(_item_icon(str(it.id), 20))
	var name := _plain_label(str(it.name).capitalize(), 15, FsTheme.TEXT)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	row.add_child(name)
	var id: String = it.id
	var b := _face_button(parent, row, func(): _select_item(id), false, 12, 5)
	b.tooltip_text = str(it.name).capitalize()
	b.add_theme_stylebox_override("normal", _selected_box() if id == inv_selected else FsTheme.box(FsTheme.SURFACE_2))


func _selected_box() -> StyleBoxFlat:
	var s := FsTheme.box(FsTheme.SURFACE_3, FsTheme.RADIUS, FsTheme.ACCENT)
	s.set_border_width_all(2)
	return s


func _bag_column(items: Array) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	for tab: Array in INVENTORY_TABS:
		var key: String = tab[0]
		var n := items.size() if key == "all" else items.filter(func(it): return it.section == key).size()
		if n == 0 and key != "all":
			continue
		var b := Button.new()
		b.text = "%s  %d" % [tab[1], n]
		b.add_theme_font_size_override("font_size", 15)
		var active := key == inv_filter
		b.add_theme_stylebox_override("normal", FsTheme.box(FsTheme.ACCENT_DIM if active else Color.TRANSPARENT, FsTheme.RADIUS,
			Color.TRANSPARENT if active else FsTheme.BORDER, 10))
		b.add_theme_color_override("font_color", FsTheme.TEXT if active else FsTheme.TEXT_DIM)
		b.pressed.connect(func():
			inv_filter = key
			_open_inventory())
		tabs.add_child(b)
	col.add_child(tabs)
	var shown: Array = items if inv_filter == "all" else items.filter(func(it): return it.section == inv_filter)
	if shown.is_empty() and inv_filter != "all":
		inv_filter = "all"
		shown = items
	inv_bag_scroll = ScrollContainer.new()
	inv_bag_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	inv_bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(inv_bag_scroll)
	var grid := GridContainer.new()
	grid.columns = BAG_COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	inv_bag_scroll.add_child(grid)
	for it: Dictionary in shown:
		_bag_tile(grid, it)
	# Empty slots fill the bag out to whole rows, at least four of them.
	var total := maxi(BAG_COLUMNS * 4, ceili(shown.size() / float(BAG_COLUMNS)) * BAG_COLUMNS)
	for _i in total - shown.size():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(BAG_TILE, BAG_TILE)
		empty.add_theme_stylebox_override("panel", FsTheme.box(Color(FsTheme.SURFACE_2, 0.4)))
		grid.add_child(empty)
	if items.is_empty():
		col.add_child(FsTheme.label("Your pack is empty.", 15, FsTheme.TEXT_DIM))
	return col


## A bag slot: the item's picture, how many, and whether it is in use.
func _bag_tile(grid: GridContainer, it: Dictionary) -> void:
	var face := Control.new()
	face.custom_minimum_size = Vector2(BAG_TILE - 8, BAG_TILE - 8)
	var icon := _item_icon(str(it.id), 52)
	icon.set_anchors_preset(PRESET_CENTER)
	icon.offset_left = -26
	icon.offset_top = -26
	icon.offset_right = 26
	icon.offset_bottom = 26
	face.add_child(icon)
	if int(it.count) > 1:
		var count := _plain_label("×%d" % it.count, 14, FsTheme.TEXT)
		count.add_theme_font_override("font", FsTheme.strong_font())
		count.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		count.grow_horizontal = GROW_DIRECTION_BEGIN
		count.grow_vertical = GROW_DIRECTION_BEGIN
		face.add_child(count)
	if it.worn or it.wielded:
		var tag := FsTheme.heading("Worn" if it.worn else "Held", 11, FsTheme.ACCENT)
		tag.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
		face.add_child(tag)
	var id: String = it.id
	var b := _face_button(grid, face, func(): _select_item(id), false, 4, 4)
	b.tooltip_text = str(it.name).capitalize()
	if _quickbar_shown() and not DisplayServer.is_touchscreen_available():
		# Drag it onto an empty quickbar cell. Under a finger a drag scrolls the bag
		# instead: there the item shown goes into the empty cell that is tapped.
		b.set_drag_forwarding(_bag_drag.bind(b, id), Callable(), Callable())
	if id == inv_selected:
		b.add_theme_stylebox_override("normal", _selected_box())
		b.add_theme_stylebox_override("hover", _selected_box())


## A bag tile picked up: what the quickbar's cells take.
func _bag_drag(_at: Vector2, tile: Control, id: String) -> Variant:
	tile.set_drag_preview(QuickbarView.drag_preview(_item_icon(id, QuickbarView.ICON)))
	return QuickbarView.drag_data(id)


func _item_details(items: Array) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(330, 0)
	col.add_theme_constant_override("separation", 8)
	var found: Array = items.filter(func(x): return x.id == inv_selected)
	if found.is_empty():
		col.add_child(FsTheme.label("Select an item to see what it is and what you can do with it.", 15, FsTheme.TEXT_FAINT))
		return col
	var it: Dictionary = found[0]
	var frame := PanelContainer.new()
	var mat := FsTheme.box(FsTheme.BG, 3, FsTheme.BORDER, 10)
	frame.add_theme_stylebox_override("panel", mat)
	frame.custom_minimum_size = Vector2(0, 104)
	var center := CenterContainer.new()
	center.add_child(_item_icon(str(it.id), 84))
	frame.add_child(center)
	col.add_child(frame)
	var item_links := HBoxContainer.new()
	item_links.add_theme_constant_override("separation", 12)
	_image_links(item_links, "item", str(it.id), _has_picture(game.content.image_of("item", str(it.id))))
	col.add_child(item_links)
	var name := FsTheme.title(str(it.name).capitalize(), 24)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name)
	var tags: PackedStringArray = [{"equipment": "Wearable", "armaments": "Weapon", "consumables": "Consumable"}.get(it.section, str(it.category).capitalize())]
	if it.slot not in ["", "none"]:
		tags.append(str(it.slot))
	if int(it.count) > 1:
		tags.append("×%d carried" % it.count)
	col.add_child(FsTheme.heading("  ·  ".join(tags), 12, FsTheme.ACCENT))
	if it.worn or it.wielded:
		col.add_child(FsTheme.label("Cursed: it won't come off." if it.cursed and it.worn else ("You are wearing this." if it.worn else "You have this in hand."),
			14, FsTheme.BAD if it.cursed and it.worn else FsTheme.GOOD))
	# Its numbers first, then its description; both scroll when long.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	inner.add_child(_item_stats(str(it.id)))
	var text := FsTheme.label(str(it.description), 15, FsTheme.TEXT_DIM)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	inner.add_child(text)
	scroll.add_child(inner)
	col.add_child(scroll)
	var id: String = it.id
	var idle: bool = game.runner.status == "idle"
	var main: Array = []
	if it.usable and not it.get("worn_by_use", false):  # gear worn by use: Wear and Take off use it
		main.append(["Use", "use", "use"])
	if it.wearable:
		main.append(["Take off", "remove", "clothing"] if it.worn else ["Wear", "wear", "clothing"])
	if it.weapon:
		main.append(["Put away", "unwield", "weapon"] if it.wielded else ["Wield", "wield", "weapon"])
	if it.purifiable:
		main.append(["Microwave", "purify", ""])
	for a: Array in main:
		var b := Button.new()
		b.text = a[0]
		if a[2] != "":
			_button_icon(b, a[2])
		# Cursed gear won't come off; with a `cursed text:` the button tries (and says why not).
		b.disabled = not idle or (a[1] == "remove" and it.cursed and not it.get("cursed_text", false) and not it.get("worn_by_use", false))
		if a[1] == "remove" and it.cursed:
			b.tooltip_text = "It won't come off."
		var action: String = a[1]
		b.pressed.connect(func(): _inventory_act(action, id))
		col.add_child(b)
	var minor: Array = [["Smell", "smell_item"]] if SmellSystem.can_smell(game, "item", id) else []
	minor.append(["Drop", "drop"])
	if it.count > 1:
		minor.append(["Drop all", "drop_all"])
	if not it.keep:
		minor.append(["Junk", "junk"])
		if it.count > 1:
			minor.append(["Junk all", "junk_all"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for a: Array in minor:
		var b := Button.new()
		b.text = a[0]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT, FsTheme.RADIUS, FsTheme.BORDER, 10))
		b.disabled = not idle
		var action: String = a[1]
		if action == "junk_all":
			b.pressed.connect(func():
				if b.text == "Junk all":
					b.text = "Confirm"
					return
				_inventory_act(action, id))
		else:
			b.pressed.connect(func(): _inventory_act(action, id))
		row.add_child(b)
	col.add_child(row)
	return col


## An item's numbers (ItemSystem.stats): a label, its value, and below it the
## difference to the gear in use, green when better and red when worse.
func _item_stats(id: String) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	for row: Dictionary in ItemSystem.stats(game, id):
		var tag := FsTheme.heading(str(row.label), 11, FsTheme.TEXT_FAINT)
		tag.custom_minimum_size = Vector2(96, 0)
		tag.size_flags_vertical = SIZE_SHRINK_BEGIN
		grid.add_child(tag)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		var better := int(row.better)
		var tone := FsTheme.TEXT if better == 0 or str(row.compare) != "" else (FsTheme.GOOD if better > 0 else FsTheme.BAD)
		var v := FsTheme.label(str(row.value), 14, tone)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_child(v)
		if str(row.compare) != "":
			var c := FsTheme.label(str(row.compare), 13, FsTheme.GOOD if better > 0 else FsTheme.BAD)
			c.size_flags_horizontal = SIZE_EXPAND_FILL
			cell.add_child(c)
		grid.add_child(cell)
	return grid


## Runs an inventory action and keeps the inventory open unless a scene started.
func _inventory_act(action: String, id: String) -> void:
	# Trying to take off cursed gear with a `cursed text:` tells why on the page, as a use does.
	var stuck: bool = action == "remove" and id in game.state.equipped and WorldSystem.cursed(game, id) and WorldSystem.has_cursed_text(game, id)
	stuck = stuck or (action in ["wear", "remove"] and ItemSystem.worn_by_use(game, id))  # its use plays on the page
	if action in ["use", "smell_item"] or stuck:
		_close_overlay()
		_act(action, id)
		return
	_act(action, id)
	if game.runner.status == "idle":
		_open_inventory()
	else:
		_close_overlay()


## The help topics the packs offer (HelpSystem): their titles on the left, the
## chosen topic's text on the right.
func _open_help(topic: String = "") -> void:
	if game == null:
		return
	var view := get_viewport_rect().size
	var box := _open_overlay("Help", true, Vector2(minf(1100, view.x - 60), minf(720, view.y - 60)))
	var topics := HelpSystem.topics(game)
	if topics.is_empty():
		box.add_child(FsTheme.label("The loaded content has no help topics.", 17, FsTheme.TEXT_DIM))
		return
	if topic != "":
		help_selected = topic
	if topics.filter(func(t): return t.id == help_selected).is_empty():
		help_selected = str(topics[0].id)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.custom_minimum_size = Vector2(0, minf(590, view.y - 210))
	body.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(body)
	# The titles and the text scroll on their own, so a long list stays beside the text.
	var list_scroll := ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.custom_minimum_size = Vector2(290, 0)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	list_scroll.add_child(list)
	for t: Dictionary in topics:
		var b := Button.new()
		b.text = str(t.title)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = t.id == help_selected
		b.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT))
		var id: String = t.id
		b.pressed.connect(func(): _open_help(id))
		list.add_child(b)
	body.add_child(list_scroll)
	body.add_child(FsTheme.rule_v())
	var text_scroll := ScrollContainer.new()
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 12)
	text_scroll.add_child(text)
	var chosen: Dictionary = topics.filter(func(t): return t.id == help_selected)[0]
	text.add_child(FsTheme.title(str(chosen.title), 22))
	for p in HelpSystem.text(game, help_selected):
		var r := _rich(_bbcode(p))
		r.add_theme_font_size_override("normal_font_size", 17)
		text.add_child(r)
	body.add_child(text_scroll)


## A storage here (StorageSystem): its description, then the player's pack and
## what is stored side by side, each item with buttons to move one or all.
func _open_storage(id: String) -> void:
	var view := get_viewport_rect().size
	var box := _open_overlay(StorageSystem.field(game, id, "name", id), true, Vector2(minf(1100, view.x - 60), minf(760, view.y - 60)))
	var about: Program = game.content.program("%s#description" % id, "storage")
	if about != null:
		for spans: Array in game.runner.render_paragraphs(about):
			box.add_child(FsTheme.label(TextTemplate.plain(spans), 15, FsTheme.TEXT_DIM))
	var idle: bool = game.runner.status == "idle"
	var pack: Array = game.inventory_list()
	pack.sort_custom(func(a, b): return str(a.name) < str(b.name))
	var stored := StorageSystem.list(game, id)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	cols.size_flags_vertical = SIZE_EXPAND_FILL
	cols.custom_minimum_size = Vector2(0, minf(460, view.y - 340))
	box.add_child(cols)
	var sides := [["Your pack", pack, [["Stash", "stash"], ["All", "stash_all"]], StorageSystem.text(game, id, "pack empty")],
		[StorageSystem.field(game, id, "name", id), stored, [["Retrieve", "retrieve"], ["All", "retrieve_all"]], StorageSystem.text(game, id, "empty")]]
	for i in sides.size():
		if i == 1:
			cols.add_child(FsTheme.rule_v())
		var side: Array = sides[i]
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		col.add_child(FsTheme.section(str(side[0])))
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 4)
		scroll.add_child(list)
		col.add_child(scroll)
		if (side[1] as Array).is_empty():
			list.add_child(FsTheme.label(str(side[3]), 15, FsTheme.TEXT_FAINT))
		for it: Dictionary in side[1]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(_item_icon(str(it.id), 26))
			var name := _plain_label("%s  ×%d" % [str(it.name).capitalize(), int(it.count)], 15, FsTheme.TEXT)
			name.size_flags_horizontal = SIZE_EXPAND_FILL
			name.clip_text = true
			name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.add_child(name)
			var why := StorageSystem.refusal(game, id, str(it.id)) if i == 0 else ""
			if why != "":
				# Kept or in use: the storage's own refusal instead of buttons.
				row.add_child(_plain_label(TextTemplate.plain(game.render(TextTemplate.compile(why))), 13, FsTheme.TEXT_FAINT))
			for b_spec: Array in ([] if why != "" else side[2]):
				if b_spec[1].ends_with("_all") and int(it.count) < 2:
					continue
				var b := Button.new()
				b.text = b_spec[0]
				b.add_theme_font_size_override("font_size", 14)
				b.disabled = not idle
				var action: String = b_spec[1]
				var arg := "%s:%s" % [id, it.id]
				b.pressed.connect(func(): _storage_act(id, action, arg))
				row.add_child(b)
			list.add_child(row)
		cols.add_child(col)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	overlay_footer.add_child(spacer)
	for spec: Array in [["Stash everything", "stash_everything", pack.is_empty()], ["Retrieve everything", "retrieve_everything", stored.is_empty()]]:
		var b := Button.new()
		b.text = spec[0]
		b.disabled = not idle or spec[2]
		var action: String = spec[1]
		b.pressed.connect(func(): _storage_act(id, action, id))
		overlay_footer.add_child(b)


func _storage_act(id: String, action: String, arg: String) -> void:
	_act(action, arg)
	if game.runner.status == "idle":
		_open_storage(id)
	else:
		_close_overlay()


func _open_journal() -> void:
	var box := _open_overlay("Journal")
	var quests := game.quest_list()
	if quests.is_empty():
		box.add_child(FsTheme.label("No quests yet. Talk to people to find out what they need.", 17, FsTheme.TEXT_DIM))
	for done in [false, true]:
		var list := quests.filter(func(q): return q.done == done)
		if list.is_empty():
			continue
		box.add_child(FsTheme.section("Completed" if done else "Open"))
		for q in list:
			var card := FsTheme.card(FsTheme.SURFACE_2, 14)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 4)
			card.add_child(v)
			v.add_child(FsTheme.label(q.name, 19, FsTheme.ACCENT if not done else FsTheme.TEXT_DIM))
			v.add_child(FsTheme.label(q.region, 13, FsTheme.TEXT_FAINT))
			v.add_child(FsTheme.label(q.journal, 16, FsTheme.TEXT))
			for h in q.history:
				if h != "":
					v.add_child(FsTheme.label("·  " + h, 14, FsTheme.TEXT_DIM))
			box.add_child(card)
	_journal_notes(box)


## The player's own notes (NotesSystem) at the back of the journal: the list by
## date with a button to cross each out, a box to write a new one, and a way to
## tear them all out.
func _journal_notes(box: VBoxContainer) -> void:
	if not NotesSystem.enabled(game):
		return
	box.add_child(FsTheme.section("Notes"))
	if not NotesSystem.available(game):
		var missing := NotesSystem.text(game, "missing")
		if missing != "":
			box.add_child(FsTheme.label(missing, 16, FsTheme.TEXT_FAINT))
		return
	var entries := NotesSystem.entries(game)
	var intro := NotesSystem.text(game, "browse" if not entries.is_empty() else "none")
	if intro != "":
		box.add_child(FsTheme.label(intro, 16, FsTheme.TEXT_DIM))
	for n: Dictionary in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var cross := Button.new()
		cross.text = NotesSystem.field(game, "cross out label", "Cross out")
		cross.add_theme_font_size_override("font_size", 14)
		cross.size_flags_vertical = SIZE_SHRINK_BEGIN
		var number: int = n.number
		cross.pressed.connect(func(): _note_done(NotesSystem.cross_out(game, number)))
		row.add_child(cross)
		var line := FsTheme.label("(%d) %s: %s" % [number, n.date, n.text], 16, FsTheme.TEXT)
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(line)
		box.add_child(row)
	var prompt := NotesSystem.text(game, "write")
	if prompt != "":
		box.add_child(FsTheme.label(prompt, 15, FsTheme.ACCENT))
	var write_row := HBoxContainer.new()
	write_row.add_theme_constant_override("separation", 10)
	var field := LineEdit.new()
	field.max_length = NotesSystem.longest(game)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	write_row.add_child(field)
	var write := Button.new()
	write.text = NotesSystem.field(game, "write label", "Write")
	_button_icon(write, "journal")
	var submit := func(_t: String = "") -> void:
		if NotesSystem.write(game, field.text):
			_note_done("")
	write.pressed.connect(submit)
	field.text_submitted.connect(submit)
	write_row.add_child(write)
	box.add_child(write_row)
	if not entries.is_empty():
		var tear := Button.new()
		var label := NotesSystem.field(game, "tear out label", "Tear out all notes")
		tear.text = label
		tear.size_flags_horizontal = SIZE_SHRINK_BEGIN
		tear.pressed.connect(func():
			if tear.text == label:
				tear.text = "Confirm: " + label.to_lower()
				return
			_note_done(NotesSystem.tear_out(game)))
		box.add_child(tear)


## After a note was written, crossed out or torn out: what the game says, and the journal again at its end.
func _note_done(said: String) -> void:
	if said != "":
		_toast(said)
	_open_journal()
	_restore_scroll.call_deferred(overlay_scroll, 1 << 20)


## The map of one group of places (the player's own by default), with a way
## back to the overview of all areas the player knows.
func _open_map(key: String = "") -> void:
	var data := game.map_data(key)
	var box := _open_overlay("Map", true, Vector2(900, 640))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var all := HBoxContainer.new()
	all.add_child(_plain_label("‹  All areas", 15, FsTheme.TEXT_DIM))
	var back := _face_button(head, all, _open_map_overview, false, 10, 6)
	back.add_theme_stylebox_override("normal", FsTheme.box(Color.TRANSPARENT, FsTheme.RADIUS, FsTheme.BORDER))
	var name := FsTheme.label(_area_name(str(data.name)), 18, FsTheme.TEXT_DIM)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(name)
	box.add_child(head)
	var view := MapView.new()
	view.data = data
	view.background = _pack_image(str(data.image), true, true) if str(data.image) != "" else null
	view.place_clicked.connect(func(id):
		_close_overlay()
		_on_map_place(id))
	# A large area scrolls rather than crowding its places together.
	var frame := ScrollContainer.new()
	frame.custom_minimum_size = Vector2(840, 450)
	view.custom_minimum_size = view.preferred_size(frame.custom_minimum_size, 64.0)
	frame.add_child(view)
	box.add_child(frame)
	_center_map_on_player.call_deferred(frame, view)
	box.add_child(FsTheme.label("Click a fast-travel point (◆) to travel there. Hover a place to see its name.", 14, FsTheme.TEXT_FAINT))


## Scrolls a large map so the player's place is in view, once it is drawn.
func _center_map_on_player(frame: ScrollContainer, view: Control) -> void:
	await RenderingServer.frame_post_draw
	if is_instance_valid(frame) and is_instance_valid(view):
		var at: Vector2 = view.get("current_point")
		frame.scroll_horizontal = int(at.x - frame.size.x / 2.0)
		frame.scroll_vertical = int(at.y - frame.size.y / 2.0)


## A map group's name, or a plain word for places outside any named area.
func _area_name(name: String) -> String:
	return name if name != "" else "Other places"


## Every area with a place the player knows; each opens its own map.
func _open_map_overview() -> void:
	var box := _open_overlay("Map", true, Vector2(900, 640))
	box.add_child(FsTheme.label("Areas you know. Choose one to see its places.", 15, FsTheme.TEXT_DIM))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for g: Dictionary in game.map_groups():
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.custom_minimum_size = Vector2(240, 0)
		var title := _plain_label(_area_name(str(g.name)), 18, FsTheme.ACCENT if g.current else FsTheme.TEXT)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.custom_minimum_size = Vector2(240, 0)
		v.add_child(title)
		var known := "%d of %d places known" % [int(g.known), int(g.places)]
		if int(g.fast_travel) > 0:
			known += "  ·  %d ◆" % int(g.fast_travel)
		v.add_child(_plain_label(known, 13, FsTheme.TEXT_FAINT))
		v.add_child(_plain_label("● You are here" if g.current else " ", 13, FsTheme.ACCENT))
		var key: String = g.id
		var b := _face_button(grid, v, func(): _open_map(key), false, 14, 10)
		b.add_theme_stylebox_override("normal", FsTheme.box(FsTheme.SURFACE_2, FsTheme.RADIUS,
			FsTheme.ACCENT if g.current else FsTheme.BORDER))


func _open_travel() -> void:
	var box := _open_overlay("Fast travel")
	box.add_child(FsTheme.label("Travelling takes 1 turn, and you may run into trouble on the way.", 15, FsTheme.TEXT_DIM))
	var region := ""
	for d in game.travel_destinations():
		if d.region != region:
			region = d.region
			box.add_child(FsTheme.section(region))
		var b := Button.new()
		b.text = d.name
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = d.id
		b.pressed.connect(func():
			_close_overlay()
			_act("travel", id))
		box.add_child(b)


## The character sheet: attributes, vitals and feats on the left, how the
## player looks in words in the middle, body parts and gear on the right.
func _open_character() -> void:
	var view := get_viewport_rect().size
	var box := _open_overlay(str(game.value("player.name")), true, Vector2(minf(1240, view.x - 60), minf(780, view.y - 60)))
	var s := game.status_snapshot()
	var st: Dictionary = s.stats
	var changed := BodySystem.view(game).any(func(p): return p.form_id != "human")
	var species := SurvivalSystem.species(game, "player") if changed else "human"
	var mind := SurvivalSystem.humanity_description(game).get_slice(".", 0)
	box.add_child(FsTheme.heading("Level %d  ·  %s  ·  %s" % [int(st.level), species, mind], 13, FsTheme.ACCENT))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.custom_minimum_size = Vector2(0, minf(620, view.y - 280))
	box.add_child(body)
	var left := ScrollContainer.new()
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.custom_minimum_size = Vector2(300, 0)
	var stats := _sheet_stats(s)
	stats.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_child(stats)
	body.add_child(left)
	body.add_child(FsTheme.rule_v())
	body.add_child(_sheet_appearance())
	body.add_child(FsTheme.rule_v())
	body.add_child(_sheet_body())


func _sheet_stats(s: Dictionary) -> Control:
	var st: Dictionary = s.stats
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(300, 0)
	col.add_theme_constant_override("separation", 8)
	col.add_child(FsTheme.section("Attributes"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var applied: Dictionary = game.applied_bonuses().attributes
	for k: String in ["strength", "dexterity", "stamina", "charisma", "intelligence", "perception"]:
		var v := int(st[k])
		var a: Dictionary = applied[k]
		var raised := v - int(a.base)  # what active conditions add now (Well Rested, a drink ...)
		var block := PanelContainer.new()
		block.add_theme_stylebox_override("panel", FsTheme.box(FsTheme.SURFACE_2, FsTheme.RADIUS,
			Color.TRANSPARENT if raised == 0 else FsTheme.recede(FsTheme.GOOD if raised > 0 else FsTheme.BAD, 0.5), 10))
		block.size_flags_horizontal = SIZE_EXPAND_FILL
		var tip := "%s %d (modifier %+d)" % [k.capitalize(), v, (v - 10) / 2]
		for src: Dictionary in a.sources:
			tip += "\n%s from %s" % [src.delta, src.name]
		if raised != 0:
			tip += "\nWithout them: %d" % int(a.base)
		block.tooltip_text = tip
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 0)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		var abbr := FsTheme.heading(k.substr(0, 3), 12, FsTheme.TEXT_FAINT)
		abbr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(abbr)
		var num := FsTheme.title(str(v), 28, FsTheme.TEXT if raised == 0 else (FsTheme.GOOD if raised > 0 else FsTheme.BAD))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(num)
		var note := "%+d" % ((v - 10) / 2)
		if raised != 0:
			note += "  ·  %s%d" % ["▲" if raised > 0 else "▼", absi(raised)]
		var mod := FsTheme.heading(note, 12, FsTheme.ACCENT if v > 12 and raised == 0 else
			(FsTheme.TEXT_FAINT if raised == 0 else (FsTheme.GOOD if raised > 0 else FsTheme.BAD)))
		mod.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(mod)
		block.add_child(inner)
		_pass_clicks(inner)
		grid.add_child(block)
	col.add_child(grid)
	col.add_child(_gap(6))
	col.add_child(FsTheme.section("Vitals"))
	# The game's own vitals: the meters of its status bar, then its sheet values and money.
	var bar := game.status_bar()
	for m in bar.meters:
		col.add_child(_sheet_meter(str(m.label), int(m.value), int(m.max), FsTheme.METER.get(str(m.key), FsTheme.ACCENT)))
	var facts := HBoxContainer.new()
	for v in bar.sheet:
		facts.add_child(_sheet_fact(str(v.label), str(int(v.value))))
	facts.add_child(_sheet_fact("XP", str(int(st.xp))))
	if str(bar.currency) != "":
		facts.add_child(_sheet_fact(str(bar.currency).capitalize(), str(int(bar.money))))
	col.add_child(facts)
	col.add_child(_gap(6))
	col.add_child(FsTheme.section("Feats"))
	var feats := HFlowContainer.new()
	feats.add_theme_constant_override("h_separation", 6)
	feats.add_theme_constant_override("v_separation", 6)
	for id: String in game.state.feats:
		feats.add_child(_chip(game.content.typed_value("feat", id, "name", id.capitalize()),
			game.content.typed_value("feat", id, "description"), FsTheme.TEXT))
	if game.state.feats.is_empty():
		var none := FsTheme.label("None yet.", 15, FsTheme.TEXT_FAINT)
		none.autowrap_mode = TextServer.AUTOWRAP_OFF  # in a flow container a wrapping label shrinks to one letter
		feats.add_child(none)
	col.add_child(feats)
	if not s.conditions.is_empty():
		col.add_child(FsTheme.section("Conditions"))
		var conds := HFlowContainer.new()
		conds.add_theme_constant_override("h_separation", 6)
		conds.add_theme_constant_override("v_separation", 6)
		for id: String in s.conditions:
			var tip: String = game.content.typed_value("condition", id, "description")
			if tip == "":
				tip = game.content.typed_value("condition", id, "shows")
			var turns := int(game.state.conditions[id].get("remaining", 0))
			if turns > 0 and turns < 1 << 29:
				var unit := "round" if game.state.conditions[id].get("rounds", false) else "turn"
				tip += ("\n" if tip != "" else "") + "%d %s%s left" % [turns, unit, "" if turns == 1 else "s"]
			conds.add_child(_chip(game.content.typed_value("condition", id, "name", id), tip, FsTheme.INFO))
		col.add_child(conds)
	return col


func _sheet_meter(name: String, v: int, maxv: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := FsTheme.heading(name, 12, FsTheme.TEXT_DIM)
	label.custom_minimum_size = Vector2(74, 0)
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.max_value = maxi(1, maxv)
	bar.value = v
	bar.add_theme_stylebox_override("fill", FsTheme.box(color, 2, Color.TRANSPARENT, 0))
	row.add_child(bar)
	var num := _plain_label("%d/%d" % [v, maxv] if name == "Health" else str(v), 14, FsTheme.TEXT)
	num.add_theme_font_override("font", FsTheme.strong_font())
	num.custom_minimum_size = Vector2(46, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(num)
	return row


func _sheet_fact(name: String, value: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(FsTheme.heading(name, 12, FsTheme.TEXT_FAINT))
	v.add_child(FsTheme.title(value, 18))
	return v


## A small tag with a tooltip, for feats and conditions.
func _chip(text: String, tip: String, color: Color) -> Control:
	var p := PanelContainer.new()
	var style := FsTheme.box(FsTheme.SURFACE_2, FsTheme.RADIUS, FsTheme.BORDER, 8)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", style)
	p.tooltip_text = tip
	var l := _plain_label(text, 14, color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## How the player looks, in words (the self_description text).
func _sheet_appearance() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	col.add_child(FsTheme.section("Appearance"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 14)
	scroll.add_child(text)
	var paragraphs := game.self_description()
	if paragraphs.is_empty():
		text.add_child(FsTheme.label("There is no description of your body in the loaded content.", 15, FsTheme.TEXT_FAINT))
	for p in paragraphs:
		var r := _rich(_esc(p))
		r.add_theme_font_size_override("normal_font_size", 17)
		text.add_child(r)
	if SmellSystem.can_smell(game, "player"):
		var sniff := Button.new()
		sniff.text = "Smell yourself"
		_button_icon(sniff, "smell")
		sniff.size_flags_horizontal = SIZE_SHRINK_BEGIN
		sniff.disabled = game.runner.status != "idle"
		sniff.pressed.connect(func():
			_close_overlay()
			_act("smell_self", ""))
		col.add_child(sniff)
	return col


## A tamed companion on the character sheet: its numbers, and Summon or Dismiss
## while no scene is open.
func _ally_row(id: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var following := id in game.state.companions
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	var name := FsTheme.label(WorldSystem.companion_name(game, id) + ("  ·  with you" if following else ""), 16,
		FsTheme.TEXT if following else FsTheme.TEXT_DIM)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(name)
	var numbers := FsTheme.label("Level %d  ·  damage %d  ·  dexterity %d" % [CompanionSystem.num(game, id, "level"),
		CompanionSystem.num(game, id, "damage"), CompanionSystem.num(game, id, "dexterity")], 13, FsTheme.TEXT_FAINT)
	numbers.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(numbers)
	row.add_child(info)
	if game.runner.status == "idle":
		var b := Button.new()
		b.text = "Dismiss" if following else "Summon"
		var action := "dismiss" if following else "summon"
		b.pressed.connect(func():
			_close_overlay()
			_act(action, id))
		row.add_child(b)
	return row


## The right column of the sheet: the game's details about the body (its
## status bar's `details:`), the strain of each part, the gear in use and what
## adds to the player's numbers, the game's other detail groups and the allies.
## It scrolls when long.
func _sheet_body() -> Control:
	var outer := VBoxContainer.new()
	outer.custom_minimum_size = Vector2(330, 0)
	outer.add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	scroll.add_child(col)
	var details := game.sheet_details()
	sheet_scroll = scroll
	col.add_child(FsTheme.section("Body"))
	col.add_child(_gap(4))
	for group: Dictionary in details:
		if str(group.heading) == "":
			for row: Dictionary in group.rows:
				col.add_child(_sheet_row(str(row.label), str(row.text)))
	if details.any(func(g: Dictionary) -> bool: return str(g.heading) == ""):
		col.add_child(_gap(8))
	col.add_child(FsTheme.heading("Strains", 11, FsTheme.TEXT_FAINT))
	# The strain of each part, one row per strain: "Human  head, torso, arms ...".
	var forms := {}  # form id -> {name, parts, tips}
	for part: Dictionary in BodySystem.view(game):
		if part.id in ["cock", "cunt"] and not game.adjective("player", "male" if part.id == "cock" else "female"):
			continue
		if not forms.has(part.form_id):
			forms[part.form_id] = {"name": str(part.form), "parts": [], "tips": []}
		forms[part.form_id].parts.append(str(part.id))
		if str(part.description) != "":
			forms[part.form_id].tips.append("%s: %s" % [str(part.part), str(part.description)])
	for form: String in forms:
		var row := _sheet_row(str(forms[form].name), ", ".join(forms[form].parts), "", FsTheme.ACCENT if form != "human" else FsTheme.TEXT_DIM)
		_pass_clicks(row)
		row.tooltip_text = "\n".join(forms[form].tips)
		row.mouse_filter = MOUSE_FILTER_STOP
		col.add_child(row)
	col.add_child(_gap(10))
	col.add_child(FsTheme.section("Gear"))
	var gear := game.gear_summary()
	var worn: Array = gear.worn.map(func(w): return str(w.name).capitalize())
	col.add_child(_sheet_row("Wearing", ", ".join(worn) if not worn.is_empty() else "Nothing special"))
	col.add_child(_sheet_row("Load", "%d / %d lbs%s" % [gear.weight, gear.capacity, "  ·  overburdened" if gear.overburdened else ""]))
	# What adds to the player's numbers now, and where each part comes from.
	for row: Dictionary in game.applied_bonuses().rows:
		var from: PackedStringArray = []
		for src: Dictionary in row.sources:
			from.append(("%s %s" % [src.name, src.delta]).strip_edges())
		col.add_child(_sheet_row(str(row.label), str(row.value), "  ·  ".join(from)))
	for group: Dictionary in details:
		if str(group.heading) == "":
			continue
		col.add_child(_gap(10))
		col.add_child(FsTheme.section(str(group.heading)))
		for row: Dictionary in group.rows:
			col.add_child(_sheet_row(str(row.label), str(row.text)))
	var allies := CompanionSystem.tamed(game)
	if not allies.is_empty():
		col.add_child(_gap(10))
		col.add_child(FsTheme.section("Allies  ·  %d of %d with you" % [game.state.companions.size(), CompanionSystem.limit(game)]))
		for ally: String in allies:
			col.add_child(_ally_row(ally))
	var inv := Button.new()
	inv.text = "Open inventory"
	_button_icon(inv, "inventory")
	inv.pressed.connect(_open_inventory)
	outer.add_child(inv)
	return outer


## A row of the sheet's right column: a small label, the value, and an optional
## faint note under it (where a bonus comes from).
func _sheet_row(name: String, value: String, note: String = "", color: Color = FsTheme.TEXT) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var tag := FsTheme.heading(name, 12, FsTheme.TEXT_FAINT)
	tag.custom_minimum_size = Vector2(SHEET_TAG, 0)
	tag.size_flags_vertical = SIZE_SHRINK_BEGIN
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(tag)
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := FsTheme.label(value, 15, color)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.add_child(v)
	if note != "":
		var n := FsTheme.label(note, 13, FsTheme.TEXT_FAINT)
		n.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_child(n)
	row.add_child(cell)
	var pad := _padded(12, 3)
	pad.add_child(row)
	return pad


func _open_new_game() -> void:
	var fresh := _ensure_game()
	# Automated screenshots use the defaults, not this player's remembered choices.
	if shot_path == "" and fresh:
		_load_content_prefs()
	var view := get_viewport_rect().size
	var heading := "New game"
	var brand := db.branding()
	if str(brand.get("title", "")) != "":
		heading = "New game  ·  " + str(brand.title)
	var box := _open_overlay(heading, true, Vector2(minf(1280, view.x - 60), minf(800, view.y - 50)), false)
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_footer.visible = false
	box.size_flags_vertical = SIZE_EXPAND_FILL
	new_game = NewGameScreen.new(game, _content_settings_panel, _content_summary, _pack_image)
	box.add_child(new_game)
	new_game.begin.connect(func(scenario: String, player_name: String, pronouns: String, answers: Dictionary, modes: Array):
		pending_import = new_game.import_folder
		_close_overlay()
		_hide_title()
		_save_content_prefs()
		game.settings.mode = modes.duplicate()
		game.start_scenario(scenario, player_name, pronouns, answers)
		_drain())


func _open_settings() -> void:
	var box := _open_overlay("Settings")
	box.add_child(FsTheme.section("Display"))
	box.add_child(_choice_row("Window", "How the game window is shown.", ["Windowed", "Full screen"],
		1 if prefs.get_value("display", "fullscreen", false) else 0,
		func(i: int): _set_pref("fullscreen", i == 1)))
	box.add_child(_choice_row("Theme", "Dark ink or light paper. Also the sun and moon on the main menu.", ["Dark", "Light"],
		1 if prefs.get_value("display", "light", false) else 0,
		func(i: int): _set_theme.call_deferred(i == 1)))
	var scales: Array = UI_SCALES.map(func(f): return "%d%%" % roundi(f * 100))
	box.add_child(_choice_row("Interface size", "Text and controls grow with the window; this scales them further.", scales,
		maxi(0, UI_SCALES.find(float(prefs.get_value("display", "ui_scale", 1.0)))),
		func(i: int): _set_pref("ui_scale", UI_SCALES[i])))
	if game == null or QuickbarSystem.available(game):
		box.add_child(_choice_row("Quickbar", "Ten cells above the tool bar for the items you use most. Shift+1 to Shift+0 use them.", ["Shown", "Hidden"],
			0 if bool(prefs.get_value("display", "quickbar", true)) else 1,
			func(i: int):
				_set_pref("quickbar", i == 0)
				_refresh_quickbars()))
	box.add_child(_choice_row("Pictures", "Whether the game shows its pictures of places, people, creatures and items.", ["Shown", "Hidden"],
		0 if bool(prefs.get_value("display", "pictures", true)) else 1,
		func(i: int):
			_set_pref("pictures", i == 0)
			_refresh_pictures(false)))
	var hidden_count := Array(prefs.get_value("display", "hidden_artists", [])).size()
	var artists := FsTheme.card(FsTheme.SURFACE_2, 10)
	var artists_row := HBoxContainer.new()
	artists_row.add_theme_constant_override("separation", 12)
	artists.add_child(artists_row)
	var artists_text := VBoxContainer.new()
	artists_text.size_flags_horizontal = SIZE_EXPAND_FILL
	artists_text.add_child(FsTheme.label("Artists", 17))
	artists_text.add_child(FsTheme.label("Hide the pictures of chosen artists%s." % (" (%d hidden)" % hidden_count if hidden_count > 0 else ""), 14, FsTheme.TEXT_DIM))
	artists_row.add_child(artists_text)
	var choose := Button.new()
	choose.text = "Choose…"
	choose.custom_minimum_size = Vector2(180, 0)
	choose.size_flags_vertical = SIZE_SHRINK_CENTER
	choose.pressed.connect(_open_artists)
	artists_row.add_child(choose)
	box.add_child(artists)
	box.add_child(FsTheme.section("Content"))
	if game != null and game.settings.started:
		box.add_child(_content_settings_panel())
	else:
		box.add_child(FsTheme.label("Content filters and levels are chosen on the new-game screen, and can be changed here during a game.", 15, FsTheme.TEXT_DIM))
	box.add_child(FsTheme.section("For authors"))
	box.add_child(_choice_row("Debug tools", "A Debug button on the bottom bar (F3): run commands and actions, look up and change the game's values. Content's debug lines are shown too.", ["Off", "On"],
		1 if _debug_tools() else 0,
		func(i: int): _set_debug_tools(i == 1)))
	box.add_child(FsTheme.section("Keys"))
	box.add_child(FsTheme.label("1–9 choose · Space or Enter continue · Shift+1–0 quickbar · I inventory · J journal · M map · C character · L log · F5 quicksave · F9 quickload · Esc menu", 15, FsTheme.TEXT_DIM))


# --- Debug tools ---------------------------------------------------------------

## Whether Debug tools are switched on in Settings: the only thing that shows
## the Debug button and opens its window.
func _debug_tools() -> bool:
	return bool(prefs.get_value("debug", "tools", false))


## The debug level a game runs at (`game.debug`, for content's debug lines):
## the --debug start option, or 1 while Debug tools are on.
func _debug_level() -> int:
	return maxi(launch.debug, 1 if _debug_tools() else 0)


func _set_debug_tools(on: bool) -> void:
	prefs.set_value("debug", "tools", on)
	if shot_path == "":
		prefs.save(prefs_path)
	if game != null:
		game.debug = _debug_level()
	if debug_button != null and is_instance_valid(debug_button):
		(debug_button.get_parent() as Control).visible = on


## The Debug window (DebugView): commands and actions on the left, the game's
## values on the right. Only in a game that has started.
func _open_debug() -> DebugView:
	if not _debug_tools() or game == null or not game.settings.started or game.state.ending != "":
		return null
	var view := get_viewport_rect().size
	var box := _open_overlay("Debug", true, Vector2(minf(1280, view.x - 60), minf(800, view.y - 60)), false)
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_vertical = SIZE_EXPAND_FILL
	var debug := DebugView.new()
	debug.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(debug)
	debug.setup(game, _drain, _close_overlay)
	return debug


## A new-game question: a heading, a pick list of answers and the chosen answer's description.
func _creation_row(title: String, labels: Array, descriptions: Array, enabled: Array, selected: int, changed: Callable) -> Control:
	var col := VBoxContainer.new()
	col.add_child(FsTheme.heading(title))
	var pick := OptionButton.new()
	for i in labels.size():
		pick.add_item(str(labels[i]))
		pick.set_item_disabled(i, not bool(enabled[i]))
	pick.select(selected)
	col.add_child(pick)
	var about := FsTheme.label(str(descriptions[selected]) if selected < descriptions.size() else "", 15, FsTheme.TEXT_DIM)
	col.add_child(about)
	pick.item_selected.connect(func(i: int):
		about.text = str(descriptions[i])
		changed.call(i))
	return col


func _choice_row(name: String, description: String, options: Array, selected: int, changed: Callable) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.label(name, 17))
	text.add_child(FsTheme.label(description, 14, FsTheme.TEXT_DIM))
	row.add_child(text)
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(180, 0)
	pick.size_flags_vertical = SIZE_SHRINK_CENTER
	for o in options:
		pick.add_item(str(o))
	pick.select(selected)
	pick.item_selected.connect(changed)
	row.add_child(pick)
	return card


func _set_pref(key: String, value: Variant) -> void:
	prefs.set_value("display", key, value)
	if shot_path == "":
		prefs.save(prefs_path)
	_apply_display_prefs()


## Light or dark interface (Settings, and the sun and moon on the main menu).
## Screens are built with the palette's colors, so they are built again; in a
## game that only happens while nothing is going on (as when loading a save),
## otherwise on the way back to the main menu.
func _set_theme(use_light: bool) -> void:
	if use_light == bool(prefs.get_value("display", "light", false)) and use_light == FsTheme.light:
		return
	_set_pref("light", use_light)
	if title != null and title.visible:
		_rebuild_ui(overlay != null)
	elif not _in_game() or _can_save():
		_rebuild_ui(overlay != null)
		if _in_game():
			game.runner.show_location()
			_drain()
	else:
		_toast("The %s theme applies when you return to the main menu." % ("light" if use_light else "dark"))


## Builds every screen again with the chosen palette; reopens Settings if it was open.
func _rebuild_ui(reopen_settings: bool = false) -> void:
	var on_title := title != null and title.visible
	FsTheme.use_palette(bool(prefs.get_value("display", "light", false)))
	for child in get_children():
		remove_child(child)
		child.queue_free()
	title = null
	overlay = null
	overlay_scroll = null
	overlay_footer = null
	meters = {}
	meters_keys = []
	location_view = {}
	mode = ""
	theme = FsTheme.build()
	_build()
	if on_title:
		_show_title()
	elif _in_game():
		_hide_title()
	if reopen_settings:
		_open_settings()


func _apply_display_prefs() -> void:
	get_window().content_scale_factor = float(prefs.get_value("display", "ui_scale", 1.0)) * (keyboard.scale if keyboard != null else 1.0)
	if keyboard != null and not keyboard.open:
		keyboard.full_view = get_viewport_rect().size  # the size the interface keeps when the keyboard opens
	var full: bool = prefs.get_value("display", "fullscreen", false)
	var mode_now := DisplayServer.window_get_mode()
	if full and mode_now != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not full and mode_now == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## Phones: the on-screen keyboard makes the window shorter. The interface then
## keeps its size and layout, and slides up to keep the field typed in above the
## keyboard, instead of shrinking to fit (KeyboardRoom).
func _watch_keyboard() -> void:
	if keyboard != null:
		return
	keyboard = KeyboardRoom.new(Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width")),
		float(ProjectSettings.get_setting("display/window/size/viewport_height"))))
	grow_vertical = GROW_DIRECTION_END  # kept taller than the window, the interface stays put at the top
	get_window().size_changed.connect(_on_window_resized)
	get_viewport().gui_focus_changed.connect(func(_c: Control) -> void: _slide_to_focus())
	_on_window_resized()


func _on_window_resized() -> void:
	keyboard.resized(get_window().size)
	get_window().content_scale_factor = float(prefs.get_value("display", "ui_scale", 1.0)) * keyboard.scale
	if keyboard.open:
		custom_minimum_size = keyboard.full_view  # the layout stays as it was; its foot lies behind the keyboard
		_slide_when_laid_out()
	else:
		custom_minimum_size = Vector2.ZERO
		keyboard.full_view = get_viewport_rect().size
		get_viewport().canvas_transform = Transform2D.IDENTITY


## Slides once the interface has been laid out again for the new window.
func _slide_when_laid_out() -> void:
	await get_tree().process_frame
	_slide_to_focus()


## Slides the interface up just enough to show the text field being typed in.
func _slide_to_focus() -> void:
	if keyboard == null or not keyboard.open:
		return
	var field := get_viewport().gui_get_focus_owner()
	var slide := 0.0
	if field is LineEdit or field is TextEdit:
		slide = keyboard.slide_for(field.get_global_rect(), get_viewport_rect().size.y)
	get_viewport().canvas_transform = Transform2D(0.0, Vector2(0.0, -slide))


## Content filters and levels, as on the new-game screen and in Settings.
func _content_settings_panel() -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 10)
	_fill_content_settings(panel)
	return panel


## Rebuilds the panel from the game's settings; a change can affect other
## rows (no vore also bans the vore filters).
func _fill_content_settings(panel: VBoxContainer) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var view := game.content_settings()
	var note := "Banned content never appears. Warded creatures only appear when you hunt for them."
	if view.started:
		note += " Bans were fixed when the game started; wards and content levels can still change."
	else:
		note += " Bans are fixed once the game starts; wards and content levels can be changed later in Settings."
	panel.add_child(FsTheme.label(note, 15, FsTheme.TEXT_DIM))
	var group := ""
	for f: Dictionary in view.filters:
		if f.group != group:
			group = f.group
			panel.add_child(FsTheme.section(group if group != "" else "Other"))
		panel.add_child(_filter_row(panel, f))
	if not view.levels.is_empty():
		panel.add_child(FsTheme.section("Content levels"))
	for lv: Dictionary in view.levels:
		panel.add_child(_level_row(panel, lv))
	var art: Array = db.art_packs()
	if not art.is_empty():
		panel.add_child(FsTheme.section("Art packs"))
		panel.add_child(FsTheme.label("Picture packs: switched off, the game shows its own pictures instead. Remembered for every game.", 14, FsTheme.TEXT_DIM))
	for p: Dictionary in art:
		panel.add_child(_art_pack_row(panel, p))
	var igroup := "-"
	for it: Dictionary in view.get("interests", []):
		if it.group != igroup:
			igroup = it.group
			panel.add_child(FsTheme.section(igroup if igroup != "" else "Interested in"))
		panel.add_child(_interest_row(panel, it))


## An art pack: on or off, for every game (kept with the content settings).
func _art_pack_row(panel: VBoxContainer, p: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.label(p.name, 17))
	text.add_child(FsTheme.label("Replaces the game's pictures" if p.replaces else "Fills in where the game has no picture", 14, FsTheme.TEXT_DIM))
	row.add_child(text)
	var toggle := CheckButton.new()
	toggle.button_pressed = p.on
	toggle.text = "On" if p.on else "Off"
	toggle.size_flags_vertical = SIZE_SHRINK_CENTER
	var id: String = p.id
	toggle.toggled.connect(func(on: bool):
		if on:
			db.art_off.erase(id)
		elif id not in db.art_off:
			db.art_off.append(id)
		_save_art_prefs()
		_refresh_pictures()
		_fill_content_settings(panel))
	row.add_child(toggle)
	return card


## Keeps the art packs switched off in the content settings file.
func _save_art_prefs() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(content_prefs_path)) if FileAccess.file_exists(content_prefs_path) else {}
	var prefs: Dictionary = data if data is Dictionary else {}
	prefs["art_off"] = db.art_off.duplicate()
	var f := FileAccess.open(content_prefs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(prefs, "  "))


## Reads which art packs are switched off (at start, for every game).
func _load_art_prefs() -> void:
	if not FileAccess.file_exists(content_prefs_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(content_prefs_path))
	if data is Dictionary and data.get("art_off", []) is Array:
		db.art_off = Array(data.art_off).map(func(x: Variant) -> String: return str(x))


## An interest (Males, Females ...): a yes/no switch the player can change at any time.
func _interest_row(panel: VBoxContainer, it: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.label(it.name, 17))
	if it.description != "":
		text.add_child(FsTheme.label(it.description, 14, FsTheme.TEXT_DIM))
	row.add_child(text)
	var toggle := CheckButton.new()
	toggle.button_pressed = it.value
	toggle.text = "Yes" if it.value else "No"
	toggle.size_flags_vertical = SIZE_SHRINK_CENTER
	var id: String = it.id
	toggle.toggled.connect(func(on: bool):
		game.set_interest(id, on)
		_fill_content_settings(panel))
	row.add_child(toggle)
	return card


func _filter_row(panel: VBoxContainer, f: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.label(f.name, 17))
	if f.description != "":
		text.add_child(FsTheme.label(f.description, 14, FsTheme.TEXT_DIM))
	row.add_child(text)
	var buttons := ButtonGroup.new()
	for spec in [["normal", "Normal", f.can_normal], ["warded", "Warded", f.can_ward], ["banned", "Banned", f.can_ban]]:
		var to: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.button_group = buttons
		b.button_pressed = f.state == to
		b.disabled = not spec[2]
		b.custom_minimum_size = Vector2(96, 0)
		if to == "banned":
			b.add_theme_stylebox_override("pressed", FsTheme.box(FsTheme.recede(FsTheme.BAD, 0.6 if not FsTheme.light else 0.75), 8, FsTheme.BAD, 12))
		var id: String = f.id
		b.pressed.connect(func():
			game.set_filter(id, to)
			_fill_content_settings(panel))
		row.add_child(b)
	return card


func _level_row(panel: VBoxContainer, lv: Dictionary) -> Control:
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_child(FsTheme.label(lv.name, 17))
	if lv.description != "":
		text.add_child(FsTheme.label(lv.description, 14, FsTheme.TEXT_DIM))
	top.add_child(text)
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(180, 0)
	pick.size_flags_vertical = SIZE_SHRINK_BEGIN
	var ids: Array = []
	var chosen := ""
	for o: Dictionary in lv.options:
		pick.add_item(o.name)
		ids.append(o.id)
		# An option a story has to unlock first (`when:` under it) is shown but cannot be picked.
		pick.set_item_disabled(ids.size() - 1, not o.get("available", true) and o.id != lv.value)
		if o.id == lv.value:
			pick.select(ids.size() - 1)
			chosen = o.description
	var id: String = lv.id
	pick.item_selected.connect(func(index: int):
		game.choose_level(id, str(ids[index]))
		_fill_content_settings(panel))
	top.add_child(pick)
	v.add_child(top)
	if chosen != "":
		v.add_child(FsTheme.label(chosen, 15, FsTheme.ACCENT))
	return card


## One line naming what is banned, warded or not at its default level.
func _content_summary() -> String:
	var view := game.content_settings()
	var parts: PackedStringArray = []
	for state in ["banned", "warded"]:
		var names: Array = view.filters.filter(func(f): return f.state == state).map(func(f): return f.name)
		if not names.is_empty():
			parts.append("%s: %s" % [state.capitalize(), ", ".join(names)])
	for lv: Dictionary in view.levels:
		if lv.value != game.content.levels[lv.id].default:
			parts.append("%s: %s" % [lv.name, str(lv.value).capitalize()])
	return "Nothing banned or warded; standard content levels." if parts.is_empty() else ". ".join(parts) + "."


func _scroll_to(control: Control) -> void:
	await get_tree().process_frame
	if overlay_scroll != null and is_instance_valid(control):
		overlay_scroll.ensure_control_visible(control)
		overlay_scroll.scroll_vertical = maxi(overlay_scroll.scroll_vertical, int(control.position.y) - 40)


func _load_content_prefs() -> void:
	if not FileAccess.file_exists(content_prefs_path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(content_prefs_path))
	if not data is Dictionary:
		return
	var levels: Dictionary = data.get("levels", {}) if data.get("levels", {}) is Dictionary else {}
	for id in levels:
		game.choose_level(str(id), str(levels[id]))
	var interests: Dictionary = data.get("interests", {}) if data.get("interests", {}) is Dictionary else {}
	for id in interests:
		game.set_interest(str(id), bool(interests[id]))
	# Filters last, so they end as saved even where a level bans or allows one.
	var banned: Array = data.get("banned", []) if data.get("banned", []) is Array else []
	var warded: Array = data.get("warded", []) if data.get("warded", []) is Array else []
	for id in game.content.all_of("filter"):
		game.set_filter(id, "banned" if id in banned else "warded" if id in warded else "normal")


func _save_content_prefs() -> void:
	var f := FileAccess.open(content_prefs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"banned": game.settings.banned, "warded": game.settings.warded,
			"levels": game.settings.levels, "interests": game.settings.get("interests", {}), "art_off": db.art_off}, "  "))


## The hunt: the creatures of this area to pick from and, when the game's
## hunting rules allow hunting by name, a box to name a creature, a place or
## an event (and the area's events, when the rules list them).
func _open_hunt() -> void:
	var box := _open_overlay("Hunt")
	var zone: String = game.zone_here(game.state.location)
	var by_name := HuntSystem.by_name(game)
	if by_name:
		box.add_child(FsTheme.label("Hunting takes 1 turn. Name what you are looking for (a creature, a place or an event you have heard of), or pick a creature of this area.", 15, FsTheme.TEXT_DIM))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var field := LineEdit.new()
		field.placeholder_text = "Hunt for ..."
		field.max_length = 80
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		field.custom_minimum_size = Vector2(0, 44)
		field.add_theme_font_size_override("font_size", 17)
		row.add_child(field)
		var go := Button.new()
		go.text = "Hunt"
		go.custom_minimum_size = Vector2(110, 44)
		var submit := func(_t: String = "") -> void:
			var wanted := field.text
			if HuntSystem.plain(wanted) == "":
				return
			_close_overlay()
			_act("hunt_name", wanted)
		go.pressed.connect(submit)
		field.text_submitted.connect(submit)
		row.add_child(go)
		box.add_child(row)
		field.grab_focus.call_deferred()
	var list := box  # the window's own content scrolls
	var events: Array = HuntSystem.listed_events(game, zone)
	if not events.is_empty():
		list.add_child(FsTheme.section("Events"))
		for id: String in events:
			var name: String = game.content.typed_value("event", id, "name", id)
			var button := Button.new()
			button.text = name
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.pressed.connect(func():
				_close_overlay()
				_act("hunt_name", name))
			list.add_child(button)
	var creatures: Array = game.runner.encounter_pool(zone, true)
	if by_name and not creatures.is_empty():
		list.add_child(FsTheme.section("Creatures of this area"))
	for id: String in creatures:
		var button := Button.new()
		button.text = game.content.typed_value("creature", id, "name", id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT if by_name else HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(func():
			_close_overlay()
			_act("hunt", id))
		list.add_child(button)


func _show_combat(event: Dictionary) -> void:
	_ensure_page()
	# The foe's state sits with the actions, below the scrolling text.
	choices_box.add_child(FsTheme.section("%s  ·  Round %d" % [event.name, event.round], FsTheme.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	for spec in [["Health", event.hp, event.maxhp, FsTheme.METER.hp], ["Lust", event.lust, 100, FsTheme.METER.libido]]:
		var name := FsTheme.heading(spec[0], 13, FsTheme.TEXT_DIM)
		name.custom_minimum_size = Vector2(56, 0)
		grid.add_child(name)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 6)
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		bar.max_value = spec[2]
		bar.value = spec[1]
		bar.show_percentage = false
		bar.add_theme_stylebox_override("fill", FsTheme.box(spec[3], 2, Color.TRANSPARENT, 0))
		grid.add_child(bar)
		var num := _plain_label("%d / %d" % [spec[1], spec[2]], 15, FsTheme.TEXT)
		num.add_theme_font_override("font", FsTheme.strong_font())
		num.custom_minimum_size = Vector2(64, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(num)
	choices_box.add_child(grid)
	# Conditions that last fight rounds, on the foe and on the player.
	for side: Array in [[event.get("enemy_conditions", []), str(event.name), FsTheme.BAD], [event.get("conditions", []), "You", FsTheme.INFO]]:
		if (side[0] as Array).is_empty():
			continue
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 4)
		row.add_child(FsTheme.heading(side[1], 13, FsTheme.TEXT_DIM))
		for fc: Dictionary in side[0]:
			var rounds := int(fc.rounds)
			row.add_child(_chip("%s · %d" % [str(fc.name), rounds], "%d round%s left" % [rounds, "" if rounds == 1 else "s"], side[2]))
		choices_box.add_child(row)
	choices_box.add_child(_gap(4))
	if event.grappled:
		choices_box.add_child(FsTheme.label("You are held fast. Struggle to slip free.", 16, FsTheme.BAD))
	var buttons := GridContainer.new()
	buttons.columns = 3
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	for action: String in event.actions:
		var button := Button.new()
		button.text = {"throw": "Throw the fight", "pass": "Pass turn"}.get(action, action.capitalize())
		button.custom_minimum_size = Vector2(180, 46)
		button.pressed.connect(func():
			_new_page()
			game.runner.combat_action(action)
			_drain())
		buttons.add_child(button)
	for it in event.get("items", []):
		var item_button := Button.new()
		item_button.text = "Use %s%s" % [str(it.name), (" (%d)" % it.count) if it.count > 1 else ""]
		_button_icon(item_button, "use")
		item_button.custom_minimum_size = Vector2(180, 46)
		var item_id: String = it.id
		item_button.pressed.connect(func():
			_new_page()
			game.runner.combat_action("use " + item_id)
			_drain())
		buttons.add_child(item_button)
	# The player's extra choices (`fight actions:` of the creature, the party, items, feats and the rules).
	for fa: Dictionary in event.get("fight_actions", []):
		var fa_button := Button.new()
		fa_button.text = str(fa.label)
		fa_button.tooltip_text = str(fa.description)
		# Use limits: rounds until it is ready, or the uses left this fight.
		var ready_in := int(fa.get("ready_in", 0))
		var uses_left := int(fa.get("uses_left", -1))
		if ready_in > 0:
			fa_button.text += "  (ready in %d)" % ready_in
		elif uses_left == 0:
			fa_button.text += "  (used)"
		elif uses_left > 0:
			fa_button.text += "  (%d left)" % uses_left
		fa_button.disabled = not fa.enabled
		fa_button.custom_minimum_size = Vector2(180, 46)
		var key: String = fa.key
		fa_button.pressed.connect(func():
			_new_page()
			game.runner.combat_action("do " + key)
			_drain())
		buttons.add_child(fa_button)
	choices_box.add_child(buttons)


func _open_log() -> void:
	var box := _open_overlay("Log")
	if history.is_empty():
		box.add_child(FsTheme.label("Nothing has happened yet.", 16, FsTheme.TEXT_DIM))
	for h in history.slice(maxi(0, history.size() - 300)):
		match h.kind:
			"title":
				box.add_child(FsTheme.label(h.text, 20, FsTheme.ACCENT))
			"note":
				box.add_child(FsTheme.label("•  " + h.text, 14, FsTheme.GOOD))
			_:
				box.add_child(FsTheme.label(h.text, 16, FsTheme.TEXT))


# --- Game lifecycle and title -------------------------------------------------

## Replaces the game with a fresh, unstarted one and clears the screen's memory of the old one.
func _reset_game() -> void:
	if game != null:
		game.dispose()
	game = Game.new(db, seed_value if seed_value != 0 else int(Time.get_unix_time_from_system()))
	game.debug = _debug_level()
	game.tracing = launch.trace != ""
	_trace_written = -1
	history.clear()
	location_view = {}
	mode = ""
	last_autosave_turn = -1


## Makes sure there is a game that hasn't started, for the new-game screen.
## Returns true if a new one was made.
func _ensure_game() -> bool:
	if game != null and not game.settings.started and game.state.location == "":
		return false
	_reset_game()
	return true


func _show_title() -> void:
	if FsTheme.light != bool(prefs.get_value("display", "light", false)):
		_rebuild_ui()  # a theme chosen during a scene
	_close_overlay()
	if title == null:
		title = TitleScreen.new()
		title.chosen.connect(_on_title)
		add_child(title)
		var b := db.branding()
		title.set_branding(str(b.get("title", "")), str(b.get("subtitle", "")), _pack_image(str(b.get("logo", "")), false),
			_pack_image(str(b.get("background", "")), false, true), str(b.get("about", "")),
			Array(b.get("menu icons", [])).map(func(id): return _pack_image(str(id), false)).filter(func(t): return t != null),
			str(b.get("version", "")), ContentFiles.built_when())
		title.set_report_tip(_report_tip())
	move_child(title, get_child_count() - 1)
	title.visible = true
	title.show_message("")
	game_root.visible = false
	var latest := store.latest()
	title.set_continue(_save_line(latest) if not latest.is_empty() else "")


func _hide_title() -> void:
	if title != null:
		title.visible = false
	game_root.visible = true


func _on_title(action: String) -> void:
	match action:
		"continue":
			var latest := store.latest()
			if not latest.is_empty():
				_load_save(str(latest.id))
		"new":
			_open_new_game()
		"load":
			_open_saves(false)
		"settings":
			_open_settings()
		"light", "dark":
			_set_theme.call_deferred(action == "light")
		"credits":
			_open_credits()
		"report":
			_open_report()
		"quit":
			get_tree().quit()


## A message where the player can see it: a toast in play, a line on the title.
func _notify(text: String) -> void:
	if title != null and title.visible:
		title.show_message(text)
	else:
		_toast(text)


func _in_game() -> bool:
	return game != null and game.settings.started and not (title != null and title.visible)


func _open_pause() -> void:
	if not _in_game():
		return
	var box := _open_overlay("Menu", true, Vector2(560, 620))
	box.add_child(FsTheme.label("%s · %s · Day %d, %s" % [str(game.value("player.name")),
		game.save_summary().location, game.day(), game.time_slot()], 17, FsTheme.TEXT_DIM))
	for spec in [["Resume", _close_overlay], ["Save game", func(): _open_saves(true)], ["Load game", func(): _open_saves(false)],
			["Help", _open_help], ["Settings", _open_settings], ["Credits", _open_credits], ["Main menu", _to_main_menu], ["Quit", _quit]]:
		var b := Button.new()
		b.text = spec[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 48)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.pressed.connect(spec[1])
		box.add_child(b)
	box.add_child(FsTheme.label("Your progress is saved automatically after each turn passes, when no scene is open.", 14, FsTheme.TEXT_FAINT))


func _to_main_menu() -> void:
	_autosave_now()
	_show_title()


func _quit() -> void:
	_autosave_now()
	get_tree().quit()


# --- Saving -----------------------------------------------------------------

func _can_save() -> bool:
	return _in_game() and game.runner.status == "idle" and game.state.ending == ""


## A small picture of the screen for the save list, or nothing.
func _thumbnail() -> PackedByteArray:
	if DisplayServer.get_name() == "headless":
		return PackedByteArray()
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return PackedByteArray()
	img.resize(320, int(320.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	return img.save_png_to_buffer()


## Autosaves once each time a turn has passed and the game is waiting for the player.
func _maybe_autosave() -> void:
	if shot_path != "" or not _can_save() or game.state.turn == last_autosave_turn:
		return
	last_autosave_turn = game.state.turn
	_autosave.call_deferred()


func _autosave() -> void:
	# Wait until the new screen is drawn so the thumbnail shows it.
	await RenderingServer.frame_post_draw
	if _can_save():
		store.write(SaveStore.AUTOSAVE, game, "", _thumbnail())


func _autosave_now() -> void:
	if shot_path == "" and _can_save():
		store.write(SaveStore.AUTOSAVE, game, "", _thumbnail())


func _quicksave() -> void:
	if not _can_save():
		_notify("You can save when you are not in the middle of a scene.")
		return
	if store.write(SaveStore.QUICKSAVE, game, "", _thumbnail()):
		_toast("Quicksaved. Press F9 to load it.")
	else:
		_toast(store.last_error)


func _write_save(id: String, name: String, thumb: PackedByteArray) -> void:
	if store.write(id, game, name, thumb):
		_close_overlay()
		_toast("Game saved.")
	else:
		_notify(store.last_error)


## Loads a save into a new game object, so a failed load leaves the current game as it was.
func _load_save(id: String) -> bool:
	var fresh := Game.new(db, seed_value if seed_value != 0 else int(Time.get_unix_time_from_system()))
	fresh.debug = _debug_level()
	if not store.load_into(id, fresh):
		fresh.dispose()
		_notify(store.last_error)
		return false
	if game != null:
		game.dispose()
	game = fresh
	history.clear()
	location_view = {}
	mode = ""
	last_autosave_turn = game.state.turn
	_close_overlay()
	_hide_title()
	game.runner.show_location()
	_drain()
	_toast("Loaded: " + str(store.read(id).get("meta", {}).get("name", id)))
	return true


func _save_line(meta: Dictionary) -> String:
	if meta.get("damaged", false):
		return "This save file is damaged."
	var parts: PackedStringArray = []
	if str(meta.get("player", "")) != "":
		parts.append(str(meta.player))
	if str(meta.get("location", "")) != "":
		parts.append(str(meta.location))
	if meta.has("day"):
		parts.append("Day %d, %s" % [int(meta.day), str(meta.get("time", ""))])
	parts.append(_when(int(meta.get("saved_at", 0))))
	return " · ".join(parts)


static func _when(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%04d-%02d-%02d %02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute]


## The save list, for saving (`saving`) or loading.
func _open_saves(saving: bool) -> void:
	# Take the picture before the list covers the screen.
	var thumb := _thumbnail() if saving and _can_save() else PackedByteArray()
	var box := _open_overlay("Save game" if saving else "Load game")
	if saving:
		if not _can_save():
			box.add_child(FsTheme.label("You can save when you are not in the middle of a scene or a fight.", 16, FsTheme.BAD))
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var name := LineEdit.new()
			name.placeholder_text = "%s, %s (day %d)" % [str(game.value("player.name")), game.save_summary().location, game.day()]
			name.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(name)
			var b := Button.new()
			b.text = "Save as new"
			_button_icon(b, "save")
			b.pressed.connect(func(): _write_save(store.new_id(), name.text if name.text.strip_edges() != "" else name.placeholder_text, thumb))
			name.text_submitted.connect(func(_t: String): b.pressed.emit())
			row.add_child(b)
			box.add_child(row)
			name.grab_focus.call_deferred()
	var saves := store.list()
	if saves.is_empty():
		box.add_child(FsTheme.label("No saved games yet.", 17, FsTheme.TEXT_DIM))
	for meta: Dictionary in saves:
		box.add_child(_save_card(meta, saving, thumb))
	if not saving:
		box.add_child(FsTheme.label("F5 quicksaves and F9 loads the quicksave. The autosave is updated after each turn.", 14, FsTheme.TEXT_FAINT))


func _save_card(meta: Dictionary, saving: bool, thumb: PackedByteArray) -> Control:
	var id := str(meta.id)
	var card := FsTheme.card(FsTheme.SURFACE_2, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(176, 99)
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var img := Image.new()
	if str(meta.get("thumbnail", "")) != "" and img.load(str(meta.thumbnail)) == OK:
		pic.texture = ImageTexture.create_from_image(img)
	else:
		var ph := ColorRect.new()
		ph.color = FsTheme.SURFACE_3
		ph.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		pic.add_child(ph)
	row.add_child(pic)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 3)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var save_name := _plain_label(str(meta.get("name", id)), 18, FsTheme.TEXT)
	save_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	save_name.size_flags_horizontal = SIZE_EXPAND_FILL
	save_name.clip_text = true
	if str(meta.get("kind", "Save")) != "Save":
		head.add_child(_plain_label(str(meta.kind).to_upper(), 13, FsTheme.ACCENT))
	head.add_child(save_name)
	text.add_child(head)
	text.add_child(FsTheme.label(_save_line(meta), 14, FsTheme.BAD if meta.get("damaged", false) else FsTheme.TEXT_DIM))
	if str(meta.get("scenario", "")) != "":
		text.add_child(FsTheme.label("Scenario: %s · Level %d" % [str(meta.scenario), int(meta.get("level", 0))], 13, FsTheme.TEXT_FAINT))
	row.add_child(text)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	var damaged: bool = meta.get("damaged", false)
	if saving and _can_save() and id != SaveStore.AUTOSAVE and not damaged:
		var over := Button.new()
		over.text = "Overwrite"
		over.pressed.connect(func(): _write_save(id, str(meta.get("name", "")), thumb))
		buttons.add_child(over)
	elif not saving and not damaged:
		var load_button := Button.new()
		load_button.text = "Load"
		_button_icon(load_button, "load")
		load_button.pressed.connect(func(): _load_save(id))
		buttons.add_child(load_button)
	var del := Button.new()
	del.text = "Delete"
	del.pressed.connect(func():
		if del.text == "Delete":
			del.text = "Confirm delete"
			return
		store.delete(id)
		_open_saves(saving))
	buttons.add_child(del)
	return card


# --- Credits ------------------------------------------------------------------

func _open_credits() -> void:
	var box := _open_overlay("Credits")
	var credits := db.credits()
	var brand := db.branding()
	if str(brand.get("title", "")) != "":
		box.add_child(FsTheme.label(str(brand.title), 26, FsTheme.ACCENT))
	if str(brand.get("about", "")) != "":
		box.add_child(FsTheme.label(str(brand.about), 16, FsTheme.TEXT))
	if not credits.writers.is_empty():
		box.add_child(FsTheme.section("Writers of the content in this build"))
		box.add_child(FsTheme.label(", ".join(credits.writers) + ".", 16, FsTheme.TEXT_DIM))
	box.add_child(FsTheme.section("Art"))
	var by_artist := {}
	for a: Dictionary in credits.art:
		if not by_artist.has(a.artist):
			by_artist[a.artist] = []
		by_artist[a.artist].append(str(a.image).replace("_", " "))
	for artist in by_artist:
		box.add_child(FsTheme.label("%s — %s" % [artist, ", ".join(by_artist[artist])], 15, FsTheme.TEXT_DIM))
	box.add_child(FsTheme.section("Engine"))
	box.add_child(FsTheme.label("MAGE (Modular Adventure Game Engine), created by Seaturtle5.", 15, FsTheme.TEXT_DIM))
	box.add_child(FsTheme.label("Fonts: Literata by TypeTogether and Barlow by Jeremy Tribby, both under the SIL Open Font License (ui/fonts).", 15, FsTheme.TEXT_DIM))
	box.add_child(FsTheme.section("Content packs"))
	for p: Dictionary in credits.packs:
		box.add_child(FsTheme.label("%s %s%s" % [p.name, p.version, (" — " + str(p.authors)) if str(p.authors) != "" else ""], 15, FsTheme.TEXT_DIM))


# --- Report a bug and the start notice ---------------------------------------

## The Report a bug window: the player's text, sent with the place, what plays
## now, the last steps and the versions (FeedbackReport) to the game pack's
## `feedback webhook:`, and with the state of the game, when the player lets
## it, to its `feedback receiver:`.
func _open_report() -> ReportView:
	var view := get_viewport_rect().size
	var box := _open_overlay("Report a bug", true, Vector2(minf(860, view.x - 60), minf(760, view.y - 60)), false)
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var report := ReportView.new()
	report.size_flags_vertical = SIZE_EXPAND_FILL
	box.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(report)
	var playing: Game = game if game != null and game.settings.started else null
	var b := db.branding()
	report.setup(str(b.get("feedback webhook", "")),
		func(text: String, discord: String, options: Dictionary) -> Dictionary:
			if options.get("state", false):
				options["client"] = _report_client()
			return FeedbackReport.gather(db, playing, text, TitleScreen.engine_version(), discord, options),
		overlay_footer, _close_overlay, str(b.get("feedback receiver", "")), playing != null)
	return report


## What a report with the state of the game tells about the screen: the
## window's size, the interface size, the theme, whether Debug tools are on,
## and which packs are not the game's own (the player's, or given at the start).
func _report_client() -> Dictionary:
	var shipped: Array = _content_folders([]).slice(0, -1)  # without the player's own folder
	var own: Array = []
	for p: Dictionary in db.packs:
		if not shipped.any(func(folder: String) -> bool: return str(p.path).begins_with(folder)):
			own.append(str(p.id))
	var window := get_window().size
	return {"window": "%dx%d" % [window.x, window.y], "ui_scale": roundi(float(prefs.get_value("display", "ui_scale", 1.0)) * 100),
		"theme": "Light" if FsTheme.light else "Dark", "fullscreen": bool(prefs.get_value("display", "fullscreen", false)),
		"debug_tools": _debug_tools(), "own_packs": own}


## The game pack's `start notice:`, shown once the packs have loaded, with OK.
func _show_start_notice() -> void:
	var b := db.branding()
	var text := str(b.get("start notice", ""))
	if text.strip_edges() == "":
		return
	var view := get_viewport_rect().size
	var heading := str(b.get("start notice title", ""))
	var box := _open_overlay(heading if heading != "" else "Notice", true, Vector2(minf(860, view.x - 60), minf(540, view.y - 60)))
	var rich := _rich(notice_bbcode(text))
	rich.meta_clicked.connect(func(meta: Variant) -> void:
		var url := str(meta)
		if url.begins_with("https://") or url.begins_with("http://"):
			OS.shell_open(url))
	box.add_child(rich)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	overlay_footer.add_child(spacer)
	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(150, 44)
	ok.add_theme_font_override("font", FsTheme.strong_font())
	ok.pressed.connect(_close_overlay)
	overlay_footer.add_child(ok)
	ok.grab_focus.call_deferred()


## A notice's text as BBCode: paragraphs, **bold**, *italic* and web
## addresses as links; anything else is shown as written.
static func notice_bbcode(text: String) -> String:
	var out := text.replace("[", "[lb]")
	out = RegEx.create_from_string("\\*\\*(.+?)\\*\\*").sub(out, "[b]$1[/b]", true)
	out = RegEx.create_from_string("\\*(.+?)\\*").sub(out, "[i]$1[/i]", true)
	out = RegEx.create_from_string("(https?://[^\\s<>\\[\\]]*[^\\s<>\\[\\].,;:!?)])").sub(out,
		"[url=$1][color=#%s]$1[/color][/url]" % FsTheme.ACCENT.to_html(false), true)
	return out


# --- Automated screenshots --------------------------------------------------

## The open Report a bug window, or null.
func _report_view() -> ReportView:
	if overlay == null:
		return null
	var found := overlay.find_children("*", "ReportView", true, false)
	return found[0] as ReportView if not found.is_empty() else null


func _take_screenshot() -> void:
	for step in shot_steps:
		var parts: PackedStringArray = step.strip_edges().split(" ", false, 1)
		if parts.is_empty():
			continue
		var arg := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"new":
				_ensure_game()
				_close_overlay()
				_hide_title()
				game.start_scenario(arg)
				_drain()
			"combat":
				_new_page()
				game.runner.combat_action(arg)
				_drain()
			"choose":
				_choose(int(arg) - 1)
			"continue":
				if game.runner.status == "continue":
					_continue()
				elif mode == "moment":
					_finish_moment()
			"answer":
				# "answer Billy": a typed answer (~ ask), as typed in the box and OK pressed.
				if game.runner.enter_text(arg):
					_drain()
			"filter", "level":
				# Content settings, as on the settings screen: "filter furry banned", "level anal more".
				var words := arg.split(" ", false)
				if game == null:
					_ensure_game()
				if words.size() == 2:
					if parts[0] == "filter":
						game.set_filter(words[0], words[1])
					else:
						game.set_level(words[0], words[1])
			"save":
				# "save Name" writes a manual save (screenshot runs use their own folder).
				if _can_save():
					await RenderingServer.frame_post_draw
					store.write(store.new_id() if arg == "" else arg.to_snake_case(), game, arg, _thumbnail())
			"quicksave":
				await RenderingServer.frame_post_draw
				_quicksave()
			"load":
				# "load ID": loads a save from the screenshot run's save folder (a report's save, say).
				_load_save(arg)
			"title":
				_show_title()
			"step":
				# "step 3": the new-game screen's third step.
				if new_game != null and is_instance_valid(new_game):
					new_game.go_to_step(int(arg) - 1)
			"pick":
				# "pick 2": the second card or chip on the new-game screen's step.
				if new_game != null and is_instance_valid(new_game):
					new_game.handle_key(KEY_1 + int(arg) - 1)
			"theme":
				# "theme light" / "theme dark", as the sun and moon on the main menu.
				_set_theme(arg == "light")
			"keyboard":
				# "keyboard 500": the window as a phone's while its on-screen keyboard is open
				# (500 pixels tall, the same width); "keyboard off" closes it again.
				_watch_keyboard()
				var window := get_window()
				window.size = keyboard.full_window if arg == "off" else Vector2i(window.size.x, int(arg))
				for _i in 3:
					await get_tree().process_frame
			"focus":
				# "focus": the first text field on screen takes the focus, as when it is touched.
				for field in find_children("*", "LineEdit", true, false) + find_children("*", "TextEdit", true, false):
					if (field as Control).is_visible_in_tree():
						(field as Control).grab_focus()
						break
				for _i in 2:
					await get_tree().process_frame
			"scroll":
				# "scroll end" shows the bottom of the open overlay.
				if arg == "sheet" and is_instance_valid(sheet_scroll):
					for _i in 3:
						await get_tree().process_frame
					sheet_scroll.scroll_vertical = int(sheet_scroll.get_v_scroll_bar().max_value)
				elif arg == "actions" and sidebar_scroll != null:
					for _i in 3:
						await get_tree().process_frame
					sidebar_scroll.scroll_vertical = int(sidebar_scroll.get_v_scroll_bar().max_value)
				elif overlay != null and overlay_scroll != null:
					for _i in 3:
						await get_tree().process_frame
					overlay_scroll.scroll_vertical = int(overlay_scroll.get_v_scroll_bar().max_value)
			"effect":
				# "effect give pocketknife", "effect player.cocks = 1": one effect line, as in content.
				var e := Effect.compile(arg)
				if not e.has("error"):
					game.apply(e)
					_drain()
			"import":
				# "import FOLDER": on the new-game screen, the export folder chosen; in a game, imported now.
				if new_game != null and is_instance_valid(new_game) and overlay != null:
					new_game.set_import_folder(arg)
				else:
					pending_import = arg
					_drain()
			"report":
				# The open Report a bug window: "report text Words", "report name Discord name",
				# "report details" (show what is sent), "report kind bug|suggestion|feedback", "report state on|off",
				# "report save on|off" (the tick boxes), "report send" (to the pack's address; screenshot
				# runs use it only with no address), "report sending|sent|offline|refused" (as the answer shows).
				var view := _report_view()
				if view == null:
					continue
				var what := arg.get_slice(" ", 0)
				var rest := arg.substr(what.length()).strip_edges()
				match what:
					"text":
						view.field.text = rest.replace("\\n", "\n")
						view._on_text_changed()
					"name":
						view.name_field.text = rest
					"details":
						view._toggle_details()
					"kind":
						if view.kind_buttons.has(rest):
							view.kind_buttons[rest].button_pressed = true
							view._set_kind(rest)
					"state":
						view.state_box.button_pressed = rest != "off"
					"save":
						view.save_box.button_pressed = rest != "off"
					"send":
						if not view.can_send():
							view.send()
					"sending":
						view.set_sending()
					"sent":
						view.show_result(HTTPRequest.RESULT_SUCCESS, 204)
					"offline":
						view.show_result(HTTPRequest.RESULT_CANT_CONNECT, 0)
					"refused":
						view.show_result(HTTPRequest.RESULT_SUCCESS, 400)
			"debug":
				# "debug on" turns debug tools on, as in Settings. With the Debug window open:
				# "debug type ~ gi" (as typed on the line), "debug run ~ give rope", "debug search harvest",
				# "debug changed" (only values that differ from their start).
				var what := arg.get_slice(" ", 0)
				var rest := arg.substr(what.length()).strip_edges()
				if what == "on":
					_set_debug_tools(true)
					continue
				var found: Array = overlay.find_children("*", "DebugView", true, false) if overlay != null else []
				if found.is_empty():
					continue
				var view := found[0] as DebugView
				match what:
					"type":
						view._take(rest)
					"run":
						view._run(rest)
					"search":
						view.search.text = rest
						view._fill_values()
					"changed":
						view.changed_box.button_pressed = true
			"note":
				# "note Bob owes me soap": a note written in the journal, as in its text box.
				NotesSystem.write(game, arg)
			"quickbar":
				# "quickbar 3 pocketknife": the carried item goes into the quickbar's third cell.
				if game != null and QuickbarSystem.assign(game, int(arg.get_slice(" ", 0)) - 1, arg.get_slice(" ", 1)):
					_refresh_quickbars()
			"select":
				# "select pocketknife": the item the inventory shows (open it after).
				inv_selected = arg
			"reveal":
				# "reveal": every place counts as known (to see whole maps).
				for id: String in game.content.all_of("location"):
					game.state.known[id] = true
			"open":
				if arg.begins_with("map "):
					_open_map(arg.substr(4))
				match arg:
					"areas": _open_map_overview()
					"inventory": _open_inventory()
					"storage":
						if not StorageSystem.here(game).is_empty():
							_open_storage(StorageSystem.here(game)[0])
					"journal": _open_journal()
					"map": _open_map()
					"character": _open_character()
					"log": _open_log()
					"travel": _open_travel()
					"settings": _open_settings()
					"newgame": _open_new_game()
					"saves": _open_saves(true)
					"load": _open_saves(false)
					"credits": _open_credits()
					"report": _open_report()
					"notice": _show_start_notice()
					"help": _open_help()
					"menu": _open_pause()
					"hunt": _open_hunt()
					"debug": _open_debug()
					"picture": _open_picture(scene_art.texture, scene_credit.text)
					"content":
						if new_game != null and is_instance_valid(new_game):
							new_game.show_content()
			_:
				_act(parts[0], arg)
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot_path)
	get_tree().quit()
