-- ClassMarks - ClassMarks.lua
-- Class, spec and role icons above nameplates: who gets them, and how each
-- player's class, spec and role are worked out. Icons.lua draws them.
--
-- Nameplates live in their own "anchor family" on this client: an addon may
-- put frames inside a nameplate and draw on them, but can't read where a
-- plate is or join it to anything outside. So each plate gets a small mark
-- frame of its own, created inside it. Plates are recycled from unit to
-- unit, and the mark goes with the plate, refreshed whenever it changes hands.
--
-- Roles: your group's chosen roles when there are any; otherwise ClassMarks
-- quietly inspects players in range, one at a time, and reads their talents.
-- Forever keeps the classic three trees inside one modern talent tree: every
-- node is tagged with its tree's group ID, and the trees run left to right in
-- the usual order (Arms, Fury, Protection...). The tree with the most points
-- decides the role. Results are cached per player, so each is inspected once.
--
-- Unit queries go through pcall, because some values come back "secret".

local ADDON, CM = ...
_G.ClassMarks = CM

CM.VERSION = "1.9.0"
local PREFIX = "|cffe8c25aClassMarks|r: "
local function Print(msg) print(PREFIX .. msg) end
CM.Print = Print

local ROLE_TEX = CM.ROLE_TEX

-- Trees left to right: name, the role it means, and the classic talent-tab
-- icon. "FERAL" is decided by Bear Form at the time.
local TREES = {
    WARRIOR = { { "Arms", "DAMAGER", "Ability_Rogue_Eviscerate" }, { "Fury", "DAMAGER", "Ability_Warrior_InnerRage" },
                { "Protection", "TANK", "INV_Shield_06" } },
    PALADIN = { { "Holy", "HEALER", "Spell_Holy_HolyBolt" }, { "Protection", "TANK", "Spell_Holy_DevotionAura" },
                { "Retribution", "DAMAGER", "Spell_Holy_AuraOfLight" } },
    HUNTER  = { { "Beast Mastery", "DAMAGER", "Ability_Hunter_BeastTaming" }, { "Marksmanship", "DAMAGER", "Ability_Marksmanship" },
                { "Survival", "DAMAGER", "Ability_Hunter_SwiftStrike" } },
    ROGUE   = { { "Assassination", "DAMAGER", "Ability_Rogue_Eviscerate" }, { "Combat", "DAMAGER", "Ability_BackStab" },
                { "Subtlety", "DAMAGER", "Ability_Stealth" } },
    PRIEST  = { { "Discipline", "HEALER", "Spell_Holy_WordFortitude" }, { "Holy", "HEALER", "Spell_Holy_HolyBolt" },
                { "Shadow", "DAMAGER", "Spell_Shadow_ShadowWordPain" } },
    SHAMAN  = { { "Elemental", "DAMAGER", "Spell_Nature_Lightning" }, { "Enhancement", "DAMAGER", "Spell_Nature_LightningShield" },
                { "Restoration", "HEALER", "Spell_Nature_MagicImmunity" } },
    MAGE    = { { "Arcane", "DAMAGER", "Spell_Holy_MagicalSentry" }, { "Fire", "DAMAGER", "Spell_Fire_FireBolt02" },
                { "Frost", "DAMAGER", "Spell_Frost_FrostBolt02" } },
    WARLOCK = { { "Affliction", "DAMAGER", "Spell_Shadow_DeathCoil" }, { "Demonology", "DAMAGER", "Spell_Shadow_Metamorphosis" },
                { "Destruction", "DAMAGER", "Spell_Shadow_RainOfFire" } },
    DRUID   = { { "Balance", "DAMAGER", "Spell_Nature_StarFall" }, { "Feral", "FERAL", "Ability_Racial_BearForm" },
                { "Restoration", "HEALER", "Spell_Nature_HealingTouch" } },
}
CM.TREES = TREES
-- The classes that can heal for a living.
local HEALER_CLASS = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }
local ICONS = "Interface\\Icons\\"
CM.ICONS = ICONS
local MIN_POINTS = 5            -- below this, too early to call a spec
local FRESH_FOR = 15 * 60       -- re-inspect after 15 minutes, in case of a respec
local KEEP_FOR = 7 * 24 * 3600  -- remembered roles older than a week are dropped
local KEEP_HEALERS = 14 * 24 * 3600   -- healers seen in finished battlegrounds are kept two weeks
local TRUST_TALENTS = 24 * 3600       -- talents that say "not a healer" outrank the scoreboard for a day
local INSPECT_GAP = 1.0         -- seconds between background inspects
local INSPECT_TIMEOUT = 2.5

CM.DEFAULTS = {
    enabled       = true,
    -- Icons
    classIcon     = true,   -- the class icon itself (spec and role still show when off)
    size          = 30,     -- 16-64 px
    offset        = 4,      -- px above the name
    placement     = "auto", -- "auto", "above", "left", "right" (of the health bar) or "custom"
    -- Custom arrangements, one per role, dragged in the options preview:
    -- where each piece's centre sits, in icon sizes, from the spot just
    -- above the name. Players whose role isn't known yet use the DPS one.
    layout = {
        TANK    = { class = { x = -1.1, y = 1.5 }, spec = { x = 0, y = 1.5 }, role = { x = 1.1, y = 1.5 },
                    text = { x = 0, y = 0.75 }, arrow = { x = 0, y = 0.3 } },
        HEALER  = { class = { x = -1.1, y = 1.5 }, spec = { x = 0, y = 1.5 }, role = { x = 1.1, y = 1.5 },
                    text = { x = 0, y = 0.75 }, arrow = { x = 0, y = 0.3 } },
        DAMAGER = { class = { x = -1.1, y = 1.5 }, spec = { x = 0, y = 1.5 }, role = { x = 1.1, y = 1.5 },
                    text = { x = 0, y = 0.75 }, arrow = { x = 0, y = 0.3 } },
    },
    targetScale   = 135,    -- your target's icons, % of normal (100 = same size)
    otherAlpha    = 100,    -- everyone else's opacity while you have a target, %
    glow          = true,   -- soft glow in the class colour behind the class icon
    specIcon      = true,   -- the talent tree's icon
    specName      = false,  -- the spec's name, under the icons
    specShort     = false,  -- always use short spec names (Resto, BM, Affli...)
    specCaps      = false,  -- spec name in capitals (FROST, RESTO)
    specClassColor = true,  -- spec text in the class colour (gold when off)
    specTextScale = 100,    -- spec text size, % of normal
    roleTank      = true,   -- tank role icon
    roleHealer    = true,   -- healer role icon
    roleDps       = true,   -- DPS role icon
    -- Who gets icons: "all", "healers" or "none" for each kind of player
    whoEnemy      = "all",
    whoGroup      = "all",  -- your party and raid
    whoFriend     = "all",  -- friendly players outside your group
    alwaysTarget  = true,   -- your target gets icons whatever its kind is set to
    npcs          = false,  -- NPCs report a class too, but beasts come back as Warrior
    neutralBars   = false,  -- give unflagged players of the other faction a nameplate
    remindPlates  = true,   -- open the setup check at login when the game hides nameplates
    tooltipSpec   = true,   -- a spec and role line in player tooltips
    -- Where
    hideResting   = false,  -- hide while resting (cities and inns)
    onlyPvP       = false,  -- only in battlegrounds, arenas, or while you're PvP-flagged
    combat        = "always", -- "always", "in" (only in combat) or "out" (only out of combat)
    -- Healers
    enemyHealers     = true,
    enemyHealerColor = { r = 1.0, g = 0.22, b = 0.2 },
    friendHealers    = true,
    friendHealerColor = { r = 0.3, g = 1.0, b = 0.45 },
    healerArrow      = true,  -- bobbing arrow between a healer's icons and their name
    likelyHealers    = true,  -- spot healers in battlegrounds from the scoreboard's order
}

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

