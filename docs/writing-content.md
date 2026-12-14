# Writing content by hand

Everything in a MAGE game is plain text in `.fsc` files. The editor writes these files for you, but you can also write them yourself in any text editor: draft a scene in a notes app, paste it into a file, or keep working in text altogether. This guide lists what you can write: the structure of a file, the lines of a story, the options a choice can have, the bracket tags inside text, the conditions and the actions.

The editor reads and writes the same text, so nothing is lost by moving between the two. In the editor, **Show the line** reveals the line behind any block.

**Contents**

1. [The short version](#1-the-short-version)
2. [Files and definitions](#2-files-and-definitions)
3. [Where a story goes](#3-where-a-story-goes)
4. [The lines of a story](#4-the-lines-of-a-story)
5. [Choices](#5-choices)
6. [Text markup: the bracket tags](#6-text-markup-the-bracket-tags)
7. [Values: what the game remembers](#7-values-what-the-game-remembers)
8. [Conditions](#8-conditions)
9. [Actions](#9-actions)
10. [Fights](#10-fights)
11. [Hooks: reacting to a moment](#11-hooks-reacting-to-a-moment)
12. [Adding to other content](#12-adding-to-other-content)
13. [Checking your work](#13-checking-your-work)
14. [Every type at a glance](#14-every-type-at-a-glance)

## 1. The short version

One scene that uses most of what a writer needs:

```
== scene market.stall
// A comment: never shown in the game.
The stall is piled high with apples. [if time is night]A lantern swings above it.[end if]

'Morning, [name of player],' Mira says. [one of]She yawns.[or]She waves.[at random]
---
if mira.trust >= 2:
    'For you, half price.'
else:
    'Two coins each.'

* Buy an apple -- Costs 2 coins [if player.coins >= 2]
    ~ player.coins - 2
    ~ give apple
    You pocket the apple.
* Ask about the key [if not player has old_key] [always shown]
    'That old thing?' She hands it over.
    ~ give old_key
    ~ mira.trust + 1
* Leave
    -> end

Mira goes back to stacking fruit.
```

| You write | It is |
|---|---|
| A plain line | Text the player reads. A blank line starts a new paragraph. |
| `// ...` | A comment for authors. |
| `---` | A page break: the player clicks to go on. |
| `[...]` inside text | Markup: text that depends on the game, variation, names, numbers. |
| `*word*`, `**word**` | Italic and bold. |
| `~ ...` | An action: something changes. |
| `* ...` | A choice the player can pick. What happens is indented below it. |
| `if ...:`, `else if ...:`, `else:` | The indented lines below run only when the condition holds. |
| `-> scene_id` | Go to another scene. `-> end` ends the scene, `-> back` returns to the menu that opened it. |
| `play scene_id` | Play another scene here, then carry on with the next line. |
| `fight creature_id:` | A fight, with `won:`, `lost:` and `fled:` blocks below. |
| `show image_id` | Show a picture for this scene. `show nothing` clears it. |

## 2. Files and definitions

### A pack

A pack is a folder with a `pack.fsc` file, any number of `.fsc` content files and an `images/` folder. The engine reads every `.fsc` file in the folder and its subfolders, so arrange them as you like: one file per character, one per area, or one big file.

```
my-pack/
    pack.fsc
    characters/mira.fsc
    places/market.fsc
    images/mira.png
```

`pack.fsc` names the pack and the packs it builds on:

```
== pack my-pack
name: My pack
version: 0.1.0
authors: Your name
requires: base-pack
```

### A definition

A file holds one or more definitions. Each starts with a header line and runs until the next header:

```
== character mira
name: Mira
pronouns: she
lives at: market
description:
    A broad-shouldered woman with flour on her sleeves and a
    ready laugh.
values:
    trust: number 0
```

- **The header** is `== <type> <id>`. The type says what the thing is (`character`, `location`, `scene`, `item` ...; the full list is in [section 14](#14-every-type-at-a-glance)).
- **The ID** uses small letters, digits and underscores: `mira`, `old_key`. A dot groups related things by name only: `mira.talk`, `market.stall`. Saved games refer to IDs, so never change one after a release. Two things of different types may share an ID.
- **Fields** are `key: value` lines. A field the type does not have is reported as an error, so a typing mistake never goes unnoticed.
- **A list** is separated by commas: `flags: fast travel, safe rest`.
- **A long text** has the key alone on its line and the text indented below. Wrap the lines wherever you like.
- **Fields inside a field** are indented below it (`values:` above).
- **Indent with four spaces** (or a tab). A block ends where the indentation ends.
- **Comments** are whole lines that start with `//`.

A `scene` or a `text` has no fields: everything after its header is the story itself.

## 3. Where a story goes

Stories are written in two places: in a `scene` of their own, or inside the field of the thing they belong to. Both are written the same way.

| You want | Write | The story goes in |
|---|---|---|
| A passage other content can go to or play | `== scene <id>` | The whole definition |
| Words to reuse inside other text | `== text <id>` | The whole definition; insert it with `[id]` |
| A place | `== location <id>` | `description`, `enter` (on arrival), `actions` and `observe` (menus) |
| A person | `== character <id>` | `description`, `presence`, `scent`, `talk`, `sex`, `actions` (a menu), `gift` |
| A list of topics or options | `== menu <id>` | One `*` option per topic |
| Something found while exploring or on arrival | `== event <id>` | `play` |
| A thing to carry | `== item <id>` | `description`, `use`, `on wear`, `on remove` |
| A creature to meet and fight | `== creature <id>` | `encounter`, `attack`, `defeated`, `victory` |
| A storyline in the journal | `== quest <id>` | One line per stage |
| Something that happens as time passes | `== hook <id>` | `do` |
| A way the game can end | `== ending <id>` | `play` |

A story field holds its story indented below it, or points to a scene:

```
== character mira
name: Mira
lives at: market
talk:
    Mira looks up from her crates.
    ~ mira.met = yes quietly
    -> mira.talk

== location market
name: The market
description: Stalls line the old square. [weather]
enter: -> market.first_visit
```

The example game that comes with the engine (`packs/example-adventure`) has a working example of every type, and its `template.fsc` lists the common definitions with their fields, ready to copy.

## 4. The lines of a story

### Text

Anything that is not one of the lines below is text.

- Lines without a blank line between them are joined into one paragraph. A blank line starts a new paragraph.
- A paragraph that begins with a punctuation mark or a small letter carries on the paragraph before it. This lets a condition sit in the middle of a sentence:

  ```
  Mira hands you the basket
  if mira.trust >= 2:
      , and squeezes your hand.
  else:
      . She does not meet your eyes.
  ```

- A paragraph that begins with `...` always stands on its own.
- The interface indents and spaces paragraphs. Do not type leading spaces or empty lines for looks.
- A text line must not begin with `~`, `* `, `->`, `---`, `play `, `show `, or look like `if ...:` or `fight ...:`: such a line is read as what it looks like. Begin the sentence another way (`Play` with a capital is fine).

### Page break

```
---
```

The text so far stays on screen and the player clicks to continue.

### Going elsewhere

| Line | What happens |
|---|---|
| `-> market.stall` | Leave this scene and go on in that one. A menu's or a collection's ID works too: the menu opens. |
| `-> end` | The scene ends here. |
| `-> back` | Back to the menu that opened this scene. |
| `-> <this scene's own id>` | The scene starts again: a simple way to offer the same choices until the player leaves. |
| `play market.gossip` | Play that scene here, then go on with the next line. |
| `play market.gossip 3 times` | Play it several times in a row. Also a range, `2 to 4 times`. While it repeats, `[play.index]` is the round playing and `[play.count]` how many there are. |
| `play talk of mira`, `play sex of mira` | Play a character's own `talk` or `sex` story, as if the player had pressed the button. |
| `play picked event` | Play the event chosen by `~ pick random event tagged ...`. |
| `play picked creature victory` | Play the chosen creature's `victory` story (also `defeated`, `encounter`), after `~ pick random creature ...`. |
| `play <captivity id>` | Start a captivity. |

### Conditions around lines

```
if quest supplies is asked and player has apple 3:
    'Three apples! That will do nicely.'
    ~ take apple 3
    ~ quest supplies = done
else if quest supplies is asked:
    'Still looking?'
else:
    'Nothing I need today.'
```

`else if` and `else` are optional. Blocks can sit inside each other; each level is indented four more spaces. Conditions are listed in [section 8](#8-conditions).

### Pictures

`show market_at_dusk` shows that image (from an `images/` folder, without the file ending) while the scene plays. `show nothing` clears it.

### Notes at the top of a scene

A scene may begin with `tags:` (content tags, comma separated) and `source:` (a note about where the text came from) before its first line of story.

## 5. Choices

### The basics

Lines starting with `*`, one after the other, form one list of choices. What happens after a choice is indented under it.

```
Do you follow the sound?

* Yes
    You creep toward the pool.
    * Step into the open
        The frogs fall silent.
    * Keep hidden
        You watch from the reeds.
* No
    You decide it is not worth the risk.

Either way, the night goes on.
```

- When the chosen branch is finished, the story goes on after the list (`Either way...`).
- A branch can leave instead: `-> other_scene` or `-> end`.
- Choices can sit inside choices.
- A yes/no question is a list with two choices.
- When no choice of a list can be shown, the list is skipped.

### What a choice line can carry

```
* Label -- Description [tag] [tag]
```

| Part | Example | What it does |
|---|---|---|
| Label | `* Buy an apple` | The button's text. It may use markup: `* Greet [name of mira]`. |
| Description | `* Buy an apple -- Costs 2 coins` | A second line under the label. Everything after ` -- `. |
| `[if <condition>]` | `* Pay [if player.coins >= 2]` | The choice is only there while the condition holds. |
| `[always shown]` | `* Pay [if player.coins >= 2] [always shown]` | With `[if ...]`: shown greyed out instead of hidden when the condition does not hold. |
| `[then leave]` | `* Goodbye [then leave]` | In a menu: the menu closes after this option instead of showing again. |
| `[not yet implemented]` | `* The cellar [not yet implemented]` | Shown greyed out with "Not yet implemented" and cannot be picked: a marker for a branch you have not written yet. An `[if ...]` still hides it. |

Tags go at the end of the line, after the description, in any order.

Fight actions (the `fight actions:` of a creature, character, item, feat or the combat rules) take three more tags:

| Tag | What it does |
|---|---|
| `[once a fight]` | Usable once in each fight. |
| `[3 times a fight]` | Usable that many times in each fight. |
| `[every 3 rounds]` | Usable again that many rounds after its last use (2 or more). |

### Menus

A menu is a list of options that shows again after each one, until the player leaves: talk topics, things to do with a character, things to look at in a place.

```
== menu mira.talk
title: What do you want to talk about?
leave: Say goodbye
leave text: Mira goes back to her crates.
pause after each: yes

* The town -- Ask what happened here
    -> mira.about_town
* Supplies -- Ask if she needs anything [if quest supplies is not_started]
    'Apples, mostly. Bring me three.'
    ~ quest supplies = asked
* Come to supper [if mira.trust >= 3] [then leave]
    -> mira.supper
```

| Field | Meaning |
|---|---|
| `title` | The question above the options. |
| `leave` | The label of the option that closes the menu. |
| `leave text` | Said when the player leaves. |
| `intro` | Said when the menu opens. |
| `pause after each: yes` | A page break after each option's story, before the menu shows again. |
| `sort: by name` | Options in alphabetical order instead of the order written. |

After an option's story the menu shows again, unless the story ends with `-> end` or the option has `[then leave]`.

A character's `actions:`, and a place's `actions:` and `observe:`, are menus written inside the field, with the same fields and options:

```
actions:
    title: What do you want to do?
    leave: Never mind
    * Help with the crates -- Carry a few to the stall
        You stack the crates. Mira nods her thanks.
        ~ spend 1 turn
```

### Asking the player for something

These are actions that wait for an answer and keep it in a value (see [section 7](#7-values-what-the-game-remembers)):

| Line | The player |
|---|---|
| `~ ask pet.name: What do you call the dog?` | Types a short text. |
| `~ ask pet.name up to 12 letters: What do you call the dog?` | The same, with a limit (40 without one). |
| `~ ask guess.number as number from 1 to 10: Pick a number.` | Types a whole number. The bounds may be left out. |
| `~ ask offer.pick as item tagged fruit: Which fruit do you offer?` | Picks one of the carried items with that tag, or Nevermind. |
| `~ ask duel.pick as weapon: Which weapon?` | Picks a carried weapon. Also `as armor`, `as weapon or armor`. |
| `~ ask shift.pick as creature met: Become what?` | Picks one of the creatures already met. |

A picked item or creature is kept as its ID, and the value is empty after Nevermind: `if offer.pick is not empty:`.

## 6. Text markup: the bracket tags

Markup works in every text the player reads: story lines, descriptions, choice labels, presence lines and snippets.

### Text that depends on the game

```
[if mira.trust >= 2]She smiles.[else if mira is met]She nods.[else]She eyes you warily.[end if]
```

`[else if ...]` and `[else]` are optional; `[end if]` is not. Any condition from [section 8](#8-conditions) works. Inside a sentence use this bracket form; for whole lines and actions use an `if ...:` block.

### Variation

```
[one of]A breeze stirs.[or]Rain taps the roof.[or]It is very quiet.[at random]
```

The last tag says how the game goes through the versions:

| Ending | Which version is shown |
|---|---|
| `[at random]` | A random one, never the same twice in a row. |
| `[purely at random]` | A random one; may repeat. |
| `[in random order]` | Each once in a shuffled order, then shuffled again. |
| `[as decreasingly likely outcomes]` | Random, with earlier versions more likely. |
| `[cycling]` | One after the other, then from the start. |
| `[stopping]` | One after the other, then the last one stays. |
| `[sticky]` | One is picked the first time and kept from then on. (`[sticky random]` is the same.) |

A version may be empty (`[one of]She hums. [or][at random]`), and versions may hold other markup.

### Emphasis and styles

| Write | Shows as |
|---|---|
| `*like this*` | Italic. |
| `**like this**` | Bold. |
| `[roll]12 + 3 vs 14[/roll]` | The style for dice and check results. |
| `[warning]You feel faint.[/warning]` | The style for warnings. |

An asterisk always switches italics on or off, so do not use a lone `*` as a symbol in text.

### Names and pronouns

| Write | Gives |
|---|---|
| `[name of player]` | The player's name. |
| `[name of mira]` | A character's name (also an item's, a place's, a creature's). |
| `[name of here]` | The name of the place the player is at. |
| `[name of offer.pick]` | The name of the thing whose ID a value holds. |
| `[he of mira]`, `[him of mira]`, `[his of mira]`, `[hers of mira]`, `[himself of mira]` | The pronoun that fits the character: he/she/they/it, him/her/them/it, his/her/their/its, his/hers/theirs/its, himself/herself/themselves/itself. Always write the "he" form; the game picks the right word. |
| `[He of mira]`, `[His of mira]` ... | The same with a capital, for the start of a sentence. |
| `[sir]` | "sir" or "ma'am", by the player's body. |
| `[the enemy]`, `[enemy name]` | The creature being fought or met last: "the forest fox" and "forest fox". `[The enemy]` and `[Enemy name]` start a sentence. |
| `[ghe]`, `[ghim]`, `[ghis]`, `[ghishers]` | He/she/it, him/her/it, his/her/their and his/hers/theirs for that creature. With a capital: `[gche]`, `[gchim]`, `[gchis]`, `[gchishers]`. |
| `[picked creature]` | The name of the creature chosen by `~ pick random creature`, in small letters. |
| `[story title]` | The game's title. |

### Numbers and values

| Write | Gives |
|---|---|
| `[mira.trust]`, `[player.hp]` | A value as it is now. |
| `[player.coins * 2]`, `[max(mira.trust, 3)]` | A calculation: `+ - * /`, brackets, `min(a, b)`, `max(a, b)`, `sqrt(a)`. |
| `[player.coins in words]` | The number written out ("twelve"; up to ninety-nine). |
| `[town.names]` | A list: its entries with commas between them. |
| `[entry 1 of town.names]`, `[count of town.names]` | One entry of a list (the first is 1), or how many it has. |
| `[s of player.coins]`, `[es of player.coins]` | "s" or "es" when the number is more than one: `[player.coins] coin[s of player.coins]`. |

### Reused text

| Write | Gives |
|---|---|
| `[weather]` | The text snippet `== text weather`. |
| `[coat_words of mira]` | A snippet written about the player, said about a character instead: where the snippet reads `player.something`, it reads the character's. |
| `[a weather]`, `[A weather]` | "a" or "an" in front of what the tag gives, by its first letter. Works with any tag: `[a picked creature]`. |

A snippet is written like a small scene of text and conditions:

```
== text weather
[if time is night]The night is cold and clear.[else][one of]A light breeze stirs the pines.[or]It is a warm, still day.[at random][end if]
```

### The body and what is worn

| Write | Gives |
|---|---|
| `[species of player]` | What the player looks like overall. |
| `[body type of player]` | The kind of body: "human", "vulpine". |
| `[body descriptor of player]` | A word for the body, from its form: "sleek", "burly". |
| `[head species]`, `[torso species]`, `[skin species]`, `[tail species]`, `[cock species]`, `[cunt species]` | The name of the form that part has, in small letters. Add `of mira` for a character. |
| `[head description]`, `[tail description]` ... | The part as its form describes it. Parts: head, torso, back, arms, legs, ass, tail, cock, cunt, skin. |
| `[skin]` | The player's skin in a word or two. |
| `[cock of player]`, `[cock size]`, `[cup size]` | The cock's descriptive word, its size in a word (small, average, large, huge), the cup letter. |
| `[tail change of forest_fox]` | How that part changes into a form (the form's own `change:` text). |
| `[worn feet]` | The name of the item worn on that slot, or nothing. |
| `[worn waist, legs, crotch]` | The item on the first of those slots that has one. |
| `[worn list waist, legs, crotch]` | All of them: "jeans and boots". |
| `[strip crotch]`, `[strip chest]`, `[dress crotch]`, `[dress chest]` | The player undressing or dressing that area, worded from what is worn: "pull down your jeans and bare your crotch". |
| `[wielded weapon]` | The name of the weapon in hand. |
| `[traits of mira]` | A character's traits: "shy, stubborn and tired". |
| `[strain of forest_fox]`, `[damage of carving_knife]`, `[armor of wool_coat]`, `[strength of forest_fox]`, `[level of forest_fox]` | A number or word read from content as it is now. |

Slots for worn items: head, hair, eyes, face, neck, back, body, chest, breast, stomach, arms, hands, legs, waist, crotch, feet.

A game usually adds many snippets of its own for body words (size adjectives and the like). They are used the same way: `[snippet_id]`.

### Children

`[children at <home> as <snippet>]` repeats a text snippet once for each recorded child living at that home (`any` for all), with that child's values as `child.name`, `child.gender` and so on.

### Literal brackets

`[bracket]` gives `[` and `[close bracket]` gives `]`. A `[` with no `]` after it is shown as it is.

A tag the game does not know is reported by the check, with its file and line.

## 7. Values: what the game remembers

A value is something the game remembers and saves: how far a talk has come, a counter, a yes or no. You declare it once and then read and change it by its full name, `<owner>.<name>`.

```
== character mira
values:
    trust: number 0
    mood: calm, annoyed, furious
    told_secret: flag
    nickname: text
    last_visit: time
    favours: list

== values town
values:
    rumours_heard: number 0
```

| Kind | Declared as | Read and changed |
|---|---|---|
| Number | `trust: number 0` (with bounds: `number 50 (0 to 100)`) | `mira.trust >= 2`, `~ mira.trust + 1`, `~ mira.trust = 5` |
| States | `mood: calm, annoyed, furious` (the first is the start; they are in order) | `mira.mood is annoyed`, `mira.mood is at least annoyed`, `~ mira.mood = furious` |
| Yes/no | `told_secret: flag` (starts as no) | `mira.told_secret`, `not mira.told_secret`, `~ mira.told_secret = yes` |
| Text | `nickname: text` | `mira.nickname is empty`, `~ mira.nickname = "Mimi"`, `[mira.nickname]` |
| Time | `last_visit: time` | `~ mira.last_visit = now`, `since mira.last_visit > 2 turns` |
| List | `favours: list` (or with entries: `list 1, 2, 3`, `list "Ann", "Bob"`) | See Lists under [Actions](#9-actions) |

- **Whose value.** A character, quest, event or pack declares its values in a `values:` field. Values that belong to no one in particular go in a `== values <name>` definition (`town.rumours_heard`). `== values player` adds values to the player (`player.coins`); `== values character` gives every character a value.
- **A number's change text.** Under a number, `when raised: <text>` and `when lowered: <text>` replace the short notice of a change. The text can use `[name of change.owner]`, `[change.amount]` and `[change.value]`.
- **Time values** take `= now`, `= never`, `= 3 turns ago` and `= in 3 turns`, and are moved with `~ mira.last_visit earlier by 2 turns` (or `later by`).

### Values that are always there

| Value | Is |
|---|---|
| `player.hp`, `player.hunger`, `player.thirst`, `player.level`, `player.xp`, `player.score` | The player's own numbers. |
| `player.strength`, `player.dexterity`, `player.stamina`, `player.perception`, `player.intelligence`, `player.charisma` | The six attributes. |
| `player.scale`, `player.cock.length`, `player.breasts.size` ... | Body numbers. Characters have them too when their `body:` sets them (`mira.scale`). |
| `player.carried.<item>` | How many of an item the player carries. |
| `<character>.met`, `.romanced`, `.friended`, `.last_sex` | Every character's relationship values. |
| `<event>.resolution` | Every event's own counter, starting at 0. |
| `game.turn`, `game.scenario`, `game.debug` | Turns since the start; the start chosen; the debug level (0 in normal play). |
| `date.day`, `date.month`, `date.year` | The game's date. |
| `places.known`, `places.total` | Fast-travel places the player knows, and all of them. |
| `here.zone`, `here.first_visit` | The zone of the player's place; whether this is the first visit. |
| `party.size`, `party.limit` | Companions following now, and the most allowed. |
| `check.roll`, `check.total` | The last check's die and its total (see Chance). |
| `picked.creature`, `picked.event` | What `~ pick random ...` chose. |
| `worn.<slot>` | 1 when something is worn on that slot, else 0. |
| `enemy.hp`, `enemy.round`, `enemy.id` | In a fight: the creature's health, the round, its ID. |
| `fights.number`, `fights.won`, `fights.total` | In fights in a row. |
| `play.index`, `play.count` | While `play X N times` repeats. |

## 8. Conditions

Conditions are used after `if`, in `[if ...]` inside text, in `[if ...]` on a choice, and in fields such as `requires:` and `when:`. Combine them with `and`, `or`, `not` and brackets:

```
if (mira is met or player has old_key) and not time is night:
```

Every name in a condition is checked when the game loads.

### Values

| Write | Holds when |
|---|---|
| `mira.trust >= 2` | Comparing numbers: `=`, `!=`, `>`, `>=`, `<`, `<=`. Both sides may be calculations. |
| `mira.told_secret`, `not mira.told_secret` | A yes/no value is yes (or no). |
| `mira.mood is annoyed`, `mira.mood is not calm` | A state or a text is exactly that. |
| `mira.mood is at least annoyed`, `is at most annoyed` | States compare in the order they were declared. |
| `mira.visits is odd`, `is even` | A number's parity. |
| `mira.nickname is empty`, `is not empty` | A text or a list has nothing in it. |
| `3 is listed in mira.favours`, `"Bob" is not listed in town.names` | A list has that entry. |
| `since mira.last_visit > 2 turns` | That many turns have passed. A time never set counts as long ago. |

### The player and characters

| Write | Holds when |
|---|---|
| `player is male`, `is female`, `is herm`, `is neuter` | By the body. Also for characters: `mira is female`. |
| `mira is met`, `is romanced`, `is friended`, `is controlled` | The relationship values. |
| `mira has had sex`, `mira is virgin` (also `oral virgin`, `anal virgin`, `penile virgin`) | With the player; the virginities. |
| `mira is here`, `mira is at market`, `mira is at nowhere` | Where a character is now. |
| `mira lives at market` | The character's home. |
| `mira is companion`, `mira is tamed`, `player is lonely` | Follows the player now; can be summoned; nobody follows. (`is tamed` needs a character with a `companion:` block.) |
| `player has feat keen_eyes`, `mira has trait shy` | Feats and traits. `does not have` for the opposite. |
| `player has condition chilled` | A timed condition is active. |
| `player is naked`, `is barefoot`, `is barechest`, `is barecrotch`, `is overburdened` | What is worn and carried. |
| `player is pregnant`, `player is in heat`, `player is captive` | States that last a while. |
| `player.scale < mira.scale` | Comparing size, like any two numbers. |

### Items and gear

| Write | Holds when |
|---|---|
| `player has apple`, `player has apple 3`, `player does not have apple` | Carried items, with a count. |
| `player has an item tagged fruit` | Any carried item with that tag. |
| `market has apple`, `here has apple 2` | Items lying in a place. |
| `player wears wool_coat`, `player wields carving_knife`, `player wields anything` | Gear. `does not wear`, `does not wield`. |
| `offer.pick is tagged fruit` | The item or creature a value holds has the tag. |

### Places

| Write | Holds when |
|---|---|
| `player is in market` | The player is at that place. |
| `player has visited market`, `player knows market` | Been there; known as a fast-travel point. |
| `here is flagged safe rest`, `here is explorable` | The player's place has that flag; has a zone to explore. |
| `mira is at a place flagged home` | The character's place has that flag. |
| `shed_door is locked`, `is unlocked` | A door's lock. |
| `player arrived by walking`, `by travelling` | How the player came to this place. |
| `time is night`, `time is day` | Day or night. |
| `time is morning` | A time of day: `early morning`, `morning`, `afternoon`, `evening`, `early night`, `night`, `post midnight`, `pre dawn`. |

### Quests and events

| Write | Holds when |
|---|---|
| `quest supplies is asked` | The quest is at exactly that stage. `is not` for the opposite. |
| `quest supplies reached asked` | At that stage or a later one. Also `has not reached`, `is before`. |
| `orchard is resolved`, `is active`, `is ready` | An event is finished; switched on; its `requires:` holds now. |
| `orchard outcome is picked_clean` | An event's recorded result. |
| `orchard.resolution >= 2` | An event's own counter. |
| `scenario is forager_start`, `mode hard` | The start and the game modes chosen. |

### The body

| Write | Holds when |
|---|---|
| `player has tail`, `mira does not have cock` | Has that part: head, torso, back, arms, legs, ass, tail, cock, cunt, balls, breasts. |
| `player tail is forest_fox`, `player body is not human` | The part has that form (`body` is the torso, `face` the head). |
| `player skin is tagged woodland` | The part's form carries the tag. |
| `player is pure` | The main parts are all of one form. |
| `player parts are all human` | Every part has one of the listed forms. |
| `player tail species contains fox` | The name of the part's form contains the word. |
| `player.cock.length > 6` | Any body number. |

### Chance

| Write | Holds |
|---|---|
| `chance 1 in 3`, `chance 40%` | That often. The numbers of `N in M` may be calculations. |
| `check perception vs 15` | A die of 20 plus the attribute's bonus reaches the target. The roll is shown to the player. |
| `check town.bonus + 2 vs 12 + player.level` | The same with a calculated bonus and target. |
| `random 1 to 20 > 15` | `random A to B` rolls a whole number wherever a number can stand. |

After a check, `check.roll` and `check.total` hold the die and the total, for further steps from the same throw:

```
if check perception vs 18:
    You spot the tripwire and the snare beyond it.
else if check.total > 12:
    You spot the tripwire.
else:
    You walk straight into it.
```

### Fights and creatures

| Write | Holds when |
|---|---|
| `won`, `lost`, `fled` | How the last fight ended. More exact: `won by fighting`, `won by seduction`, `lost by injury`, `lost by lust`, `lost by submitting`. |
| `player is fighting`, `player is in an event`, `player is hunting` | What is going on now. |
| `forest_fox is met` | The player has fought that creature. |
| `forest_fox is variant male` | The creature met is that variant. |
| `enemy is tagged woodland`, `enemy has condition stunned` | In a fight. |
| `a creature is picked`, `an event is picked` | After `~ pick random ...`. `no creature is picked` for the opposite. |

### The player's content settings

| Write | Holds when |
|---|---|
| `filter spiders is allowed`, `is banned`, `is warded` | The player's choice for a content filter. |
| `level detail is more`, `is at least standard`, `is at most standard` | The player's choice for a content level. |
| `creature forest_fox is banned` | A banned filter keeps that creature out. |

## 9. Actions

An action is a line that starts with `~`. Actions run in the order written.

- **`quietly`** at the end leaves out the short notice the player would see ("You gain an apple."): `~ give apple quietly`.
- **Amounts** can be a number (`5`), a random range (`2 to 4`), a share (`10%`) or a calculation (`player.level * 2`).
- **Limits**: `up to N` and `down to N` stop a change at that number: `~ mira.trust + 1 up to 5`.

### Values

| Write | Does |
|---|---|
| `~ mira.trust + 1`, `~ mira.trust - 2` | Raise or lower a number. |
| `~ mira.trust = 5`, `~ mira.trust = player.level + 1` | Set it, also from a calculation. |
| `~ town.roll = 1 to 6` | Set it to a random whole number in a range. |
| `~ mira.mood = annoyed` | Set a state. |
| `~ mira.told_secret = yes`, `= no` | Set a yes/no value. |
| `~ mira.nickname = "Mimi"` | Set a text. |
| `~ mira.last_visit = now` | Stamp a time. |
| `~ quest supplies = asked` | Move a quest to a stage. |

### The player

| Write | Does |
|---|---|
| `~ heal 10`, `~ hurt 5` | Restore or take health. |
| `~ eat 10`, `~ drink 25` | Still hunger or thirst. |
| `~ xp + 10`, `~ score + 5` | Experience and score. Any player number works this short way: `~ strength + 1`. |
| `~ player.coins + 50` | A value the game added to the player. |
| `~ feat + keen_eyes`, `~ feat - keen_eyes` | Give or take a feat. |
| `~ condition chilled for 6 hours` | Start a timed condition. Units: `turns`, `hours`, `rounds` (in a fight). |
| `~ end condition chilled` | End it now. |
| `~ meter cold + 2` | Change a meter. |
| `~ rest` | The healing and sleep of resting, without time passing. |
| `~ spend 1 turn` | Time passes. |
| `~ go to cabin` | Move the player there when the story ends. |

### Items

| Write | Does |
|---|---|
| `~ give apple`, `~ give apple 3` | Give items. |
| `~ give one of apple, pear, plum` | Give one of them at random. |
| `~ take apple`, `~ take apple 2`, `~ take all apple` | Take items away. |
| `~ give offer.pick`, `~ take offer.pick` | The item a value holds. |
| `~ use herbal_tea` | Use an item at once, as from the inventory. |
| `~ wear wool_coat`, `~ remove wool_coat`, `~ wield carving_knife`, `~ unwield` | Gear. |
| `~ remove whatever is worn on feet` | Take off what is on a slot. |
| `~ put apple 2 in market`, `~ remove apple from market` | Items lying in a place (`here` for the player's place). |
| `~ item carving_knife damage + 1` | Change an item's `damage`, `hit bonus`, `armor` or `effectiveness` from now on. |
| `~ cancel use` | In an item's `use` story: the item is not used up. |

### People

| Write | Does |
|---|---|
| `~ move mira to cabin`, `~ move mira to nowhere` | Move a character, or take it out of play. |
| `~ move mira to player` | The character goes wherever the player goes, until moved elsewhere. |
| `~ mira lives at cabin` | Change a character's home. |
| `~ mira trait + shy`, `~ mira trait - shy` | Give or take a trait. |
| `~ character mira name "The Baker"` | Rename a character (`name default` gives the name back). |
| `~ character mira image mira_winter` | Change the portrait (`image default`, `image none`). |
| `~ character mira pronouns they` | `he`, `she`, `they`, `it`, `by body` or `default`. |
| `~ character mira description -> mira.tired_look` | Another story as the description (also `presence`; `-> default` gives it back). |
| `~ tame mira`, `~ untame mira` | The character can (or can no longer) be called as a companion. |
| `~ summon mira`, `~ dismiss mira` | Join or leave the party, with the character's own texts. |
| `~ companion + mira`, `~ companion - mira` | Join or leave at once, without texts. |
| `~ level up mira` | A companion gains a level. |
| `~ for each companion play camp.banter` | Play a story once for each companion in the party. |

The companion actions need a character with a `companion:` block.

### Places and the map

| Write | Does |
|---|---|
| `~ discover old_bridge`, `~ forget old_bridge` | Add or remove a fast-travel point the player knows. |
| `~ discover every place flagged landmark` | Many at once. |
| `~ unlock shed_door`, `~ lock shed_door` | A door's lock, from now on. |
| `~ change north exit of clearing to hollow_log` | Add or redirect a way out (`to nothing` removes it). |
| `~ continue moving` | In an event found when leaving a place: the player walks on after it. |

### Events, quests and time

| Write | Does |
|---|---|
| `~ resolve` | This event is finished and will not be found again. |
| `~ resolve orchard`, `~ unresolve orchard` | Another event; let it happen again. |
| `~ outcome picked_clean`, `~ outcome picked_clean of orchard` | Record a result that other stories can check. |
| `~ activate orchard`, `~ deactivate orchard` | Switch an event on or off. |
| `~ resolve every event tagged harvest` | Many at once. |
| `~ pick random event tagged dream` | Choose an event that could be found now; then `play picked event`. |
| `~ schedule mira.letter after 3 actions` | Play a scene after the player's next few actions, wherever they are. |
| `~ moment harvest_feast` | Raise a named moment: every hook waiting for it plays here (see [section 11](#11-hooks-reacting-to-a-moment)). |
| `~ ending left_town` | End the game with that ending. |
| `~ trigger ending wrens_friend` | Mark an ending for when the game ends. |
| `~ player leaves`, `~ player dies`, `~ player is imprisoned` | In an ending's story: how the player's tale closes. |

### Lists

| Write | Does |
|---|---|
| `~ add 3 to mira.favours`, `~ add 1, 2, 3 to mira.favours` | Add entries. `if absent` at the end skips ones already there. |
| `~ remove 3 from mira.favours` | Remove every entry equal to it. |
| `~ remove entry 1 from mira.favours` | Remove the entry at that place. |
| `~ entry 2 of mira.favours = 5` | Replace an entry. |
| `~ clear mira.favours` | Empty the list. |
| `~ sort mira.favours` | Sort it. Also `in reverse order`, `in random order`. |

Read a list with `entry 1 of mira.favours`, `count of mira.favours`, `random entry of mira.favours`, `3 is listed in mira.favours` and `mira.favours is empty`.

### Collections

For things the player owns that are not items, counted by name: `~ collect forest_fox in samples`, `~ collect 2 of forest_fox in samples`, `~ discard forest_fox from samples`, `~ discard everything from samples`. `-> samples` opens the collection as a list.

### The body

| Write | Does |
|---|---|
| `~ infect forest_fox` | One step of change toward a creature's or form's body. `2 to 3 times` for several; `keeping sex` leaves the sex alone. |
| `~ transform into forest_fox` | Every part takes the form at once. |
| `~ transform tail into forest_fox` | One part takes the form. |
| `~ shift into forest_fox` | Every part that differs changes, each with its change text. |
| `~ reset to human` | Back to a human body. |
| `~ resize to 3` | The player's size, 1 (tiny) to 5 (huge). |
| `~ grow breasts by 1`, `~ grow cock by 1 to 3`, `~ grow balls by 1` | Growth. |
| `~ player.cock.length + 2` | Any body number, like any value. |
| `~ sex change`, `~ breast change` | One more step of the sex or breast change an infection brings; `toward <form>` names which. |
| `~ pick random creature tagged woodland nearby` | Choose a creature into `picked.creature`. Where: `nearby`, `nearby or outside`, `anywhere`, `in <zone>`. Then `~ infect picked creature`, `[picked creature]`. |

### Intimacy and pregnancy

| Write | Does |
|---|---|
| `~ sex player receives oral_cock from mira` | Record an act between the player, characters and creatures: virginities, partners and the chance of pregnancy follow. Acts: `vaginal`, `anal`, `oral_cock`, `oral_pussy`, `vaginal_toy`, `anal_toy`, `oral_toy`, `stroking`, `titfuck`, `facial`, `frottage`, `grinding`, `oral_grinding`, `spanking`, `nursing`, `other`. |
| `~ impregnation chance`, `~ impregnate female by forest_fox` | A chance of pregnancy, or a certain one. |
| `~ give birth`, `~ end pregnancy`, `~ pregnancy faster by 3` | Steps of a pregnancy. |
| `~ end heat`, `~ reset heat`, `~ drive heat`, `~ extend heat by 8 turns` | Heat. |

### Creatures and the world

| Write | Does |
|---|---|
| `~ creature wild_boar found in forest, riverbank` | Where a creature is met from now on (`nowhere` takes it out). |
| `~ creature wild_boar damage + 2` | A lasting change to `damage`, `level`, `hp`, `libido`, `hit bonus`, `dodge bonus`, `scale` or an attribute. |
| `~ creature wild_boar loot truffle 50%` | What it drops. |
| `~ creature wild_boar tag + woodland`, `~ form forest_fox tag - woodland` | Tags, from now on. |
| `~ creature wild_boar attack -> boar.charge_text` | Another story as its `attack` text (also `miss`, `before attack`, `after attack`, `each round`). |
| `~ event orchard found in riverbank`, `~ event orchard level + 1` | Where and when an event can be found. |
| `~ level detail = more` | Change a content level the player chose. |

Actions that only work in a fight are in the next section.

## 10. Fights

```
fight forest_fox:
    won:
        The fox slinks off into the ferns.
        ~ outcome chased_off
    lost:
        -> fox.victory
    fled:
        You do not stop running until the trees thin out.

The woods are quiet again.
```

The game runs the fight, then the block for how it ended, then the story goes on after the fight. A block you leave out means "just go on". There is also `ended:` for a fight stopped with no winner.

| Write | Meets |
|---|---|
| `fight forest_fox:` | That creature. |
| `fight forest_fox (male):` | That variant of it. |
| `fight forest_fox 2 times:` | The same creature several times in a row, until one fight is lost or fled. |
| `fight wild_boar, forest_fox, mossback_stag:` | Several creatures one after the other. |
| `fight random:` | A random creature of the player's zone. |
| `fight random in forest, riverbank:` | A random creature of one of those zones. |
| `fight picked.creature:` | The creature a value holds. |
| `fight forest_fox quietly:` | Without the creature's own texts (encounter, defeated, victory, loot): the scene tells it all itself. |
| `fight forest_fox with its texts:` | With them, inside an event found by exploring, where fights are otherwise quiet. |
| `fight forest_fox away from home:` | Away from its usual place; its texts can ask `fight is away from home`. |

In fights in a row, an `each:` block plays before every fight; `fights.number`, `fights.total` and `fights.won` count them.

Actions for a creature's fight stories, fight actions and fight hooks:

| Write | Does |
|---|---|
| `~ no fight` | In a creature's `encounter`: the meeting ends without a fight. |
| `~ end fight` | Stop the fight with no winner. |
| `~ win fight`, `~ lose fight` | End it; also `win fight by seduction`, `lose fight by submitting`. |
| `~ enemy attack`, `~ enemy attack 50%` | The creature attacks, with a share of its damage. |
| `~ enemy strike for 5`, `~ enemy strike ignoring armor` | A blow that lands without a roll. |
| `~ cancel blow` | This turn's blow does no damage. |
| `~ enemy.hp - 5` | Hurt the creature (any of its numbers can be changed for this fight). |
| `~ enemy condition stunned for 2 rounds` | Put a condition on the creature. |
| `~ enemy becomes old_stag_enraged` | A second stage of the fight. |
| `~ this fight infects as forest_fox`, `~ this fight does not infect` | In a creature's `victory` or `defeated` story: what losing changes the player toward. |
| `~ this fight counts as won by seduction` | In the stories after a fight: how it was won or lost. |

## 11. Hooks: reacting to a moment

A hook plays its `do` story at a moment of the game, while its `when` holds:

```
== hook night_owl
on: each turn
when: time is night and chance 1 in 4
do:
    An owl hoots somewhere.
```

| `on:` | Plays |
|---|---|
| `game starts` | Once, when a new game starts. |
| `each turn` | Every turn of the game's clock. |
| `day starts`, `night starts` | At sunrise and at sunset. |
| `arriving` | Whenever the player arrives at a place (`arrival.from` is where they came from). |
| `while travelling` | On a fast-travel trip, before arriving. |
| `resting`, `after resting` | When a rest goes ahead; after it. |
| `instead of resting` | In place of resting. |
| `instead of talking to mira`, `instead of sex with mira` | In place of the character's own story. |
| `using an item`, `after using an item` | Around every use of any item (`use.item` names it). |
| `after using herbal_tea`, `instead of using herbal_tea` | After, or in place of, one item's use. |
| `before picking up lucky_acorn`, `after picking up lucky_acorn` | Around taking an item from the ground. `~ cancel pick up` leaves it lying. |
| `player's turn`, `player hits`, `enemy below 50%` | In a fight. |
| `fight won`, `fight lost` | After a fight. |
| `random meeting`, `hunting` | Before a creature is drawn; `~ meeting may meet <creature>` adds one to the draw. |
| `after sex` | After each `~ sex` record. |
| `<a name of your own>` | When a story raises it with `~ moment <name>`. This is how one pack lets other packs add to its scene. |

`while incapacitated: skip` keeps a hook from playing during a fight.

Something that lasts for a while and then ends is better written as a `condition` (`~ condition chilled for 6 hours`), and a number that rises and falls with stages as a `meter`.

## 12. Adding to other content

A pack adds to another pack's content with `extend`:

```
== extend menu mira.talk
* The festival -- Ask about the lanterns [if town.festival_on]
    -> festival.mira

== extend location market
presence: [if town.festival_on]A juggler works the crowd.[end if]
exits:
    east: festival_ground
```

New options are added to a menu, new text after the existing text, new exits and missing fields to a place, character or item. To replace something instead, write `== replace <type> <id>`; the game lists every replacement when it loads.

## 13. Checking your work

The game checks every pack when it loads and refuses to start with errors, showing each with its file, line and a plain explanation. The same check runs from the engine folder without starting the game:

```
godot --headless --path . --script res://validate_packs.gd
```

Add folders after `--` to check packs somewhere else. It reports, among other things:

- a field, tag, action or condition it cannot read;
- an ID, value, state, feat, tag or picture that does not exist;
- a value compared or changed in a way that does not fit its kind;
- an `[if]` without `[end if]`, a `[one of]` without an ending.

To try one story without playing up to it, start the game with options after `--`: `--start <place>` or `--scenario <id>` skips the title screen, `--play <scene id>` (or `event:<id>`) plays a story at once, and `--set mira.trust=3` sets a value first. With **Debug tools** switched on in Settings, the Debug window (F3) runs any action line, plays any scene and shows every value.

## 14. Every type at a glance

The types most games use, with the fields that hold a story. `template.fsc` in the example game shows each with its other fields.

| Type | Is | Story fields |
|---|---|---|
| `pack` | The pack itself (in `pack.fsc`) | |
| `scenario` | A way to start a new game | `setup`, `intro` |
| `region`, `zone` | A district of the map; an area to explore | `ambient` (zone) |
| `location` | A place | `description`, `enter`, `presence`, `scent`, `actions`, `observe` |
| `door` | A door or passage between places | `description`, `shown in room`, `locked text`, `going text` |
| `character` | A person | `description`, `presence`, `scent`, `talk`, `sex`, `actions`, `gift`, `summon`, `dismiss` |
| `menu` | A list of options that repeats | `intro`, `leave text`, the options |
| `scene` | A story | The whole definition |
| `text` | A text snippet | The whole definition |
| `quest` | A storyline with stages | The stages' journal lines |
| `event` | Something found or met | `play` |
| `item` | A thing | `description`, `scent`, `use`, `given`, `on wear`, `on remove`, `worn each turn` |
| `creature` | Something to meet and fight | `encounter`, `attack`, `miss`, `defeated`, `victory`, `each round`, `fight actions` |
| `form` | A body the player can take | `each turn`; a `description` and `change` per body part |
| `values` | Values that belong to no one thing | |
| `condition` | A timed state | `enters`, `each turn`, `ends` |
| `meter` | A number with stages | `at limit` |
| `hook` | A reaction to a moment | `do` |
| `feat` | A talent of the player | `gained`, `fight actions` |
| `shop` | A place to buy, sell and trade | `intro`, `closed`, `bought`, `sold`, `traded` |
| `captivity` | Being held, round by round | `start`, `situation`, `struggle`, `escape`, `lost` and more |
| `ending` | A way the game ends, or a part of the epilogue | `play` |
| `command` | An action of the player's, available everywhere | `play` |
| `help` | A topic on the Help screen | `text` |
| `storage`, `collection` | A place to stash items; things owned that are not items | `description`; `entry`, `options` |
| `filter`, `tag`, `level`, `interest` | The player's content settings | |
| `status_bar` | The top bar and the character sheet | |
| `image` | The credit of a picture (in `images/credits.fsc`) | |

A game also sets its rules once each, in definitions of their own: `combat_rules`, `survival_rules`, `rest_rules`, `scavenge_rules`, `hunt_rules`, `level_rules`, `item_rules`, `infection_rules`, `companion_rules`, `creation_rules`, `game_mode`, `heat`, `heat_rules`, `pregnancy_rules`, `vore_rules`, `sex_rules`, `smell_rules` and `notes_rules`. Writers of stories rarely need to touch them.
