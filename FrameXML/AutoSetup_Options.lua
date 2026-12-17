-- Options UI controller for AutoSetup

local addonName, AutoSetup = ...
AutoSetup = AutoSetup or {}

local GetCurrentResolution = AutoSetup.GetCurrentResolution

-- Parse addons string: "Addon1, !Addon2, WeakAuras"
--  "Name"  => enable
--  "!Name" => disable
local function ParseAddonsString(str)
    if not str then return nil end
    local trimmed = str:gsub("^%s*(.-)%s*$", "%1")
    if trimmed == "" then return nil end

    local map = {}
    -- Split ONLY on commas/semicolons/newlines; allow spaces inside addon names
    for rawToken in string.gmatch(trimmed, "[^,;\n\r]+") do
        local token = rawToken:gsub("^%s*(.-)%s*$", "%1") -- trim spaces around
        if token ~= "" then
            local disable = false
            if token:sub(1, 1) == "!" then
                disable = true
                token = token:sub(2)
                token = token:gsub("^%s*(.-)%s*$", "%1") -- trim again after '!'
            end
            if token ~= "" then
                map[token] = not disable
            end
        end
    end
    return next(map) and map or nil
end

local function BuildAddonsString(...)
    local parts = {}
    for _, tbl in ipairs({ ... }) do
        for name, enabled in pairs(tbl) do
            if enabled then
                table.insert(parts, name)
            else
                table.insert(parts, "!" .. name)
            end
        end
    end
    table.sort(parts)
    return table.concat(parts, ", ")
end

local ASP = AutoSetup.Print

-- Find the installed addon matching a user-entered name or title (case-insensitive).
-- Returns its folder name, or nil.
local function ResolveAddonName(userName)
    local lowerUser = string.lower(userName)
    for i = 1, AutoSetup.GetAddOnCount() do
        local name, title = AutoSetup.GetAddOnNameAndTitle(i)
        if name then
            local lowerTitle = title and string.lower(title) or nil
            if lowerUser == string.lower(name) or (lowerTitle and lowerUser == lowerTitle) then
                return name
            end
        end
    end
    return nil
end

-- Split the parsed entries into addons and addon features. "Provider:feature" entries (or
-- "Provider=feature") whose provider is a known feature provider (e.g. "QoL:viewport") become
-- features, keyed by the provider's folder name and the lowercased feature; everything else stays an
-- addon, so titles that contain a colon or "=" keep working.
local function SplitFeatures(userMap)
    if not userMap then return nil, nil end

    local addons, features = {}, {}
    for userName, enabled in pairs(userMap) do
        local provider, feature = AutoSetup.SplitFeatureKey((userName:gsub("=", ":")))
        local folder = provider and ResolveAddonName(provider:gsub("^%s*(.-)%s*$", "%1"))
        if folder and AutoSetup.FeatureProviders[folder] then
            features[folder .. ":" .. feature:gsub("^%s*(.-)%s*$", "%1"):lower()] = enabled
        else
            addons[userName] = enabled
        end
    end
    return next(addons) and addons or nil, next(features) and features or nil
end

-- Resolve user-entered addon names (which may be titles) to real folder names
local function ResolveAddonNames(userMap)
    if not userMap then return nil end

    local resolved = {}
    for userName, enabled in pairs(userMap) do
        local name = ResolveAddonName(userName)
        if name then
            resolved[name] = enabled
        else
            -- If we didn't find a matching addon, keep the raw key as a fallback,
            -- but let the user know so a typo isn't a silent no-op.
            resolved[userName] = enabled
            ASP("No installed addon matches '" ..
                userName .. "' — check the spelling; this entry will not affect any addon until corrected.")
        end
    end

    return next(resolved) and resolved or nil
end

-- Warn about features the provider (when loaded) doesn't know, so a typo isn't a silent no-op.
local function ValidateFeatures(features)
    if not features then return end
    for key in pairs(features) do
        local provider, feature = AutoSetup.SplitFeatureKey(key)
        local api = AutoSetup.GetFeatureProvider(provider)
        if api then
            -- A failed call was reported by CallFeatureProvider; the save goes on.
            local ok, enabled = AutoSetup.CallFeatureProvider(api.IsFeatureEnabled, feature)
            if ok and enabled == nil then
                ASP("'" .. provider .. "' has no feature '" .. feature .. "' — this entry will have no effect.")
            end
        end
    end
