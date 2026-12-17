# Addon profiles are switched through AceDB or a registration API, not per-addon code

A Profile can choose an Addon profile for other addons, so they follow the screen like Edit Mode does. AutoSetup finds those addons in two ways: every loaded addon that keeps its settings in AceDB, through the list of databases that library keeps, and any addon that registers itself with AutoSetup's public API. There is no code for particular addons. That covers many addons at once without maintaining support for each, and an addon with its own profile system can join without a change in AutoSetup. An addon that registers and also uses AceDB is switched through its registration.

## Considered Options

- **Code per addon**: rejected, since each one would break with that addon's updates and need work here.
- **Only announcing that a Profile applied**: other addons and helpers can still react to that event, but on its own it needs a helper addon for every addon the player wants switched.
- **Slash commands the player types in**: reaches more addons, but AutoSetup can't tell whether the switch worked or which profile is active.

## Consequences

- The registration API is public, so its shape has to stay compatible.
- AceDB creates a profile when asked for one that doesn't exist, so AutoSetup checks that the name exists first and never creates one.
- AceDB remembers the active profile per character while a Profile is account-wide, so a Profile's choice applies to every character.
- AceDB can't say whether an addon needs a reload to follow a switch. Only registered addons can ask for one.
