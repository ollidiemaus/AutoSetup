-- Addon profiles: what the other addon, the player and the saved file see when a Profile chooses one.

return function(test, check, FakeGame)
    local PC, TV = "1920x1080", "3840x2160"

    -- Profiles for PC and TV with these Addon profile choices (nil: none).
    local function Saved(pc, tv)
        return { version = 3, profiles = {
            [PC] = { name = "PC", addonProfiles = pc },
            [TV] = { name = "TV", addonProfiles = tv },
        } }
    end

    -- Install an addon that registers with AutoSetup's API. state is what it keeps and what it was
    -- asked: current, names, sets (every SetProfile name) and result (what SetProfile returns).
    local function InstallRegistered(game, folder, state)
        state.names = state.names or { "Desk", "Couch" }
        state.current = state.current or "Desk"
        state.sets = {}
        game:InstallAddon(function(env)
            env.AutoSetup.RegisterAddonProfiles(folder, {
                GetProfiles = function() return state.names end,
                GetCurrentProfile = function() return state.current end,
                SetProfile = function(name)
                    table.insert(state.sets, name)
                    if state.result == false then return false end
                    state.current = name
                    return state.result or true
                end,
            })
        end, true)
        return state
    end

    test("a registered addon switches at login and on a resolution change", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Desk" }, { Bars = "Couch" }) })
        local bars = InstallRegistered(game, "Bars", { current = "Couch" })
        game:Login()
        check.eq(bars.sets, { "Desk" }, "switches at login")

        game:SetResolution(TV)
        check.eq(bars.sets, { "Desk", "Couch" }, "switches after the resolution change")
        check.no(game.popupShown, "reload popup")
    end)

    test("an addon already on the chosen Addon profile is left untouched", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Desk" }) })
        local bars = InstallRegistered(game, "Bars", { current = "Desk" })
        game:Login()
        check.eq(bars.sets, {}, "switches")
    end)

    test("an addon the Profile doesn't choose for is left alone", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Couch" }, nil) })
        local bars = InstallRegistered(game, "Bars", {})
        local chat = InstallRegistered(game, "Chat", {})
        game:Login()
        game:SetResolution(TV)
        check.eq(bars.sets, { "Couch" }, "the chosen addon's switches")
        check.eq(chat.sets, {}, "the other addon's switches")
    end)

    test("a switch by hand is undone the next time the Profile applies", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Desk" }) })
        local bars = InstallRegistered(game, "Bars", {})
        game:Login()
        bars.current = "Couch"
        game:Reload()
        check.eq(bars.current, "Desk", "Addon profile after the reload")
    end)

    test("a missing Addon profile gets one chat line, no switch, and the choice is kept", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Tablet" }) })
        local bars = InstallRegistered(game, "Bars", {})
        game:Login()
        check.eq(bars.sets, {}, "switches")
        local lines = 0
        for _, line in ipairs(game.chat) do
            if line:find("Tablet", 1, true) then lines = lines + 1 end
        end
        check.eq(lines, 1, "chat lines about it")
        check.eq(game:SavedDB().profiles[PC].addonProfiles, { Bars = "Tablet" }, "saved choice")
    end)

    test("a choice for an addon that isn't loaded is skipped silently and kept", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Couch" }) })
        game:Login()
        check.no(game:ChatContains("Bars"), "chat line about it")
        check.eq(game:SavedDB().profiles[PC].addonProfiles, { Bars = "Couch" }, "saved choice")

        local bars = InstallRegistered(game, "Bars", {})
        game:Reload()
        check.eq(bars.sets, { "Couch" }, "switches once it loads")
    end)

    test("in combat the switch waits until combat ends", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Desk" }, { Bars = "Couch" }) })
        local bars = InstallRegistered(game, "Bars", {})
        game:Login()
        game:StartCombat()
        game:SetResolution(TV)
        check.eq(bars.sets, {}, "switches in combat")

        game:EndCombat()
        check.eq(bars.sets, { "Couch" }, "switches after combat")
    end)

    test("an addon that needs a reload brings up the reload popup, once", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Couch" }) })
        InstallRegistered(game, "Bars", { result = "reload" })
        game:Login()
        check.yes(game.popupShown, "reload popup")
        check.yes(game.popupText:find("Bars", 1, true), "the popup names the addon")
        check.eq(game.reloadRequests, 0, "reloads without asking")

        game.popupShown = false
        game:Reload()
        check.no(game.popupShown, "reload popup after the reload")
    end)

    test("an addon that can't switch costs only its own switch", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Couch", Chat = "Couch" }) })
        InstallRegistered(game, "Bars", { result = false })
        local chat = InstallRegistered(game, "Chat", {})
        game:Login()
        check.eq(chat.sets, { "Couch" }, "the other addon's switches")
        check.no(game.popupShown, "reload popup")
        check.eq(game:SavedDB().profiles[PC].addonProfiles.Bars, "Couch", "saved choice")
    end)

    test("an error in any of an addon's functions costs only its own switch", function()
        for _, broken in ipairs({ "GetProfiles", "GetCurrentProfile", "SetProfile" }) do
            local saved = Saved({ Bars = "Couch", Aura = "Couch", Chat = "Couch" })
            saved.profiles[PC].damageMeter = true
            local game = FakeGame.new({ saved = saved, damageMeter = true })
            local aura = InstallRegistered(game, "Aura", {})
            game:InstallAddon(function(env)
                local api = {
                    GetProfiles = function() return { "Desk", "Couch" } end,
                    GetCurrentProfile = function() return "Desk" end,
                    SetProfile = function() return true end,
                }
                api[broken] = function() error("broken " .. broken) end
                env.AutoSetup.RegisterAddonProfiles("Bars", api)
            end, true)
            local chat = InstallRegistered(game, "Chat", {})
            game:Login()
            check.eq(#game.errors, 1, broken .. ": errors reported")
            check.eq(aura.sets, { "Couch" }, broken .. ": an addon before it")
            check.eq(chat.sets, { "Couch" }, broken .. ": an addon after it")
            check.eq(game.cvars.damageMeterEnabled, "1", broken .. ": the rest of the Profile")
        end
    end)

    test("a listener to AutoSetup.ProfileApplied finds the Addon profile switched", function()
        local game = FakeGame.new({ saved = Saved({ Bars = "Couch" }) })
        local bars = InstallRegistered(game, "Bars", {})
        local seen
        game:InstallAddon(function(env)
            env.EventRegistry:RegisterCallback("AutoSetup.ProfileApplied", function() seen = bars.current end)
        end)
        game:Login()
        check.eq(seen, "Couch", "Addon profile at the announcement")
    end)

    test("registering without the three functions is an error for the author", function()
        local game = FakeGame.new()
        game:Login()
        local register = game.env.AutoSetup.RegisterAddonProfiles
        check.no(pcall(register, "Bars", nil), "no api")
        check.no(pcall(register, "Bars", { GetProfiles = function() end }), "half an api")
        check.no(pcall(register, nil, {}), "no name")
    end)

    ---------------------------------------------------------------------------
    -- AceDB addons
    ---------------------------------------------------------------------------

    local TOMTOM = { name = "TomTom", title = "TomTom Waypoints" }

    -- Install an addon that keeps its settings in AceDB under the global globalName. Returns its saved
    -- table, which like a saved file outlives a reload: sv.current is the active Addon profile.
    local function InstallAce(game, globalName, setup)
        local sv = { current = "Desk", profiles = { Desk = {}, Couch = {} } }
        game:InstallAddon(function(env)
            env[globalName] = sv
            local db = FakeGame.LoadAceDB(env):New(globalName)
            if setup then setup(db, env) end
        end)
        return sv
    end

    -- What the form offers, as { key, title } pairs.
    local function Offered(game)
        local offered = {}
        for _, addon in ipairs(game.env.AutoSetup.GetAddonsWithProfiles()) do
            table.insert(offered, { addon.key, addon.title })
        end
        return offered
    end

    test("an AceDB addon switches at login and on a resolution change, with no reload popup", function()
        local game = FakeGame.new({ saved = Saved({ TomTomDB = "Couch" }, { TomTomDB = "Desk" }) })
        local sv = InstallAce(game, "TomTomDB")
        game:Login()
        check.eq(sv.current, "Couch", "Addon profile after login")

        game:SetResolution(TV)
        check.eq(sv.current, "Desk", "Addon profile after the resolution change")
        check.no(game.popupShown, "reload popup")
    end)

    test("a missing Addon profile is never created in an AceDB addon", function()
        local game = FakeGame.new({ saved = Saved({ TomTomDB = "Tablet" }) })
        local sv = InstallAce(game, "TomTomDB")
        game:Login()
        check.eq(sv.current, "Desk", "Addon profile")
        check.eq(sv.profiles, { Desk = {}, Couch = {} }, "the addon's profiles")
        check.yes(game:ChatContains("Tablet"), "chat line about it")
    end)

    test("a registration wins over AceDB for the same addon", function()
        for _, key in ipairs({ "TomTom", "TomTomDB" }) do
            local game = FakeGame.new({ addons = { TOMTOM }, saved = Saved({ [key] = "Couch" }) })
            local sv = InstallAce(game, "TomTomDB")
            local registered = InstallRegistered(game, "TomTom", {})
            game:Login()
            check.eq(registered.sets, { "Couch" }, key .. ": switches through the registration")
            check.eq(sv.current, "Desk", key .. ": the AceDB profile")
            check.eq(Offered(game), { { "TomTom", "TomTom Waypoints" } }, key .. ": offered")
        end
    end)

    test("a choice saved for the registration beats an older one saved for AceDB", function()
        local game = FakeGame.new({ addons = { TOMTOM },
            saved = Saved({ TomTomDB = "Tablet", TomTom = "Couch" }) })
        InstallAce(game, "TomTomDB")
        local registered = InstallRegistered(game, "TomTom", {})
        game:Login()
        check.eq(registered.sets, { "Couch" }, "switches")
        check.no(game:ChatContains("Tablet"), "chat line about the older choice")
    end)

    test("the form offers each loaded addon with profiles once, by title where it's known", function()
        local game = FakeGame.new({ addons = { TOMTOM, { name = "Tom", title = "Tom" },
            { name = "Bars", title = "Action Bars" } } })
        InstallAce(game, "TomTomDB", function(db) db:RegisterNamespace("Arrow") end)
        InstallAce(game, "TomTomWaypoints")
        InstallAce(game, "ElvDB")
        InstallRegistered(game, "Bars", {})
        game:Login()
        check.eq(Offered(game), {
            { "Bars", "Action Bars" },
            { "ElvDB", "ElvDB" },
            { "TomTomDB", "TomTom Waypoints" },
            { "TomTomWaypoints", "TomTom Waypoints (TomTomWaypoints)" },
        }, "offered")
        check.eq(game.env.AutoSetup.GetAddonProfileNames("TomTomDB"), { "Couch", "Desk" }, "its profiles")
    end)

    test("titles are offered without their color codes, in order", function()
        local game = FakeGame.new({ addons = { { name = "Zed", title = "|cff00ff00Action|r Zed" },
            { name = "Bars", title = "Bars" } } })
        InstallRegistered(game, "Bars", {})
        InstallRegistered(game, "Zed", {})
        game:Login()
        check.eq(Offered(game), { { "Zed", "Action Zed" }, { "Bars", "Bars" } }, "offered")
    end)

    test("an AceDB database without a global is not offered", function()
        local game = FakeGame.new()
        InstallAce(game, "HiddenDB", function(_, env) env.HiddenDB = nil end)
        game:Login()
        check.eq(Offered(game), {}, "offered")
    end)

    test("without AceDB only registered addons are offered", function()
        local game = FakeGame.new({ addons = { { name = "Bars", title = "Action Bars" } } })
        InstallRegistered(game, "Bars", {})
        game:Login()
        check.eq(Offered(game), { { "Bars", "Action Bars" } }, "offered")
        check.eq(game.env.AutoSetup.GetAddonProfileNames("TomTomDB"), nil, "profiles of an addon that isn't loaded")
    end)
end
