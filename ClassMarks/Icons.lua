-- ClassMarks - Icons.lua
-- The pieces that make up a player's icons, and where each one goes. Both
-- nameplates and the live preview in the options are drawn from here, so
-- what the preview shows is what the game shows.

local ADDON, CM = ...

local MEDIA = "Interface\\AddOns\\ClassMarks\\Media\\"
local CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GLOW, RING, ARROW = MEDIA .. "glow", MEDIA .. "ring", MEDIA .. "arrow"
local SPEC_FONT = "Fonts\\FRIZQT__.TTF"
local GAP = 3                   -- px between icons
local BAR_GAP = 5               -- px between the icons and a health bar beside them

-- Fallback if the client doesn't provide CLASS_ICON_TCOORDS.
local TCOORDS = CLASS_ICON_TCOORDS or {
    WARRIOR = { 0, 0.25, 0, 0.25 },
    MAGE    = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE   = { 0.49609375, 0.7421875, 0, 0.25 },
    DRUID   = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER  = { 0, 0.25, 0.25, 0.5 },
    SHAMAN  = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST  = { 0.49609375, 0.7421875, 0.25, 0.5 },
    WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 },
}

-- Role icons: ClassMarks' own 128px art, so they stay sharp at any size
-- (the game's LFG sheet only has them at about 19px).
local ROLE_TEX = { TANK = MEDIA .. "role_tank", HEALER = MEDIA .. "role_healer", DAMAGER = MEDIA .. "role_dps" }
-- The setting that turns each role's icon on or off.
local ROLE_KEY = { TANK = "roleTank", HEALER = "roleHealer", DAMAGER = "roleDps" }
CM.ROLE_TEX = ROLE_TEX

-- Short forms, used when a spec name doesn't fit or short names are on.
local SHORT = {
    ["Beast Mastery"] = "BM", Marksmanship = "MM", Survival = "Surv",
    Assassination = "Assa", Combat = "Combat", Subtlety = "Sub",
    Discipline = "Disc", Holy = "Holy", Shadow = "Shadow",
    Elemental = "Ele", Enhancement = "Enh", Restoration = "Resto",
    Arcane = "Arcane", Fire = "Fire", Frost = "Frost",
    Affliction = "Affli", Demonology = "Demo", Destruction = "Destro",
    Balance = "Balance", Feral = "Feral",
    Arms = "Arms", Fury = "Fury", Protection = "Prot", Retribution = "Ret",
}

function CM.ClassColor(token)
    if C_ClassColor and C_ClassColor.GetClassColor then
        local ok, c = pcall(C_ClassColor.GetClassColor, token)
        if ok and c then return c end
    end
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
end

-- Put a spec name in a FontString, fitted into maxW: the full name at the
-- base size, then smaller (down to 75%), then the short form the same way.
-- Returns the font size used.
local function FitSpecText(fs, name, basePx, maxW, shortOnly, caps)
    local abbr = SHORT[name] or name
    if caps then name, abbr = name:upper(), abbr:upper() end
    local tries = shortOnly and { abbr } or (abbr == name and { name } or { name, abbr })
    local minPx = math.ceil(basePx * 0.75)
    for _, text in ipairs(tries) do
        for px = basePx, minPx, -1 do
            fs:SetFont(SPEC_FONT, px, "OUTLINE")
            fs:SetText(text)
            local ok, w = pcall(fs.GetStringWidth, fs)
            if not ok or type(w) ~= "number" or w <= maxW then return px end
        end
    end
    fs:SetFont(SPEC_FONT, minPx, "OUTLINE")
    fs:SetText(abbr)
    return minPx
end

-- Turn the healer arrow: "down" at the name, or for icons "left" or "right"
-- of the bar, sideways at the icons. The bob follows the way it points.
local function AimArrow(m, aim)
    if m.arrowAim == aim then return end
    m.arrowAim = aim
    local turn = (aim == "left" and math.pi / 2) or (aim == "right" and -math.pi / 2) or 0
    pcall(m.arrow.SetRotation, m.arrow, turn)
    if m.bob and m.bobMove then
        m.bob:Stop()
        m.bobMove:SetOffset((aim == "left" and 4) or (aim == "right" and -4) or 0, aim == "down" and -4 or 0)
    end
end

-- One set of pieces in a frame of its own, hidden to start with.
function CM.NewIcons(parent)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(30, 30)
    m:Hide()

    m.glow = m:CreateTexture(nil, "BACKGROUND")
    m.glow:SetTexture(GLOW)
    m.glow:SetBlendMode("ADD")

    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetTexture(CIRCLES)

    -- Spec icon: the talent tree's icon, cut to a circle with a gold ring.
    m.spec = m:CreateTexture(nil, "ARTWORK")
    pcall(m.spec.SetMask, m.spec, CIRCLE_MASK)
    m.spec:Hide()
    m.specRing = m:CreateTexture(nil, "OVERLAY")
    m.specRing:SetTexture(RING)
    m.specRing:SetVertexColor(0.86, 0.7, 0.36, 1)
    m.specRing:SetPoint("CENTER", m.spec, "CENTER")
    m.specRing:Hide()

    -- Role icon, beside the class icon at the same size.
    m.role = m:CreateTexture(nil, "ARTWORK")
    m.role:Hide()

    -- Healer highlight: a glow behind the whole row that pulses, and a ring
    -- around the healer icon. Red for enemies, green for friends by default.
    m.alert = m:CreateTexture(nil, "BACKGROUND", nil, -2)
    m.alert:SetTexture(GLOW)
    m.alert:SetBlendMode("ADD")
    m.alert:Hide()
    m.alertRing = m:CreateTexture(nil, "OVERLAY", nil, 2)
    m.alertRing:SetTexture(RING)
    m.alertRing:Hide()
    -- Only kept if the whole animation could be built; otherwise a steady glow.
    local ok, group, anim = pcall(function()
        local g = m.alert:CreateAnimationGroup()
        g:SetLooping("BOUNCE")
        local a = g:CreateAnimation("Alpha")
        a:SetFromAlpha(0.3)
        a:SetToAlpha(1)
        a:SetSmoothing("IN_OUT")
        return g, a
    end)
    if ok and type(group) == "table" and type(anim) == "table" then
        m.pulse, m.pulseAnim = group, anim
    else
        m.pulse, m.pulseAnim = false, false
    end

    -- Spec name, under the icons.
    m.specText = m:CreateFontString(nil, "OVERLAY")
    m.specText:SetFont(SPEC_FONT, 12, "OUTLINE")
    m.specText:SetShadowOffset(1, -1)
    m.specText:SetJustifyH("CENTER")
    m.specText:SetWordWrap(false)
    m.specText:Hide()

    -- Healer arrow: points down at the name from under the icons, bobbing.
    m.arrow = m:CreateTexture(nil, "OVERLAY", nil, 3)
    m.arrow:SetTexture(ARROW)
    m.arrow:Hide()
    local okB, bob, bobMove = pcall(function()
        local g = m.arrow:CreateAnimationGroup()
        g:SetLooping("BOUNCE")
        local t = g:CreateAnimation("Translation")
        t:SetOffset(0, -4)
        t:SetDuration(0.5)
        t:SetSmoothing("IN_OUT")
        return g, t
    end)
    if okB and type(bob) == "table" and type(bobMove) == "table" then m.bob, m.bobMove = bob, bobMove else m.bob = false end

    -- A question mark on healers we're only fairly sure about.
    m.unsure = m:CreateFontString(nil, "OVERLAY")
    m.unsure:SetFont(SPEC_FONT, 14, "THICKOUTLINE")
    m.unsure:SetText("?")
    m.unsure:Hide()

    -- Shown instead of the icon when the client hides the class token.
    m.label = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.label:Hide()
    return m
end

-- Draw one player's icons into m with your settings. Returns nil if there's
-- nothing to show, else how far to lift m to make room under the icons.
-- who:
--   size       icon size in px
--   token      class ("PRIEST"), or nil if the client hides it
--   className  the class in words, shown when there's no token (may be secret)
--   specName, specIcon   their spec, if known
--   role       "TANK", "HEALER", "DAMAGER" or nil
--   likely     true for a healer who's only a good guess
--   enemy      true for enemies: picks the healer colours
--   side       "left" or "right" when the icons sit beside a health bar
-- seed: optional table, filled with where each piece's centre sits in icon
-- sizes from the spot just above the name, to start a custom arrangement.
function CM.DrawIcons(m, who, seed)
    local db = CM.db
    local size, token, role = who.size, who.token, who.role
    local color = token and CM.ClassColor(token)
    local coords = token and TCOORDS[token]

    -- Class: the icon, or its name when the class is hidden.
    local classIcon, classText = false, false
    if db.classIcon then
        if coords then
            m.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            classIcon = true
        elseif type(who.className) ~= "nil" and pcall(m.label.SetText, m.label, who.className) then
            classText = true
        else
            return nil
        end
    end
    m.classVia = classIcon and "circles" or (classText and "text" or "nothing")
    local specIcon = db.specIcon and who.specIcon or nil
    local specName = db.specName and who.specName or nil
    local roleTex = role and db[ROLE_KEY[role]] and ROLE_TEX[role] or nil

    -- Healer highlight: its colour, and how fast it pulses.
    local alert, pulse
    if role == "HEALER" then
        if who.enemy then
            if db.enemyHealers then alert, pulse = db.enemyHealerColor, who.likely and 0.8 or 0.45 end
        elseif db.friendHealers then
            alert, pulse = db.friendHealerColor, 1.1
        end
    end
    if not (classIcon or classText or specIcon or specName or roleTex or alert) then return nil end

    m.icon:SetShown(classIcon)
    m.label:SetShown(classText)
    if specIcon then
        m.spec:SetTexture(specIcon)
        pcall(m.spec.SetMask, m.spec, CIRCLE_MASK)
    end
    m.spec:SetShown(specIcon ~= nil)
    m.specRing:SetShown(specIcon ~= nil)
    if roleTex then m.role:SetTexture(roleTex) end
    m.role:SetShown(roleTex ~= nil)

    m.icon:SetSize(size, size)
    m.spec:SetSize(size, size)
    m.specRing:SetSize(size * 1.25, size * 1.25)
    m.role:SetSize(size, size)
    -- No glow without an icon to glow around (it showed as a white wisp).
    m.glow:SetSize(size * 2.2, size * 2.2)
    m.glow:ClearAllPoints()
    m.glow:SetPoint("CENTER", m.icon, "CENTER")
    if color then m.glow:SetVertexColor(color.r, color.g, color.b, 0.85) else m.glow:SetVertexColor(1, 1, 1, 0.6) end
    m.glow:SetShown(db.glow and classIcon)

    -- Class, spec and role side by side, the row centred over the name.
    local row, keys = {}, {}
    if classIcon then row[1], keys[1] = m.icon, "class" end
    if classText then row[1], keys[1] = m.label, "class" end
    if specIcon then row[#row + 1], keys[#keys + 1] = m.spec, "spec" end
    if roleTex then row[#row + 1], keys[#keys + 1] = m.role, "role" end
    local total = math.max(0, #row * size + (#row - 1) * GAP)

    -- Custom: each piece at its own dragged spot, from the bottom centre of m
    -- (which sits just above the name). Unknown roles use the DPS arrangement.
    local custom = db.placement == "custom"
    local side = not custom and who.side or nil
    local L = db.layout[role] or db.layout.DAMAGER
    local function At(region, key)
        region:ClearAllPoints()
        region:SetPoint("CENTER", m, "BOTTOM", L[key].x * size, L[key].y * size)
    end
    -- The row's own width, so it can sit flush beside a bar.
    m:SetSize(custom and size or math.max(total, size), size)
    local x = -total / 2 + size / 2
    for i, piece in ipairs(row) do
        if custom then
            At(piece, keys[i])
        else
            piece:ClearAllPoints()
            piece:SetPoint("CENTER", m, "CENTER", x, 0)
        end
        if seed then seed[keys[i]] = { x = x / size, y = 0.5 } end
        x = x + size + GAP
    end

    if alert then
        local ringOn = (roleTex and m.role) or (classIcon and m.icon) or (specIcon and m.spec)
        m.alert:ClearAllPoints()
        if custom and ringOn then
            -- Pieces can be anywhere: glow behind the one the ring is on.
            m.alert:SetPoint("CENTER", ringOn, "CENTER")
            m.alert:SetSize(size * 2.4, size * 2.4)
        else
            m.alert:SetPoint("CENTER", m, "CENTER")
            m.alert:SetSize(total + size * 1.6, size * 2.4)
        end
        m.alert:SetVertexColor(alert.r, alert.g, alert.b, 1)
        m.alert:Show()
        m.alertRing:ClearAllPoints()
        if ringOn then
            m.alertRing:SetPoint("CENTER", ringOn, "CENTER")
            m.alertRing:SetSize(size * 1.3, size * 1.3)
            m.alertRing:SetVertexColor(alert.r, alert.g, alert.b, 1)
        end
        m.alertRing:SetShown(ringOn and true or false)
        if m.pulse then
            if m.pulseRate ~= pulse then
                m.pulse:Stop()
                m.pulseAnim:SetDuration(pulse)
                m.pulseRate = pulse
            end
            if not m.pulse:IsPlaying() then m.pulse:Play() end
        end
    else
        m.alert:Hide()
        m.alertRing:Hide()
        if m.pulse and m.pulse:IsPlaying() then m.pulse:Stop() end
    end

    -- "?" on the corner of the healer icon while it's only likely.
    local arrowOn = alert and db.healerArrow
    local mark = who.likely and ((roleTex and m.role) or (alert and ((classIcon and m.icon) or (specIcon and m.spec) or (arrowOn and m.arrow)))) or nil
    if mark then
        m.unsure:SetFont(SPEC_FONT, math.max(10, math.floor(size * 0.55)), "THICKOUTLINE")
        m.unsure:ClearAllPoints()
        m.unsure:SetPoint("CENTER", mark, "BOTTOMRIGHT", -size * 0.12, size * 0.16)
        m.unsure:SetTextColor(1, 0.9, 0.35)
    end
    m.unsure:SetShown(mark ~= nil)

    -- Under the icons, in the gap the row is lifted to make: the spec name,
    -- then (for healers) the arrow pointing down at the player's name.
    local lift, room = 0, 0
    if specName then
        local basePx = math.floor(math.max(8, size * 0.4) * db.specTextScale / 100 + 0.5)
        local px = FitSpecText(m.specText, specName, basePx, math.max(total, size * 3), db.specShort, db.specCaps)
        if db.specClassColor and color then
            m.specText:SetTextColor(color.r, color.g, color.b)
        else
            m.specText:SetTextColor(1, 0.82, 0)
        end
        if custom then
            At(m.specText, "text")
        else
            m.specText:ClearAllPoints()
            m.specText:SetPoint("TOP", m, "BOTTOM", 0, -1)
        end
        if seed then seed.text = { x = 0, y = (-1 - px / 2) / size } end
        lift = px + 3
        room = lift
    end
    m.specText:SetShown(specName ~= nil)
    if arrowOn then
        local w = size * 0.7   -- square texture; the triangle fills its middle band
        m.arrow:SetSize(w, w)
        if custom then
            At(m.arrow, "arrow")
        elseif side then
            -- Beside the bar: on the far end of the icons, pointing in at them.
            m.arrow:ClearAllPoints()
            m.arrow:SetPoint(side == "left" and "RIGHT" or "LEFT", m, side == "left" and "LEFT" or "RIGHT", side == "left" and -2 or 2, 0)
        else
            m.arrow:ClearAllPoints()
            m.arrow:SetPoint("TOP", m, "BOTTOM", 0, w * 0.15 - lift)
        end
        if seed then seed.arrow = { x = 0, y = (w * 0.15 - lift - w / 2) / size } end
        AimArrow(m, side or "down")
        m.arrow:SetVertexColor(alert.r, alert.g, alert.b, 1)
        m.arrow:Show()
        if m.bob and not m.bob:IsPlaying() then m.bob:Play() end
        room = lift + size * 0.55 + 2
        if not side then lift = room end
    else
        m.arrow:Hide()
        if m.bob and m.bob:IsPlaying() then m.bob:Stop() end
    end

    -- The seeds were measured from the bottom of the row: count in the room
    -- the pieces under it need.
    if seed then for _, pos in pairs(seed) do pos.y = pos.y + room / size end end
    if custom then return 0 end
    return lift
end

-- Put m where it belongs: above a region (the name), or beside a health bar.
function CM.PlaceIcons(m, region, lift, side)
    m:ClearAllPoints()
    if side == "left" then
        m:SetPoint("RIGHT", region, "LEFT", -BAR_GAP, CM.db.offset - 4)
    elseif side == "right" then
        m:SetPoint("LEFT", region, "RIGHT", BAR_GAP, CM.db.offset - 4)
    else
        m:SetPoint("BOTTOM", region, "TOP", 0, CM.db.offset + lift)
    end
end
