# Kudos

Kudos is a WoW Forever addon that thanks other players for common Classic class buffs, including Mark of the Wild, Arcane Intellect, Fortitude, and paladin blessings.

When WoW identifies the caster, Kudos waits one second and picks a random friendly emote aimed at them. Casters don't have to be in your party: if no unit token is available, Kudos looks up the caster's name from the aura's caster GUID. Each caster has a ten-second cooldown after an emote. Kudos skips self-buffs, combat, and casters WoW doesn't identify.

## Install

Download the ZIP from [Releases](https://github.com/LarsEckart/Kudos/releases), extract the `Kudos` folder into `World of Warcraft/_forever_/Interface/AddOns`, and restart WoW.

In game, use `/kudos` to see which active buffs Kudos tracks, or `/kudos debug` to toggle logging for new buffs.
