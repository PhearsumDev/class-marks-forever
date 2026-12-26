-- ClassMarks - Options.lua
-- Options > AddOns > ClassMarks: the on/off switch and live preview, then
-- four tabs. Every setting is in exactly one of them. The game gives an
-- addon's page about 665 x 600 to fill.

local ADDON, CM = ...
local UI = CM.UI
local OnRefresh = UI.OnRefresh

local INNER = 580   -- width inside a section

---------------------------------------------------------------------------
-- Who: who gets icons, and when
---------------------------------------------------------------------------

local KINDS = { { "whoEnemy", "Enemy players" }, { "whoGroup", "Your party and raid" }, { "whoFriend", "Other friendly players" } }
local WHO = { { "Everyone", "all" }, { "Healers only", "healers" }, { "Nobody", "none" } }

local function BuildWho(page)
    local quick, c = UI.Section(page, "Quick setup", 26)
    local x = 0
    for _, p in ipairs(CM.PRESETS) do
        local b = UI.Choice(c, p[1], x, 0, nil,
            function() return CM:IsWho(p[2], p[3], p[4], p[5]) end,
            function() CM:SetWho(p[2], p[3], p[4], p[5]) end)
        x = x + b.width + 6
    end

    local who
    who, c = UI.Section(page, "Who gets icons", 114, quick)
    for i, kind in ipairs(KINDS) do
        local y = -(i - 1) * 29
        UI.Text(c, kind[2], 0, y - 6)
        for j, choice in ipairs(WHO) do
            UI.Choice(c, choice[1], 180 + (j - 1) * 135, y, 129,
                function() return CM.db[kind[1]] == choice[2] end,
                function() UI.Set(kind[1], choice[2]) end)
        end
    end
    UI.Toggle(c, "Always show your target's icons, whatever it's set to above", nil, 0, -91, "alwaysTarget")

    local when
    when, c = UI.Section(page, "When", 26, who)
    UI.Choices(c, 0, 0, "combat", { { "Always", "always" }, { "In combat", "in" }, { "Out of combat", "out" } })
    UI.Toggle(c, "Only in PvP", nil, 290, -1, "onlyPvP")
    UI.Toggle(c, "Hide while resting", nil, 425, -1, "hideResting")
end

---------------------------------------------------------------------------
-- Icons: what's drawn, how big, and where
---------------------------------------------------------------------------

local function BuildIcons(page)
    local show, c = UI.Section(page, "Show", 50)
    UI.Toggle(c, "Class icon", nil, 0, 0, "classIcon")
    local glow = UI.Toggle(c, "Class glow", nil, 145, 0, "glow")
    UI.Toggle(c, "Spec icon", nil, 290, 0, "specIcon")
    UI.Toggle(c, "Spec name", nil, 435, 0, "specName")
    UI.Toggle(c, "Tank icon", nil, 0, -25, "roleTank")
    UI.Toggle(c, "Healer icon", nil, 145, -25, "roleHealer")
    UI.Toggle(c, "DPS icon", nil, 290, -25, "roleDps")

    -- How the spec name looks, only there while it's on.
    local name = CreateFrame("Frame", nil, c)
    name:SetPoint("TOPLEFT", 0, -56)
    name:SetSize(INNER, 34)
    local line = name:CreateTexture(nil, "BACKGROUND")
    line:SetColorTexture(1, 1, 1, 0.07)
    line:SetPoint("TOPLEFT", 0, 6)
    line:SetSize(INNER + 20, 1)
    UI.Slider(name, "Spec name size", 0, 0, 165, 70, 150, 5, "specTextScale", "%")
    UI.Toggle(name, "Class colour", nil, 190, -7, "specClassColor")
    UI.Toggle(name, "Short names", nil, 315, -7, "specShort")
    UI.Toggle(name, "Capitals", nil, 440, -7, "specCaps")

    local size
    size, c = UI.Section(page, "Size and fade", 74, show)
    UI.Slider(c, "Icon size", 0, 0, 270, 16, 64, 2, "size", " px")
    UI.Slider(c, "Height above the name", 305, 0, 270, -20, 60, 2, "offset", " px")
    local target = UI.Slider(c, "Your target's icons", 0, -39, 270, 100, 200, 5, "targetScale", "%")
    UI.Slider(c, "Others while you have a target", 305, -39, 270, 10, 100, 5, "otherAlpha", "%")

    local where
    where, c = UI.Section(page, "Position", 26, size)
    UI.Choices(c, 0, 0, "placement", { { "Auto", "auto" }, { "Above", "above" }, { "Left", "left" }, { "Right", "right" }, { "Custom", "custom" } })
    local reset = UI.Button(c, "Reset arrangement", 140, function() CM:ResetLayout() end)
    reset:SetPoint("TOPRIGHT", 0, -1)

    OnRefresh(function()
        glow:SetUsable(CM.db.classIcon)
        target:SetUsable(CM.OthersShown())
        name:SetShown(CM.db.specName)
        show:SetContentHeight(CM.db.specName and 92 or 50)
    end)
