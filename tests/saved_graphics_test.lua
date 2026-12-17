-- Saved graphics: a Profile's copy of the game's graphics settings, put back when the Profile applies.

return function(test, check, FakeGame)
    local PC, TV = "1920x1080", "3840x2160"

    -- Profiles for PC and TV with these Saved graphics (nil: none).
    local function Saved(pc, tv)
        return { version = 3, profiles = {
            [PC] = { name = "PC", savedGraphics = pc },
            [TV] = { name = "TV", savedGraphics = tv },
        } }
    end

    test("login puts the Saved graphics back, quietly", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1", maxFPS = "144" },
            saved = Saved({ RenderScale = "0.6", maxFPS = "60" }) }):Login()
        check.eq(game.cvars.RenderScale, "0.6", "render scale")
        check.eq(game.cvars.maxFPS, "60", "frame rate cap")
        check.no(game:ChatContains("raphics"), "a chat line about graphics")
    end)

    test("a resolution change applies the new Profile's Saved graphics", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1" },
            saved = Saved({ RenderScale = "1" }, { RenderScale = "0.6" }) }):Login()
        check.eq(game:CVarSets("RenderScale"), {}, "writes at login, where it matches")

        game:SetResolution(TV)
        check.eq(game.cvars.RenderScale, "0.6", "render scale on the TV")
        game:SetResolution(PC)
        check.eq(game.cvars.RenderScale, "1", "render scale back on the PC")
    end)

    test("values that only differ in format aren't written", function()
        local game = FakeGame.new({
            cvars = { RenderScale = "0.60000002384186", Gamma = "1.000000", MSAAQuality = "4", vsync = "1" },
            saved = Saved({ RenderScale = "0.6", Gamma = "1", MSAAQuality = "4,0", vsync = "1" }),
        }):Login()
        check.eq(game.cvarSets, {}, "CVar writes")
    end)

    test("a Profile without Saved graphics leaves graphics alone", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1" },
            saved = Saved({ RenderScale = "0.6" }, nil) }):Login()
        game.cvarSets = {}
        game:SetResolution(TV)
        check.eq(game.cvarSets, {}, "CVar writes")
        check.eq(game.cvars.RenderScale, "0.6", "render scale keeps the PC's value")
    end)

    test("refused values are named in one chat line, the rest apply, and the next time tries again", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1", shadowrt = "0", vrsValar = "0", maxFPS = "144" },
            saved = Saved({ RenderScale = "0.6", shadowrt = "3", vrsValar = "2", maxFPS = "60" }) })
        game.refusedCVars = { shadowrt = true, vrsValar = true }
        game:Login()
        check.eq(game.cvars.RenderScale, "0.6", "render scale")
        check.eq(game.cvars.maxFPS, "60", "frame rate cap")

        local lines = {}
        for _, line in ipairs(game.chat) do
            if line:find("refused", 1, true) then table.insert(lines, line) end
        end
        check.eq(#lines, 1, "chat lines about refused settings")
        check.yes(lines[1]:find("Ray Traced Shadows", 1, true), "naming the first refused setting")
        check.yes(lines[1]:find("Variable Rate Shading", 1, true), "naming the second refused setting")
        check.no(lines[1]:find("Render Scale", 1, true), "naming a setting that took")

        game.refusedCVars = {}
        game:Reload()
        check.eq(game.cvars.shadowrt, "3", "ray traced shadows once the game takes them")
    end)

    test("a setting the client doesn't have is skipped without a word", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1" },
            saved = Saved({ RenderScale = "0.6", LowLatencyMode = "3" }) }):Login()
        check.eq(game.cvars.RenderScale, "0.6", "render scale")
        check.eq(game:CVarSets("LowLatencyMode"), {}, "writes to the missing CVar")
        check.no(game:ChatContains("refused"), "a chat line")
    end)

    test("in combat nothing is written, and the end of combat catches up", function()
        local game = FakeGame.new({ cvars = { RenderScale = "1" },
            saved = Saved({ RenderScale = "1" }, { RenderScale = "0.6" }) }):Login()
        game:StartCombat()
        game:SetResolution(TV)
        check.eq(game:CVarSets("RenderScale"), {}, "writes in combat")

        game:EndCombat()
        check.eq(game.cvars.RenderScale, "0.6", "render scale after combat")
    end)

    test("overall quality is written first, and the sliders it moved are put right", function()
        for _, case in ipairs({
            { quality = "graphicsQuality", shadow = "graphicsShadowQuality", ssao = "graphicsSSAO" },
            { quality = "raidGraphicsQuality", shadow = "raidGraphicsShadowQuality", ssao = "raidGraphicsSSAO" },
        }) do
            local game = FakeGame.new({
                cvars = { [case.quality] = "9", [case.shadow] = "5", [case.ssao] = "1" },
                saved = Saved({ [case.quality] = "3", [case.shadow] = "5", [case.ssao] = "2" }),
            })
            game.cvarEffects[case.quality] = { [case.shadow] = "2", [case.ssao] = "2" }
            game:Login()
            check.eq(game.cvars[case.quality], "3", case.quality)
            -- Matched before the quality moved it.
            check.eq(game.cvars[case.shadow], "5", case.shadow)
            -- The quality already brought it to the saved value.
            check.eq(game:CVarSets(case.ssao), {}, "writes to " .. case.ssao)
        end
    end)

    test("capturing copies the graphics the client has and leaves out the excluded settings", function()
        local graphics = { RenderScale = "0.75", raidGraphicsQuality = "4", RAIDsettingsEnabled = "1",
            graphicsViewDistance = "7", cameraFov = "90", MSAAQuality = "4,0", useMaxFPS = "1", maxFPS = "60",
            bloomUserMult = "0.4" }
        local cvars = { gxMonitor = "1", gxMaximize = "1", gxWindowedResolution = "1920x1080",
            NotchedDisplayMode = "1", gxAdapter = "GPU", gxapi = "D3D12", useUiScale = "1",
            gxMaxFrameLatency = "3", physicsLevel = "1", farclip = "8000",
            useHighResTextures = "1" }
        for name, value in pairs(graphics) do cvars[name] = value end
        local game = FakeGame.new({ cvars = cvars }):Login()

        check.eq(game.env.AutoSetup.CaptureGraphics(), graphics, "captured graphics")
        check.eq(game.cvarSets, {}, "CVar writes")
    end)

    test("changing the game's graphics doesn't change the copy, which returns at the next login", function()
        local saved = { RenderScale = "0.6" }
        local game = FakeGame.new({ cvars = { RenderScale = "1" }, saved = Saved(saved) }):Login()
        game.cvars.RenderScale = "0.9"
        game:Reload()
        check.eq(game:SavedDB().profiles[PC].savedGraphics, saved, "Saved graphics")
        check.eq(game.cvars.RenderScale, "0.6", "render scale")
    end)
end