end

-- The names of the user's layouts for one input mode (controller true or false). The other mode's
-- layouts aren't offered, since the game won't select them; the presets aren't either.
local function GetLayoutNames(controller)
    local names = {}
    local manager = EditModeManagerFrame
    if manager and manager:IsInitialized() then
        for _, layoutInfo in ipairs(manager:GetLayouts()) do
            if layoutInfo.layoutName and layoutInfo.layoutType ~= Enum.EditModeLayoutType.Preset
                and AutoSetup.IsLayoutOfInputMode(layoutInfo, controller) then
                table.insert(names, layoutInfo.layoutName)
            end
        end
    end
    table.sort(names)
    return names
end

-- Shared popup for picking one entry of a list: layouts, addons and their profiles. A plain frame,
-- not a dropdown menu, which has frozen the game on WoW Forever (see the Damage Meter button).
local pickPopup
local pickPopupButtons = {}

local function HidePickPopup()
    if pickPopup then
        pickPopup:Hide()
    end
end

-- entries: { { text = , value = } }; onPick(value) runs after the popup has closed.
local function ShowPickPopup(anchorButton, entries, onPick)
    -- Toggle behavior: clicking the same button again hides the popup
    if pickPopup and pickPopup:IsShown() and pickPopup.anchorButton == anchorButton then
        HidePickPopup()
        return
    end

    if not pickPopup then
        pickPopup = CreateFrame("Frame", "AutoSetupPickPopup", UIParent, "BackdropTemplate")
        pickPopup:SetSize(220, 220)
        pickPopup:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        pickPopup:SetFrameStrata("TOOLTIP")
        pickPopup:SetClampedToScreen(true) -- the Addon profiles button sits at the panel's right edge

        -- Close button in the top-right
        local close = CreateFrame("Button", nil, pickPopup, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -3, -3)
        close:SetScript("OnClick", HidePickPopup)

        local scroll = CreateFrame("ScrollFrame", nil, pickPopup, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 10, -10)
        scroll:SetPoint("BOTTOMRIGHT", -30, 10)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(180, 400)
        scroll:SetScrollChild(content)
        pickPopup.scroll = scroll
        pickPopup.content = content
    end

    pickPopup:ClearAllPoints()
    pickPopup:SetPoint("TOPLEFT", anchorButton, "BOTTOMLEFT", 0, -2)
    pickPopup.anchorButton = anchorButton

    -- Hide existing item buttons
    for _, btn in ipairs(pickPopupButtons) do
        btn:Hide()
    end

    local y = 0
    for i, entry in ipairs(entries) do
        local btn = pickPopupButtons[i]
        if not btn then
            btn = CreateFrame("Button", nil, pickPopup.content, "GameMenuButtonTemplate")
            btn:SetSize(180, 20)
            pickPopupButtons[i] = btn
        end
        btn:SetPoint("TOPLEFT", 0, -y)
        btn:SetText(entry.text)
        local label = btn:GetFontString()
        label:SetWidth(170)
        label:SetWordWrap(false)
        btn:SetScript("OnClick", function()
            HidePickPopup()
            onPick(entry.value)
        end)
        btn:Show()
        y = y + 22
    end

    pickPopup.content:SetHeight(math.max(y, 20))
    pickPopup:Show()
end

-- Entries for ShowPickPopup where the name is the value too.
local function NameEntries(names)
    local entries = {}
    for _, name in ipairs(names) do
        table.insert(entries, { text = name, value = name })
    end
    return entries
end

local function ShowLayoutPopup(anchorButton, targetEditBox, controller)
    local entries = NameEntries(GetLayoutNames(controller))
    if #entries == 0 then
        ASP(controller and "No controller Edit Mode layouts found. Open Edit Mode in the controller interface and save a layout."
            or "No Edit Mode layouts found. Open Edit Mode once and save a layout.")
    end
    ShowPickPopup(anchorButton, entries, function(name) targetEditBox:SetText(name) end)
