## AutoSetup

AutoSetup is a World of Warcraft addon that automatically applies **per‑resolution profiles** for:

- **Edit Mode layouts** (base layout + optional combat/target layout, for keyboard and for controller)
- **UI scale**
- **AddOn enable/disable sets**
- **The game's Damage Meter** (on, off or left alone)
- **Graphics settings** (render scale, quality, frame rate caps, ...)
- **Other addons' own profiles** (action bars, nameplates, unit frames, ...)

When you play on different devices (e.g. PC monitor, laptop, Steam Deck, TV) that run WoW at different resolutions, AutoSetup detects the current resolution and applies the right profile without you touching Edit Mode or the AddOns screen.

Works on Retail and WoW Forever.

---

### Why this addon exists

With a **newborn child**, playtime is short and precious.  
Switching between PC, laptop, and Steam Deck meant that every session started with:

- Manually picking the correct **Edit Mode layout** for that device
- Toggling a different set of **addons** on or off
- Adjusting **UI scale** so things were readable on small screens

AutoSetup removes that friction: once profiles are configured, you log in and just play. The addon quietly applies the correct layout, scale, and addon set based on the resolution WoW is currently running at.

---

### Features

- **Per‑resolution profiles**
  - Each profile is keyed by resolution (e.g. `1920x1080`, `1280x800`).
  - Store a friendly name, base layout, optional target/combat layout, scale, and addon set.

- **Base + target layout support**
  - `Base` layout is used out of combat / no target.
  - Optional `Target` layout is used when:
    - you are in combat, or
    - you have a target / soft enemy.
  - On WoW Forever each profile has a Base and Target layout for keyboard and for controller.
    AutoSetup uses the ones of the input mode the game is in, and switches right away when you
    toggle the controller interface in the game's options (no reload; in combat it waits until
    combat ends). A blank Base layout leaves Edit Mode alone in that input mode.

- **AddOn set management**
  - Per‑profile addon map: enable some addons, disable others.
  - Supports addon names with spaces and resolves titles (e.g. `Midnight Viewport`) to folder names.
  - Only touches the addons you list; everything else is left alone.

- **UI scale per profile**
  - Optional override for `uiScale` per resolution.

- **Damage Meter per profile**
  - Each profile can turn the game's Damage Meter on or off, or leave it alone, which is what a new profile does. No reload needed.
  - It is the same switch as the game's advanced options, not Edit Mode's Damage Meter checkbox, which only controls the preview shown while placing it.
  - Leave alone changes nothing, and nothing restores an earlier value: a profile that needs the Damage Meter on after a profile that turned it off should say On.