function CM:LoadSettings()
    ClassMarksDB = ClassMarksDB or {}
    local db = ClassMarksDB
    -- Roles remembered between sessions, so people you've seen show at once.
    db.roleCache = type(db.roleCache) == "table" and db.roleCache or {}
    local cutoff = (time and time() or 0) - KEEP_FOR
    for k, e in pairs(db.roleCache) do
        if type(e) ~= "table" or not e.stamp or e.stamp < cutoff then db.roleCache[k] = nil end
    end
    -- Classes by "Name-Realm", for when the client hides them (battlegrounds).
    db.classByName = type(db.classByName) == "table" and db.classByName or {}
    for k, e in pairs(db.classByName) do
        if type(e) ~= "table" or not e.t or e.t < cutoff then db.classByName[k] = nil end
    end
    -- Healers, by squashed name: from finished battlegrounds, and marked by hand.
    db.healers = type(db.healers) == "table" and db.healers or {}
    local oldest = (time and time() or 0) - KEEP_HEALERS
    for k, e in pairs(db.healers) do
        if type(e) ~= "table" or not e.t or e.t < oldest then db.healers[k] = nil end
    end
    db.marked = type(db.marked) == "table" and db.marked or {}
    -- 1.8: a mark was just true or false; now it keeps their name and class.
    for k, e in pairs(db.marked) do
        if type(e) == "boolean" then db.marked[k] = { h = e } elseif type(e) ~= "table" then db.marked[k] = nil end
    end
    -- 0.4: the on/off "bigger target" became a size slider.
    if db.bigTarget == false and db.targetScale == nil then db.targetScale = 100 end
    db.bigTarget = nil
    -- 0.5: the spec icon toggle became a mode (icon, text, both, off), and in
    -- 1.9 two switches.
    if db.specMode == nil and db.specs ~= nil then db.specMode = db.specs and "icon" or "off" end
    if db.specMode ~= nil and db.specIcon == nil and db.specName == nil then
        db.specIcon = db.specMode == "icon" or db.specMode == "both"
        db.specName = db.specMode == "text" or db.specMode == "both"
    end
    db.specs, db.specMode = nil, nil
    -- 1.4: one role icon switch (plus "tanks and healers only") became one per role.
    if db.roleTank == nil and (db.roles ~= nil or db.rolesNoDps ~= nil) then
        local on = db.roles ~= false
        db.roleTank, db.roleHealer, db.roleDps = on, on, on and not db.rolesNoDps
    end
    db.roles, db.rolesNoDps = nil, nil
    -- 1.9: everyone, enemies, group, friendly and healersOnly became one
    -- choice per kind of player.
    if db.whoEnemy == nil and (db.everyone ~= nil or db.enemies ~= nil or db.group ~= nil or db.friendly ~= nil or db.healersOnly ~= nil) then
        local some = db.healersOnly and "healers" or "all"
        local function Choice(on) return db.everyone ~= false and on ~= false and some or "none" end
        db.whoEnemy, db.whoGroup, db.whoFriend = Choice(db.enemies), Choice(db.group), Choice(db.friendly)
        db.alwaysTarget = not db.healersOnly
        -- Healers only on just your target has no match: show all healers.
        if db.healersOnly and db.everyone == false then db.whoEnemy, db.whoGroup, db.whoFriend = some, some, some end
    end
    db.everyone, db.enemies, db.group, db.friendly, db.healersOnly = nil, nil, nil, nil, nil
    for k, v in pairs(CM.DEFAULTS) do
        if db[k] == nil then
            db[k] = Copy(v)
        end
    end
    -- A layout missing a piece (saved by an older version) gets the default spot.
    if type(db.layout) ~= "table" then db.layout = Copy(CM.DEFAULTS.layout) end
    -- 1.5.0 kept one arrangement for everyone: give each role a copy of it.
    if type(db.layout.class) == "table" then
        local old = db.layout
        db.layout = { TANK = Copy(old), HEALER = Copy(old), DAMAGER = Copy(old) }
    end
    for role, pieces in pairs(CM.DEFAULTS.layout) do
        if type(db.layout[role]) ~= "table" then db.layout[role] = {} end
        for k, v in pairs(pieces) do
            if type(db.layout[role][k]) ~= "table" then db.layout[role][k] = Copy(v) end
        end
    end
    self.db = db
end

function CM:ResetLayout()
    self.db.layout = Copy(CM.DEFAULTS.layout)
    self:Changed()
end

function CM:ResetToDefaults()
    for k, v in pairs(CM.DEFAULTS) do self.db[k] = Copy(v) end
    self:Changed()
end

-- The Quick setup buttons: name, enemies, group, other friends, always your target.
CM.PRESETS = {
    { "Everyone",       "all",     "all",     "all",     true },
    { "Enemies only",   "all",     "none",    "none",    true },
    { "Enemy healers",  "healers", "none",    "none",    false },
    { "All healers",    "healers", "healers", "healers", false },
    { "My target only", "none",    "none",    "none",    true },
}

function CM:SetWho(enemy, group, friend, target)
    local db = self.db
    db.whoEnemy, db.whoGroup, db.whoFriend, db.alwaysTarget = enemy, group, friend, target
    self:Changed()
end

function CM:IsWho(enemy, group, friend, target)
    local db = self.db
    return db.whoEnemy == enemy and db.whoGroup == group and db.whoFriend == friend and db.alwaysTarget == target
end

-- Does anyone besides your target get icons? And is any kind on healers only?
function CM.OthersShown()
    local db = CM.db
    return db.whoEnemy ~= "none" or db.whoGroup ~= "none" or db.whoFriend ~= "none"
end
local function HealersOnlyAnywhere()
    local db = CM.db
    return db.whoEnemy == "healers" or db.whoGroup == "healers" or db.whoFriend == "healers"
end

function CM:Changed()
    if self.SyncFriendPlates then self:SyncFriendPlates() end
    self:UpdateAll()
    if self.RefreshOptions then self:RefreshOptions() end
end

---------------------------------------------------------------------------
-- Safe access
---------------------------------------------------------------------------

-- Can addon code use this value? (Secret values can only be handed to widgets.)
local function Readable(v)
    if type(v) == "nil" then return false end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, v)
        if ok then return not secret end
    end
    if type(v) == "string" then return (pcall(function() return v .. "" end)) end
    if type(v) == "number" then return (pcall(function() return v < 0 end)) end
    return true
end

local function Test(fn, ...)
    local ok, v = pcall(function(...) if fn(...) then return true end return false end, ...)
    return ok and v
end

-- First return value, only if readable.
local function Get(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, v = pcall(fn, ...)
    if ok and Readable(v) then return v end
end

-- A yes/no question: true, false, or nil when the client won't say (the
-- answer is secret, as it can be inside instances, or the call failed).
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok then return nil end
    if type(v) == "nil" then return false end
    if not Readable(v) then return nil end
    return v and true or false
end

-- "pvp", "arena", "party", "raid", "scenario", or "none" in the open world.
local function InstanceKind()
    local ok, inside, kind = pcall(IsInInstance)
    if not ok then return "none" end
    if not (Readable(inside) and inside) then return "none" end
    return Readable(kind) and kind or "unknown"
end

local ClassColor = CM.ClassColor

-- "Name-Realm" (your realm filled in), or nil if the client won't say.
local function FullName(unit)
    local ok, name, realm = pcall(UnitName, unit)
    if not ok or not Readable(name) or type(name) ~= "string" or name == "" then return end
    if not (Readable(realm) and type(realm) == "string" and realm ~= "") then
        realm = Get(GetNormalizedRealmName) or Get(GetRealmName) or ""
    end
    return ((name .. "-" .. realm):gsub("%s", ""))
end

-- Classes remembered by name: from players seen out in the world, and from
-- the battleground scoreboard. Inside battlegrounds the client hides the
-- class itself but still gives the name.
local bgSpec = {}        -- "Name-Realm" -> talent tree, from the scoreboard (this match only)
local bgRows = {}        -- name as the scoreboard spells it -> { class, tree, full, faction, score, reads, likely }
local bgShort = {}       -- squashed name -> its row in bgRows; false if two players share it
local scoreNames = {}    -- names as the scoreboard spells them, for /classmarks debug

-- Names lose spaces, hyphens, apostrophes, dots and capitals, so "Frosty Bolt",
-- "Frosty-Bolt" and "frostybolt" all match. Forever names have two parts, and
-- the client hands the second one back where a realm would go.
local function Squash(s) return (s:gsub("[%s%-'%.]", "")):lower() end

-- A unit's name squashed two ways: both parts, and the first part alone.
local function UnitKeys(unit)
    local ok, name, second = pcall(UnitName, unit)
    if not ok or not Readable(name) or type(name) ~= "string" or name == "" then return end
    local rest = (Readable(second) and type(second) == "string") and second or ""
    return Squash(name .. rest), Squash(name)
end

-- What this match's scoreboard says about a unit, matched by name.
local function ScoreFor(unit)
    local k1, k2 = UnitKeys(unit)
    local b = k1 and bgShort[k1]
    if b == nil and k2 then b = bgShort[k2] end
    return b
end
local scoreCount = 0     -- players read off the scoreboard, for /classmarks debug

local function RememberClass(name, token)
    local db = CM.db
    if not (db and db.classByName and name and token) then return end
    local now = time and time() or 0
    local e = db.classByName[name]
    if not e or e.c ~= token or now - (e.t or 0) > 86400 then db.classByName[name] = { c = token, t = now } end
end

local function KnownClass(unit)
    local db = CM.db
    if not (db and db.classByName) then return end
    local name = FullName(unit)
    local e = name and db.classByName[name]
    if e and e.c then return e.c, "name" end
    -- In a battleground the realm can come back hidden, so try the name
    -- alone against this match's scoreboard.
    local b = ScoreFor(unit)
    if b then return b.class, "scoreboard" end
end

-- The class token: from the client, else remembered by name.
local function ClassToken(unit)
    local ok, _, token = pcall(UnitClass, unit)
    if ok and Readable(token) then return token end
    return KnownClass(unit)
end

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return end
    local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() and true or false end)
    if not okF or forbidden then return end
    return plate
end

---------------------------------------------------------------------------
-- Roles
---------------------------------------------------------------------------

local cache = {}       -- player key -> { tree = n, points = {a, b, c}, stamp = time() }; saved in ClassMarksDB.roleCache
local pending          -- { key, unit, at } while one of our inspects is out
local nextInspect = 0
local pausedUntil = 0  -- after an inspect we didn't ask for (you inspecting someone)

-- GUID if readable, else name: what the cache is keyed on.
local function KeyFor(unit)
    return Get(UnitGUID, unit) or FullName(unit)
end

-- Bear Form and Dire Bear Form, by spell ID so it works in every language.
local BEAR_FORMS = { [5487] = true, [9634] = true }

local function InBearForm(unit)
    local ok, found = pcall(function()
        for i = 1, 40 do
            local id
            if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
                local aura = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
                if not aura then return false end
                id = aura.spellId
            elseif UnitAura then
                local name, _, _, _, _, _, _, _, _, spellId = UnitAura(unit, i, "HELPFUL")
                if not name then return false end
                id = spellId
            else
                return false
            end
            if Readable(id) and BEAR_FORMS[id] then return true end
        end
        return false
    end)
    return ok and found or false
end

