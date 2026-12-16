# MAGE

MAGE (Modular Adventure Game Engine) is an engine for text-driven adventure and role-playing games. The engine knows the rules: time, travel, conversations, fights, items, saving. The game itself comes from content packs: folders of plain text files and pictures that describe the places, characters, items, events and creatures, and every line the player reads. You write a game without programming, and the engine turns your packs into a finished game for Windows, Linux, macOS, Android and the web.

![A place in the example game: its description, who is here, the ways out and what the player can do](docs/images/place.png)

- **A game is text you can read.** Packs are plain files; any text editor will do, and a checker names every mistake with its file and line.
- **Or use the editor.** [MAGE:EDITOR](https://github.com/Seaturtle5/MAGE-EDITOR) builds packs from sentences, a story board and a map, starts the real game on your pack, and builds the finished game.
- **A finished game is yours.** The engine's program under your game's name, with your title and icon, and one content file that players cannot open with ordinary tools.
- **It plays offline.** No account and no server. Nothing is sent anywhere unless a player sends a bug report to an address the game's maker has set.

To try it, take the newest download from [Releases](https://github.com/Seaturtle5/MAGE/releases), unpack it and start `MAGE.exe` (Windows) or `MAGE.x86_64` (Linux): the small example game starts. The content format and the save format can still change between versions; the [changelog](CHANGELOG.md) says what did.

MAGE is a Godot 4.7 project written in GDScript.

## Contents

- [What a game looks like](#what-a-game-looks-like)
- [What the engine handles](#what-the-engine-handles)
- [Content packs](#content-packs)
- [Running it](#running-it)
- [Building a game](#building-a-game)
- [Layout](#layout)
- [License](#license)

## What a game looks like

The pictures show *The Quiet Woods*, the small example game that comes with the engine. Everything in them is content of that pack: the engine brings the screens, the pack brings the words.

### The moment, not a scrolling log

The middle of the screen shows what is happening now: the place and who is there, or the scene that is playing. The ways out and the things to do stand beside it in panels of their own, each with what it costs in turns. The top bar holds the meters the game defines (here health, hunger, thirst and cold), and a small map shows where the player is.

### Conversations and choices

Scenes are prose with choices. A talk menu lists what can be said; a choice can be offered only under a condition, and it can lead to another scene, change a value or move a quest along. Every choice has a number key.

![Talking with a character: her greeting, and four things to say](docs/images/talk.png)

### Fights

Fights are turn-based, against the creatures the packs define, with the rolls shown. A creature brings its own attacks and texts, and a pack can add buttons, special moves and scripted stages.

![A fight after its first round: the rolls, the creature's bars and the player's moves](docs/images/fight.png)

### Shops

A shop buys, sells and trades at a place, when its keeper is there and it is open. Prices are in a currency the game chooses.

![A shop: what the keeper says, the player's coins and what can be bought](docs/images/shop.png)

### The map

The map is drawn from the places and their exits; a pack does not have to draw one. Places next to the ones the player knows show as question marks, the rest stay hidden, and fast-travel points can be clicked to go there.

![The map of a region, with the player's place marked](docs/images/map.png)

### Items and gear

The inventory shows what the player carries, by kind, with what each thing is and what can be done with it: use, wear, wield, drop. Worn and wielded things have their slots, and everything has a weight.

![The inventory: equipment slots, the carried items and the chosen item's details](docs/images/inventory.png)

### The game's own title and start

The title, subtitle, logo, background and the line under the menu come from the game's pack, so the engine carries no branding of its own. A new game starts from one of the pack's scenarios, and the player sets up their character in a few steps.

![The title screen of the example game](docs/images/title.png)

![A new game: where the story begins, with the character on the right](docs/images/newgame.png)

### What the player controls

Settings hold the window, the theme and the interface size, and the content settings the game defines: kinds of content a player can ban or keep at a distance. There are a dark and a light theme.

![Settings: display, and the game's own content settings](docs/images/settings.png)

![The same place in the light theme](docs/images/light.png)

Also there: a journal for quests and the player's own notes, a character sheet, a log of what was shown, help topics the game writes, named saves with a picture of the moment, an autosave and a quicksave, and a button that sends a bug report to an address the game sets.

## What the engine handles

- **Content packs.** Packs can be stacked: a pack can require others, and the engine loads them in the order they need. A validator checks every pack and reports each problem with its file, line and a plain explanation.
- **Scenes.** Scenes are written as prose with choices, talk menus, conditions, effects and varied text. A scene can wait for the player and continue later.
- **The world.** Regions, zones and locations with exits, a map drawn from the location data, fast travel, and things to find while exploring.
- **People and quests.** Characters have their own values, such as how much they trust the player. Quests move through named stages.
- **Time.** Actions take turns. Hunger, thirst, rest and conditions tick along with the clock, and scenes can be scheduled for later.
- **Fights.** Turn-based combat against creatures, with weapons and gear.
- **Bodies.** A character's body is made of parts, and content can change them.
- **Items.** Inventory, carry weight, equipment, and items that can be used or dropped.
- **Saves.** Named save slots with thumbnails, an autosave and a quicksave.
- **Repeatable runs.** A built-in random number generator, so the same seed always plays out the same way.
- **A Debug window for authors.** With Debug tools switched on in Settings, a Debug button on the bottom bar opens it: type a command or a line of story script (`~ give rope 2`, `~ go to great_hall`, `play bonfire`) with suggestions as you type, run the test commands your packs define (`== command` with `debug: yes`), and look up and change the game's values.

The interface shows the current moment rather than a scrolling log, with navigation and actions in separate panels. The game pack supplies the title, logo, background and about text, so the engine carries no branding of its own.

## Content packs

A pack is a folder with a `pack.fsc` manifest, content files ending in `.fsc` and an `images/` folder:

```
my-pack/
    pack.fsc
    characters/
    creatures/
    events/
    items/
    locations/
    images/
```

The manifest names the pack and what it needs:

```
== pack my-pack
name: My pack
version: 0.1.0
authors: Your name
requires: base-pack
```

The pack that is the game also sets `title`, `subtitle`, `logo`, `background`, `icon` (a picture for the game's window, in place of the engine's) and `about`, and may set a `start notice` (shown each time the game starts), a `feedback webhook` (a Discord webhook address that the Report a bug / Feedback button sends players' short reports to) and a `feedback receiver` (an address of your own that gets the whole report as JSON, with the state of the game and a save when the player allows it).

Content files are meant to be read and written without programming. [Writing content by hand](docs/writing-content.md) lists everything a writer can use: the structure of a file, the lines of a story, the options of a choice, the bracket tags in text, the conditions and the actions. The same guide with figures and pictures, as a PDF made for version 1.0.3.3: [MAGE-writing-content-1.0.3.3.pdf](docs/MAGE-writing-content-1.0.3.3.pdf). A short example:

```
== menu mira.talk
title: What do you want to talk about?
leave: Nevermind

* The town -- Ask what happened here
    -> mira.about_town
* Supplies -- Ask if the shelter needs anything [if quest supplies is not_started]
    Mira sighs. 'Food, mostly. If you find anything sealed, bring it here.'
    ~ quest supplies = asked
```

The engine looks for packs in these places:
- the `packs/` folder inside the project
- a `packs/` folder next to the game's program
- the player's own data folder (`user://packs`)
- any folder given with `--packs`
- a built game's content file, `content.mage`, next to the game's program (see [Building a game](#building-a-game))

One small example game comes with the engine: `packs/example-adventure` (*The Quiet Woods*). It shows the content format at work in small, commented pieces: two starts, places with a locked door, a dangerous door into a wilder zone and fast travel, a character with body and relationship values, talk and actions menus and a quest, a shop that buys, sells and trades, items of every kind, creatures with variants, special attacks, scripted fights, loot and a transformation, exploration, arrival, travel and scavenging events, a captivity, a meter with conditions and a hook, the top bar, content settings, and endings with an epilogue. Its [README](packs/example-adventure/README.md) maps each feature to its file, and `template.fsc` holds the common definitions with their fields, ready to copy. To start your own game, copy the folder, rename it and change the pack's ID in `pack.fsc`.

Check your packs with the validator, which lists every problem with its file and line:

```
godot --headless --path . --script res://validate_packs.gd
```

Add folders after `--` to check packs elsewhere.

## Running it

From a download, start the program: it plays the packs in the `packs` folder beside it.

From this repository, open the folder in the Godot 4.7 editor and press Play to play the example game, or start it from a terminal:

```
godot --path . -- --packs /path/to/packs
```

Options go after `--`:

| Option | Effect |
|---|---|
| `--packs DIR` | Load packs from this folder, or the one pack whose folder this is (can be repeated) |
| `--only-packs` | Load packs from the `--packs` folders only |
| `--data DIR` | Keep saves and remembered settings in this folder instead of the player's own |
| `--scenario ID` | Skip the title screen and start this scenario |
| `--start ID` | Skip the title screen and start at this location |
| `--play ID` | Then play a story: a scene's ID, `event:<id>`, or a story inside content as `<type>:<id>#<field>` (`character:adam#talk`) |
| `--set PATH=VALUE` | Set a value before the story plays (can be repeated): a number, `yes` or `no`, or words |
| `--do LINE` | Do an action before the story plays, as a story would (can be repeated): `--do "transform into wolf"` |
| `--trace FILE` | Keep writing there which passages the stories play, as JSON (`count`, and `played`: the last forty, each with `story`, `path`, `line` and how its `text` begins), for a tool that shows where the game is |
| `--debug [N]` | Debug mode: `game.debug` reads N (1 when no number follows) instead of 0, so content can show its debug lines (`if game.debug:`); not saved |
| `--seed N` | Fix the random seed |
| `--check-only DIR` | Check only this pack's scripts as the game loads (can be repeated): for a tool that has checked the other packs itself and tries one pack again and again |
| `--content FILE` | Play this built content file instead of the `content.mage` next to the program |
| `--build FILE` | Do not play: build the packs of the `--packs` folders into this content file, then quit |
| `--build-report FILE` | With `--build`: write the result there as JSON (`ok`, `errors` with file, line and message, `packs`, `files`, `bytes`, `game`, `id`, `version`) |
| `--build-progress FILE` | With `--build`: while building, keep writing there how far the build has come, as JSON (`step`, `pack`, `done`, `total`) |

`--only-packs` with `--data` tries out a pack without touching the player's saves, settings or own packs.

A game played from pack folders checks its content when it starts. A clean check is remembered (in `content_check.json` in the data folder), so the next start of the very same files, by the same engine, is not checked again; any file added, removed or changed brings the check back.

## Building a game

A finished game is the engine's program and one content file beside it:

```
My Game/
    My Game.exe        the engine's program, under the game's name
    content.mage       every pack of the game
```

The easy way is [MAGE:EDITOR](https://github.com/Seaturtle5/MAGE-EDITOR): put its program in the folder of a MAGE download and choose **Pack › Build the game**. It makes the game for every system whose engine file lies there, with the game's name, version and icon, and a zip of each to hand out. The games for macOS, Android and the web are made without a Mac or a phone; we have not yet run them on a Mac, a phone or a web server.

By hand it is one command. The engine makes the content file itself, so no Godot is needed to build a game: the program from a MAGE download is enough.

```
MAGE.exe --headless -- --build "My Game/content.mage" --packs packs
```

Then copy the engine's program into the folder and give it the game's name.

- `content.mage` holds the packs' `.fsc` files and the pictures in their `images` folders, compressed and encrypted. Players cannot open, read or change it with ordinary tools. It is not a vault: the game has to read it, so someone who studies the engine can.
- The content file keeps when it was built. A built game shows that after its version on the main menu ("Version 1.2 · Built 2026-12-15 14:32 UTC"), and a bug report sent from the game carries it, so two builds of the same version can be told apart.
- The packs are checked as the game checks them, and a game with errors is not built: the problems are listed with file and line.
- A built game skips the content check when it starts, because the build did it. Packs lying beside it (in `packs/` next to the program, or the player's own) still load and are checked. A content file built by another version of the engine is checked again in full.
- A built game keeps its saves and settings in a folder of its own inside the engine's data folder (`games/<the game pack's ID>`), so two games made with the engine do not share them.

On macOS the content file lies inside the app, in `Contents/Resources`. The app's signature seals every file of the app, so a content file put in afterwards has to be added to the seal (the MAGE editor does this when it builds a game).

On Android the content file lies among the app's own files, stored uncompressed (`assets/content.mage` in the package). A package with a file added must be signed again, with a key the game's maker keeps (the MAGE editor does both). Godot's own Android export compresses a file it is given under that name, and the game cannot use it then; given as `content.mage.pck` it is stored as it is, and the game looks for that name too.

For the web, the game is the engine's web files (`index.html` and the files beside it, a web export of this project) with the game's `content.mage` in the same folder. It needs a web host: a browser does not run it from a folder. When the page opens it fetches the start of the content file (all text, and the pictures of the loading screen and the main menu); every other picture is fetched by itself when the game first shows it, so a game with many pictures starts as fast as one with few. This works on a host that can send parts of a file (byte ranges), as most do; from a host that cannot, the page fetches the whole content file and keeps it in memory. To bring out a new version, upload the new `content.mage` over the old one: a page opened after that plays the new one.

## Layout

| Folder | Contents |
|---|---|
| `engine/content/` | Pack loading, the `.fsc` parser, the validator, and the built content file (`MageFile`, `GameBuilder`) |
| `engine/runtime/` | Game state, the scene runner, conditions, effects, text and the game systems |
| `engine/save/` | Save slots |
| `ui/` | The interface: screens, map, theme, fonts and icons |
| `packs/` | The example game; packs shipped with a build go here |

The code in `engine/` does not use Godot's scene tree, so the rules can run headless and be tested on their own. The interface only draws what the engine reports and passes the player's input back.

## License

Copyright © 2026 Seaturtle5.

MAGE is licensed under [CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/). You may copy and share it unchanged, for non-commercial purposes, as long as you credit it. Selling it or sharing modified versions requires permission. Content packs are separate works and belong to their authors. The fonts in `ui/fonts/` are under the SIL Open Font License. See [LICENSE](LICENSE) for the full terms.
