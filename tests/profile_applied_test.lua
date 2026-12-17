-- AutoSetup.ProfileApplied on EventRegistry, as another addon listening to it sees it.

return function(test, check, FakeGame)
    local LAYOUTS = {
        { name = "keyboard-pc" }, { name = "keyboard-combat" }, { name = "keyboard-tv" },
        { name = "controller-pc", controller = true },
    }

    -- Profiles for 1920x1080 ("PC") and 3840x2160 ("TV"); extra fields go to PC.
    local function Saved(extra)
        local pc = { name = "PC", keyboardLayoutBase = "keyboard-pc", keyboardLayoutTarget = "keyboard-combat",
            controllerLayoutBase = "controller-pc" }
        for k, v in pairs(extra or {}) do pc[k] = v end
        return { version = 3, profiles = {
            ["1920x1080"] = pc,
            ["3840x2160"] = { name = "TV", keyboardLayoutBase = "keyboard-tv", scale = 0.8, damageMeter = true },
        } }
    end

    -- A game with another addon that notes every announcement as { resolution, name }.
    local function GameWithListener(opts, loadsAfter)
        opts.layouts = LAYOUTS
        local game = FakeGame.new(opts)
        local heard = {}
        game:InstallAddon(function(env)
            env.EventRegistry:RegisterCallback("AutoSetup.ProfileApplied", function(_, ...)
                table.insert(heard, { ... })
            end, "Listener")
        end, loadsAfter)
        return game, heard
    end

    local PC, TV = { "1920x1080", "PC" }, { "3840x2160", "TV" }

    test("login and reload announce the profile once each, whichever addon loads first", function()
        for _, loadsAfter in ipairs({ false, true }) do
            local game, heard = GameWithListener({ saved = Saved() }, loadsAfter)
            game:Login()
            check.eq(heard, { PC }, "after login")

            game:Reload()
            check.eq(heard, { PC, PC }, "after the reload")
        end
    end)

    test("a resolution change announces the new resolution's profile", function()
        local game, heard = GameWithListener({ saved = Saved() })
        game:Login()
        game:SetResolution("3840x2160")
        check.eq(heard, { PC, TV }, "announcements")
    end)

    test("a resolution without a profile announces nothing", function()
        local game, heard = GameWithListener({ resolution = "1280x800", saved = Saved() })
        game:Login()
        check.eq(heard, {}, "after login")

        game:SetResolution("1920x1080")
        game:SetResolution("1280x800")
        check.eq(heard, { PC }, "after changing to a profile's resolution and back")
    end)

    test("saving the active profile announces it, with its new name", function()
        local game, heard = GameWithListener({ saved = Saved() })
        game:Login()
        game.env.AutoSetup.EnsureProfile("1920x1080").name = "Desk"
        game.env.AutoSetup.ApplyCurrentProfile()
        check.eq(heard, { PC, { "1920x1080", "Desk" } }, "announcements")
    end)

    test("a listener finds the whole profile applied", function()
        local game = FakeGame.new({ resolution = "3840x2160", damageMeter = true, layouts = LAYOUTS,
            saved = Saved() })
        local layout, scale, damageMeter
        game:InstallAddon(function(env)
            env.EventRegistry:RegisterCallback("AutoSetup.ProfileApplied", function()
                layout, scale, damageMeter = game:ActiveLayoutName(), env.GetCVar("uiScale"),
                    env.GetCVar("damageMeterEnabled")
            end)
        end)
        game:Login()
        check.eq(layout, "keyboard-tv", "layout")
        check.eq(tonumber(scale), 0.8, "scale")
        check.eq(damageMeter, "1", "Damage Meter")
    end)

    test("a profile applied in combat is announced once, after combat", function()
        local game, heard = GameWithListener({ saved = Saved() })
        game:Login()
        game:StartCombat()
        game:SetResolution("3840x2160")
        check.eq(heard, { PC }, "in combat")

        game:EndCombat()
        check.eq(heard, { PC, TV }, "after combat")

        game:StartCombat()
        game:EndCombat()
        check.eq(heard, { PC, TV }, "after another fight")
    end)

    test("target, combat and input mode changes announce nothing", function()
        local game, heard = GameWithListener({ saved = Saved() })
        game:Login()
        game:SetTarget(true)
        check.eq(game:LastSelectedLayout(), "keyboard-combat", "layout with a target")
        game:SetTarget(false)
        game:StartCombat()
        game:EndCombat()
        game:SetInputMode("controller")
        check.eq(game:LastSelectedLayout(), "controller-pc", "layout in the controller input mode")
        check.eq(heard, { PC }, "announcements")
    end)

    test("a controller support change at login is announced only after its reload", function()
        local game, heard = GameWithListener({ saved = Saved({ controllerSupport = true }) })
        game:Login()
        check.eq(game.reloadRequests, 1, "reloads")
        check.eq(heard, {}, "before the reload")

        game:Reload()
        check.eq(heard, { PC }, "after the reload")
    end)

    test("a pending reload popup doesn't hold the event back", function()
        local game, heard = GameWithListener({ saved = Saved({ controllerSupport = true }) })
        game.blockControllerCVar = true
        game:Login()
        check.yes(game.popupShown, "reload popup shown")
        check.eq(heard, { PC }, "announcements")
    end)

    test("an error in a listener doesn't break AutoSetup", function()
        local game = FakeGame.new({ layouts = LAYOUTS, saved = Saved() })
        game:InstallAddon(function(env)
            env.EventRegistry:RegisterCallback("AutoSetup.ProfileApplied", function() error("broken listener") end)
        end)
        game:Login()
        check.eq(#game.errors, 1, "errors reported")

        game:SetResolution("3840x2160")
        check.eq(game:LastSelectedLayout(), "keyboard-tv", "layout after the resolution change")
    end)
end
