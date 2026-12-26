-- ClassMarks - Widgets.lua
-- The building blocks of the options pages: titled sections, checkboxes,
-- sliders, choice buttons, colour swatches and tabs. Each control reads and
-- writes one setting, and catches up whenever settings change.

local ADDON, CM = ...
local UI = {}
CM.UI = UI

local floor, max = math.floor, math.max
local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil
local FLAT = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }
local SLIDER_BACKDROP = {
    bgFile   = "Interface\\Buttons\\UI-SliderBar-Background",
    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 3, right = 3, top = 6, bottom = 6 },
}

local refreshers = {}
function UI.RefreshAll() for _, run in ipairs(refreshers) do run() end end
function UI.OnRefresh(fn) refreshers[#refreshers + 1] = fn end
local OnRefresh = UI.OnRefresh

function UI.Set(key, value)
    CM.db[key] = value
    CM:Changed()
end
local Set = UI.Set

local function OpenColorPicker(r, g, b, onChange)
    local function changed()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        onChange(nr, ng, nb)
    end
    local function cancelled() onChange(r, g, b) end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = changed, cancelFunc = cancelled,
        })
    else
        ColorPickerFrame:Hide()
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.func = changed
        ColorPickerFrame.cancelFunc = cancelled
        ColorPickerFrame.previousValues = { r, g, b }
        ColorPickerFrame:SetColorRGB(r, g, b)
        ShowUIPanel(ColorPickerFrame)
    end
end

-- A flat box: background and a one pixel edge.
function UI.Box(parent, kind)
    local f = CreateFrame(kind or "Frame", nil, parent, BACKDROP_TEMPLATE)
    function f:Paint(bg, edge)
        if not self.SetBackdrop then return end
        self:SetBackdrop(FLAT)
        self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
        self:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
    end
    return f
end

-- A titled box. Sections stack: each hangs under the one before it. Things
-- inside go at x, y from its content area, just under the title.
local TITLE_H, PAD_X, GAP = 28, 14, 6
function UI.Section(page, title, contentHeight, above)
    local s = UI.Box(page)
    s:Paint({ 0.07, 0.06, 0.05, 0.85 }, { 0.32, 0.27, 0.19 })
    if above then
        s:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
        s:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -GAP)
    else
        s:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
        s:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    end
    local label = s:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", PAD_X, -8)
    label:SetText(title)
    s.content = CreateFrame("Frame", nil, s)
    s.content:SetPoint("TOPLEFT", PAD_X, -TITLE_H)
    s.content:SetPoint("BOTTOMRIGHT", -PAD_X, 8)
    function s:SetContentHeight(h) self:SetHeight(TITLE_H + h + 8) end
    s:SetContentHeight(contentHeight)
    return s, s.content
end

function UI.Text(parent, text, x, y, font, width)
    local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    if font == "GameFontDisableSmall" then fs:SetTextColor(0.71, 0.67, 0.58) end
    fs:SetText(text)
    return fs
end

-- A checkbox with a label, and optionally a line of explanation under it.
function UI.Check(parent, text, desc, x, y, width)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x - 3, y + 2)
    cb.label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(text)
    cb:SetHitRectInsets(0, -max(cb.label:GetStringWidth() + 6, 60), 0, 0)
    if desc then
        cb.desc = cb:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        cb.desc:SetPoint("TOPLEFT", cb.label, "BOTTOMLEFT", 0, -2)
        cb.desc:SetJustifyH("LEFT")
        if width then cb.desc:SetWidth(width) end
        cb.desc:SetTextColor(0.71, 0.67, 0.58)
        cb.desc:SetText(desc)
    end
    function cb:SetUsable(on)
        self:SetEnabled(on)
        self.label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
    end
    return cb
end

-- A checkbox for an on/off setting.
function UI.Toggle(parent, text, desc, x, y, key, width)
    local cb = UI.Check(parent, text, desc, x, y, width)
    cb:SetScript("OnClick", function(self) Set(key, self:GetChecked() and true or false) end)
    OnRefresh(function() cb:SetChecked(CM.db[key]) end)
    return cb
end

