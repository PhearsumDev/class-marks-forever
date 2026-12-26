-- ClassMarks - Preview.lua
-- The live preview at the top of the options: four players drawn with your
-- settings by the same code as real nameplates (Icons.lua). Drag any piece
-- to arrange it.

local ADDON, CM = ...
local UI = CM.UI

local SAMPLES = {
    { label = "Enemy healer", class = "PRIEST",  tree = 2, role = "HEALER",  who = "whoEnemy", enemy = true },
    { label = "Enemy DPS",    class = "MAGE",    tree = 3, role = "DAMAGER", who = "whoEnemy", enemy = true },
    { label = "Your healer",  class = "DRUID",   tree = 3, role = "HEALER",  who = "whoGroup" },
    { label = "Your tank",    class = "WARRIOR", tree = 3, role = "TANK",    who = "whoGroup" },
    { label = "Your DPS",     class = "ROGUE",   tree = 2, role = "DAMAGER", who = "whoGroup" },
}
local BAR_W, BAR_H = 100, 8
local NAME_TOP = 6 + BAR_H + 3 + 12   -- the top of the name, from the bottom of the preview
local HEIGHT, CAPTION = 146, 20

local function MakeSample(holder, info)
    local s = { seed = {} }
    s.base = CreateFrame("Frame", nil, holder)
    s.base:SetSize(BAR_W, 1)
    s.bar = holder:CreateTexture(nil, "ARTWORK")
    if info.enemy then s.bar:SetColorTexture(0.7, 0.15, 0.11) else s.bar:SetColorTexture(0.17, 0.54, 0.21) end
    s.bar:SetSize(BAR_W, BAR_H)
    s.bar:SetPoint("BOTTOM", s.base, "BOTTOM", 0, 6)
    local edge = holder:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(0, 0, 0, 1)
    edge:SetPoint("TOPLEFT", s.bar, -1, 1)
    edge:SetPoint("BOTTOMRIGHT", s.bar, 1, -1)
    s.name = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.name:SetPoint("BOTTOM", s.bar, "TOP", 0, 3)
    s.name:SetText(info.label)
    s.none = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.none:SetPoint("BOTTOM", s.name, "TOP", 0, 8)
    s.none:SetText("no icons")
    s.m = CM.NewIcons(holder)
    return s
end

-- Draw one sample. Returns the height it needs, how far it reaches left and
-- right of its middle, and how far below the health bar.
local function DrawSample(s, info)
    local db = CM.db
    local size = db.size
    local tree = CM.TREES[info.class][info.tree]
    local side = (db.placement == "left" or db.placement == "right") and db.placement or nil
    for k in pairs(s.seed) do s.seed[k] = nil end
    local lift = CM.DrawIcons(s.m, {
        size = size, token = info.class, specName = tree[1], specIcon = CM.ICONS .. tree[3],
        role = info.role, enemy = info.enemy, side = side,
    }, s.seed)
    local who = db[info.who]
    local shown = lift and (who == "all" or (who == "healers" and info.role == "HEALER")) and true or false
    s.m:SetShown(shown)
    s.m:SetAlpha(db.enabled and 1 or 0.35)
    s.none:SetShown(not shown)
    if not lift then return NAME_TOP + 24, BAR_W / 2, BAR_W / 2 end
    CM.PlaceIcons(s.m, side and s.bar or s.name, lift, side)

    local half = math.max(BAR_W, s.m:GetWidth() + size * 0.9, db.specName and size * 3 or 0) / 2
    if db.placement == "custom" then
        -- Room for the highest and widest piece on show.
        local L, top = db.layout[info.role], 0
        half = BAR_W / 2
        for key in pairs(s.seed) do
            top = math.max(top, L[key].y * size + size / 2)
            half = math.max(half, math.abs(L[key].x * size) + size * (key == "text" and 1.5 or 0.6))
        end
        return NAME_TOP + db.offset + top + 8, half, half
    elseif side then
        local reach = BAR_W / 2 + 5 + math.max(s.m:GetWidth(), db.specName and size * 2.5 or 0) + (s.m.arrow:IsShown() and size * 0.7 + 4 or 0) + size * 0.25
        local middle = 6 + BAR_H / 2 + db.offset - 4
        local text = db.specName and math.max(8, size * 0.4) * db.specTextScale / 100 * 1.3 + 4 or 0
        local tall = math.max(NAME_TOP + 4, middle + size * 0.75)
        local below = math.max(0, size / 2 + math.max(size * 0.25, text) - middle)
        if side == "left" then return tall, reach, BAR_W / 2, below end
        return tall, BAR_W / 2, reach, below
    end
    return NAME_TOP + db.offset + lift + size + 8, half, half
