local A = _G[...]
-- GetSpellInfo resolves localized names and other ranks of the same CC.
local controlIDs = {
    118, 122, 853, 339, 408, 605, 1513, 1776, 1833, 2094, 2637, 3355,
    5211, 5246, 5484, 5782, 6358, 6770, 6789, 8122, 9005,
    9484, 10326, 12355, 12809, 15487, 18425, 18469, 18647, 19386,
    19503, 20066, 20253, 20549, 22570, 24394, 28271, 28272, 30283, 31661,
    33395, 33786, 34490, 44572, 47476, 47481, 47847, 49203, 50519, 50541,
    51514, 51722, 53308, 53359, 55080, 58861, 60210, 61305, 61721, 61780,
    63529, 64044, 64695, 46968, 7922, 676, 51209,
}
-- Explicit absorb aura IDs. Sacred Shield's activation and passive buff
-- share a name, but only the short-lived proc absorbs damage.
local shields = {}
for _, id in ipairs({
    17,592,600,3747,6065,6066,10898,10899,10900,10901,25217,25218,48065,48066,
    58597,47753,64413,62606,48707,60218,
    11426,13031,13032,13033,27134,33405,43038,43039,
    1463,8494,8495,10191,10192,10193,27131,43019,43020,
    543,8457,8458,10223,10225,27128,43010,6143,8461,8462,10177,28609,43012,
    7812,19438,19440,19441,19442,19443,27273,47985,47986,
    6229,11739,11740,28610,47890,47891,
}) do shields[id] = true end
local controls, starred, ignored = {}, {}, {}
for _, id in ipairs(controlIDs) do
    local name = GetSpellInfo(id)
    controls[id] = true
    if name then controls[name] = true end
end
function A.IsCC(id, name)
    return controls[id] or controls[name] or false
end

function A.SetFilters(include, exclude)
    local _, important = A.ParseIDs(include)
    local _, blocked = A.ParseIDs(exclude)
    starred, ignored = important or {}, blocked or {}
end

-- One ticker per addon, only while timed icons are in use.
local ticking, timer, elapsed = {}, CreateFrame("Frame"), 0
timer:Hide()
local function updateTime(cell, now)
    local left = cell.expires - now
    if left <= 0 then
        ticking[cell] = nil
        cell:Hide()
        return
    end
    local label = left >= 60 and math.ceil(left / 60).."м" or tostring(math.ceil(left))
    if label ~= cell.label then
        cell.label = label
        cell.time:SetText(label)
        if left <= 3 then cell.time:SetTextColor(1, .34, .2)
        else cell.time:SetTextColor(1, 1, 1) end
    end
end
timer:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + dt
    if elapsed < .1 then return end
    elapsed = 0
    local now = GetTime()
    for cell in pairs(ticking) do updateTime(cell, now) end
    if not next(ticking) then self:Hide() end
end)

local function icon(row)
    local cell = CreateFrame("Frame", nil, row)
    cell.edge = cell:CreateTexture(nil, "BACKGROUND")
    cell.edge:SetAllPoints()
    cell.texture = cell:CreateTexture(nil, "ARTWORK")
    cell.texture:SetTexCoord(.07, .93, .07, .93)
    cell.texture:SetPoint("TOPLEFT", 1, -1)
    cell.texture:SetPoint("BOTTOMRIGHT", -1, 1)
    cell.time = cell:CreateFontString(nil, "OVERLAY")
    cell.time:SetPoint("CENTER")
    cell.count = cell:CreateFontString(nil, "OVERLAY")
    cell.count:SetPoint("BOTTOMRIGHT", 1, -1)
    return cell
end

local function draw(row, i, data, size, reverse, now)
    local cell = row.cells[i]
    if not cell then cell = icon(row) row.cells[i] = cell end
    if cell.size ~= size or cell.reverse ~= reverse then
        cell.size, cell.reverse = size, reverse
        cell:ClearAllPoints()
        local x = (size + 3) * (i - 1)
        if reverse then cell:SetPoint("RIGHT", row, "RIGHT", -x, 0)
        else cell:SetPoint("LEFT", row, "LEFT", x, 0) end
        cell:SetSize(size, size)
        cell.time:SetFont(STANDARD_TEXT_FONT, math.min(18, math.max(9, math.floor(size * .55))), "OUTLINE")
        cell.count:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(size * .4)), "OUTLINE")
    end
    if data.cc then cell.edge:SetTexture(1, .26, .12)
    elseif data.star then cell.edge:SetTexture(1, .77, .23)
    elseif data.buff then cell.edge:SetTexture(.28, .9, .88)
    else cell.edge:SetTexture(.04, .05, .07) end
    cell.texture:SetTexture(data.texture)
    cell.count:SetText(data.count > 1 and data.count or "")
    cell:Show()
    cell.expires = data.expires
    if data.expires > 0 then
        ticking[cell] = true
        updateTime(cell, now)
        timer:Show()
    else
        ticking[cell], cell.label = nil, nil
        cell.time:SetText("")
    end
end

local function trim(row, keep)
    for i = keep + 1, row.used do
        local cell = row.cells[i]
        ticking[cell] = nil
        cell:Hide()
    end
    row.used = keep
end

local function clear(row)
    trim(row, 0)
    row:Hide()
end

-- Ranks, caster and spell ID follow UnitAura's 3.3.5a return order.
local function scan(row, unit, filter, buff, now)
    local results = row.results
    local count = 0
    for i = 1, 40 do
        local name, _, texture, stacks, kind, _, expires, caster, stealable, _, id =
            UnitAura(unit, i, buff and "HELPFUL" or "HARMFUL")
        if not name then break end
        local cc = not buff and A.IsCC(id, name)
        local star = starred[id]
        local match = filter == "harmful" or filter == "helpful"
            or (filter == "cc" and cc)
            or (filter == "shield" and shields[id])
            or (filter == "purge" and (stealable or kind == "Magic"))
            or (filter == "important" and (cc or star))
            or (filter == "mine" and (cc or star or caster == "player" or caster == "pet" or caster == "vehicle"))
        if match and texture and not ignored[id] and (not expires or expires == 0 or expires > now) then
            count = count + 1
            local item = results[count] or {}
            results[count] = item
            item.texture, item.count, item.expires = texture, stacks or 0, expires or 0
            item.cc, item.star, item.buff = cc, star, buff
            item.priority = cc and 1 or star and 2 or 3
        end
    end
    return count
end

local function update(row, unit, filter, limit, size, reverse)
    if not unit or not UnitExists(unit) or limit < 1 then clear(row) return false end
    local now = GetTime()
    local total = scan(row, unit, filter, filter == "helpful" or filter == "purge" or filter == "shield", now)
    if total == 0 then clear(row) return false end
    -- Stable priority without sorting or allocating a table on each UNIT_AURA.
    local used = 0
    for priority = 1, 3 do
        for i = 1, total do
            local item = row.results[i]
            if item.priority == priority then
                used = used + 1
                draw(row, used, item, size, reverse, now)
                if used == limit then break end
            end
        end
        if used == limit then break end
    end
    trim(row, used)
    row:SetSize((size + 3) * used - 3, size)
    row:Show()
    return true
end

function A.NewAuras(parent)
    local row = CreateFrame("Frame", nil, parent)
    row.cells, row.results, row.used = {}, {}, 0
    row.Update, row.Clear = update, clear
    row:Hide()
    return row
end
