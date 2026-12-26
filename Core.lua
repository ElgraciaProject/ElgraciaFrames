-- Each addon receives its own namespace, saved variables and event handlers.
local name = ...
local A = { name = name, db = {}, frames = name == "ElgraciaFrames" }
_G[name] = A
A.command = A.frames and "/bbf" or "/bbp"
A.title = A.frames and "Elgracia Frames" or "Elgracia Plates"

function A.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff67ddce"..A.title.."|r  "..text)
end

function A.BarTexture(flat)
    return flat and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-StatusBar"
end

local function short(n)
    if n >= 1000000 then return ("%.1fM"):format(n / 1000000) end
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(math.floor(n))
end

function A.Health(hp, maximum, mode)
    if not hp or not maximum or maximum <= 0 then return "" end
    hp = math.max(hp, 0)
    if mode == 2 then return short(hp) end
    if mode == 4 then return short(hp).." / "..short(maximum) end
    local percent = math.floor(math.min(hp / maximum, 1) * 100 + 0.5).."%"
    return mode == 3 and short(hp).."  "..percent or percent
end

local schema, ordered, saved = {}, {}, nil
local slots = { standard = true, pvp = true, pve = true }
local prefix = (A.frames and "EF1" or "EP1")..";"
function A.ParseIDs(raw, maximum)
    if type(raw) ~= "string" or #raw > 512 or raw:find("[^0-9,%s]") then return end
    local items, seen = {}, {}
    for value in raw:gmatch("%d+") do
        local id = tonumber(value)
        if id < 1 or id > (maximum or 2147483647) then return end
        if not seen[id] then items[#items+1] = tostring(id) seen[id] = true end
    end
    return table.concat(items, ","), seen
end

-- Original GUIDs have a 16-bit type, 24-bit entry and 24-bit spawn counter.
-- Do not convert the whole 64-bit GUID to a Lua number (would lose precision).
local hiddenNPCs
function A.IsHiddenNPC(guid)
    if not hiddenNPCs or not guid or #guid ~= 18 then return false end
    local kind = guid:sub(3, 6):upper()
    return (kind == "F130" or kind == "F150") and hiddenNPCs[tonumber(guid:sub(7, 12), 16)] or false
end

local function valid(key, value)
    local spec = schema[key]
    if not spec or type(value) ~= type(spec[3]) then return false end
    if type(value) == "number" then
        return value >= spec[4] and value <= spec[5] and (value - spec[4]) % (spec[6] or 1) == 0
    elseif type(value) == "string" then
        return value == A.ParseIDs(value, key == "npcIDs" and 16777215 or nil)
    end
    return true
end

local function defaults(slot)
    local values = { positions = {} }
    for key, spec in pairs(schema) do values[key] = spec[3] end
    for key, value in pairs(A.presets[slot] or {}) do
        if valid(key, value) then values[key] = value end
    end
    return values
end

-- Keep A.db stable. Modules may cache the reference at file load time.
local function selectSlot(slot, replacement)
    local profile = defaults(slot)
    local src = replacement or saved.profiles[slot]
    if type(src) == "table" then
        for key in pairs(schema) do
            if valid(key, src[key]) then profile[key] = src[key] end
        end
        if A.frames and type(src.positions) == "table" then
            for key, xy in pairs(src.positions) do
                if type(key) == "string" and type(xy) == "table" and
                   type(xy[1]) == "number" and type(xy[2]) == "number" then
                    profile.positions[key] = {xy[1], xy[2]}
                end
            end
        end
    end
    if saved.active and slots[saved.active] and A.active then
        local previous = {}
        for k, v in pairs(A.db) do previous[k] = v end
        saved.profiles[saved.active] = previous
    end
    for key in pairs(A.db) do A.db[key] = nil end
    for key, value in pairs(profile) do A.db[key] = value end
    saved.active, A.active, saved.profiles[slot] = slot, slot, A.db
end

function A.Switch(slot, reset)
    if slots[slot] then selectSlot(slot, reset and {} or nil) end
end

-- Only portable settings travel between screens. Frame coordinates stay local.
function A.Export()
    local items = {}
    for _, key in ipairs(ordered) do
        local value = A.db[key]
        if type(value) == "boolean" then value = value and "1" or "0" end
        items[#items + 1] = key.."="..value
    end
    return prefix..table.concat(items, ";")
end

function A.Import(text)
    text = text:match("^%s*(.-)%s*$")
    if #text > 4096 or text:sub(1, #prefix) ~= prefix then return false end
    local result = {}
    for item in (text:sub(#prefix + 1)..";"):gmatch("(.-);") do
        local key, raw = item:match("^(%w+)=([%d,%.%-]*)$")
        if not key or not schema[key] or result[key] ~= nil then return false end
        local kind = type(schema[key][3])
        local value = raw
        if kind == "boolean" then
            if raw ~= "0" and raw ~= "1" then return false end
            value = raw == "1"
        elseif kind == "number" then value = tonumber(raw) end
        if not valid(key, value) then return false end
        result[key] = value
    end
    for key in pairs(schema) do if result[key] == nil then return false end end
    for key, value in pairs(result) do A.db[key] = value end
    return true
end

function A.Refresh(first)
    if not A.frames then
        local _, entries = A.ParseIDs(A.db.npcIDs, 16777215)
        hiddenNPCs = entries
    end
    A.SetFilters(A.db.starred, A.db.ignored)
    A.Apply(first or false)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    for _, page in ipairs(A.pages) do
        for i = 2, #page do
            local spec = page[i]
            schema[spec[1]] = spec
            ordered[#ordered + 1] = spec[1]
        end
    end
    for _, key in ipairs({"starred", "ignored", not A.frames and "npcIDs" or nil}) do
        schema[key] = {key, "", ""}
        ordered[#ordered + 1] = key
    end
    local key = name.."DB"
    saved = type(_G[key]) == "table" and _G[key] or {}
    _G[key] = saved
    if type(saved.profiles) ~= "table" then saved.profiles = {} end
    selectSlot(slots[saved.active] and saved.active or "standard")
    A.RegisterOptions()
    A.Refresh(true)
end)