end

-- Drag handles: an invisible button over each piece of a sample. Dragging
-- moves that piece for everyone with that role, and switches Position to
-- Custom, starting from what the preview showed.
local PIECES = {
    { "class", "icon", "Class icon" }, { "spec", "spec", "Spec icon" }, { "role", "role", "Role icon" },
    { "text", "specText", "Spec name" }, { "arrow", "arrow", "Healer arrow" },
}
local MOVES = {
    TANK    = "Moves on every tank. Healers and DPS keep their own arrangement.",
    HEALER  = "Moves on every healer. Tanks and DPS keep their own arrangement.",
    DAMAGER = "Moves on every DPS player. Tanks and healers keep their own arrangement.",
}

local function AddHandles(s, info, holder, samples, refreshPreview, setDragging)
    s.handles = {}
    for _, piece in ipairs(PIECES) do
        local key, field = piece[1], piece[2]
        local h = CreateFrame("Button", nil, holder)
        h:SetAllPoints(s.m[field])
        h:SetFrameLevel(holder:GetFrameLevel() + 10)
        h:RegisterForDrag("LeftButton")
        local hi = h:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetColorTexture(1, 1, 1, 0.15)
        h:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(piece[3])
            GameTooltip:AddLine(MOVES[info.role], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        -- Measure from where the button went down: the game only starts a
        -- drag once the mouse has moved a few pixels.
        h:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then self.pressX, self.pressY = GetCursorPosition() end
        end)
        local function snap(v) return math.floor(v * 20 + 0.5) / 20 end   -- 1/20th of an icon
        h:SetScript("OnDragStart", function(self)
            local db = CM.db
            if GameTooltip then GameTooltip:Hide() end
            -- Hold the preview box still from here on, so it can't resize or
            -- rescale under the cursor (switching to Custom changes its size).
            setDragging(true)
            if db.placement ~= "custom" then
                -- Each role starts from what its sample showed.
                for i, sample in ipairs(samples) do
                    local mine = db.layout[SAMPLES[i].role]
                    for k, pos in pairs(sample.seed) do mine[k] = { x = pos.x, y = pos.y } end
                end
                db.placement = "custom"
                CM:Changed()
            end
            local cx, cy = self.pressX, self.pressY
            if not cx then cx, cy = GetCursorPosition() end
            self.pressX, self.pressY = nil, nil
            local start = db.layout[info.role][key]
            self.x0, self.y0, self.cx, self.cy = start.x, start.y, cx, cy
            -- Let the game move the piece, as it moves windows: it stays on
            -- the cursor. (Redrawing the arrangement every frame trailed a
            -- frame behind.) The piece rides on this handle until dropped.
            local region = s.m[field]
            local rx, ry = region:GetCenter()
            local left, bottom = holder:GetLeft(), holder:GetBottom()
            self.native = false
            local moveErr
            if rx and left then
                -- Leave it where it is: the game's own move already counts
                -- from where the button went down (shifting it here as well
                -- doubled that, leaving the piece off the cursor).
                local w, hgt = region:GetWidth(), region:GetHeight()
                self:ClearAllPoints()
                self:SetSize(math.max(w, 4), math.max(hgt, 4))
                self:SetPoint("CENTER", holder, "BOTTOMLEFT", rx - left, ry - bottom)
                region:ClearAllPoints()
                region:SetPoint("CENTER", self, "CENTER")
                self:SetMovable(true)
                local okMove, err = pcall(self.StartMoving, self)
                self.native = okMove
                moveErr = not okMove and tostring(err) or nil
            end
            if not self.native then
                -- Fallback: follow the cursor by redrawing.
                self:SetScript("OnUpdate", function()
                    local nx, ny = GetCursorPosition()
                    local scale = holder:GetEffectiveScale()
                    local size = CM.db.size
                    CM.db.layout[info.role][key] = {
                        x = snap(self.x0 + (nx - self.cx) / scale / size),
                        y = snap(self.y0 + (ny - self.cy) / scale / size),
                    }
                    refreshPreview()
                end)
            end
        end)
        h:SetScript("OnDragStop", function(self)
            local db = CM.db
            if self.native then
                pcall(self.StopMovingOrSizing, self)
                pcall(self.SetUserPlaced, self, false)
                -- Where it was dropped, from the spot just above the name.
                local hx, hy = self:GetCenter()
                local name = s.name
                local nx = name:GetCenter()
                local top = name:GetTop()
                if hx and nx and top then
                    local size = db.size
                    db.layout[info.role][key] = {
                        x = snap((hx - nx) / size),
                        y = snap((hy - top - db.offset) / size),
                    }
                end
                -- Back to riding the arrangement.
                local region = s.m[field]
                region:ClearAllPoints()
                self:ClearAllPoints()
                self:SetAllPoints(region)
                self.native = false
            else
                self:SetScript("OnUpdate", nil)
            end
            setDragging(false)
            CM:Changed()
        end)
        s.handles[key] = h
    end
