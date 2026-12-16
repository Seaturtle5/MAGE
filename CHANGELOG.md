# MAGE changelog

Changes to MAGE, the Modular Adventure Game Engine, for people who make games with it. The newest version is at the top; changes since the last version are listed under "Next version" until that version is built, one short line each. The content format is described in the engine's documentation and the example game in `packs/example-adventure`.

## Next version (not built yet)

## 1.0.3.4 (2026-12-16)

**Fixed**
- An Android game made with Godot's own export can carry its content file inside the app: put there as `content.mage.pck`, which Godot stores as it is. Godot compresses a `content.mage` it puts into an Android app, and the game then said "This is not a MAGE content file".

## 1.0.3.3 (2026-12-15)

**New**
- A guide for writers, `docs/writing-content.md`: how a content file is built, the lines of a story, what a choice can carry, every bracket tag for text, the conditions and the actions, each checked against the engine.
- The writers' guide as a PDF with figures and pictures from the example game: `docs/MAGE-writing-content-1.0.3.3.pdf`.
- A quickbar of ten cells on the screen and in the inventory: drag an item from the bag onto an empty cell (or, with the item shown in the inventory, click an empty cell), drag cells to reorder them, drag a cell off the bar or right-click it to empty it. Shift+1 to Shift+0 (or a click) uses the cell's item: Use, else Wear or Take off, else Wield or Put away. Saved with the game.
- A quickbar cell keeps its item when the last one is used up or put away: it is greyed and does nothing until the item is carried again.
- The quickbar is hidden in a game without items, and Settings can hide it (Quickbar: Shown or Hidden).
- Screenshot step `quickbar N ITEM` (the carried item goes into the quickbar's Nth cell).
- In a browser the game fetches only the start of its content file when the page opens (all text, and the pictures of the loading screen and the main menu) and each other picture by itself when it is first shown. A game of 59 packs: 17 MB at the start in place of 408 MB. Nothing is added to the build or the upload: the game asks the web host for parts of the same `content.mage`. From a host that cannot send parts of a file the whole file is fetched, as before.
- A build says when it was made: `--build` writes the time into the content file, a built game shows it after its version on the main menu ("Built 2026-12-15 14:32 UTC"), and a bug report from the game carries it (`build.build_id`), so two builds of one version can be told apart.
- A content file is written with all text first, then the pictures shown before the game is played, then the other pictures. Content files built before still play everywhere; in a browser they are fetched whole.
- Screenshot steps `keyboard N` (the window as a phone's with the on-screen keyboard open, N pixels tall; `keyboard off` closes it) and `focus` (the first text field on screen takes the focus).

**Fixed**
- A built game shows its loading animation: the picture was looked for on the disk and not in the content file.
- In a browser the content file downloads as fast as the line allows; before, it came in at a few megabytes a second at most, and slower in a slow tab.
- On a touch screen, dragging a finger scrolls a list or the story text wherever the drag starts (on a button, on text, on a panel or a card; only a text field keeps the drag to itself), and no longer presses the button it began on or selects the text.
- On a touch screen a tap may move a little without turning into a scroll: the same distance on the glass on every screen, whatever its sharpness and the interface's size.
- On a touch screen a large map can be dragged with a finger. A place on the map is chosen when the press on it is let go (also with a mouse), not when it begins.
- On a touch screen a drop-down list inside a scrolled window opens when the finger lifts, so a drag that starts on it scrolls the window.
- The New game, Report a bug and Debug windows no longer close when the player touches or clicks beside them (their Close button still does), so what was chosen or typed there is not lost.
- A choice on a step of the New game window keeps the step and its feat lists where they were scrolled, instead of going back to the top.
- On a phone the interface no longer shrinks while the on-screen keyboard is open: it keeps its size, and the screen slides up so the field being typed in stays above the keyboard.

## 1.0.3.2 (2026-12-01)

**New**
- Building a game: the engine packs a game's packs into one content file, `content.mage` (their text and pictures, compressed and encrypted, so players cannot open, read or change them with ordinary tools): `MAGE --headless -- --build FILE --packs DIR`, with `--build-report FILE` for the result as JSON. No Godot is needed. A game with errors is not built.
- A program with a `content.mage` beside it plays that content (`--content FILE` names another); packs in the usual folders still load beside it.
- A built game skips the content check at start, because the build did it (a game of 59 packs: 33 seconds to 7). Packs lying beside it are still checked, and a content file built by another engine version is checked again in full.
- A built game keeps its saves and settings in a folder of its own (`games/<the game pack's ID>` in the engine's data folder).
- The window shows the game's title instead of the engine's name.
- An Android app reads a `content.mage` that lies among the app's own files (`assets/content.mage` in the package).
- A game played from pack folders remembers a clean content check: the next start of the very same files, by the same engine, is not checked again (a game of 59 packs: 22 seconds to under 5). Any file added, removed or changed brings the check back.
- Packs are read on every processor when the game loads.
- `--check-only DIR` checks only that pack's scripts as the game loads, for a tool that has checked the other packs itself and tries one pack again and again.
- `--build-progress FILE` with `--build`: the engine keeps writing there how far the build has come, so a tool can show it.
- The game pack's `icon:` (a picture's ID) is the icon of the game's window, in place of the engine's.
- The values the game keeps by itself (`game.turn`, `check.roll`, `enemy.hp`, `here.first_visit` and the rest) are in one list, `GameValues`, grouped by when they mean something: the content check reads it, and a tool can offer them to choose from.
- `--trace FILE` keeps writing which passages the stories play (story, file, line and how the text begins), so a tool can show where the game is; `--do LINE` does an action before the story plays (`--do "transform into wolf"`).
- A game in a browser: the engine built for the web fetches the `content.mage` that lies beside its page and plays it, and loads on the page's one thread. A game for the web is the engine's web files and its `content.mage`, on any web host.

## 1.0.3.1 (2026-11-30)

**New**
- Test runs: an `effect LINE` step in scenarios, and `answer TEXT` in screenshot steps for a typed answer; `load ID` in screenshot steps loads a save from the run's save folder (a bug report's save, say), and `open picture` shows the scene's picture large.
- The game needs about a third of the memory with many packs: a definition's raw lines go once its pack is read, scene scripts and script fields are kept as compact lines and parsed when first played, and the content check lets checked scripts go as it goes (a game of 59 packs: 2.4 GB at most, now 0.75 GB). Loading takes a few seconds longer.

**Changed**
- The pack check script is now in the engine's own folder: `godot --headless --path . --script res://validate_packs.gd`.

**Fixed**
- A scene that a rest's or a fast travel's turn starts and that waits for the player (a birth asking for the child's name, a choice) no longer loses its text box or choices under the rest's last line or the trip, which left the game stuck; rest and fast travel now play as steps in the original's order (the turn, then the rest of the rest or the trip).
- Pack pictures load from their own path, also from packs inside the game (`res://packs`), as in an Android build where no folder lies beside the program.
- A bug report's save made while choices wait offers the same choices again when loaded, with the page's title and text, instead of a Continue that went on past the question.
- Pictures no longer stay in memory at full size for the whole session: each is shrunk when loaded to what the screen can show, and only the most recently shown are kept (a 3000 x 4000 picture took 48 MB, now about 4 MB on a 1080p screen).

## 1.0.3 (2026-11-28)

**New**
- `fight X quietly:` leaves out the creature's own texts (encounter, vore offer, trophies and loot, `defeated` and `victory`), as fights inside the original's events did; the scene's own blocks tell what happens.
- `~ pick random infectious creature ...` leaves out creatures with `infectious: no`.
- Events found by exploring, hunting or scavenging play in a situation, as in the original: every fight in them (also in scenes they play) is quiet as with `quietly`, and a random fight there can meet banned creatures; `fight X with its texts:` keeps the creature's texts.
- A feat's `flag: player.<value>` names a yes/no value that reads yes while the player has the feat, however it came (also in older saves); losing the feat sets it back to no.
- A hook `on: instead of defeated` plays in place of a beaten creature's `defeated` scene and the vore offer after a won fight that is not quiet (a companion eating the foe); `enemy is unique` tells a unique creature.
- `here.first_visit` holds while the player stays at a place they had never been to before, until they leave, so a description can greet a first visit differently.
- After any visible check, `check.roll` is its d20 and `check.total` the roll plus the bonus, so tiers can read the same throw (`else if check.total > 15:`) instead of rolling again.
- `~ move X to player` makes a character go along with the player: from then on it is wherever the player is (to talk to, look at and so on), until it is moved elsewhere.
- `~ this fight infects as X` also decides what a meal (`~ infect enemy` after a vore scene) infects with, and `~ this fight infects as player head` (or another part) names the creature of the strain that part has.
- Combat rules texts `player seduces`, `seduce fails`, `seduce immune`, `seduce gives up` (the automatic seduction then attacks a creature that cannot be seduced), `throw`, `surprise`, `surprise spotted` and `first shot` (a ranged weapon may fire once before the melee of a random meeting), and `passing floor` (the enemy's least to-hit bonus while the player passes on instinct).
- `fight.natural_armor` and `fight.bare_armor` set the player's natural protection for a fight, also against blows that ignore armor; `fight.strike_with` tells the `avoid` script whether a blow is physical.
- `~ infect X even if not infectious`; the infection rules' `infects regardless when`; the infection rules' `asks when` with `ask`, `allow label`, `refuse label` and `refused` let the player refuse each change an infection is about to make.
- The vore rules' `absorbed` script tells which attribute a meal gave (`vore.absorbed`), and `unbirth eggs when` makes an unbirthed creature an egg.
- `worn by use: yes` on wearable gear: Wear and Take off play its use script (or `instead of using` hook), which puts it on or takes it off itself; the inventory then shows no separate Use, and Take off is offered even for cursed gear.
- A shop's `traded:` script says a trade in the game's words (`shop.given_name`, `shop.item_name`, `shop.keeper`, `shop.bonus`) instead of the short notices.
- Hunting rules `event level limit`, `event level limit off when` and `explored event level limit` set the highest level of events exploring and scavenging find (without them, one level above the player's as before).
- Hunting rules texts `explore fight`, `explored place`, `explored event` (said under the title of what exploring finds) and `safe travel` (fast travel without a fight); a fight on the way may now be followed by a second one, as after exploring.
- Rest rules `fast travel zone` (the creatures that may interrupt a rest at a fast-travel place without a zone), `sheltered` (a nap on a feat's bedding where it is safe) and `rested` (after the rest).
- Survival rules `corruption parts` (groups of body parts the mind's wear counts) and `corruption modifiers`, and `extended`, played whenever `~ extend game by` moves the rescue (`extend.turns`); `game.extended` and `game.scenario` can be read.
- A feat's or game mode's `exploration bonus`, `encounter bonus` and `scavenge bonus` may be an expression of values.
- The validator warns when an event asks in its own scene whether it is resolved (the answer is fixed there; `X.resolution = 0` reads the original's resolution number).
- Hook moments `using an item` (before the use text of every use: the inventory's Use, gear worn by use, an item used in a fight, `~ use X`; `use.item`, `use.used_up`) and `after using an item`; an `instead of using` hook replaces both.
- A tag's `image:` is the picture of items that have none of their own.
- Combat rules `weapon examined`: words after a weapon's description when it is looked at, with its damage as `examined.damage`.
- The status bar's `shows:` readings in the top bar; the top bar shows the experience against what the next level needs.
- `~ end condition X` ends a condition now, undoing its `while active` (with its `ends:` unless quietly).
- Settings: Pictures (shown or hidden) and Artists (hide the pictures of chosen artists), kept for every game.
- A companion's `guards rests: yes` keeps a rest from being interrupted while it follows the player (the bedding's line then ends with a full stop), and hooks `on: resting` play when a rest goes ahead, before its healing and its two turns, with page breaks if they like.
- Fight actions can be limited: `[once a fight]`, `[3 times a fight]` and `[every 3 rounds]`; a used or waiting action is shown greyed out with its uses left or rounds to wait.
- Conditions can last fight rounds, on the player (`~ condition rage for 2 rounds`) or on the enemy (`~ enemy condition burning for 3 rounds`, `enemy has condition burning`): `each round:` plays at the start of each of the holder's turns, `skips turn: yes` costs it the turn (a stun), and they end with the fight. The fight screen shows them.
- A condition's `while active:` may change the enemy's numbers (`enemy.damage - 2`) and the player's fight bonuses (`fight.hit_bonus + 3`) while it lasts.
- An item's `in combat when:` condition: the item is offered and usable in a fight only while it holds (an item that stops working until it is repaired).
- Hook moment `random meeting`: before a random meeting draws its creature, `~ meeting may meet X [N times]` adds creatures from anywhere to the draw (something that follows the player wherever they go).
- `player is ambushed` holds while a creature strikes first in a random meeting, before the player's first turn, so its attack can hold back on that blow (a cop's last warning).
- Hooks `on: fight won` and `on: fight lost` play after a fight ends that way, after the combat rules' `won:` or `lost:` and before companions gain experience (a companion counting the fights it won beside the player); in a quiet fight `player is in an event` holds in them.
- Rules texts for the game's own words, with plain engine lines without them: the new `item_rules` (wearing, wielding, dropping, trashing, purifying, trading, what examining yourself says of your gear) and `sex_rules` (virginity lines), the combat rules' `hump`, `pounce` and `breath ...` lines and `xp won` / `xp lost`, the companion rules' `party full` and `seduction breather`, the hunting rules' `too injured` and the infection rules' `part change` with `part words`.

**Fixed**
- `~ feat + X` plays the feat's `gained:`, as a feat chosen at a level-up does; `quietly` only adds the feat.
- Sex records count a toy as the act it stands for (`anal_toy` as `anal`, `vaginal_toy` as `vaginal`) and say the original's virginity lines between two characters and between a character and a creature.
- Only a random meeting can open with the creature's blow; a named fight or a hunted creature never does (the original's challenge).
- Seduction counts the creature's mind bonus, and the lust penalty of the player's blows after the roll's caps, as in the original.
- Throwing a fight leaves the player at 1 health, as a loss by injury.
- `~ infect X` no longer changes the body for a creature marked `infectious: no` or a banned one.
- An item's `infectious:` strain no longer infects when every creature of that strain is `infectious: no`, and a creature's research bypass gets it past the infection rules' block.
- Dropping one item says "You lose your X!" (or "1 X"), as junking does.
- `player is fighting` holds in the creature's `victory` and `defeated` scenes too, and `-> end` in them no longer skips the fight's infection, experience and the combat rules' `won:` / `lost:`.
- After a birth the unbirthed creature is forgotten, and `pregnancy.unbirth` reads empty while none is carried (it read 0, so `!= ""` always held).
- A creature whose ID is also an item's, a character's or an event's plays its own encounter, `defeated` and `victory` scenes; they were looked up under the other definition and never played.
- Scenes started together during a running scene (the turn's meters, conditions and hooks inside `~ spend 1 turn`) and those waiting while the player chooses play in the order they were started (hooks in pack load order); they played in reverse, so a later hook's change could be undone by an earlier one.
- An event without a `name:` plays without a title instead of showing its ID (most walk-in events); a walk-in event also comes up after a leaving event's `~ continue moving` and after the place's `enter:` scene waits for the player, as in the original.
- The validator reports `X is here` when X is not a character (such a condition never held); a place is tested with `player is in <place>`.
- `player is in an event` is the original's inasituation: true in events found by exploring, hunting or scavenging and in quiet fights, no longer in walk-in or other events.
- A captivity keeps `captivity.struggle` and the free numbers (`segment`, `mod`, `mod2`, `counter`, `timer`) that a scene sets just before starting it; they were reset at the start, so a first stage, timer or head start was lost. They are still cleared when it ends.
- A prose line that starts with a small letter goes on with the paragraph before it (with a space), as one starting with a punctuation mark does: a sentence split by a condition no longer breaks into two paragraphs.
- The validator checks every way an event is found: the places of `walking into` and `travelling to` were not checked when the event could also be found by exploring.
- `~ pick random creature ...` picks the zone's creatures of any level and time of day, as the original's picks did; only `as a meeting` keeps the level limit and the time of day of random meetings. Bans and wards still hold.
- `-> end` in an ending's `play` ends only that ending; the epilogue goes on with the next ending (it stopped the whole epilogue, so no later ending was told).
- A new body checks the worn gear for fit (and says so) only when it changes the player's size, as the original's attributeinfect; a body of the same size no longer repeats "hangs fairly loose" for every piece.
- A creature's `fight starts` (and the combat rules' before it) plays before its encounter scene, as the original's PrepCombat did before the description, so the encounter can read what the preparation rolled; the encounter still plays outside the fight.
- A rest says its bedding's line before telling whether a creature interrupts it.
- Endings of the same priority play in the order of their IDs every time.
- A low perception or charisma no longer stops counting against the mind's wear each turn: below 10 it adds, as in the original.
- An import sets the pregnancy's kept numbers (feral births, male pregnancies) from the original's values.
- A loaded game keeps its text variations as whole numbers (a save turned them into decimals, so the restored game differed from the saved one).
- An event that `replaces trip` answers every try, also a second one in the same turn, unless it sets a `cooldown`; a second try went through as an ordinary trip.
- Infection moves libido toward the infecting creature's libido when a scene changed it (`~ creature X libido = N`), as the original's libido entry; it read only the form's.
- `~ transform into X` changes the parts, size and descriptors only, as the original's turn the Player into; it no longer sets the sex numbers, breasts and libido to the form's.
- A character's or a place's `actions:` menu no longer comes back after an action that took the player elsewhere.
- The validator warns about `+` and `-` on a time value (they do not move it; use `earlier by` / `later by`), and allows `earlier by` / `later by` on `last_sex` and `last_fight`.

## 1.0.2 (2026-11-21)

**New**
- `picked.feat`: after `~ choose feat`, the feat the player took, empty after Skip or when nothing was offered.
- `[not yet implemented]` on a choice or menu option: shown greyed out with "Not yet implemented" under it, and it cannot be picked.
- `fight picked.creature:` (or any value holding a creature ID) fights that creature; with none held, the scene goes on.
- `hunt_rules`: `explored nothing:`, what exploring says when it finds nothing in a zone without `ambient:` lines.
- `[name of here]`: the name of the player's location.
- Hooks `on: instead of birth`, `on: instead of child` and `on: after birth`, for a story's own births; a birth's litter follows `pregnancy.litter` when a hook changes it.
- Feats: `bonuses when:`, a condition for the feat's bonus fields to count.
- `~ pick random creature ... as a meeting`: the pick is weighted as a random meeting is (the combat rules' kindred).
- `survival_rules`: `morale limit:`, `morale limit modifiers:` and `morale reset modifiers:` (the top of morale was fixed in the engine as charisma plus perception).
- `rescue.turn`: the turn the rescue comes, or -1 while none will. `~ discover every place flagged X but not Y` leaves out places with the second flag.

**Fixed**
- `== extend text X` and `== extend scene X` add their lines after the original's (they were ignored).
- A scenario's `setup` and `intro` play even when another definition shares the scenario's ID; either may be left out.

## 1.0.1 (2026-11-19)

**New**
- Report window: the player says whether it is a bug, a suggestion or other feedback; each report has its own number.
- `feedback receiver:` in the game's pack: an address of your own that gets every report as JSON (a POST; any 2xx answer is success).
- With a receiver, a report holds the state of the game unless the player switches it off, and a save when the player attaches one.
- Reports never hold the player's name, the journal's notes or a text the player typed (`~ ask`); "Show exactly what is sent" shows the whole report.
- The Discord message stays short: the kind of report, the operating system and the report's number, never the state or the save.
- Debug window (the Debug button or F3, while Debug tools are switched on in Settings): commands and actions with suggestions, and every value and event flag looked up and changed by hand.
- `== command` with `debug: yes` runs from the Debug window only.
- Hunting by name: `by name: yes` in `hunt_rules`, with a search roll (`search bonus`, `search target`, `search certain when`) and an answer for each way a hunt finds nothing.
- `hunt_rules`: `events listed when:`, `tracks:`, `kindred when:` and `kindred chance:`.
- `combat_rules`: `kindred when:`, `kindred parts:` and `before aftermath:`; `~ no aftermath` leaves the beaten creature's scene out.
- Hooks `on: hunting` with `~ hunt may meet <creature> [N times]`.
- New values: `here.zone`, `player.milk_item`, `player.cum_item`.
- A feat can be bedding for a rest anywhere: `rest: rough` and `rest text:`.
- The feats offered when a new game is made follow the answers given.
- A scene's picture is shown whole, and a click shows it large.
- A long page shows "More below", and a level gained has a notice of its own.

**Fixed**
- A creature of any level can be hunted for; the level limit is for random meetings only.
- Tall pictures and long lists of choices no longer push buttons off the screen.
- Starting feats are checked one after the other, and one the answers no longer open up gives way to the default.
- Scavenging's special find is drawn from all of the area's scavenging events.

**For tools that load content**
- `ContentDB.layer()` and `protect_definitions`: load more packs onto a copy of loaded content.
- `Validator.run(content, [pack folders])` and `Validator.check_program(content, program)` check part of a game.
- Scripts compile from several threads at once; `ContentDB.forget_compiled()` frees them.

## 1.0.0 (2026-11-17): first public version

The first public version.

**Player-facing**
- A **Report a bug / Feedback** button in the bottom bar and on the main menu. A game sets `feedback webhook:` (a Discord webhook) in its pack; the report holds the player's text, an optional Discord username, the place and scene, the last ten steps and the game's and engine's versions, and nothing else.
- A game's `start notice:` is shown each time the game has loaded.
- The title screen's lower right corner shows the engine's card: MAGE, its Discord and GitHub, version.
- On macOS the game reads its packs from inside the app bundle (`Contents/Resources/packs`).

**For content authors** (all with validator checks and documented in the content format)
- Fights: `fight actions:` (extra player buttons from creatures, items, feats, companions and the combat rules), hooks on the player's turn and below a share of the enemy's health, `~ enemy becomes X` (second stages), `~ end fight` and `~ no second fight`, `fight random in <zones>:`, `fight X away from home:`, `player is hunting`, creature and form tags, attack texts and loot changed in play, `~ cancel blow`, fight scripts that give items and break the page.
- Story: `~ moment <name>` for other packs' hooks, hooks `after picking up`, `before picking up` (with `~ cancel pick up`), `instead of using`, `arriving`, `after import`; `~ rest`; random events by tag; area arrivals; `given:` items; discovering places by flag; level options with `when:`; events moved to other zones or levels in play; renamed characters and companions' own names; `no rescue when:` (extended play).
- Systems: smelling (`smell_rules`, door and scenery scents), the player's notes (`notes_rules`), help topics (`== help`), storage (`== storage`), collections (`== collection`), importing a player's progress from another game's export files (`== save_import`).
- Body and text: `player is looking at themself`, a form's body numbers (`form.<id>.cock.length`), the unborn child's looks, weapons and armor in scenes, `strain of x`, `level of x`, `zones of x`, `[traits of x]`, `player.heat_name`, `~ for each creature by level play X`.
- A character counts as met once its first talk is over, so first-meeting branches play.
- Text values and choice descriptions that hold markup are rendered when shown.
- An action's leading `command:` line is kept as its command words, not shown as text.
- The validator checks feat names, the form in `transform … into X`, fight values changed in an encounter, and choices in scenes played for each companion.
- Faster loading: a game of 59 packs loads in about 18 seconds instead of 41.
