# Class Marks Forever changelog

## 1.9.0

- **New options menu.** Four tabs instead of five (Who, Icons, Healers, More), with every setting in one place. Your settings carry over
- **Quick setup.** One click for Everyone, Enemies only, Enemy healers, All healers or My target only
- **Choose who gets icons for each side.** Set enemies, your group and other friendly players to Everyone, Healers only or Nobody, so you can mark only the enemy's healers and still see your whole group
- **Known healers list.** See everyone ClassMarks has on file as a healer, mark or unmark your target with a button, and remove anyone it got wrong
- **A key to mark healers.** Put your mouse over a player and press it to mark them as a healer, and again to unmark them. Set it under Healers, or in the game's Keybindings under ClassMarks
- **Setup check finds the most common problem.** It now looks at the game's "Always Show Nameplates" setting. With that off, most players have no nameplate out of combat, so no icons. The Setup check button is at the top of the options, and a warning shows there while nameplates are hidden
- **Better preview.** It now shows an enemy healer, an enemy DPS, your healer, your tank and your DPS, and follows your Who choices. It's drawn by the same code as real nameplates, so what you see is what you get
- The setup check opens at login while the game hides nameplates. Switch that off under More
- Fixed: slider knobs sat too far to the right
- `Settings.lua` is gone. It was a workaround for a beta that didn't save settings. If you still have the file, you can delete it
- This version adds new files, so restart the game after updating. `/reload` isn't enough

## 1.8.0

- Enemy healers in battlegrounds. ClassMarks now works out who's healing from the order of the scoreboard, and gives them the healer glow, icon and arrow even if you've never met them. It needs about two minutes of fighting first.
- A ? on the healer icon means likely, not certain. A hybrid who heals a lot and does little damage can be called a healer by mistake.
- When a battleground ends, ClassMarks remembers who really healed for two weeks, so the next time you meet them they're flagged straight away, with no ?.
- Mark healers yourself: target a player and use `/classmarks healer`, `/classmarks nothealer` or `/classmarks unmark`. `/classmarks healers` lists the healers spotted this match, and `/classmarks forget` clears them all.
- New "Healers only" setting (Who & Where, or `/classmarks healersonly`): icons on healers and nobody else, not even your target.
- The healer glow and arrow now show even with the class, spec and role icons all turned off.
- The healer arrow now shows when the icons sit beside the health bar, as they do on Plater and ElvUI. Before, it only showed above the name.
- Fixed Horde players losing their class icons if you left the scoreboard on the Alliance tab, and the other way round.
- `/classmarks debug` now says when the game has locked a nameplate, and shows how a healer was worked out.
- New setting: Healers > Spot battleground healers. While it's on, your scoreboard is re-sorted when it's closed. Your own tab and sorting come back when you open it.

## 1.7.0

- Spec and role in player tooltips: hover a player and their tooltip shows their spec (with its icon) and role, in their class colour, once ClassMarks knows them. Switch it off under Show → Tooltips.

## 1.6.0

- New setup check: the first time you log in with ClassMarks, a window shows what has to be on for the icons to appear (enemy nameplates, friendly player nameplates, ClassMarks itself), with a Turn on button for each, plus a few tips.
- It opens again at login if no nameplates are on at all, so nothing could show. Clear "Show this at login when no nameplates are on" to stop that.
- Open it any time with `/classmarks setup` or the Setup check button at the top of the options.

## 1.5.0

- Arrange the icons yourself: drag any icon in the options preview (class, spec, role, spec name, healer arrow). Tanks, healers and DPS each have their own arrangement, so moving the tank's class icon moves it on tank nameplates only. Players whose role isn't known yet use the DPS arrangement. Position switches to the new Custom option on your first drag, starting from what the preview showed.
- The arrangement scales with icon size, so changing Size later keeps it intact.
- Reset arrangement button under Icons → Position.
- Reset to defaults button at the top of the options, after a yes/no.

## 1.4.0

- New Show tab (Options → AddOns → ClassMarks → Show): every icon on or off on its own. Class icon, class glow, spec icon, spec name, tank, healer and DPS icons, enemy and friendly healer glows, and the healer arrow.
- The role icon now has a switch per role, so you can hide just the tank icon, for example. Your old role settings carry over.
- The preview now shows a tank, a healer and a DPS player side by side, each drawn with your settings.

## 1.3.0

- Class icons in battlegrounds. The game hides enemy classes there, so ClassMarks reads them from the battleground scoreboard, matching players by name.
- Classes are remembered by name for a week, and talent inspects are filed under the player's name too, so people you've inspected out in the world keep their spec and role in battlegrounds.
- New Position setting (Options → AddOns → ClassMarks → Icons): Auto, Above the name, Left of the bar, Right of the bar. Auto puts the icons beside the health bar on Plater and ElvUI plates, clear of their buffs, and above the name on Blizzard's own.
- Icons now draw on top of Plater and ElvUI frames instead of behind them.
- The neutral-bars option no longer does anything inside instances.
- New `/classmarks debug` command: shows what the game reports about your target, for bug reports.
- Known limit: enemy spec and role can't be shown in battlegrounds for players you haven't inspected before. Forever hides spec, casts and buffs from addons there.

## 1.2.1

- Fixed an error at login from the new neutral-bars option, which also stopped icons appearing on nameplates already on screen.
- The neutral-bars option now finds the friendly nameplate setting under any of its names, and says so if it can't.

## 1.2.0

- New option to give unflagged players of the other faction a nameplate (Options → AddOns → ClassMarks → Who & Where → Bars on neutral other-faction players, or `/classmarks neutral`). The game normally shows them no bar; this turns friendly nameplates on and hides the extra bars on your own faction and friendly NPCs.
- Players of the other faction now count as enemies even when they aren't flagged, so they follow the Enemy players filter and their healers get the enemy highlight.

## 1.1.1

- Fixed icons not showing on nameplates drawn by Plater (including UI packs that use it, such as NaowhUI). Icons now sit on the name of whichever nameplate addon is drawing it: Plater, ElvUI and other oUF-based addons, or Blizzard's own.
- New `/classmarks anchor` command: shows what your target's icons are attached to, to help with nameplate addon reports.

## 1.1.0

- Role icons redrawn at high resolution, so they stay sharp at any icon size.
- New option to hide the class icon and show just spec and role (Options → AddOns → ClassMarks → Icons → Class icon).

## 1.0.0

First release.

- Class icon above player nameplates, for everyone around you or just your target.
- Spec from each player's talents, shown as an icon, as text, or both. The text fits itself: it shrinks, then shortens (Resto, BM, Affli), and can be shown in capitals.
- Role icon (tank, healer, DPS) from talents, or from the group role for your party and raid. Feral Druids count as tanks in Bear Form.
- Enemy healers get a pulsing red glow and arrow, and friendly healers a softer green one. Both colours are adjustable.
- Your target can be shown larger, and everyone else dimmed while you have a target.
- Filters for enemy players, friendly players, your group and NPCs. Options to hide while resting, show only in PvP, and show always, only in combat or only out of combat.
- Players nearby are inspected quietly, one at a time, and remembered for a week. In combat only your target is inspected.
- Options under Options → AddOns → ClassMarks, with a live preview. `/classmarks` for commands.