end

-- The panel holds the form's state until save: true = On, false = Off, nil = Leave alone.
local function SetDamageMeterState(panel, state)
    panel.damageMeterState = state
    local stateText = state == nil and "Leave alone" or state and "On" or "Off"
    panel.damageMeterButton:SetText("Damage Meter: " .. stateText)
end

-- The four layout pickers: the profile field each one edits and the input mode it belongs to.
local LAYOUT_PICKERS = {
    { field = "keyboardLayoutBase", input = "KeyboardBaseLayoutInput", controller = false },
    { field = "keyboardLayoutTarget", input = "KeyboardTargetLayoutInput", controller = false },
    { field = "controllerLayoutBase", input = "ControllerBaseLayoutInput", controller = true },
    { field = "controllerLayoutTarget", input = "ControllerTargetLayoutInput", controller = true },
}

-- Which input modes' layouts a profile with this Controller support can use: both for Leave alone,
-- the one it switches to for On or Off. Without the controller interface, keyboard only.
local function ShownInputModes(controllerSupport)
    if not AutoSetup.hasControllerInterface then return true, false end
    return controllerSupport ~= true, controllerSupport ~= false
end

-- Show the pickers of the shown input modes, stacked from the top so none leaves a gap. The popup
-- may belong to a picker that goes, so it closes.
local function UpdateLayoutPickers(panel)
    HidePickPopup()
    local keyboard, controller = ShownInputModes(panel.controllerSupportState)
    local y = -150
    for _, picker in ipairs(panel.layoutPickers) do
        local shown = keyboard
        if picker.controller then shown = controller end
        picker.input:SetShown(shown)
        if shown then
            picker.input:ClearAllPoints()
            picker.input:SetPoint("TOPLEFT", 20, y)
            y = y - 50
        end
    end
end

-- The panel holds the form's state until save: true = On, false = Off, nil = Leave alone. The value
-- is kept without the controller interface too (button hidden), so a profile synced from a client
-- with it keeps its setting.
local function SetControllerSupportState(panel, state)
    panel.controllerSupportState = state
    local stateText = state == nil and "Leave alone" or state and "On" or "Off"
    panel.controllerSupportButton:SetText("Controller support: " .. stateText)
    UpdateLayoutPickers(panel)
end

-- The panel holds the form's choices until save: panel.addonProfiles, [addon key] = Addon profile
-- name. Only these addons are listed; one that isn't loaded shows greyed out and keeps its choice.
local RefreshAddonProfileRows

local function PickAddonProfile(panel, anchorButton, key)
    local title = AutoSetup.GetAddonProfilesTitle(key)
    if not AutoSetup.IsAddonWithProfilesLoaded(key) then
        ASP(title .. " isn't loaded, so its addon profiles can't be listed. The choice is kept.")
        return
    end
    local entries = NameEntries(AutoSetup.GetAddonProfileNames(key) or {})
    if #entries == 0 then
        ASP(title .. " lists no addon profiles.")
        return
    end
    ShowPickPopup(anchorButton, entries, function(name)
        panel.addonProfiles[key] = name
        RefreshAddonProfileRows(panel)
    end)
end

local function PickAddonWithProfiles(panel, anchorButton)
    local entries = {}
    for _, addon in ipairs(AutoSetup.GetAddonsWithProfiles()) do
        if not panel.addonProfiles[addon.key] then
            table.insert(entries, { text = addon.title, value = addon.key })
        end
    end
    if #entries == 0 then
        ASP(next(panel.addonProfiles) and "No other loaded addon has addon profiles AutoSetup can switch."
            or "No loaded addon has addon profiles AutoSetup can switch.")
        return
    end
    ShowPickPopup(anchorButton, entries, function(key) PickAddonProfile(panel, anchorButton, key) end)
end

