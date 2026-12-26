# Class Marks Forever

**Know who you're looking at.**

**[Download Class Marks Forever on CurseForge](https://www.curseforge.com/wow/addons/class-marks-forever)**

ClassMarks is a World of Warcraft: Forever addon that puts each player's class, spec and role above their nameplate. Healers stand out with a glow and a bobbing arrow, including enemy healers in battlegrounds.

## Features

- **Class, spec and role:** each icon has its own switch, and the spec can show as an icon, a name, or both
- **Healers highlighted:** red for enemies and green for friends, or any colours you like
- **Battleground healers:** the game hides enemy specs there, so ClassMarks works out who's healing from the order of the scoreboard
- **Mark only who you care about:** everyone, healers only or nobody, set separately for enemies, your group and other friendly players
- **Mark healers yourself:** put your mouse over a player and press your healer key, and fix the list whenever it's wrong
- **Live preview:** drag any icon to move it, with a separate arrangement for tanks, healers and DPS
- **Works with other nameplates:** Blizzard's own, Plater, ElvUI and NaowhUI
- **Tooltips:** spec and role when you hover a player

## Installing

1. Install [Class Marks Forever from CurseForge](https://www.curseforge.com/wow/addons/class-marks-forever). The CurseForge app keeps it up to date for you. If you download the zip there instead, copy its `ClassMarks` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Fully restart the game. `/reload` doesn't pick up new files.
3. Log in. A setup check shows which nameplates have to be on, and turns them on for you.

## Commands

| Command | What it does |
| --- | --- |
| `/classmarks` | open the options |
| `/classmarks setup` | check what has to be on for the icons to show |
| `/classmarks on`, `/classmarks off` | switch ClassMarks on or off |
| `/classmarks all`, `/classmarks target` | icons on everyone, or only your target |
| `/classmarks healersonly` | icons on healers and nobody else |
| `/classmarks key` | set the key that marks healers |
| `/classmarks healer`, `/classmarks nothealer` | mark your target as a healer, or as not one |
| `/classmarks unmark` | go back to working your target out |
| `/classmarks healers` | list the healers spotted this battleground |
| `/classmarks forget` | forget every known healer |
| `/classmarks size 30`, `/classmarks offset 4` | icon size (16 to 64) and height (-20 to 60) |
| `/classmarks npc`, `/classmarks neutral` | icons on NPCs, nameplates for unflagged players of the other faction |
| `/classmarks role`, `/classmarks debug`, `/classmarks anchor` | what ClassMarks knows about your target, for bug reports |
| `/classmarks reset` | back to the defaults |

## Game versions

Built for World of Warcraft: Forever only.

## Reporting a bug

Open an issue and say what went wrong and where you were. If a player's icons are missing or wrong, target them, type `/classmarks debug`, and include what it prints.

## The code

ClassMarks is plain Lua with no libraries. The addon is in `ClassMarks/`:

| File | What's in it |
| --- | --- |
| `ClassMarks.lua` | who gets icons, how class, spec and role are worked out, spotting healers, settings and commands |
| `Icons.lua` | drawing the icons, for both nameplates and the preview |
| `Options.lua`, `Widgets.lua` | the options tabs, and the controls they're built from |
| `Preview.lua` | the live preview and dragging icons |
| `Setup.lua` | the setup check |
| `Bindings.xml` | the healer key, for the game's Keybindings page |

The tests run the addon's real code against a small stand-in for the game:

```
pip install lupa
python3 test/run.py
```

[Changelog](CHANGELOG.md)