-- A button that lights up while it's the current choice.
function UI.Choice(parent, text, x, y, width, isOn, pick)
    local b = UI.Box(parent, "Button")
    b:SetPoint("TOPLEFT", x, y)
    b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    b:SetSize(width or (b.text:GetStringWidth() + 22), 24)
    b.width = b:GetWidth()
    local on, over = false, false
    local function Paint()
        if on then
            b:Paint({ 0.38, 0.08, 0.06 }, { 0.9, 0.7, 0.3 })
        else
            b:Paint({ 0.05, 0.04, 0.03 }, over and { 0.7, 0.57, 0.3 } or { 0.36, 0.3, 0.2 })
        end
        b.text:SetFontObject(on and "GameFontNormalSmall" or "GameFontHighlightSmall")
    end
    b:SetScript("OnEnter", function() over = true; Paint() end)
    b:SetScript("OnLeave", function() over = false; Paint() end)
    b:SetScript("OnClick", pick)
    OnRefresh(function() on = isOn() and true or false; b.on = on; Paint() end)
    Paint()
    return b
end

-- A row of choices for one setting: { { "Always", "always" }, ... }
function UI.Choices(parent, x, y, key, list)
    for _, item in ipairs(list) do
        local b = UI.Choice(parent, item[1], x, y, nil,
            function() return CM.db[key] == item[2] end,
            function() Set(key, item[2]) end)
        x = x + b.width + 6
    end
end

function UI.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

function UI.Slider(parent, text, x, y, width, minV, maxV, step, key, unit)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, 34)
    holder:SetPoint("TOPLEFT", x, y)

    local label = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 2, 0)
    label:SetText(text)
    local value = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    value:SetPoint("TOPRIGHT", -2, 0)

    local s = CreateFrame("Slider", nil, holder, BACKDROP_TEMPLATE)
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(17)
    s:SetPoint("TOPLEFT", 0, -15)
    s:SetPoint("TOPRIGHT", 0, -15)
    s:SetHitRectInsets(0, 0, -4, -4)
    if s.SetBackdrop then s:SetBackdrop(SLIDER_BACKDROP) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:EnableMouseWheel(true)

    local function show(v) value:SetText(v .. unit) end
    s:SetScript("OnValueChanged", function(self, v)
        v = floor(v / step + 0.5) * step
        show(v)
        if self.updating or CM.db[key] == v then return end
        Set(key, v)
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        if self:IsEnabled() then self:SetValue(self:GetValue() + delta * step) end
    end)
    function holder:SetUsable(on)
        if on then s:Enable() else s:Disable() end
        label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
        value:SetFontObject(on and "GameFontNormal" or "GameFontDisable")
    end
    OnRefresh(function()
        s.updating = true
        s:SetValue(CM.db[key])
        s.updating = false
        show(CM.db[key])
    end)
    return holder
end

-- A colour button for a { r, g, b } setting. Right-click puts the default back.
function UI.Swatch(parent, x, y, key)
    local b = UI.Box(parent, "Button")
    b:SetSize(74, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:Paint({ 0.05, 0.04, 0.03 }, { 0.36, 0.3, 0.2 })
    local fill = b:CreateTexture(nil, "ARTWORK")
    fill:SetSize(14, 14)
    fill:SetPoint("LEFT", 6, 0)
    local label = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("LEFT", fill, "RIGHT", 6, 0)
    label:SetText("Colour")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function setColor(r, g, bl) Set(key, { r = r, g = g, b = bl }) end
    b:SetScript("OnClick", function(_, button)
        local c = button == "RightButton" and CM.DEFAULTS[key] or CM.db[key]
        if button == "RightButton" then setColor(c.r, c.g, c.b) else OpenColorPicker(c.r, c.g, c.b, setColor) end
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Click to pick a colour")
        GameTooltip:AddLine("Right-click for the default.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    OnRefresh(function()
        local c = CM.db[key]
        fill:SetColorTexture(c.r, c.g, c.b)
    end)
    return b
end

function UI.Tab(parent, text, onClick)
    local tab = UI.Box(parent, "Button")
    tab.text = tab:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(text)
    tab:SetSize(tab.text:GetStringWidth() + 40, 26)
    tab:SetScript("OnClick", onClick)
    function tab:SetSelected(on)
        self:Paint(on and { 0.17, 0.14, 0.1 } or { 0.07, 0.06, 0.05 }, on and { 0.6, 0.48, 0.26 } or { 0.32, 0.27, 0.19 })
        self.text:SetFontObject(on and "GameFontNormal" or "GameFontHighlight")
    end
    return tab
end