local function CreateAddonProfileRow(panel)
    local row = CreateFrame("Button", nil, panel.addonProfilesContent)
    row:SetSize(180, 20)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.removeButton = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    row.removeButton:SetSize(20, 20)
    row.removeButton:SetPoint("RIGHT")

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 2, 0)
    row.text:SetPoint("RIGHT", row.removeButton, "LEFT", -2, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    return row
end

function RefreshAddonProfileRows(panel)
    HidePickPopup() -- it may hang off a row that goes
    for _, row in ipairs(panel.addonProfileRows) do row:Hide() end

    local entries = {}
    for key, name in pairs(panel.addonProfiles) do
        table.insert(entries, { key = key, name = name, title = AutoSetup.GetAddonProfilesTitle(key) })
    end
    AutoSetup.SortByAddonTitle(entries)

    for i, entry in ipairs(entries) do
        local row = panel.addonProfileRows[i]
        if not row then
            row = CreateAddonProfileRow(panel)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 22)
            panel.addonProfileRows[i] = row
        end
        local text = entry.title .. ": " .. entry.name
        if not AutoSetup.IsAddonWithProfilesLoaded(entry.key) then
            text = "|cff888888" .. text .. " (not loaded)|r"
        end
        row.text:SetText(text)
        row:SetScript("OnClick", function(self) PickAddonProfile(panel, self, entry.key) end)
        row.removeButton:SetScript("OnClick", function()
            panel.addonProfiles[entry.key] = nil
            RefreshAddonProfileRows(panel)
        end)
        row:Show()
    end
    panel.addonProfilesContent:SetHeight(math.max(#entries * 22, 20))
end

-- addonProfiles: a Profile's saved choices, nil for none. The form works on a copy.
local function SetAddonProfiles(panel, addonProfiles)
    panel.addonProfiles = AutoSetup.ResolveAddonProfiles(addonProfiles)
    RefreshAddonProfileRows(panel)
end

-- The resolution in the form, as a profile key.
local function GetFormResolution(panel)
    return ((panel.resInput:GetText() or ""):gsub("%s+", ""):lower())
end

-- The game's graphics are those of the screen it runs on now, so they can only be saved for that one.
local function IsFormForCurrentResolution(panel)
    return GetFormResolution(panel) == GetCurrentResolution()
end

local function UpdateSaveGraphicsButton(panel)
    panel.saveGraphicsButton:SetEnabled(IsFormForCurrentResolution(panel))
end

-- The panel holds the form's Saved graphics until save (nil: none), with the resolution they belong to.
local function SetSavedGraphics(panel, graphics, resolution)
    panel.savedGraphics = graphics
    panel.savedGraphicsResolution = graphics and resolution
    panel.clearGraphicsButton:SetEnabled(graphics ~= nil)
    panel.savedGraphicsText:SetText((graphics and "Saved graphics: |cff00ff00Yes|r" or "Saved graphics: Leave alone") ..
        "\nEach screen needs its own, or it keeps the last screen's graphics.")
end

-- "base -> target" for the profile list; "none" for no Base layout.
local function LayoutPairText(base, target)
    return (base or "none") .. (target and (" -> " .. target) or "")
end

-- The layouts that apply in each input mode the profile can be in. With On or Off the game can still
-- be in the other mode (blocked, or switched by hand), so that mode's layouts show too when set.
local function ProfileLayoutsText(data)
    if not AutoSetup.hasControllerInterface then
        return "Layout: " .. LayoutPairText(data.keyboardLayoutBase, data.keyboardLayoutTarget)
    end
    local keyboard, controller = ShownInputModes(data.controllerSupport)
    keyboard = keyboard or data.keyboardLayoutBase ~= nil or data.keyboardLayoutTarget ~= nil
    controller = controller or data.controllerLayoutBase ~= nil or data.controllerLayoutTarget ~= nil
    local parts = {}
    if keyboard then
        table.insert(parts, "Keyboard: " .. LayoutPairText(data.keyboardLayoutBase, data.keyboardLayoutTarget))
    end
    if controller then
        table.insert(parts, "Controller: " .. LayoutPairText(data.controllerLayoutBase, data.controllerLayoutTarget))
    end
    return table.concat(parts, "  |  ")
end

-- nil leaves the UI scale alone; the slider only matters with the box ticked.
local function SetScaleOverride(panel, scale)
    panel.scaleCheck:SetChecked(scale ~= nil)
    panel.scaleSlider:SetEnabled(scale ~= nil)
    panel.scaleSlider:SetValue(scale or tonumber(GetCVar("uiScale")) or 1.0)
end

local function RefreshProfileList(panel)
    if not panel or not panel.listContent then return end

    panel.rows = panel.rows or {}

    for _, row in ipairs(panel.rows) do
        row:Hide()
    end

    if panel.placeholderRow then
        panel.placeholderRow:Hide()
    end

    local index = 1
    local yOffset = 0
    local hasAny = false

    for res, data in AutoSetup.IterateProfiles() do
        hasAny = true
        local row = panel.rows[index]
        if not row or not row.subtext then
            row = CreateFrame("Frame", nil, panel.listContent, "BackdropTemplate")
            row:SetSize(620, 55)
            row:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
                tile = true,
                tileSize = 16
            })
            row:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
            row:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.text:SetPoint("TOPLEFT", 10, -5)

            row.subtext = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.subtext:SetPoint("BOTTOMLEFT", 10, 5)
            row.subtext:SetJustifyH("LEFT")

            row.delBtn = CreateFrame("Button", nil, row, "UIPanelCloseButton")
            row.delBtn:SetPoint("RIGHT", -5, 0)

            row.editBtn = CreateFrame("Button", nil, row, "GameMenuButtonTemplate")
            row.editBtn:SetSize(50, 20)
            row.editBtn:SetPoint("RIGHT", row.delBtn, "LEFT", -5, 0)
            row.editBtn:SetText("Edit")

            panel.rows[index] = row
        end

        local displayName = data.name or "Profile"
        local hasAddons = (data.addonSet or data.featureSet) and "|cff00ff00Addons|r" or "|cffff0000No Addons|r"
        local scaleText = data.scale and tostring(data.scale) or "unchanged"
        local controllerText = ""
        if AutoSetup.hasControllerInterface and data.controllerSupport ~= nil then
            controllerText = data.controllerSupport and " | |cff00ff00Controller On|r" or " | |cffff0000Controller Off|r"
        end
        local damageMeterText = ""
        if data.damageMeter ~= nil then
            damageMeterText = data.damageMeter and " | |cff00ff00Meter On|r" or " | |cffff0000Meter Off|r"
        end

        local addonProfilesText = data.addonProfiles and " | |cff00ff00Addon Profiles|r" or ""

        local graphicsText = data.savedGraphics and " | |cff00ff00Graphics|r" or ""

        row.text:SetText(displayName)
        row.subtext:SetText(res .. " | Scale: " .. scaleText .. " | " .. hasAddons .. addonProfilesText ..
            controllerText .. damageMeterText .. graphicsText .. "\n" .. ProfileLayoutsText(data))

        row.delBtn:SetScript("OnClick", function()
            AutoSetup.DeleteProfile(res)
            AutoSetup.RefreshOptionsList()
            -- Another resolution's profile plays no part in what applies now. Evaluating anyway
            -- would re-apply the current profile, and deleting shouldn't change anything.
            if res == GetCurrentResolution() then AutoSetup.ApplyCurrentProfile() end
        end)

        row.editBtn:SetScript("OnClick", function()
            if not panel.nameInput then return end
            panel.nameInput:SetText(data.name or "")
            panel.resInput:SetText(res)
            for _, picker in ipairs(panel.layoutPickers) do
                picker.input:SetText(data[picker.field] or "")
            end
            SetScaleOverride(panel, data.scale)
            SetControllerSupportState(panel, data.controllerSupport)
            SetDamageMeterState(panel, data.damageMeter)
            SetAddonProfiles(panel, data.addonProfiles)
            SetSavedGraphics(panel, data.savedGraphics, res)
            panel.addonsInput:SetText(BuildAddonsString(data.addonSet or {}, data.featureSet or {}))
        end)

        row:SetPoint("TOPLEFT", 0, yOffset)
        row:Show()

        yOffset = yOffset - 60
        index = index + 1
    end

    -- Show a friendly placeholder when there are no profiles yet (use separate frame so we never reuse it as a profile row)
    if not hasAny then
        local row = panel.placeholderRow
        if not row then
            row = CreateFrame("Frame", nil, panel.listContent, "BackdropTemplate")
            row:SetSize(620, 40)
            row:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1,
                tile = true,
                tileSize = 16
            })
            row:SetBackdropColor(0.05, 0.05, 0.05, 0.6)
            row:SetBackdropBorderColor(0.2, 0.2, 0.2, 1)

            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.text:SetPoint("CENTER")

            panel.placeholderRow = row
        end
        row.text:SetText("No profiles saved yet. Fill the form above and click 'Save / Update'.")
        row:SetPoint("TOPLEFT", 0, 0)
        row:Show()
    end

    -- The scroll range follows the child's height; without this, rows past it can't be reached.
    panel.listContent:SetHeight(math.max(-yOffset, 40))
