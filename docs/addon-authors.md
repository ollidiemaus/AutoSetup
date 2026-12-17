# For addon authors

## Let players choose your addon's profile

If your addon has profiles, players can choose one per screen in AutoSetup. An addon that uses AceDB needs nothing for that. Any other addon registers, and so can one with AceDB that wants to control how the switch happens:

```lua
-- in the TOC:  ## OptionalDeps: AutoSetup
if AutoSetup and AutoSetup.RegisterAddonProfiles then
    AutoSetup.RegisterAddonProfiles("MyAddon", {
        GetProfiles = function() return { "Desk", "Couch" } end,
        GetCurrentProfile = function() return MyAddonDB.activeProfile end,
        SetProfile = function(name)
            -- switch to the profile
            return true
        end,
    })
end
```

- The first argument is your addon's folder name. The functions are called without a `self`.
- `GetProfiles()` returns a list of names, `GetCurrentProfile()` the active one.
- `SetProfile(name)` returns `true` if it switched, `false` if it couldn't, or `"reload"` if the switch needs a reload, which brings up AutoSetup's reload popup. It is only called out of combat, with a name from `GetProfiles()` that isn't the active one.
- `GetCurrentProfile()` has to return the new name right after the switch, also while its reload is still pending. Otherwise AutoSetup can't tell that a change back is needed, or the popup comes back after the reload.
- Register while your addon loads, or at `PLAYER_LOGIN` at the latest. A later registration is picked up the next time a profile applies.
- A registration wins over AceDB for the same addon. AutoSetup matches the two by name: the global your database uses has to start with your folder name (`MyAddonDB` for `MyAddon`), otherwise players see both.

## React to a profile

AutoSetup triggers `AutoSetup.ProfileApplied` on the game's `EventRegistry` each time it has applied a profile, so your addon can follow the screen without detecting resolutions itself:

```lua
EventRegistry:RegisterCallback("AutoSetup.ProfileApplied", function(_, resolution, profileName)
    -- resolution: "1920x1080", profileName: "PC 1440p"
end, "MyAddon")
```

- **Values**: the resolution as `"WIDTHxHEIGHT"`, then the profile's name. Use the resolution as your key, since the player can rename a profile. The callback's first argument is the owner you registered with (`"MyAddon"` above), as for every `EventRegistry` callback.
- **When**: at login and after a reload, when the resolution changes, and when the player saves a profile (always with the profile in use, also if another one was saved). It comes once AutoSetup has applied the whole profile. If that happens in combat, it comes after combat.
- **Not for**: base/target layout switches, input mode switches (keyboard/controller), and a resolution without a profile.
- The same profile can be announced more than once in a row, so your callback has to cope with that.
- Two things can still be pending when it comes: a change that needs a reload (e.g. the addon set), and the layout switch, while the player has Edit Mode open or if the game is slow to load its layouts at login.
- Register when your addon loads. It needs no dependency on AutoSetup: the load order doesn't matter, and without AutoSetup the event just never comes.
