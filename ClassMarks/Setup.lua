-- ClassMarks - Setup.lua
-- The setup check: a window that shows what has to be switched on for the
-- icons to appear, with a button to turn each one on. ClassMarks can only
-- draw on nameplates the game shows, so with nameplates off it looks broken.
--
-- Opens on the first login with ClassMarks, and again at login (not on a
-- /reload) when the game is hiding the nameplates icons need, unless the
-- "remind me" box is cleared. /classmarks setup opens it any time.

local ADDON, CM = ...

local DIALOG_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NOT_READY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local WIDTH = 540

local function Readable(v)
    if issecretvalue and issecretvalue(v) then return false end
    return true
end

local function ReadCVar(name)
    local ok, v
    if C_CVar and C_CVar.GetCVar then ok, v = pcall(C_CVar.GetCVar, name) end
    if (not ok or v == nil) and GetCVar then ok, v = pcall(GetCVar, name) end
    if ok and v ~= nil and Readable(v) then return tostring(v) end
end

local function WriteCVar(name, value)
    local fn = (C_CVar and C_CVar.SetCVar) or SetCVar
    return type(fn) == "function" and (pcall(fn, name, value)) or false
end

local function InCombat()
    local ok, v = pcall(InCombatLockdown)
    return ok and v == true
end

local function KeyFor(binding, fallback) return CM.KeyText(binding) or fallback end

-- What has to be on. Each check says whether it's on (true/false, or nil if
-- this client has no such setting) and how to turn it on.
local function FriendSetting()
    if CM.FriendCVar then
        local name, value = CM.FriendCVar()
        return name, value
    end
end

local CHECKS = {
    {
        label = "Always show nameplates",
        detail = function() return "With this off, the game hides most nameplates while you're out of combat." end,
        state = function()
            local v = ReadCVar("nameplateShowAll")
            if v == nil then return nil end
            return v == "1"
        end,
        turnOn = function() return WriteCVar("nameplateShowAll", "1") end,
        combatLocked = true,
    },
    {
        label = "Enemy nameplates",
        detail = function() return "Needed for icons on enemy players. Key: " .. KeyFor("NAMEPLATES", "V") .. "." end,
        state = function()
            local v = ReadCVar("nameplateShowEnemies")
            if v == nil then return nil end
            return v == "1"
        end,
        turnOn = function() return WriteCVar("nameplateShowEnemies", "1") end,
        combatLocked = true,
    },
    {
        label = "Friendly player nameplates",
        detail = function()
            return "For icons on your party, raid and other friendly players. Key: "
                .. KeyFor("FRIENDNAMEPLATES", "Shift-V") .. "."
        end,
        state = function()
            local name, value = FriendSetting()
            if not name then return nil end
            return value == "1"
        end,
        turnOn = function()
            local name = FriendSetting()
            return name and WriteCVar(name, "1") or false
        end,
        combatLocked = true,
        optional = true,
    },
    {
        label = "ClassMarks switched on",
        detail = function() return "The Enabled box at the top of the ClassMarks options." end,
        state = function() return CM.db and CM.db.enabled and true or false end,
        turnOn = function()
            CM.db.enabled = true
            CM:Changed()
            return true
        end,
    },
    {
        label = "A key to mark healers",
        detail = function()
            local key = CM.KeyText(CM.MARK_KEY)
            return key and ("Put your mouse over a player and press " .. key .. ".")
                or "Put your mouse over a player and press it, if ClassMarks missed a healer."
        end,
        state = function() return CM.KeyText(CM.MARK_KEY) ~= nil end,
        button = "Set a key",
        turnOn = function()
            CM.HideWelcome()
            CM:OpenOptions("Healers")
            return true
        end,
        optional = true,
    },
}

local TIPS = "Spec and role fill in once you've been close to someone or targeted them. In battlegrounds, healers take about two minutes to show. On Plater, ElvUI and NaowhUI the icons sit beside the health bar."

local frame