- **Saved graphics per profile**
  - A profile can hold a copy of the game's graphics settings, e.g. 100% render scale on the PC and 60% on a tablet. Set the graphics up in the game's options, then save them into the profile.
  - Covers render scale, the quality sliders and their raid and battleground versions, anti‑aliasing, VSync, low latency mode, texture filtering, ray traced shadows, upscaling and sharpness, variable rate shading, field of view, brightness, contrast, gamma, bloom and the frame rate caps.
  - Never covers the monitor, window mode, resolution, notch handling, graphics card or graphics API, nor settings that need a restart (triple buffering, physics). UI scale is its own setting.
  - Changing the game's graphics later doesn't change the copy: the profile's graphics come back the next time it applies. Click the button again to update them.
  - Nothing restores earlier graphics, so each screen needs its own copy: a profile without one keeps whatever the last screen set.
  - In combat the change waits until combat ends. If the game refuses a setting (e.g. one this graphics card can't do), AutoSetup names it in chat and applies the rest.

- **Addon profiles**
  - Many addons keep named profiles of their own. A profile here can choose one for each such addon, so they follow the screen too.
  - Works with every loaded addon that keeps its settings in AceDB (a library many addons use) and with any addon that registers with AutoSetup (see "For addon authors").
  - Addons are switched live whenever the profile applies; in combat the switch waits until combat ends. If an addon says it needs a reload, the reload popup comes up. AceDB can't say so: if such an addon looks half switched, `/reload`.
  - Addons you don't choose for are left alone. AutoSetup never creates an addon profile: if a chosen one no longer exists, it tells you in chat and changes nothing.
  - The choice applies to all your characters. Leave out an addon that should have a different profile per character, or that switches its profile by specialization itself.

- **Controller support per profile (WoW Forever only)**
  - Leave alone (the default for a new profile), On or Off: which input mode the game starts in for this resolution. Leave alone never changes it, so you can switch between keyboard and controller freely on one screen.
  - It only sets the input mode; it never picks the profile, which always goes by resolution.
  - This setting doesn't exist on any other flavor, so the button is hidden unless the game has the controller interface.
  - With On or Off, AutoSetup switches it at login/reload and then **reloads the UI once by itself**, which is when the switch takes effect (the game's own checkbox reloads too). The game logs an "action blocked" error for AutoSetup when this happens; the switch works regardless.
  - The game doesn't let addons change it later in a session (e.g. right when you switch resolutions), and AutoSetup never reloads by itself in combat or twice in a row. In those cases it shows the "reload required" popup instead, and applies the layouts of the input mode the game is actually in.

- **Non‑intrusive behavior**
  - Never changes your actual resolution; it only **observes** it.
  - Skips layout and addon changes in combat to avoid taint.
  - Avoids redundant layout switches and stutter when you're already on the right layout.
  - Switches layouts quietly: AutoSetup's own switches print no "layout applied" line in chat. A layout you pick in Edit Mode yourself, or the one a specialization change brings, still shows Blizzard's message.

---

### Installation

1. Copy the `AutoSetup` folder into:
   - `World of Warcraft/_retail_/Interface/AddOns/AutoSetup/`
2. Restart WoW or run `/reload`.
3. Enable **AutoSetup** on the AddOns screen.

---

### Configuration

You can configure AutoSetup via:

- **Settings → AddOns → AutoSetup**, or
- The slash command: `/autosetup` (alias: `/as`)

In the options panel:

1. **Resolution**
   - Click **Use Current** to fill in the current resolution (e.g. `1920x1080`).
2. **Profile name**
   - Any descriptive name (e.g. `PC 1440p`, `Steam Deck`, `Laptop`).
3. **Base layout** (keyboard and controller on WoW Forever)
   - Either type the layout name or click **Pick Layout** to choose from your saved Edit Mode layouts of that input mode. The game only selects a layout in its own input mode, so the controller picker lists controller layouts and the keyboard picker keyboard layouts.
   - A blank controller Base layout leaves Edit Mode alone in controller mode.
4. **Target layout (optional)**
   - Optional alternate layout used while in combat or when you have a target, one per input mode.
   - Leave blank if you only want one layout for that input mode.
5. **UI Scale**
   - Tick **Set UI scale** and adjust the slider for a per‑profile UI scale. Unticked leaves the scale alone.
6. **Damage Meter**
   - Click the button to step through `Damage Meter: Leave alone`, `On` and `Off`.
   - On and Off apply whenever the profile is applied. In combat the change waits until combat ends.
7. **Controller support** (only shown on WoW Forever)
   - Click the button to step through `Controller support: Leave alone`, `On` and `Off`.
   - Leave alone shows both the keyboard and the controller layouts; On shows only the controller ones, Off only the keyboard ones.
   - With On or Off, AutoSetup switches the input mode at the next login/reload and reloads the UI once by itself to finish. Mid-session (e.g. right after you save the profile or switch resolutions) it shows the reload popup first.
8. **Saved graphics**
   - Click **Save current graphics** to copy the graphics the game has right now, then **Save / Update** to store them. The button only works while the form's resolution is the current one.
   - **Clear** removes them, for any profile, so that it leaves graphics alone again.
   - If you change the form's resolution, the copy isn't stored for the other one.
9. **Addon Profiles**
   - Click **Add**, pick an addon, then one of its profiles. The list shows only the addons you've set.
   - Click an entry to pick another profile, or its **X** to leave that addon alone again.
   - An addon that isn't loaded stays in the list, greyed out, and its choice works again once you enable it.
10. **AddOns**
   - Comma/semicolon‑separated list of addons to enable/disable:
     - `WeakAuras, Details, Midnight Viewport`
     - `WeakAuras, !Details, !Midnight Viewport`
   - `Name` = enable that addon
   - `!Name` = disable that addon
   - Names can be either **folder names** or **titles** from the AddOns list; the addon resolves them internally.
   - **Addon features** (no reload needed): `Addon:feature` switches a single feature of a supported addon instead of the whole addon, e.g. `QoL:viewport` turns the Viewport of Quality of Life on and `!QoL:viewport` turns it off (`QoL=viewport` works too). It is applied live whenever the profile is evaluated. If the addon isn't loaded, the entry is skipped.
11. Click **Save / Update** to store the profile for that resolution.

Saved profiles are listed in the scrollable list at the bottom:

- **Edit**: loads the profile back into the form for changes.
- **X**: deletes the profile for that resolution.

---

### Behavior overview

- On login / `/reload` (once, not again after loading screens):
  - As soon as Edit Mode's layouts are loaded, AutoSetup detects the current resolution and applies:
    - Scale (if set)
    - Base or target layout of the current input mode (depending on combat/target state)
    - Addon set (enabling/disabling only the configured addons) and addon features
    - Addon profiles (only for the addons the profile chooses one for)
    - Damage Meter (if the profile says On or Off)
    - Saved graphics (if the profile has them)

- When resolution changes (e.g. window resize, different screen), or you save a profile or delete the current resolution's:
  - AutoSetup reapplies the matching profile (if any).

- When combat/target state changes:
  - AutoSetup re‑evaluates whether to be on the **base** or **target** layout and switches only if needed. Scale, addons, features, addon profiles, the Damage Meter and graphics are left alone.
  - While Edit Mode is open it doesn't switch layouts; it catches up when you close Edit Mode.

- When you switch between keyboard and controller (WoW Forever):
  - AutoSetup switches to that input mode's base or target layout. Nothing else changes and no reload is needed.

If AutoSetup detects that addons need to change for a profile, that an addon needs a reload to follow its addon profile, or that controller support needs a reload it won't do by itself, it shows a popup with **Reload UI** and **Later** buttons so you can apply those changes when it's convenient. If more than one thing needs a reload at the same time, the popup lists each reason on its own line rather than showing them one at a time.

---

### For addon authors

#### Let players choose your addon's profile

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

#### React to a profile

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

---

### Debugging

Use:

- `/autosetup debug`

This will:

- Print the current resolution.
- Dump the recent internal debug log (layout switches, resolution changes, etc.) to chat for troubleshooting.

---

### Notes

- AutoSetup never changes your screen resolution.
- It avoids making changes while you are in combat.
- AutoSetup itself is never disabled by its own addon set configuration, even if you accidentally list it with a `!`.