end

---------------------------------------------------------------------------
-- Healers: how they stand out, and who's on file
---------------------------------------------------------------------------

local ROWS = 6
local KEY_H = 30     -- the healer key's line, above the list

local function Ago(t)
    local days = math.floor(((time and time() or 0) - t) / 86400)
    return days < 1 and "in the last day" or (days == 1 and "yesterday" or days .. " days ago")
end

local function Why(e)
    if e.mark == "healer" then return "You marked them as a healer" end
    if e.mark == "not" then return "You marked them as not a healer" end
    return "Healed in a battleground " .. Ago(e.t)
end

local function BuildKnown(page, above)
    local known, c = UI.Section(page, "Known healers", KEY_H + 44 + ROWS * 22, above)
    UI.Text(c, "Healer key: marks who your mouse is over, or unmarks them.", 0, -7)
    UI.KeyButton(c, 160, CM.MARK_KEY):SetPoint("TOPRIGHT", 0, -1)
    local no = UI.Button(known, "Target isn't a healer", 150, function() CM:MarkHealer(false) end)
    no:SetPoint("TOPRIGHT", -14, -5)
    local yes = UI.Button(known, "Target is a healer", 140, function() CM:MarkHealer(true) end)
    yes:SetPoint("RIGHT", no, "LEFT", -6, 0)

    local head = CreateFrame("Frame", nil, c)
    head:SetPoint("TOPLEFT", 0, -KEY_H)
    head:SetSize(INNER, 16)
    UI.Text(head, "Player", 0, -2, "GameFontDisableSmall")
    UI.Text(head, "Class", 170, -2, "GameFontDisableSmall")
    UI.Text(head, "Why", 260, -2, "GameFontDisableSmall")

    local empty = UI.Text(c, "No healers yet. Mark one with the key above, or play a battleground.", 0, -KEY_H - 52, "GameFontDisable", INNER)
    empty:SetJustifyH("CENTER")

    local first = 0   -- how many are scrolled past
    local rows, Refresh = {}, nil
    for i = 1, ROWS do
        local row = CreateFrame("Frame", nil, c)
        row:SetPoint("TOPLEFT", 0, -KEY_H - 17 - (i - 1) * 22)
        row:SetPoint("TOPRIGHT", 0, -KEY_H - 17 - (i - 1) * 22)
        row:SetHeight(22)
        local line = row:CreateTexture(nil, "BACKGROUND")
        line:SetColorTexture(1, 1, 1, 0.07)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT")
        line:SetPoint("TOPRIGHT")
        row.name = UI.Text(row, "", 0, -5, "GameFontHighlightSmall", 165)
        row.name:SetWordWrap(false)
        row.class = UI.Text(row, "", 170, -5, "GameFontHighlightSmall", 85)
        row.why = UI.Text(row, "", 260, -5, "GameFontDisableSmall", 240)
        row.remove = UI.Button(row, "Remove", 70, function()
            if row.key then CM:ForgetHealer(row.key) end
        end)
        row.remove:SetHeight(19)
        row.remove:SetPoint("RIGHT", 0, 0)
        rows[i] = row
    end

    local note = UI.Text(c, "Battleground healers drop off after 14 days. Your marks stay.", 0, -KEY_H - 28 - ROWS * 22, "GameFontDisableSmall")
    local forget = UI.Button(c, "Forget all", 80, function()
        if StaticPopup_Show then StaticPopup_Show("CLASSMARKS_FORGET") else CM:ForgetHealer() end
    end)
    forget:SetPoint("BOTTOMRIGHT", 0, 0)
    local function Page(by) first = first + by; Refresh() end
    local nextPage = UI.Button(c, ">", 24, function() Page(ROWS) end)
    nextPage:SetPoint("RIGHT", forget, "LEFT", -10, 0)
    local count = c:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    count:SetPoint("RIGHT", nextPage, "LEFT", -6, 0)
    local lastPage = UI.Button(c, "<", 24, function() Page(-ROWS) end)
    lastPage:SetPoint("RIGHT", count, "LEFT", -6, 0)

    function Refresh()
        local list = CM:KnownHealers()
        first = math.max(0, math.min(first, math.floor((#list - 1) / ROWS) * ROWS))
        for i, row in ipairs(rows) do
            local e = list[first + i]
            row.key = e and e.key
            row:SetShown(e ~= nil)
            if e then
                local col = e.class and CM.ClassColor(e.class)
                row.name:SetText(e.name)
                if col then row.name:SetTextColor(col.r, col.g, col.b) else row.name:SetTextColor(1, 1, 1) end
                row.class:SetText(e.class and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[e.class])
                    or (e.class:sub(1, 1) .. e.class:sub(2):lower())) or "")
                row.why:SetText(Why(e))
            end
        end
        head:SetShown(#list > 0)
        note:SetShown(#list > 0)
        forget:SetShown(#list > 0)
        empty:SetShown(#list == 0)
        local paged = #list > ROWS
        nextPage:SetShown(paged)
        lastPage:SetShown(paged)
        count:SetShown(paged)
        if paged then
            count:SetText(string.format("%d-%d of %d", first + 1, math.min(first + ROWS, #list), #list))
            nextPage:SetEnabled(first + ROWS < #list)
            lastPage:SetEnabled(first > 0)
        end
    end
    OnRefresh(Refresh)
end

local function BuildHealers(page)
    local look, c = UI.Section(page, "Highlight", 66)
    UI.Toggle(c, "Enemy healers glow", nil, 0, -1, "enemyHealers")
    UI.Swatch(c, 180, 0, "enemyHealerColor")
    UI.Toggle(c, "Friendly healers glow", nil, 305, -1, "friendHealers")
    UI.Swatch(c, 500, 0, "friendHealerColor")
    UI.Toggle(c, "Arrow at healers", "Bobs by their icons, in the glow colour.", 0, -31, "healerArrow")
    UI.Toggle(c, "Spot battleground healers", "Reads the scoreboard. A ? means likely.", 305, -31, "likelyHealers")
    BuildKnown(page, look)
end

---------------------------------------------------------------------------
-- More
---------------------------------------------------------------------------

local function BuildMore(page)
    local extras, c = UI.Section(page, "Extras", 126)
    UI.Toggle(c, "Spec and role in player tooltips", nil, 0, 0, "tooltipSpec")
    UI.Toggle(c, "Icons on NPCs too", "The game reports most beasts as Warriors, so expect some odd ones.", 0, -26, "npcs")
    UI.Toggle(c, "Nameplates for unflagged players of the other faction",
        "The game normally gives them none. Your own faction and friendly NPCs still won't get one.", 0, -64, "neutralBars")
    UI.Toggle(c, "Open the setup check at login when nameplates are hidden", nil, 0, -102, "remindPlates")

    local again
    again, c = UI.Section(page, "Start again", 32, extras)
    UI.Text(c, "Reset to defaults", 0, -2)
    UI.Text(c, "Every setting and your icon arrangements. Known healers are kept.", 0, -18, "GameFontDisableSmall")
    local reset = UI.Button(c, "Reset", 140, function()
        if StaticPopup_Show then StaticPopup_Show("CLASSMARKS_RESET") else CM:ResetToDefaults() end
    end)
    reset:SetPoint("TOPRIGHT", 0, -4)
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local function AddPopup(name, text, yes, accept)
    if not StaticPopupDialogs then return end
    StaticPopupDialogs[name] = {
        text = text, button1 = yes, button2 = "Cancel", OnAccept = accept,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

local function BuildPanel()
    local p = CreateFrame("Frame")
    p.name = "ClassMarks"
    p:Hide()

    AddPopup("CLASSMARKS_RESET", "Reset every ClassMarks setting?\nYour icon arrangements go back to default too. Healers you've marked are kept.",
        "Reset", function() CM:ResetToDefaults() end)
    AddPopup("CLASSMARKS_FORGET", "Forget every known healer?\nThat includes the ones you've marked yourself.",
        "Forget all", function() CM:ForgetHealer() end)

    local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("ClassMarks")
    local version = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)
    version:SetText("v" .. CM.VERSION)

    local enable = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    enable:SetSize(24, 24)
    enable:SetPoint("TOPRIGHT", -12, -8)
    local label = enable:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("RIGHT", enable, "LEFT", -2, 0)
    label:SetText("Enabled")
    enable:SetHitRectInsets(-60, 0, 0, 0)
    enable:SetScript("OnClick", function(self) UI.Set("enabled", self:GetChecked() and true or false) end)
    OnRefresh(function() enable:SetChecked(CM.db.enabled) end)

    local check = UI.Button(p, "Setup check", 110, function() CM.ShowWelcome() end)
    check:SetPoint("RIGHT", label, "LEFT", -14, 0)

    local preview = CM.BuildPreview(p)
    preview:SetPoint("TOPLEFT", 12, -36)
    preview:SetPoint("TOPRIGHT", -12, -36)

    local pane = UI.Box(p)
    pane:Paint({ 0.17, 0.14, 0.1, 0.6 }, { 0.32, 0.27, 0.19 })
    pane:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -33)
    pane:SetPoint("BOTTOMRIGHT", -12, 8)

    local tabs, pages = {}, {}
    local function Select(index)
        for i, tab in ipairs(tabs) do
            tab:SetSelected(i == index)
            pages[i]:SetShown(i == index)
        end
    end
    for i, t in ipairs({ { "Who", BuildWho }, { "Icons", BuildIcons }, { "Healers", BuildHealers }, { "More", BuildMore } }) do
        local tab = UI.Tab(p, t[1], function() Select(i) end)
        if i == 1 then
            tab:SetPoint("BOTTOMLEFT", pane, "TOPLEFT", 8, -1)
        else
            tab:SetPoint("LEFT", tabs[i - 1], "RIGHT", 4, 0)
        end
        tabs[i] = tab
        local page = CreateFrame("Frame", nil, pane)
        page:SetPoint("TOPLEFT", 8, -8)
        page:SetPoint("BOTTOMRIGHT", -8, 8)
        pages[i] = page
        t[2](page)
    end

    -- Across from the tabs: a warning while the game hides nameplates.
    local warning = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    warning:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", -4, 8)
    warning:SetTextColor(1, 0.4, 0.3)
    local function Warn()
        local problem = CM.SetupProblem and CM.SetupProblem()
        warning:SetText(problem and (problem .. ". Press Setup check.") or "")
    end
    OnRefresh(Warn)
    local since = 0
    p:SetScript("OnUpdate", function(_, dt)   -- the setup check may fix it while this is open
        since = since + dt
        if since > 0.5 then since = 0; Warn() end
    end)

    function p:SelectTab(name)
        for i, tab in ipairs(tabs) do if tab.text:GetText() == name then Select(i) end end
    end
    p:SetScript("OnShow", UI.RefreshAll)
    Select(1)
    local function reset() CM:ResetToDefaults() end
    local function nothing() end
    p.OnRefresh, p.refresh = UI.RefreshAll, UI.RefreshAll
    p.OnDefault, p.default = reset, reset
    p.OnCommit, p.okay, p.cancel = nothing, nothing, nothing
    return p
end

local panel, category
local pendingOpen = false

function CM:BuildOptions()
    panel = BuildPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, "ClassMarks")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function CM:RefreshOptions()
    if panel and panel:IsShown() then UI.RefreshAll() end
end

-- name: a tab to open on, or nil to leave it where it was.
function CM:OpenOptions(name)
    if name and panel then panel:SelectTab(name) end
    if InCombatLockdown() then
        if not pendingOpen then
            pendingOpen = true
            local f = CreateFrame("Frame")
            f:RegisterEvent("PLAYER_REGEN_ENABLED")
            f:SetScript("OnEvent", function(self)
                self:UnregisterAllEvents()
                pendingOpen = false
                CM:OpenOptions()
            end)
        end
        CM.Print("options will open when you leave combat.")
        return
    end
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

function ClassMarks_OpenOptions() CM:OpenOptions() end