end

function AutoSetup_OpenOptionsPanel()
    if AutoSetup.optionsCategory then
        Settings.OpenToCategory(AutoSetup.optionsCategory:GetID())
    end
end

function AutoSetup_OptionsPanel_OnLoad(panel)
    panel.name                = "AutoSetup"

    -- Resolve XML-created children by name and attach them to the panel for convenience
    local baseName            = panel:GetName() or "AutoSetupOptionsPanel"
    panel.titleText           = _G[baseName .. "TitleText"]
    panel.nameInput           = _G[baseName .. "NameInput"]
    panel.resInput            = _G[baseName .. "ResInput"]
    panel.scaleCheck          = _G[baseName .. "ScaleCheck"]
    panel.scaleSlider         = _G[baseName .. "ScaleSlider"]
    panel.scaleSliderText     = _G[baseName .. "ScaleSliderText"] -- the slider template's $parentText
    panel.controllerSupportButton = _G[baseName .. "ControllerSupportButton"]
    panel.damageMeterButton   = _G[baseName .. "DamageMeterButton"]
    panel.saveGraphicsButton  = _G[baseName .. "SaveGraphicsButton"]
    panel.clearGraphicsButton = _G[baseName .. "ClearGraphicsButton"]
    panel.savedGraphicsText   = _G[baseName .. "SavedGraphicsText"]
    panel.addonProfilesButton = _G[baseName .. "AddonProfilesButton"]
    panel.addonProfilesContent = _G[baseName .. "AddonProfilesScrollFrameContent"]
    panel.addonsInput         = _G[baseName .. "AddonsInput"]
    panel.saveButton          = _G[baseName .. "SaveButton"]
    panel.clearButton         = _G[baseName .. "ClearButton"]
    panel.useCurrentResButton = _G[baseName .. "UseCurrentResButton"]
    panel.scrollFrame         = _G[baseName .. "ScrollFrame"]
    panel.listContent         = _G[baseName .. "ScrollFrameListContent"]

    if panel.titleText then
        panel.titleText:SetText("AutoSetup - Resolution Profiles")
    end

    if panel.nameInput then panel.nameInput:SetAutoFocus(false) end
    if panel.resInput then panel.resInput:SetAutoFocus(false) end
    if panel.addonsInput then panel.addonsInput:SetAutoFocus(false) end

    -- Without the controller interface there is one input mode, so the labels don't name it.
    local labels = AutoSetup.hasControllerInterface and {
        keyboardLayoutBase = "Keyboard Base Layout",
        keyboardLayoutTarget = "Keyboard Target Layout (optional, combat/target)",
        controllerLayoutBase = "Controller Base Layout (blank = leave Edit Mode alone)",
        controllerLayoutTarget = "Controller Target Layout (optional, combat/target)",
    } or {
        keyboardLayoutBase = "Base Edit Mode Layout Name",
        keyboardLayoutTarget = "Target Layout (optional, used in combat/with target)",
    }
    panel.layoutPickers = {}
    for _, info in ipairs(LAYOUT_PICKERS) do
        local input = _G[baseName .. info.input]
        local picker = { field = info.field, controller = info.controller, input = input }
        table.insert(panel.layoutPickers, picker)
        input.Label:SetText(labels[info.field] or "")
        input.PickButton:SetScript("OnClick", function()
            ShowLayoutPopup(input.PickButton, input, info.controller)
        end)
    end

    -- Controller support needs the game's controller interface; without it the button is hidden
    -- and only the keyboard pickers show. Like the Damage Meter, a button that steps through the
    -- states rather than a dropdown (see below).
    panel.controllerSupportButton:SetShown(AutoSetup.hasControllerInterface)
    SetControllerSupportState(panel, nil)
    panel.controllerSupportButton:SetScript("OnClick", function()
        local state = panel.controllerSupportState
        if state == nil then
            SetControllerSupportState(panel, true)
        elseif state then
            SetControllerSupportState(panel, false)
        else
            SetControllerSupportState(panel, nil)
        end
    end)

    -- A button that steps through the states, not a dropdown: opening a dropdown menu in the
    -- controller interface and closing the settings has frozen the game on WoW Forever.
    SetDamageMeterState(panel, nil)
    panel.damageMeterButton:SetScript("OnClick", function()
        local state = panel.damageMeterState
        if state == nil then
            SetDamageMeterState(panel, true)
        elseif state then
            SetDamageMeterState(panel, false)
        else
            SetDamageMeterState(panel, nil)
        end
    end)

    panel.addonProfileRows = {}
    SetAddonProfiles(panel, nil)
    panel.addonProfilesButton:SetScript("OnClick", function(self) PickAddonWithProfiles(panel, self) end)

    -- The resolution in the form and the game's own both decide whether the button works; the game's
    -- can change with the panel open (deferred: the new size may lag the event by a frame).
    SetSavedGraphics(panel, nil)
    UpdateSaveGraphicsButton(panel)
    panel.resInput:HookScript("OnTextChanged", function() UpdateSaveGraphicsButton(panel) end)
    panel:HookScript("OnShow", UpdateSaveGraphicsButton)
    panel:RegisterEvent("DISPLAY_SIZE_CHANGED")
    panel:SetScript("OnEvent", function()
        C_Timer.After(0.1, function() UpdateSaveGraphicsButton(panel) end)
    end)
    panel.saveGraphicsButton:SetScript("OnClick", function()
        if not IsFormForCurrentResolution(panel) then return end
        SetSavedGraphics(panel, AutoSetup.CaptureGraphics(), GetCurrentResolution())
        ASP("Copied the current graphics. Click Save / Update to store them in the profile.")
    end)
    panel.clearGraphicsButton:SetScript("OnClick", function() SetSavedGraphics(panel, nil) end)

    if panel.useCurrentResButton then
        panel.useCurrentResButton:SetScript("OnClick", function()
            panel.resInput:SetText(GetCurrentResolution())
            UpdateSaveGraphicsButton(panel)
            panel.resInput:ClearFocus()
        end)
    end

    if panel.saveButton then
        panel.saveButton:SetScript("OnClick", function()
            local name = panel.nameInput:GetText() or ""
            -- Profiles are looked up by the exact "WIDTHxHEIGHT" key GetCurrentResolution builds.
            local res = GetFormResolution(panel)
            -- Hidden pickers keep what Edit put in them, so the other input mode's layouts survive
            -- a profile set to On or Off, and a client without the controller interface.
            local layouts = {}
            for _, picker in ipairs(panel.layoutPickers) do
                local text = picker.input:GetText() or ""
                layouts[picker.field] = (text ~= "" and text) or nil
            end
            local scale = panel.scaleCheck:GetChecked()
                and tonumber(string.format("%.2f", panel.scaleSlider:GetValue())) or nil
            local controllerSupport = panel.controllerSupportState
            local addonsStr = panel.addonsInput:GetText() or ""

            if res == "" then
                ASP("Please enter a resolution.")
                return
            end
            if not res:match("^%d+x%d+$") then
                ASP("Please enter the resolution as WIDTHxHEIGHT, e.g. 1920x1080.")
                return
            end
            panel.resInput:SetText(res)
            local keyboard, controller = ShownInputModes(controllerSupport)
            -- Keyboard only (Off, or no controller interface): a Base layout is needed, as before
            -- the input modes. With controller layouts shown, a blank Base leaves Edit Mode alone.
            if keyboard and not controller and not layouts.keyboardLayoutBase then
                ASP(AutoSetup.hasControllerInterface
                    and "Please enter a keyboard Base layout, or set Controller support to Leave alone or On."
                    or "Please enter a base Edit Mode layout name.")
                return
            end
            -- A Target layout needs a Base layout of the same input mode to switch back to.
            if (keyboard and layouts.keyboardLayoutTarget and not layouts.keyboardLayoutBase)
                or (controller and layouts.controllerLayoutTarget and not layouts.controllerLayoutBase) then
                ASP("Please enter a Base layout for each Target layout, to switch back to after combat.")
                return
            end

            local profile = AutoSetup.EnsureProfile(res)
            profile.name = (name ~= "" and name) or ("Profile " .. res)
            for _, picker in ipairs(panel.layoutPickers) do profile[picker.field] = layouts[picker.field] end
            profile.scale = scale
            profile.controllerSupport = controllerSupport
            profile.damageMeter = panel.damageMeterState
            profile.addonProfiles = next(panel.addonProfiles) and CopyTable(panel.addonProfiles) or nil
            -- Graphics of another screen (the resolution was changed after Edit or after copying them)
            -- aren't stored; the profile keeps what it had.
            if panel.savedGraphics and panel.savedGraphicsResolution ~= res then
                ASP("The form's saved graphics belong to " .. panel.savedGraphicsResolution ..
                    ", so they weren't stored for " .. res .. ".")
            else
                profile.savedGraphics = panel.savedGraphics and CopyTable(panel.savedGraphics) or nil
            end
            SetSavedGraphics(panel, profile.savedGraphics, res)
            local addons, features = SplitFeatures(ParseAddonsString(addonsStr))
            profile.addonSet = ResolveAddonNames(addons)
            profile.featureSet = features
            ValidateFeatures(features)

            ASP("Saved AutoSetup profile for " .. res .. ".")
            AutoSetup.RefreshOptionsList()
            AutoSetup.ApplyCurrentProfile()
        end)
    end

    if panel.clearButton then
        panel.clearButton:SetScript("OnClick", function()
            panel.nameInput:SetText("")
            panel.resInput:SetText("")
            for _, picker in ipairs(panel.layoutPickers) do picker.input:SetText("") end
            SetScaleOverride(panel, nil)
            SetControllerSupportState(panel, nil)
            SetDamageMeterState(panel, nil)
            SetAddonProfiles(panel, nil)
            SetSavedGraphics(panel, nil)
            panel.addonsInput:SetText("")
        end)
    end

    if panel.scaleSlider and panel.scaleSliderText then
        panel.scaleSlider:SetMinMaxValues(0.65, 1.15)
        panel.scaleSlider:SetValueStep(0.01)
        panel.scaleSlider:SetObeyStepOnDrag(true)
        panel.scaleSlider:SetScript("OnValueChanged", function(self, value)
            panel.scaleSliderText:SetText(string.format("UI Scale: %.2f", value))
        end)
        if panel.scaleCheck.Text then panel.scaleCheck.Text:SetText("Set UI scale") end
        panel.scaleCheck:HookScript("OnClick", function(self)
            panel.scaleSlider:SetEnabled(self:GetChecked())
        end)
        SetScaleOverride(panel, nil)
        panel.scaleSliderText:SetText(string.format("UI Scale: %.2f", panel.scaleSlider:GetValue()))
    end

    local category = Settings.RegisterCanvasLayoutCategory(panel, "AutoSetup")
    Settings.RegisterAddOnCategory(category)
    AutoSetup.optionsCategory = category

    AutoSetup.optionsPanel = panel

    AutoSetup.RefreshOptionsList = function()
        RefreshProfileList(panel)
    end

    -- Built when shown, so it's current every time and costs nothing until the panel is opened.
    -- Save and delete refresh it while it's open.
    panel:HookScript("OnShow", AutoSetup.RefreshOptionsList)
    -- The popup hangs off UIParent, so it wouldn't close with the settings by itself.
    panel:HookScript("OnHide", HidePickPopup)
end