end

local function ShowHandles(s)
    for _, piece in ipairs(PIECES) do
        s.handles[piece[1]]:SetShown(s.m:IsShown() and s.m[piece[2]]:IsShown())
    end
end

function CM.BuildPreview(panel)
    local box = UI.Box(panel)
    box:SetHeight(HEIGHT)
    box:Paint({ 0.13, 0.17, 0.11, 0.95 }, { 0.32, 0.27, 0.19 })
    local left = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    left:SetPoint("TOPLEFT", 10, -6)
    left:SetText("Live preview")
    left:SetTextColor(0.76, 0.8, 0.7)
    local right = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    right:SetPoint("TOPRIGHT", -10, -6)
    right:SetText("Drag an icon to move it")
    right:SetTextColor(0.76, 0.8, 0.7)

    local clip = CreateFrame("Frame", nil, box)
    clip:SetPoint("TOPLEFT", 2, -2)
    clip:SetPoint("BOTTOMRIGHT", -2, 2)
    clip:SetClipsChildren(true)
    -- Everything sits on a holder pinned to the bottom of the box, which
    -- scales down when the icons need more room than there is.
    local holder = CreateFrame("Frame", nil, clip)
    holder:SetPoint("BOTTOM", clip, "BOTTOM", 0, 0)
    local samples = {}
    for i, info in ipairs(SAMPLES) do samples[i] = MakeSample(holder, info) end

    local dragging = false
    local function Refresh()
        local needed, l, r, below = 1, 0, 0, 0
        for i, info in ipairs(SAMPLES) do
            local n, a, b, under = DrawSample(samples[i], info)
            needed, l, r, below = math.max(needed, n), math.max(l, a), math.max(r, b), math.max(below, under or 0)
            if samples[i].handles then ShowHandles(samples[i]) end
        end
        -- The scale stays put mid-drag, so the icon doesn't run off from
        -- under the cursor.
        if dragging then return end
        needed = needed + below
        local room = HEIGHT - CAPTION - 4
        local boxW = math.max(200, clip:GetWidth() or 0)
        local each = l + r + 10
        local scale = math.min(1, room / needed, boxW / (each * #SAMPLES))
        holder:SetScale(scale)
        holder:SetSize(boxW / scale, needed)
        -- Spread them over the width there is.
        local step = boxW / scale / #SAMPLES
        for i, s in ipairs(samples) do
            s.base:ClearAllPoints()
            s.base:SetPoint("BOTTOM", holder, "BOTTOM", (i - (#SAMPLES + 1) / 2) * step + (l - r) / 2, below)
        end
    end
    -- While dragging, don't clip: the piece stays visible past the box's edge.
    local function SetDragging(on)
        dragging = on
        clip:SetClipsChildren(not on)
    end
    for i, s in ipairs(samples) do AddHandles(s, SAMPLES[i], holder, samples, Refresh, SetDragging) end
    UI.OnRefresh(Refresh)
    return box
end