-- Points per tree from the inspect data now loaded, or nil.
local function ReadTrees()
    if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return end
    local consts = Constants and Constants.TraitConsts
    local cfg = (consts and consts.INSPECT_TRAIT_CONFIG_ID) or -1
    local ok, info = pcall(C_Traits.GetConfigInfo, cfg)
    if not ok or type(info) ~= "table" or type(info.treeIDs) ~= "table" then return end
    local treeID = info.treeIDs[1]
    if not Readable(treeID) then return end
    local okN, nodeIDs = pcall(C_Traits.GetTreeNodes, treeID)
    if not okN or type(nodeIDs) ~= "table" then return end

    -- Every node carries its tree's group ID; that group is the most common
    -- one across the whole tree (gate groups cover only part of a tree).
    local nodes, counts = {}, {}
    for _, nodeID in ipairs(nodeIDs) do
        local okI, n = pcall(C_Traits.GetNodeInfo, cfg, nodeID)
        if okI and type(n) == "table" and type(n.groupIDs) == "table" then
            local groups = {}
            for _, g in ipairs(n.groupIDs) do
                if Readable(g) then
                    groups[#groups + 1] = g
                    counts[g] = (counts[g] or 0) + 1
                end
            end
            local bought = Readable(n.ranksPurchased) and n.ranksPurchased or 0
            nodes[#nodes + 1] = { id = nodeID, groups = groups, bought = bought, x = Readable(n.posX) and n.posX or nil }
        end
    end

    local trees = {}
    for _, n in ipairs(nodes) do
        local best
        for _, g in ipairs(n.groups) do
            if not best or counts[g] > counts[best] or (counts[g] == counts[best] and g < best) then best = g end
        end
        if best then
            local t = trees[best] or { points = 0, xs = {}, size = 0, ids = {} }
            trees[best] = t
            t.points = t.points + n.bought
            t.size = t.size + 1
            if n.x then t.xs[#t.xs + 1] = n.x end
            t.ids[#t.ids + 1] = n.id
        end
    end

    -- The three biggest groups are the trees; order them left to right by
    -- median x (a few nodes have odd coordinates, so not the mean).
    local list = {}
    for _, t in pairs(trees) do
        table.sort(t.xs)
        t.mid = t.xs[math.floor((#t.xs + 1) / 2)] or 0
        list[#list + 1] = t
    end
    table.sort(list, function(a, b) return a.size > b.size end)
    if #list < 3 then return end
    local three = { list[1], list[2], list[3] }
    table.sort(three, function(a, b) return a.mid < b.mid end)
    return { three[1].points, three[2].points, three[3].points }, three, cfg
end


local function TopTree(points)
    local best, second = 0, 0
    local index
    for i, p in ipairs(points) do
        if p > best then best, second, index = p, best, i elseif p > second then second = p end
    end
    if best < MIN_POINTS or best == second then return end
    return index
end

-- The role to show for a unit, or nil if unknown.
-- Their top talent tree: inspected (by GUID, or by name when the GUID is
-- hidden), else from the battleground scoreboard.
local function Inspected(unit)
    local key = KeyFor(unit)
    local entry = key and cache[key]
    if entry and entry.tree then return entry end
    local name = FullName(unit)
    entry = name and cache[name]
    if entry and entry.tree then return entry end
end

local function TreeFor(unit)
    local entry = Inspected(unit)
    if entry then return entry.tree end
    local name = FullName(unit)
    if name and bgSpec[name] then return bgSpec[name] end
    local b = ScoreFor(unit)
    return b and b.tree or nil
end

-- Is this player a healer? Returns true, false or nil (can't tell), then for
-- healers "confirmed" or "likely", then what it's based on. Best evidence
-- first: your own mark, their talents, what they did in a finished
-- battleground, and last the order of this match's scoreboard.
local function HealerCall(unit, token)
    local db = CM.db
    local key = UnitKeys(unit)
    local mark = key and db.marked[key]
    if mark then return mark.h, "confirmed", "marked by you" end
    if not (token and HEALER_CLASS[token]) then return end
    local entry = Inspected(unit)
    if entry and TREES[token][entry.tree] then
        if TREES[token][entry.tree][2] == "HEALER" then return true, "confirmed", "talents" end
        local now = time and time() or 0
        if now - (entry.stamp or 0) < TRUST_TALENTS then return false, nil, "talents" end
    end
    local row = ScoreFor(unit)
    local old = key and db.healers[key]
    if old and old.h then
        -- Healed more than they damaged last time. If this match's scoreboard
        -- keeps saying otherwise they may have respecced, so say it less loudly.
        local doubt = row and (row.reads or 0) >= 4 and (row.score or 0) == 0
        return true, doubt and "likely" or "confirmed", "an earlier battleground"
    end
    if db.likelyHealers and row and row.likely then return true, "likely", "this match's scoreboard" end
end

-- The role, and for healers how sure that is ("confirmed" or "likely").
local function RoleFor(unit, token)
    local group = Get(UnitGroupRolesAssigned, unit)
    if group and ROLE_TEX[group] then return group, "confirmed" end
    local healer, sure = HealerCall(unit, token)
    if healer then return "HEALER", sure end
    local tree = TreeFor(unit)
    local trees = token and TREES[token]
    if not (tree and trees and trees[tree]) then return end
    local role = trees[tree][2]
    if role == "FERAL" then role = InBearForm(unit) and "TANK" or "DAMAGER" end
    if role == "HEALER" and healer == false then return end   -- you marked them as not a healer
    return role, "confirmed"
end

-- The spec (top talent tree) to show for a unit: name and icon, or nil.
local function SpecFor(unit, token)
    local tree = TreeFor(unit)
    local trees = token and TREES[token]
    if not (tree and trees and trees[tree]) then return end
    local t = trees[tree]
    return t[1], ICONS .. t[3]
end

---------------------------------------------------------------------------
-- Marks, one per nameplate
---------------------------------------------------------------------------

local marks = {}   -- plate -> mark frame
local units = {}   -- unit token -> plate it's on

local function NewMark(plate)
    local m = CM.NewIcons(plate)
    pcall(function() m:SetFrameLevel(plate:GetFrameLevel() + 20) end)
    m.plate = plate
    marks[plate] = m
    return m
end

-- What to sit on. Nameplate addons (Plater, ElvUI and other oUF-based ones)
-- hide Blizzard's plate and draw their own on plate.unitFrame, so their name
-- comes first; Blizzard's name only counts while its plate is showing.
local function Field(t, k)
    if type(t) ~= "table" then return end
    local ok, v = pcall(function() return t[k] end)
    if ok and type(v) == "table" then return v end
end

local function Visible(r)
    if type(r) ~= "table" then return false end
    local ok, v = pcall(function() return r:IsVisible() end)
    return ok and v == true
end

local function Anchors(plate)
    local list = {}
    local own = Field(plate, "unitFrame")             -- Plater, ElvUI, oUF
    local blizz = Field(plate, "UnitFrame")
    if own == blizz then own = nil end
    local function add(region, gap, label)
        if Visible(region) then list[#list + 1] = { region, gap, label } end
    end
    -- Another addon's plate: its profile may put the name above or below
    -- the bar, so sit above the bar, leaving room for a name there. The name
    -- only when there's no bar (name-only plates).
    add(Field(own, "healthBar"), 14, "Plater health bar")
    add(Field(own, "Health"), 14, "addon health bar (ElvUI/oUF)")
    add(Field(plate, "CurrentUnitNameString"), 0, "Plater name")  -- the name Plater is drawing now
    add(Field(own, "Name"), 0, "addon name (ElvUI/oUF)")
    add(Field(own, "unitName"), 0, "Plater name")
    -- Blizzard's plate: the name is above the bar.
    if Visible(blizz) then
        add(Field(blizz, "name"), 0, "Blizzard name")
        add(Field(blizz, "healthBar") or Field(Field(blizz, "HealthBarsContainer"), "healthBar"), 14, "Blizzard health bar")
    end
    return list
end

-- Beside the health bar instead of above it? Returns "left" or "right" and
-- the bar. Auto: beside the bar on Plater and ElvUI plates, whose buffs fill
-- the space above it; above the name on Blizzard's own.
local function SideFor(plate)
    local p = CM.db.placement
    if p ~= "auto" and p ~= "left" and p ~= "right" then return end
    local own = Field(plate, "unitFrame")
    local blizz = Field(plate, "UnitFrame")
    if own == blizz then own = nil end
    local bar
    if own then
        local hb, h = Field(own, "healthBar"), Field(own, "Health")
        bar = (Visible(hb) and hb) or (Visible(h) and h) or nil
    elseif p ~= "auto" and Visible(blizz) then
        local hb = Field(blizz, "healthBar") or Field(Field(blizz, "HealthBarsContainer"), "healthBar")
        bar = Visible(hb) and hb or nil
    end
    if not bar then return end
    return (p == "auto") and "left" or p, bar
end

-- Draw over another addon's frames, not behind its bar or buffs.
local function RaiseOver(m, plate)
    local own = Field(plate, "unitFrame")
    if own and own ~= Field(plate, "UnitFrame") then
        pcall(function()
            m:SetFrameStrata(own:GetFrameStrata())
            m:SetFrameLevel(own:GetFrameLevel() + 50)
        end)
    end
end

-- Above the plate's name when there is one; otherwise a fixed height
-- above the bottom of the plate. Or beside the health bar (side).
local function Place(m, plate, lift, side, bar)
    if side then
        local ok = pcall(function()
            CM.PlaceIcons(m, bar, 0, side)
        end)
        if ok then
            m.anchor = side .. " of the health bar"
            RaiseOver(m, plate)
            return
        end
    end
    for _, a in ipairs(Anchors(plate)) do
        -- Fails for frames outside the plate (Plater's "UIParent" mode).
        local ok = pcall(function()
            CM.PlaceIcons(m, a[1], lift + a[2])
        end)
        if ok then
            m.anchor = a[3]
            RaiseOver(m, plate)
            return
        end
    end
    pcall(function()
        m:ClearAllPoints()
        m:SetPoint("BOTTOM", plate, "BOTTOM", 0, 44 + CM.db.offset + lift)
    end)
    m.anchor = "the nameplate itself (fallback)"
end

-- Where you are and what you're doing: do the Where filters allow icons?
local function WhereAllows()
    local db = CM.db
    if db.hideResting and Test(IsResting) then return false end
    if db.onlyPvP then
        local ok, _, kind = pcall(IsInInstance)
        local pvpZone = ok and (kind == "pvp" or kind == "arena")
        if not (pvpZone or Test(UnitIsPVP, "player")) then return false end
    end
    if db.combat ~= "always" then
        local inCombat = Test(UnitAffectingCombat, "player") or Test(InCombatLockdown)
        if db.combat == "in" and not inCombat then return false end
        if db.combat == "out" and inCombat then return false end
    end
    return true
end
CM.WhereAllows = WhereAllows

---------------------------------------------------------------------------
-- Bars for neutral players of the other faction
---------------------------------------------------------------------------
-- The game files unflagged players of the other faction under friendly
-- nameplates, so with those off they get no bar at all. With neutralBars on
-- this turns friendly nameplates on, then hides the bar again on everything
-- else that gains one (your own faction, friendly NPCs): the only new bars
-- are theirs. Only if friendly nameplates were off; if you had them on
-- already, nothing is hidden.

local function Faction(unit)
    local f = Get(UnitFactionGroup, unit)
    if f == "Alliance" or f == "Horde" then return f end
end

-- A player of the other faction (flagged or not).
local function OtherFaction(unit)
    if not Test(UnitIsPlayer, unit) then return false end
    local mine, theirs = Faction("player"), Faction(unit)
    return (mine and theirs and mine ~= theirs) and true or false
end

-- nil if the client has no such setting.
local function ReadCVar(name)
    local v
    if C_CVar and C_CVar.GetCVar then v = Get(C_CVar.GetCVar, name) end
    if v == nil then v = Get(GetCVar, name) end
    if v == nil then return nil end
    return tostring(v)
end

-- The friendly nameplate setting goes by different names on different
-- clients; use the first one this client has.
local FRIEND_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyPlayerUnits" }
local function FriendCVar()
    for _, name in ipairs(FRIEND_CVARS) do
        local v = ReadCVar(name)
        if v ~= nil then return name, v end
    end
end
CM.FriendCVar = FriendCVar

local function WriteCVar(name, value)
    local fn = (C_CVar and C_CVar.SetCVar) or SetCVar
    return type(fn) == "function" and (pcall(fn, name, value)) or false
end

local friendPlatesPending = false
local warnedNoCVar = false

-- Turn friendly nameplates on for neutralBars, or back off when it's turned
-- off (only if we were the ones who turned them on). Not in combat.
function CM:SyncFriendPlates()
    local db = self.db
    if not db then return end
    if Test(InCombatLockdown) then friendPlatesPending = true return end
    friendPlatesPending = false
    local cvar, value = FriendCVar()
    if not cvar then
        if db.neutralBars and not warnedNoCVar then
            warnedNoCVar = true
            Print("can't find the friendly nameplate setting on this client, so bars for neutral players can't be turned on. Type |cffffd200/classmarks cvars|r and send the author what it lists.")
        end
        return
    end
    local on = value == "1"
    if db.neutralBars then
        if not on and WriteCVar(cvar, "1") then db.forcedFriendPlates = cvar end
    elseif db.forcedFriendPlates then
        local forced = type(db.forcedFriendPlates) == "string" and db.forcedFriendPlates or cvar
        if ReadCVar(forced) == "1" then WriteCVar(forced, "0") end
        db.forcedFriendPlates = nil
    end
end

local barHidden = {}   -- plate -> true while we've hidden Blizzard's bar on it

-- Hide or restore Blizzard's bar on a plate. Plates another addon draws
-- (Plater, ElvUI) are left to that addon.
local function SetBarHidden(plate, hide)
    if not hide and not barHidden[plate] then return end
    local uf = Field(plate, "UnitFrame")
    local own = Field(plate, "unitFrame")
    if not uf or (own and own ~= uf) then barHidden[plate] = nil return end
    local okP, protected = pcall(function() return uf:IsProtected() end)
    if (not okP or protected) and Test(InCombatLockdown) then return end
    if pcall(function() uf:SetAlpha(hide and 0 or 1) end) then
        barHidden[plate] = hide or nil
    end
end

-- Friendly nameplates were turned on only for the other faction: is this
-- plate one of the extras to hide?
local function ExtraPlate(unit)
    local db = CM.db
    return db.neutralBars and db.forcedFriendPlates and InstanceKind() == "none"
        and Ask(UnitCanAttack, "player", unit) == false and not OtherFaction(unit) or false
end

-- Can you fight them? true, false, or nil if the client won't say.
local function Hostile(unit)
    local h = Ask(UnitCanAttack, "player", unit)
    if h == nil then h = Ask(UnitIsEnemy, "player", unit) end
    if h == nil then
        local r = Get(UnitReaction, unit, "player")
        if type(r) == "number" then h = r <= 4 end
    end
    return h
end

-- "group", "enemy" or "friendly". Out in the world, players of the other
-- faction count as enemies even when you can't attack them; in battlegrounds
-- only who you can fight counts. If the client won't say, a plate in a
-- battleground or arena is taken as an enemy.
local function Relation(unit)
    if Test(UnitInParty, unit) or Test(UnitInRaid, unit) then return "group" end
    local hostile = Hostile(unit)
    local kind = InstanceKind()
    if hostile then return "enemy" end
    if hostile == nil then
        return (kind == "pvp" or kind == "arena") and "enemy" or "friendly"
    end
    if kind == "none" and OtherFaction(unit) then return "enemy" end
    return "friendly"
end

local WHO_KEY = { group = "whoGroup", enemy = "whoEnemy", friendly = "whoFriend" }

local function Update(unit, plate, where, targetPlate)
    local db = CM.db
    plate = plate or units[unit]
    if not (db and plate) then return end
    local m = marks[plate]
    local extra = ExtraPlate(unit)
    SetBarHidden(plate, extra)
    if extra then
        if m then m:Hide() end
        return
    end
    if where == nil then where = WhereAllows() end
    if targetPlate == nil then targetPlate = PlateFor("target") or false end

    local isTarget = targetPlate == plate
    -- If the client won't say, assume a player: hiding real players is
    -- worse than the odd NPC getting an icon.
    local isPlayer = Ask(UnitIsPlayer, unit) ~= false
    local relation = Relation(unit)
    local who = db[WHO_KEY[relation]]
    local forced = isTarget and db.alwaysTarget
    local show = db.enabled and where and (db.npcs or isPlayer) and (forced or who ~= "none")
    local ok, className, secretToken = false, nil, nil
    if show then ok, className, secretToken = pcall(UnitClass, unit) end
    if not show or not ok then
        if m then m:Hide() end
        return
    end

    m = m or NewMark(plate)
    local token = Readable(secretToken) and secretToken or nil
    if token then
        if isPlayer then RememberClass(FullName(unit), token) end
        m.classFrom = "client"
    else
        local how
        token, how = KnownClass(unit)
        m.classFrom = token and (how == "scoreboard" and "from the scoreboard" or "remembered by name") or "hidden"
    end
    local role, sure, specName, specIcon
    if isPlayer then
        role, sure = RoleFor(unit, token)
        specName, specIcon = SpecFor(unit, token)
    end
    -- Healers only: nothing on anyone else of this kind.
    if who == "healers" and not forced and role ~= "HEALER" then
        m:Hide()
        return
    end
    local side, bar = SideFor(plate)
    local lift = CM.DrawIcons(m, {
        size = db.size * (isTarget and CM.OthersShown() and db.targetScale / 100 or 1),
        token = token, className = className,
        specName = specName, specIcon = specIcon,
        role = role, likely = role == "HEALER" and sure == "likely",
        enemy = relation == "enemy", side = side,
    })
    if not lift then
        m:Hide()
        return
    end
    m:SetAlpha((targetPlate and not isTarget) and db.otherAlpha / 100 or 1)
    Place(m, plate, lift, side, bar)
    m:Show()
end

function CM:UpdateAll()
    local where = WhereAllows()
    local targetPlate = PlateFor("target") or false
    for unit, plate in pairs(units) do Update(unit, plate, where, targetPlate) end
end

local function UpdateKey(key)
    for unit, plate in pairs(units) do
        if KeyFor(unit) == key then Update(unit, plate) end
    end
end

local function Added(unit)
    if type(unit) ~= "string" then return end
    local plate = PlateFor(unit)
    if not plate then return end
    -- A recycled plate may still be listed under its previous unit.
    for u, p in pairs(units) do if p == plate and u ~= unit then units[u] = nil end end
    units[unit] = plate
    Update(unit, plate)
end

local function Removed(unit)
    local plate = units[unit]
    units[unit] = nil
    if plate and marks[plate] then marks[plate]:Hide() end
    if plate then SetBarHidden(plate, false) end
end

-- Pick up plates that were already showing (login, reload, loading screens).
local function Rescan()
    for u, p in pairs(units) do
        if marks[p] then marks[p]:Hide() end
        units[u] = nil
    end
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local token = plate.namePlateUnitToken
        if Readable(token) then Added(token) end
    end
end

---------------------------------------------------------------------------
-- Inspect queue
---------------------------------------------------------------------------

local function Now() return GetTime and GetTime() or 0 end
local function InCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function Stamp() return time and time() or Now() end

local function YouAreInspecting()
    return (InspectFrame and InspectFrame.IsShown and Test(InspectFrame.IsShown, InspectFrame)) or false
end

local function NeedsInspect(unit, now)
    if not Test(UnitIsPlayer, unit) then return end
    local token = ClassToken(unit)
    if not (token and TREES[token]) then return end
    local group = Get(UnitGroupRolesAssigned, unit)
    if group and ROLE_TEX[group] and not (CM.db.specIcon or CM.db.specName) then return end
    local key = KeyFor(unit)
    if not key then return end
    local entry = cache[key]
    if entry and entry.stamp and Stamp() - entry.stamp < FRESH_FOR then return end
    if CanInspect and not Test(CanInspect, unit) then return end
    -- Range check, out of combat only: the client blocks addons from range-
    -- checking enemies in combat (that was the "fn()" blocked action).
    if not InCombat() and CheckInteractDistance and not Test(CheckInteractDistance, unit, 1) then return end
    return key
end

local requested = {}   -- GUIDs we asked about recently, so their answers aren't mistaken for yours

local function Send(unit, key, now)
    if pcall(NotifyInspect, unit) then
        local guid = Get(UnitGUID, unit)
        pending = { key = key, unit = unit, at = now, guid = guid, class = ClassToken(unit), name = FullName(unit) }
        if guid then requested[guid] = now end
    end
    nextInspect = now + INSPECT_GAP
end

-- targetFirst: you just clicked someone. They jump the queue, even past an
-- inspect that's still out (its late answer is ignored by GUID).
local function PumpInspects(targetFirst)
    local db = CM.db
    if not (db and db.enabled and (db.roleTank or db.roleHealer or db.roleDps or db.specIcon or db.specName or db.enemyHealers or db.friendHealers or HealersOnlyAnywhere())) or not NotifyInspect then return end
    local now = Now()
    if now < pausedUntil or YouAreInspecting() then return end
    if targetFirst then
        local key = NeedsInspect("target", now)
        if key and not (pending and pending.key == key) then Send("target", key, now) end
        return
    end
    if pending and now - pending.at > INSPECT_TIMEOUT then pending = nil end
    if pending or now < nextInspect then return end

    -- In combat only your target is inspected (no range checks then, so
    -- the background queue waits until the fight is over).
    local candidates = { "target" }
    if CM.OthersShown() and not InCombat() then for unit in pairs(units) do candidates[#candidates + 1] = unit end end
    for _, unit in ipairs(candidates) do
        -- Healers only: don't spend inspects on classes that can't heal.
        local skip = unit ~= "target" and db[WHO_KEY[Relation(unit)]] == "healers" and not HEALER_CLASS[ClassToken(unit) or ""]
        local key = not skip and NeedsInspect(unit, now)
        if key then
            Send(unit, key, now)
            return
        end
    end
end

local function OnInspectReady(guid)
    local now = Now()
    for g, at in pairs(requested) do if now - at > 30 then requested[g] = nil end end
    local known = Readable(guid)
    if known and pending and pending.guid and guid ~= pending.guid then
        -- A late answer to one we gave up on (you clicked someone else), or
        -- yours. Only yours should make us back off.
        if not requested[guid] then pausedUntil = now + 10 end
        return
    end
    if not pending then
        if not (known and requested[guid]) then pausedUntil = now + 10 end   -- you're inspecting someone
        return
    end
    local p = pending
    pending = nil
    local points = ReadTrees()
    if points then
        cache[p.key] = { tree = TopTree(points), points = points, stamp = Stamp(), class = p.class }
        -- Under their name too, for battlegrounds where the GUID is hidden.
        if p.name and p.name ~= p.key then cache[p.name] = cache[p.key] end
    elseif not cache[p.key] then
        cache[p.key] = { stamp = Stamp() }   -- unreadable: don't hammer them
    end
    UpdateKey(p.key)
end

---------------------------------------------------------------------------
-- /classmarks role: what ClassMarks makes of your target
---------------------------------------------------------------------------

function CM:ExplainTarget()
    if not Test(UnitIsPlayer, "target") then Print("target a player first.") return end
    local token = ClassToken("target")
    local group = Get(UnitGroupRolesAssigned, "target")
    if group and ROLE_TEX[group] and not (CM.db.specIcon or CM.db.specName) then Print("group role: " .. group) return end
    local key = KeyFor("target")
    local entry = key and cache[key]
    if not (entry and entry.points) then
        Print("not inspected yet" .. ((not InCombat() and CheckInteractDistance and not Test(CheckInteractDistance, "target", 1))
            and " (out of inspect range, about 28 yards)" or ", give it a moment") .. ".")
        return
    end
    local trees = TREES[token] or {}
    local parts = {}
    for i, pts in ipairs(entry.points) do
        parts[#parts + 1] = (trees[i] and trees[i][1] or ("tree " .. i)) .. " " .. pts
    end
    local role = RoleFor("target", token)
    local spec = SpecFor("target", token)
    Print(table.concat(parts, ", ") .. "  ->  " .. (role and ((spec or "?") .. ", " .. role)
        or ("no call yet (needs " .. MIN_POINTS .. "+ points with a clear lead)")))
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local reported = false
local function Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not reported then
        reported = true
        Print("|cffff5555error:|r " .. tostring(err))
    end
end

---------------------------------------------------------------------------
-- Blocked-action reporter. "Interface action failed because of an AddOn"
-- doesn't say who; these events do. Only ClassMarks' own are reported: each
-- function once a session in chat, and the last 20 kept in
-- ClassMarksDB.blocked so a bug report can include them.
---------------------------------------------------------------------------

local reportedBlocks = {}
local function OnBlocked(kind, addon, func)
    addon = Readable(addon) and tostring(addon) or "?"
    if addon ~= ADDON then return end
    func = Readable(func) and tostring(func) or "?"
    local log = CM.db.blocked
    if type(log) ~= "table" then log = {}; CM.db.blocked = log end
    table.insert(log, 1, {
        when = date and date("%Y-%m-%d %H:%M:%S") or "?", kind = kind, addon = addon, func = func,
        combat = Test(InCombatLockdown) or nil,
    })
    while #log > 20 do table.remove(log) end
    local key = addon .. "|" .. func
    if reportedBlocks[key] then return end
    reportedBlocks[key] = true
    Print(string.format("|cffff9933blocked:|r |cffffd200%s|r tried |cffffd200%s|r%s",
        addon, func, Test(InCombatLockdown) and " (in combat)" or ""))
end

-- Battleground scoreboard: every player's name and class (and spec, if the
-- client lists it). Returns true if anything new was learned.
local MIN_WORK = 1000    -- healing plus damage below this says nothing about a player
local savedCount = 0     -- players whose final numbers were saved this match
local function ReadScoreboard()
    local saved = 0
    local kind = InstanceKind()
    if kind ~= "pvp" and kind ~= "arena" then return end
    local n = Get(GetNumBattlefieldScores) or 0
    if type(n) ~= "number" or n < 1 then return end
    local myRealm = (Get(GetNormalizedRealmName) or Get(GetRealmName) or ""):gsub("%s", "")
    local learned, count = false, 0
    local over = CM.MatchOver()
    for i = 1, n do
        local name, token, spec, faction, healing, damage
        if C_PvP and C_PvP.GetScoreInfo then
            local ok, info = pcall(C_PvP.GetScoreInfo, i)
            if ok and type(info) == "table" then
                name, token, spec = Get(function() return info.name end), Get(function() return info.classToken end),
                    Get(function() return info.talentSpec end)
                faction = Get(function() return info.faction end)
                if over then   -- the numbers are only hidden while the match is running
                    healing, damage = Get(function() return info.healingDone end), Get(function() return info.damageDone end)
                end
            end
        end
        if not (name and token) and GetBattlefieldScore then
            local ok, a, _, _, _, _, _, _, _, _, j = pcall(GetBattlefieldScore, i)
            if ok then name, token = Readable(a) and a or nil, Readable(j) and j or nil end
        end
        if type(name) == "string" and type(token) == "string" and TREES[token] then
            count = count + 1
            local raw = name
            if count <= 40 then scoreNames[count] = raw end
            if not name:find("-", 1, true) then name = name .. "-" .. myRealm end
            name = name:gsub("%s", "")
            local e = CM.db.classByName[name]
            if not (e and e.c == token) then learned = true end
            RememberClass(name, token)
            local tree
            if type(spec) == "string" then
                for idx, t in ipairs(TREES[token]) do
                    if t[1]:lower() == spec:lower() then tree = idx end
                end
                if tree and bgSpec[name] ~= tree then bgSpec[name] = tree; learned = true end
            end
            local keys = { Squash(raw) }
            local before = raw:match("^([^-]+)")
            if before and Squash(before) ~= keys[1] then keys[2] = Squash(before) end
            local row = bgRows[raw]
            if not row then
                row = { full = raw, score = 0, reads = 0 }
                bgRows[raw] = row
                learned = true
            end
            if tree and row.tree ~= tree then learned = true end
            row.class, row.tree, row.faction = token, tree or row.tree, faction
            for _, key in ipairs(keys) do
                local b = bgShort[key]
                if b == nil then
                    bgShort[key] = row
                elseif b and b ~= row then
                    bgShort[key] = false   -- two players by that name: don't guess
                end
            end
            -- The match is over: remember who really healed.
            if type(healing) == "number" and type(damage) == "number" and HEALER_CLASS[token]
                and healing + damage >= MIN_WORK then
                for _, key in ipairs(keys) do
                    if bgShort[key] then
                        CM.db.healers[key] = { h = healing > damage, c = token, t = time and time() or 0, n = raw }
                    end
                end
                saved = saved + 1
            end
        end
    end
    scoreCount = count
    if saved > 0 then
        if saved ~= savedCount then learned = true end
        savedCount = saved
    end
    return learned
end

-- The scoreboard's team tabs also filter what addons can read, so with it on
-- the Alliance tab the Horde can't be seen at all. While it's closed, read
-- both teams; when you open it, your own tab and sorting come back.
local BOTH_TEAMS = -1
local readingBoth = false
local yourSort, ourSort        -- the column you last sorted by, and the one we did
local sorting = false          -- true during our own sort calls
local watching = false

local function BoardOpen()
    local open = false
    for _, name in ipairs({ "PVPMatchScoreboard", "PVPMatchResults" }) do
        local f = _G[name]
        if type(f) == "table" and f.IsShown and Test(f.IsShown, f) then open = true end
    end
    return open
end

local function ReadBothTeams()
    if readingBoth or not SetBattlefieldScoreFaction then return end
    if pcall(SetBattlefieldScoreFaction, BOTH_TEAMS) then readingBoth = true end
end

local function Sort(column)
    if not SortBattlefieldScoreData then return false end
    sorting = true
    local ok = pcall(SortBattlefieldScoreData, column)
    sorting = false
    if ok then ourSort = column end
    return ok
end

local function GiveBoardBack(board)
    if readingBoth then
        readingBoth = false
        local id = board.selectedTab
        local tab = id and (board["Tab" .. id] or board["tab" .. id] or (type(board.Tabs) == "table" and board.Tabs[id]))
        local team = type(tab) == "table" and tab.factionEnum
        if type(team) == "number" and team ~= BOTH_TEAMS then pcall(SetBattlefieldScoreFaction, team) end
    end
    if ourSort and yourSort and yourSort ~= ourSort then Sort(yourSort) end
    ourSort = nil
end

local function WatchBoard()
    if watching or type(PVPMatchScoreboard) ~= "table" or not PVPMatchScoreboard.HookScript then return end
    watching = true
    PVPMatchScoreboard:HookScript("OnShow", function(board) if CM.db then Safe(GiveBoardBack, board) end end)
    if type(PVPMatchResults) == "table" and PVPMatchResults.HookScript then
        PVPMatchResults:HookScript("OnShow", function(board) if CM.db then Safe(GiveBoardBack, board) end end)
    end
    if hooksecurefunc and SortBattlefieldScoreData then
        pcall(hooksecurefunc, "SortBattlefieldScoreData", function(column) if not sorting then yourSort = column end end)
    end
end

local function AskForScores()
    local kind = InstanceKind()
    if not (kind == "pvp" or kind == "arena") then return end
    WatchBoard()
    if not BoardOpen() then ReadBothTeams() end
    if RequestBattlefieldScoreData then pcall(RequestBattlefieldScoreData) end
end

---------------------------------------------------------------------------
-- Spotting healers from the scoreboard's order
---------------------------------------------------------------------------
-- During a match Forever hides the healing and damage numbers from addons,
-- but not the names, the classes, or the order the scoreboard is sorted in.
-- So: sort by healing, note everyone's place; sort by damage, do the same.
-- A priest, druid, paladin or shaman near the top for healing and well
-- further down for damage is healing. (Healing alone isn't enough: Shadow
-- Priests and Retribution Paladins out-heal every pure class too.)
--
-- Sorting may run either way up, so the classes that can't heal show which
-- end is which. It takes two agreeing readings to call someone a healer, and
-- several disagreeing ones to take it back.

local RANK_EVERY = 15          -- seconds between readings
local RANK_AFTER = 90          -- seconds into a match before the first
local RANK_WAIT = 0.6          -- seconds for a sort to settle
local HEAL_TOP = 0.4           -- a healer is in the top 40% for healing...
local HEAL_GAP = 0.4           -- ...and at least 40% of the board lower for damage
local MAX_SCORE = 4
local NO_HEALS = { WARRIOR = true, ROGUE = true, MAGE = true, HUNTER = true }   -- not Warlocks: they drain
local ranking = { state = "no reading yet", at = nil, good = 0 }
local rankRun = 0              -- goes up on every zone change, so old timers give up

function CM.MatchOver()
    return C_PvP and Test(C_PvP.IsMatchComplete) or false
end

local function CanRank()
    local db = CM.db
    if not (db and db.enabled and db.likelyHealers and (db.enemyHealers or db.friendHealers or db.roleHealer or HealersOnlyAnywhere())) then return false end
    if InstanceKind() ~= "pvp" or CM.MatchOver() or BoardOpen() then return false end
    local seconds = C_PvP and Get(C_PvP.GetActiveMatchDuration)
    return type(seconds) ~= "number" or seconds >= RANK_AFTER
end

-- The scoreboard's rows in the order it's sorted now.
local function ReadOrder()
    local rows = {}
    for i = 1, Get(GetNumBattlefieldScores) or 0 do
        local ok, info = pcall(C_PvP.GetScoreInfo, i)
        if ok and type(info) == "table" then
            local name, token = Get(function() return info.name end), Get(function() return info.classToken end)
            if type(name) == "string" and type(token) == "string" then rows[#rows + 1] = { name = name, class = token } end
        end
    end
    return rows
end

-- Everyone's place, 1 = most, and whether the list runs most-first. high and
-- low pick out players who should sit near the top and the bottom. If they
-- don't settle it, assume is used, or it returns nil.
local function Places(rows, high, low, assume)
    local hSum, hN, lSum, lN = 0, 0, 0, 0
    for i, r in ipairs(rows) do
        if high(r) then hSum, hN = hSum + i, hN + 1 elseif low(r) then lSum, lN = lSum + i, lN + 1 end
    end
    local mostFirst, clear = assume, false
    if hN >= 2 and lN >= 2 then
        local gap = lSum / lN - hSum / hN
        if math.abs(gap) >= #rows / 6 then mostFirst, clear = gap > 0, true end
    end
    if mostFirst == nil then return end
    local place = {}
    for i, r in ipairs(rows) do place[r.name] = mostFirst and i or #rows + 1 - i end
    return place, mostFirst, clear
end

-- Do healing and damage sort the same way up on this client? Assumed so until
-- a clear reading says otherwise.
local sameWay = true

-- Turn the two orders into calls. Returns what happened, for debug.
local function Judge(byHealing, byDamage)
    local heals, mostFirst = Places(byHealing, function(r) return HEALER_CLASS[r.class] end, function(r) return NO_HEALS[r.class] end)
    if not heals then return "healing order unclear" end
    local n = #byHealing
    local top, order = {}, {}
    for _, r in ipairs(byHealing) do
        if HEALER_CLASS[r.class] and heals[r.name] <= n * HEAL_TOP then
            top[r.name] = true
            order[#order + 1] = r.name
        end
    end
    -- The better half of those are the surest healers: they should be low for damage.
    table.sort(order, function(a, b) return heals[a] < heals[b] end)
    local best = {}
    for i = 1, math.min(#order, math.max(2, math.floor(#order / 2))) do best[order[i]] = true end
    local guess = mostFirst
    if not sameWay then guess = not mostFirst end
    local hits, hitsFirst, clear = Places(byDamage, function(r) return NO_HEALS[r.class] end,
        function(r) return best[r.name] end, guess)
    if clear then sameWay = hitsFirst == mostFirst end
    for _, r in ipairs(byHealing) do
        local row = bgRows[r.name]
        if row and HEALER_CLASS[r.class] and hits[r.name] then
            row.healPlace, row.hitPlace, row.placeOf = heals[r.name], hits[r.name], n
            local yes = top[r.name] and hits[r.name] - heals[r.name] >= n * HEAL_GAP
            row.reads = row.reads + 1
            row.score = math.max(0, math.min(MAX_SCORE, row.score + (yes and 1 or -1)))
            if row.score >= 2 then row.likely = true elseif row.score == 0 then row.likely = nil end
        end
    end
    ranking.good = ranking.good + 1
    return "ok"
end
CM.Judge = Judge

local function Rank()
    if not (CanRank() and C_Timer and C_Timer.After) then return end
    local run = rankRun
    local function Step(fn)
        C_Timer.After(RANK_WAIT, function() if run == rankRun and CanRank() then Safe(fn) end end)
    end
    ReadBothTeams()
    if not Sort("healing") then ranking.state = "sorting not allowed" return end
    Step(function()
        local byHealing = ReadOrder()
        Sort("damage")
        Step(function()
            ranking.state, ranking.at = Judge(byHealing, ReadOrder()), Now()
            CM:UpdateAll()
        end)
    end)
end

local function NewMatch()
    for _, t in ipairs({ bgSpec, bgRows, bgShort, scoreNames }) do
        for k in pairs(t) do t[k] = nil end
    end
    scoreCount, savedCount = 0, 0
    rankRun = rankRun + 1
    readingBoth, yourSort, ourSort = false, nil, nil
    ranking.state, ranking.at, ranking.good = "no reading yet", nil, 0
end

-- The numbers are readable once the match ends: fetch both teams, even with
-- the results window up, then put its tab back.
local function MatchEnded()
    if InstanceKind() ~= "pvp" or not CM.MatchOver() then return end
    readingBoth = false
    ReadBothTeams()
    if RequestBattlefieldScoreData then pcall(RequestBattlefieldScoreData) end
    local run = rankRun
    if C_Timer and C_Timer.After then
        C_Timer.After(2, function()
            if run ~= rankRun then return end
            Safe(ReadScoreboard)
            if type(PVPMatchResults) == "table" then ourSort = nil; Safe(GiveBoardBack, PVPMatchResults) end
        end)
    end
end

---------------------------------------------------------------------------
-- Marking healers by hand
---------------------------------------------------------------------------

-- The name to list someone under. Forever's second name comes back where a
-- realm would go.
local function ListName(unit)
    local ok, name, second = pcall(UnitName, unit)
    if not ok or not Readable(name) or type(name) ~= "string" then return end
    if Readable(second) and type(second) == "string" and second ~= "" then return name .. " " .. second end
    return name
end

-- value: true (healer), false (not a healer), nil (work it out again).
function CM:MarkHealer(value)
    local unit = Test(UnitIsPlayer, "target") and "target" or (Test(UnitIsPlayer, "mouseover") and "mouseover")
    if not unit then Print("target a player first.") return end
    local key = UnitKeys(unit)
    if not key then Print("the game won't say who that is.") return end
    if value == nil then
        self:ForgetHealer(key)
    else
        self.db.marked[key] = { h = value, c = ClassToken(unit), t = Stamp(), n = ListName(unit) }
        self:Changed()
    end
    local name = ListName(unit) or "?"
    Print(name .. (value and " marked as a healer." or (value == false and " marked as not a healer." or ": back to working it out.")))
end

-- The key for marking healers. Bindings.xml adds it to the game's own
-- Keybindings page; the Healers tab can set it too.
BINDING_NAME_CLASSMARKS_MARKHEALER = "Mark or unmark a healer (mouse over them)"
CM.MARK_KEY = "CLASSMARKS_MARKHEALER"

-- A binding's key as the game would print it ("Shift-V"), or nil.
function CM.KeyText(binding)
    if type(GetBindingKey) ~= "function" then return end
    local ok, key = pcall(GetBindingKey, binding)
    if not ok or type(key) ~= "string" or key == "" then return end
    local okT, text = pcall(GetBindingText, key)
    text = (okT and type(text) == "string" and text ~= "") and text or key
    return (text:gsub("SHIFT", "Shift"):gsub("CTRL", "Ctrl"):gsub("ALT", "Alt"))
end

-- In the middle of the screen, where it's seen mid-fight.
local function Flash(msg, good)
    if not (UIErrorsFrame and UIErrorsFrame.AddMessage
        and pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, msg, good and 0.4 or 1, good and 1 or 0.82, good and 0.5 or 0)) then
        Print(msg)
    end
end

-- The key itself: flips whoever your mouse is over, or else your target,
-- between healer and not, whatever ClassMarks thought of them before.
function CM:ToggleHealer()
    local db = self.db
    if not db then return end
    local unit = (Test(UnitIsPlayer, "mouseover") and "mouseover") or (Test(UnitIsPlayer, "target") and "target")
    if not unit then Flash("Put your mouse over a player first, then press the key.") return end
    local key, name = UnitKeys(unit), ListName(unit)
    if not (key and name) then Flash("The game won't say who that is.") return end
    local group = Get(UnitGroupRolesAssigned, unit)
    if group and ROLE_TEX[group] then Flash(name .. "'s role comes from your group.") return end
    local token = ClassToken(unit)
    local was = RoleFor(unit, token) == "HEALER"
    if not was and token and not HEALER_CLASS[token] then Flash(name .. "'s class can't heal, so they weren't marked.") return end
    -- Drop any old mark first: if that alone flips them, no new one's needed.
    db.marked[key] = nil
    if (RoleFor(unit, token) == "HEALER") == was then
        db.marked[key] = { h = not was, c = token, t = Stamp(), n = name }
    end
    self:Changed()
    Flash(name .. (was and " is no longer marked as a healer." or " is marked as a healer."), not was)
end
function ClassMarks_ToggleHealer() Safe(CM.ToggleHealer, CM) end

-- The first battleground: say how to mark a healer, once.
local function HealerTip()
    local db = CM.db
    if not db or db.keyTipSeen or InstanceKind() ~= "pvp" then return end
    db.keyTipSeen = true
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(6, function()
        local key = CM.KeyText(CM.MARK_KEY)
        Print(key and ("see an enemy healing? Put your mouse over them and press |cffffd200" .. key .. "|r to mark them.")
            or "see an enemy healing? You can set a key to mark them: type |cffffd200/classmarks key|r.")
    end)
end

-- key: a squashed name, or nil for everyone.
function CM:ForgetHealer(key)
    if key then
        -- The scoreboard can file one player under two spellings.
        local e = self.db.marked[key] or self.db.healers[key]
        local name = e and e.n
        self.db.marked[key], self.db.healers[key] = nil, nil
        for k, other in pairs(self.db.healers) do
            if name and other.n == name then self.db.healers[k] = nil end
        end
    else
        self.db.marked, self.db.healers = {}, {}
    end
    self:Changed()
end

-- Everyone ClassMarks has on file as a healer, and those you've marked as
-- not one: your marks first, then the most recently met.
function CM:KnownHealers()
    local list, listed = {}, {}
    for key, e in pairs(self.db.marked) do
        if e.n then listed[e.n] = true end
        list[#list + 1] = { key = key, name = e.n or key, class = e.c, t = e.t or 0, mark = e.h and "healer" or "not" }
    end
    for key, e in pairs(self.db.healers) do
        if e.h and not self.db.marked[key] and not (e.n and listed[e.n]) then
            if e.n then listed[e.n] = true end
            list[#list + 1] = { key = key, name = e.n or key, class = e.c, t = e.t or 0 }
        end
    end
    table.sort(list, function(a, b)
        if (a.mark ~= nil) ~= (b.mark ~= nil) then return a.mark ~= nil end
        if a.t ~= b.t then return a.t > b.t end
        return a.key < b.key
    end)
    return list
end

-- The healers called so far this match, enemies first.
function CM:ListHealers()
    if InstanceKind() ~= "pvp" then Print("this lists healers during a battleground.") return end
    local mine = Get(GetBattlefieldArenaFaction)
    if type(mine) ~= "number" then mine = Faction("player") == "Horde" and 0 or 1 end
    local teams = { {}, {} }
    for name, row in pairs(bgRows) do
        local key = Squash(name)
        local mark, old = self.db.marked[key], self.db.healers[key]
        local how
        if mark then
            how = mark.h and "marked by you" or nil
        else
            how = (old and old.h and "confirmed") or (row.likely and "likely") or nil
        end
        if how then
            local c = ClassColor(row.class)
            local hex = c and string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) or "|cffffffff"
            local list = teams[row.faction == mine and 2 or 1]
            list[#list + 1] = hex .. name .. "|r (" .. how .. ")"
        end
    end
    for i, title in ipairs({ "enemy healers", "your healers" }) do
        table.sort(teams[i])
        Print(title .. ": " .. (#teams[i] > 0 and table.concat(teams[i], ", ") or "none spotted yet"))
    end
    if ranking.good < 2 then Print("the scoreboard needs about two minutes of fighting first (" .. ranking.state .. ").") end
end

local handlers = {
    NAME_PLATE_UNIT_ADDED   = Added,
    NAME_PLATE_UNIT_REMOVED = Removed,
    PLAYER_TARGET_CHANGED   = function() CM:UpdateAll(); PumpInspects(true) end,
    PLAYER_ENTERING_WORLD   = function() HealerTip(); NewMatch(); Safe(CM.SyncFriendPlates, CM); Rescan(); MatchEnded() end,
    PVP_MATCH_COMPLETE      = MatchEnded,
    ADDON_RESTRICTION_STATE_CHANGED = MatchEnded,
    UPDATE_BATTLEFIELD_SCORE = function() if ReadScoreboard() then CM:UpdateAll() end end,
    INSPECT_READY           = OnInspectReady,
    GROUP_ROSTER_UPDATE     = function() CM:UpdateAll() end,
    PLAYER_ROLES_ASSIGNED   = function() CM:UpdateAll() end,
    UNIT_NAME_UPDATE        = function(unit) if units[unit] then Update(unit) end end,
    ADDON_ACTION_BLOCKED    = function(addon, func) OnBlocked("blocked", addon, func) end,
    ADDON_ACTION_FORBIDDEN  = function(addon, func) OnBlocked("forbidden", addon, func) end,
    PLAYER_REGEN_DISABLED   = function() CM:UpdateAll() end,
    PLAYER_REGEN_ENABLED    = function()
        if friendPlatesPending then CM:SyncFriendPlates() end
        CM:UpdateAll()
    end,
    PLAYER_UPDATE_RESTING   = function() CM:UpdateAll() end,
    ZONE_CHANGED_NEW_AREA   = function() CM:UpdateAll() end,
    UNIT_FLAGS              = function(unit) if unit == "player" then CM:UpdateAll() end end,
    UNIT_FACTION            = function(unit) if units[unit] then Update(unit) end end,
    UNIT_AURA               = function(unit) if units[unit] and ClassToken(unit) == "DRUID" then Update(unit) end end,
}

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
for e in pairs(handlers) do pcall(events.RegisterEvent, events, e) end

events:SetScript("OnEvent", function(self, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        CM:LoadSettings()
        cache = CM.db.roleCache
        if CM.BuildOptions then CM:BuildOptions() end
        self:UnregisterEvent("ADDON_LOADED")
        return
    end
    if not CM.db then return end
    local h = handlers[event]
    if h then Safe(h, arg1, ...) end
end)

-- Refresh as a safety net, and feed the inspect queue.
local since, sinceInspect, sinceScores, sinceRank = 0, 0, 5, 0
events:SetScript("OnUpdate", function(_, dt)
    if not CM.db then return end
    sinceInspect = sinceInspect + dt
    if sinceInspect >= 0.25 then
        sinceInspect = 0
        Safe(PumpInspects)
    end
    sinceScores = sinceScores + dt
    if sinceScores >= 5 then
        sinceScores = 0
        Safe(AskForScores)
    end
    sinceRank = sinceRank + dt
    if sinceRank >= RANK_EVERY then
        sinceRank = 0
        Safe(Rank)
    end
    since = since + dt
    if since >= 0.5 then
        since = 0
        Safe(CM.UpdateAll, CM)
    end
end)

---------------------------------------------------------------------------
-- Spec and role in player tooltips
---------------------------------------------------------------------------
-- Hovering a player adds a line with what ClassMarks knows about them, e.g.
-- the Frost icon then "Frost · DPS". Nothing is added until it knows their
-- spec or role.

local ROLE_WORD = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }

local function TooltipLine(tooltip)
    local db = CM.db
    if not (db and db.enabled and db.tooltipSpec) then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or type(unit) ~= "string" or not Readable(unit) then return end
    if not Test(UnitIsPlayer, unit) then return end
    local token = ClassToken(unit)
    local tree = token and TreeFor(unit)
    local t = tree and TREES[token] and TREES[token][tree]
    local role, sure = RoleFor(unit, token)
    -- In battlegrounds, say what the healer key would do to them.
    local key = InstanceKind() == "pvp" and CM.KeyText(CM.MARK_KEY)
    local group = key and Get(UnitGroupRolesAssigned, unit)
    if key and not (group and ROLE_TEX[group]) and (role == "HEALER" or not token or HEALER_CLASS[token]) then
        tooltip:AddLine(key .. (role == "HEALER" and ": not a healer" or ": mark as a healer"), 0.6, 0.6, 0.6)
        if tooltip.Show then tooltip:Show() end
    end
    if not (t or role) then return end
    local parts = {}
    if t then parts[#parts + 1] = "|T" .. ICONS .. t[3] .. ":14:14:0:0:64:64:5:59:5:59|t " .. t[1] end
    if role then parts[#parts + 1] = ROLE_WORD[role] .. (sure == "likely" and " (likely)" or "") end
    local c = ClassColor(token)
    local hex = c and string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) or "|cffffd200"
    tooltip:AddLine(hex .. table.concat(parts, "  ·  ") .. "|r")
    if tooltip.Show then tooltip:Show() end   -- resize to fit the new line
end
CM.TooltipLine = TooltipLine

do
    local hooked = false
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tooltip)
            Safe(TooltipLine, tooltip)
        end)
    end
    if not hooked and GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tooltip) Safe(TooltipLine, tooltip) end)
    end
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------

SLASH_CLASSMARKS1 = "/classmarks"
SLASH_CLASSMARKS2 = "/classmark"
SlashCmdList.CLASSMARKS = function(msg)
    msg = strlower(strtrim(msg or ""))
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    local db = CM.db
    local n = tonumber(rest)
    if cmd == "" or cmd == "options" then
        CM:OpenOptions()
    elseif cmd == "on" or cmd == "off" then
        db.enabled = (cmd == "on")
        CM:Changed()
        Print(db.enabled and "on" or "off")
    elseif cmd == "all" or cmd == "everyone" then
        CM:SetWho("all", "all", "all", true)
        Print("showing on everyone around you")
    elseif cmd == "target" then
        CM:SetWho("none", "none", "none", true)
        Print("showing on your target only")
    elseif cmd == "role" or cmd == "roles" then
        CM:ExplainTarget()
    elseif cmd == "npc" or cmd == "npcs" then
        db.npcs = not db.npcs
        CM:Changed()
        Print("NPCs " .. (db.npcs and "shown" or "hidden"))
    elseif cmd == "size" and n then
        db.size = math.max(16, math.min(64, math.floor(n)))
        CM:Changed()
        Print("size " .. db.size)
    elseif cmd == "offset" and n then
        db.offset = math.max(-20, math.min(60, math.floor(n)))
        CM:Changed()
        Print("offset " .. db.offset)
    elseif cmd == "reset" then
        CM:ResetToDefaults()
        Print("settings reset.")
    elseif cmd == "healer" then
        CM:MarkHealer(true)
    elseif cmd == "nothealer" then
        CM:MarkHealer(false)
    elseif cmd == "unmark" then
        CM:MarkHealer(nil)
    elseif cmd == "key" then
        CM:OpenOptions("Healers")
    elseif cmd == "healersonly" then
        local on = not CM:IsWho("healers", "healers", "healers", false)
        if on then CM:SetWho("healers", "healers", "healers", false) else CM:SetWho("all", "all", "all", true) end
        Print(on and "showing on healers only." or "showing on everyone again.")
    elseif cmd == "healers" then
        CM:ListHealers()
    elseif cmd == "forget" then
        CM:ForgetHealer()
        Print("forgot every remembered and marked healer.")
    elseif cmd == "neutral" then
        db.neutralBars = not db.neutralBars
        CM:Changed()
        Print(db.neutralBars and "bars on for unflagged players of the other faction." or "bars for unflagged players of the other faction off.")
    elseif cmd == "setup" or cmd == "welcome" then
        if CM.ShowWelcome then CM.ShowWelcome() end
    elseif cmd == "debug" then
        -- What the client tells ClassMarks about your target, for bug reports.
        local function Say(fn, ...)
            if type(fn) ~= "function" then return "n/a" end
            local ok, v = pcall(fn, ...)
            if not ok then return "error" end
            if type(v) == "nil" then return "nil" end
            if not Readable(v) then return "SECRET" end
            return tostring(v)
        end
        -- true: include plates the game has locked, which it otherwise leaves out.
        local okRaw, raw = pcall(C_NamePlate.GetNamePlateForUnit, "target", true)
        local plate = PlateFor("target")
        local plateText = plate and "yes" or (okRaw and type(raw) == "table" and "locked by the game" or "none")
        local _, classToken = pcall(UnitClass, "target")
        local function Kind(fn, ...)
            local ok, v = pcall(fn, ...)
            if not ok then return "error" end
            if type(v) == "nil" then return "nil" end
            return Readable(v) and "readable" or "SECRET"
        end
        Print(string.format("v%s, zone %s, nameplate %s", CM.VERSION, InstanceKind(), plateText))
        Print(string.format("player %s, attackable %s, enemy %s, reaction %s, faction %s, class %s",
            Say(UnitIsPlayer, "target"), Say(UnitCanAttack, "player", "target"), Say(UnitIsEnemy, "player", "target"),
            Say(UnitReaction, "target", "player"), Say(UnitFactionGroup, "target"),
            type(classToken) == "nil" and "nil" or (Readable(classToken) and classToken or "SECRET")))
        if plate then
            local m = marks[plate]
            local rel = Relation("target")
            Print(string.format("counts as %s (set to %s%s), where filters %s, icons %s%s",
                rel, db[WHO_KEY[rel]], db.alwaysTarget and ", target always shown" or "", WhereAllows() and "pass" or "BLOCK",
                (m and m:IsShown()) and "shown" or "HIDDEN", (m and m.anchor) and (", on " .. m.anchor) or ""))
            Print(string.format("class %s, drawn as %s; guid %s, name %s; scoreboard %d players",
                (m and m.classFrom) or "?", (m and m.classVia) or "?", Kind(UnitGUID, "target"), Kind(UnitName, "target"), scoreCount))
            local k1, k2 = UnitKeys("target")
            local b = ScoreFor("target")
            Print(string.format("looked up as %s / %s; scoreboard has %s",
                tostring(k1), tostring(k2),
                b and (b.full .. " (" .. b.class .. ")") or (b == false and "two players by that name" or "no match")))
            if not b then
                -- How the scoreboard spells names, to see why it didn't match.
                local okN, first = pcall(UnitName, "target")
                local hits, sample = {}, {}
                for i, raw in ipairs(scoreNames) do
                    if okN and Readable(first) and type(first) == "string" and raw:lower():find(first:lower(), 1, true) then
                        hits[#hits + 1] = raw
                    end
                    if i <= 4 then sample[#sample + 1] = raw end
                end
                Print("scoreboard names: " .. (#hits > 0 and table.concat(hits, ", ") or ("none like that; e.g. " .. table.concat(sample, ", "))))
            end
            local tree = TreeFor("target")
            local tk = ClassToken("target")
            Print("spec " .. ((tree and tk and TREES[tk] and TREES[tk][tree]) and TREES[tk][tree][1] or "unknown")
                .. ", role " .. tostring(RoleFor("target", tk) or "unknown"))
            local healer, sure, why = HealerCall("target", tk)
            Print("healer: " .. ((healer and (sure .. ", from " .. why)) or (healer == false and ("no, from " .. why)) or "no sign of it"))
            if InstanceKind() == "pvp" then
                Print(string.format("scoreboard order: %s, %d good readings%s", ranking.state, ranking.good,
                    ranking.at and string.format(", last %ds ago", Now() - ranking.at) or ""))
                if b and b.healPlace then
                    Print(string.format("healing place %d, damage place %d of %d; score %d", b.healPlace, b.hitPlace, b.placeOf, b.score))
                end
                if savedCount > 0 then Print("final numbers saved for " .. savedCount .. " players") end
            end
        end
    elseif cmd == "cvars" then
        -- Nameplate settings this client has, for working out the right names.
        local fn = (C_Console and C_Console.GetAllCommands) or ConsoleGetAllCommands
        local ok, list = pcall(fn or error)
        local found = 0
        if ok and type(list) == "table" then
            for _, c in ipairs(list) do
                local n = type(c) == "table" and c.command
                if type(n) == "string" and n:lower():find("nameplate", 1, true)
                    and (n:lower():find("friend", 1, true) or n:lower():find("show", 1, true)) then
                    found = found + 1
                    Print(n .. " = " .. tostring(ReadCVar(n)))
                end
            end
        end
        if found == 0 then
            for _, n in ipairs(FRIEND_CVARS) do Print(n .. " = " .. tostring(ReadCVar(n))) end
        end
        local cvar = FriendCVar()
        Print("using: " .. (cvar or "none found"))
    elseif cmd == "anchor" then
        -- What your target's icons are sitting on, for nameplate addon reports.
        local plate = PlateFor("target")
        local m = plate and marks[plate]
        if not plate then
            Print("target something with a nameplate first.")
        elseif not (m and m:IsShown()) then
            Print("no icons on your target's nameplate right now (filters, or class not known yet).")
        else
            local own = Field(plate, "unitFrame")
            Print("target icons sit on: " .. tostring(m.anchor or "?")
                .. (own and own ~= Field(plate, "UnitFrame") and " (nameplate addon detected)" or ""))
        end
    else
        Print("/classmarks opens options. Also: on, off, all, target, role, npc, size <16-64>, offset <-20-60>, healersonly, key, healer, nothealer, unmark, healers, forget, setup, neutral, anchor, debug, reset")
    end
end
