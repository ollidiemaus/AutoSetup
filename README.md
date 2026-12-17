# AutoSetup

**Play WoW on more than one screen? AutoSetup sets up your UI for each one.**

Desktop, laptop, Steam Deck or TV: make one profile per screen resolution, and AutoSetup applies the right one when you log in. No more picking Edit Mode layouts and toggling addons every time you switch.

Works on Retail and WoW Forever.

## What a profile can change

- **Edit Mode layout**, with an optional second one for when you're in combat or have a target
- **UI scale**
- **Addons** to turn on or off
- **Other addons' profiles**, such as your action bars or nameplates (any addon that uses AceDB, and many do)
- **Graphics settings**, such as full quality on the PC and lower on the Steam Deck
- **Damage Meter** on or off
- **Controller support** on or off, with separate layouts for keyboard and controller (WoW Forever only)

Everything except the layout is optional, and AutoSetup leaves alone whatever you don't set.

## Getting started

1. Type `/as` to open the options.
2. Click **Use Current** to fill in your resolution, and give the profile a name.
3. Pick a layout and anything else you want to change.
4. Click **Save / Update**, then do the same on your other devices.

In the AddOns box, separate names with commas and put `!` in front of an addon to turn it off: `WeakAuras, !Details`.

## Good to know

- Turning addons on or off needs a UI reload. AutoSetup asks first, so you can do it later.
- If your resolution or profile changes in the middle of a fight, AutoSetup waits until combat ends.
- With controller support set to On or Off, the UI may reload once by itself at login, and the game may show an "action blocked" error. The switch still works.
- Something not working? `/autosetup debug` shows what AutoSetup did.

## For addon authors

Let players pick your addon's profile in AutoSetup, or react when a profile is applied: see [the guide](https://github.com/ollidiemaus/AutoSetup/blob/main/docs/addon-authors.md).