local function Build()
    local f = CreateFrame("Frame", "ClassMarksWelcome", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(WIDTH, 340)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then f:SetBackdrop(DIALOG_BACKDROP) end
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "ClassMarksWelcome") end   -- Escape closes it

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", f, "TOP", 0, -22)
    title:SetText("|cffe8c25aClass|r|cfff2ead8Marks|r setup check")

    local intro = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    intro:SetPoint("TOPLEFT", f, "TOPLEFT", 26, -52)
    intro:SetWidth(WIDTH - 52)
    intro:SetJustifyH("LEFT")
    intro:SetText("The icons sit on players' nameplates, so the game has to be showing them.")

    -- The checklist.
    f.rows = {}
    local y = -76
    for i, check in ipairs(CHECKS) do
        local row = CreateFrame("Frame", nil, f)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 22, y)
        row:SetSize(WIDTH - 44, 42)
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, i % 2 == 1 and 0.04 or 0.02)
        row.mark = row:CreateTexture(nil, "ARTWORK")
        row.mark:SetSize(22, 22)
        row.mark:SetPoint("LEFT", row, "LEFT", 6, 0)
        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -5)
        row.label:SetText(check.label .. (check.optional and "  |cff888888(optional)|r" or ""))
        row.detail = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.detail:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
        row.detail:SetWidth(WIDTH - 44 - 36 - 110)
        row.detail:SetJustifyH("LEFT")
        row.detail:SetTextColor(0.75, 0.75, 0.75)
        row.button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.button:SetSize(96, 22)
        row.button:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.button:SetText(check.button or "Turn on")
        row.button:SetScript("OnClick", function()
            if check.combatLocked and InCombat() then return end
            check.turnOn()
            f:Refresh()
        end)
        row.status = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.status:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.check = check
        f.rows[i] = row
        y = y - 46
    end

    local tips = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    tips:SetPoint("TOPLEFT", f, "TOPLEFT", 26, y - 6)
    tips:SetWidth(WIDTH - 52)
    tips:SetJustifyH("LEFT")
    tips:SetSpacing(2)
    tips:SetTextColor(0.71, 0.67, 0.58)
    tips:SetText(TIPS)
    f.tips = tips

    -- Bottom: reminder switch and buttons.
    local remind = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    remind:SetSize(24, 24)
    remind:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 18)
    local remindText = remind:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    remindText:SetPoint("LEFT", remind, "RIGHT", 2, 0)
    remindText:SetText("Open this at login when nameplates are hidden")
    remind:SetHitRectInsets(0, -(remindText:GetStringWidth() + 6), 0, 0)
    remind:SetScript("OnClick", function(self)
        CM.db.remindPlates = self:GetChecked() and true or false
        CM:RefreshOptions()
    end)
    f.remind = remind

    local done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    done:SetSize(84, 24)
    done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 18)
    done:SetText("Got it")
    done:SetScript("OnClick", function() f:Hide() end)

    local options = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    options:SetSize(84, 24)
    options:SetPoint("RIGHT", done, "LEFT", -8, 0)
    options:SetText("Settings")
    options:SetScript("OnClick", function()
        f:Hide()
        if CM.OpenOptions then CM:OpenOptions() end
    end)

    f.combatNote = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    f.combatNote:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 26, 46)
    f.combatNote:SetTextColor(1, 0.4, 0.3)
    f.combatNote:SetText("Nameplate settings can't change in combat.")

    function f:Refresh()
        local combat = InCombat()
        local anyLocked = false
        for _, row in ipairs(self.rows) do
            local check = row.check
            local on = check.state()
            row.detail:SetText(check.detail())
            if on == nil then
                -- This client has no such setting: nothing to do here.
                row.mark:SetTexture(nil)
                row.button:Hide()
                row.status:SetText("|cff888888not on this client|r")
                row.status:Show()
            elseif on then
                row.mark:SetTexture(READY)
                row.button:Hide()
                row.status:SetText("|cff55dd55On|r")
                row.status:Show()
            else
                row.mark:SetTexture(NOT_READY)
                row.status:Hide()
                row.button:Show()
                local locked = check.combatLocked and combat
                row.button:SetEnabled(not locked)
                if locked then anyLocked = true end
            end
        end
        self.combatNote:SetShown(anyLocked)
        self.remind:SetChecked(CM.db.remindPlates ~= false)
        -- Fit the height to the tips text.
        self:SetHeight(76 + #self.rows * 46 + 6 + (self.tips:GetStringHeight() or 40) + 74)
    end

    -- Keep the ticks live while it's open: the player may press V instead.
    local since = 0
    f:SetScript("OnUpdate", function(self, dt)
        since = since + dt
        if since < 0.5 then return end
        since = 0
        self:Refresh()
    end)
    f:SetScript("OnShow", function(self) self:Refresh() end)
    -- Closing it, however, counts as having seen it.
    f:SetScript("OnHide", function() if CM.db then CM.db.welcomeSeen = true end end)
    return f
end

function CM.ShowWelcome()
    if not CM.db then return end
    frame = frame or Build()
    frame:Show()
    frame:Refresh()
end

function CM.HideWelcome() if frame then frame:Hide() end end

-- Is the game showing the nameplates icons need?
local function AnyPlates()
    if ReadCVar("nameplateShowAll") == "0" then return false end
    local enemy = ReadCVar("nameplateShowEnemies")
    local _, friend = FriendSetting()
    if enemy == nil and friend == nil then return true end   -- can't tell: don't nag
    return enemy == "1" or friend == "1"
end

-- What's stopping icons from showing, for the warning in the options.
function CM.SetupProblem()
    if ReadCVar("nameplateShowAll") == "0" or ReadCVar("nameplateShowEnemies") == "0" or not AnyPlates() then
        return "The game is hiding some nameplates"
    end
end

-- At login: first time ever, or (initial login only) nothing could show.
local pending = false
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", function(self, event, isLogin, isReload)
    if event == "PLAYER_ENTERING_WORLD" then
        local db = CM.db
        if not db then return end
        local first = not db.welcomeSeen
        local nag = isLogin and not isReload and db.remindPlates ~= false and not AnyPlates()
        if not (first or nag) then return end
        pending = true
    end
    if not pending then return end
    -- A moment after loading in, and never in combat.
    local function Try()
        if not pending then return end
        if InCombat() then return end   -- PLAYER_REGEN_ENABLED tries again
        pending = false
        CM.ShowWelcome()
    end
    if C_Timer and C_Timer.After then C_Timer.After(3, Try) else Try() end
end)
