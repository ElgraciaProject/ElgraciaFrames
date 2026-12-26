-- Optional second view. Never replace, move or hide Blizzard's raid UI.
local A = ElgraciaFrames
A.pages[#A.pages + 1] = {
    "Рейд",
    {"raidFrames", "Компактные рамки рейда", false},
    {"raidColors", "Цвета классов", true},
    {"raidPercent", "Здоровье в процентах", true},
    {"raidTarget", "Выделить цель", true},
    {"raidFont", "Размер имени", 11, 9, 14, 1},
    {"raidWidth", "Ширина рамки", 74, 54, 110, 2},
    {"raidHeight", "Высота рамки", 32, 30, 50, 2},
    {"raidGap", "Расстояние между рамками", 3, 1, 8, 1},
    {"raidX", "По горизонтали от центра", 0, -800, 800, 10},
    {"raidTop", "Отступ сверху", 120, 0, 900, 10},
}

local grid, enabled, colors, percent, highlight
local buttons = {}

-- During combat only change graphic content. SecureStateDriver owns visibility
-- and the template's OnClick targets the unit bound to this permanent slot.
local function paint(button)
    local unit = button.token
    local hp, max = UnitHealth(unit), UnitHealthMax(unit)
    local offline = not UnitIsConnected(unit)
    local dead = UnitIsDeadOrGhost(unit)
    local _, class = UnitClass(unit)
    local color = colors and RAID_CLASS_COLORS[class]
    local bar = button.health
    button.label:SetText(UnitName(unit) or "")
    if highlight and UnitIsUnit(unit, "target") then
        button.edge:SetTexture(1, .83, .34)
    else
        button.edge:SetTexture(.03, .04, .06)
    end
    if offline or dead then
        bar:SetValue(0)
        button.info:SetText(offline and "Не в сети" or "Мёртв")
    else
        if color then bar:SetStatusBarColor(color.r*.76, color.g*.76, color.b*.76)
        else bar:SetStatusBarColor(.06,.55,.42) end
        bar:SetValue(max > 0 and hp / max or 0)
        button.info:SetText(percent and A.Health(hp, max, 1) or "")
    end
end

local function refresh()
    for i = 1, math.min(40, GetNumRaidMembers()) do
        if UnitExists(buttons[i].token) then paint(buttons[i]) end
    end
end

local function createGrid()
    grid = CreateFrame("Frame", "ElgraciaFramesRaidGrid", UIParent)
    grid:Hide()
    grid:SetClampedToScreen(true)
    local elapsed = 0
    grid:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < .15 then return end
        elapsed = 0
        refresh()
    end)
    for i = 1, 40 do
        local b = CreateFrame("Button", nil, grid, "SecureUnitButtonTemplate")
        buttons[i] = b
        b.token = "raid"..i
        b:RegisterForClicks("LeftButtonUp")
        b:SetAttribute("unit", b.token)
        b:SetAttribute("*type1", "target")
        b.edge = b:CreateTexture(nil, "BACKGROUND")
        b.edge:SetAllPoints()
        local bar = CreateFrame("StatusBar", nil, b)
        b.health = bar
        bar:EnableMouse(false)
        bar:SetPoint("TOPLEFT", 2, -2)
        bar:SetPoint("BOTTOMRIGHT", -2, 2)
        bar:SetMinMaxValues(0, 1)
        bar:SetStatusBarTexture(A.BarTexture(true))
        local bg = bar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(.10, .13, .17)
        b.label = bar:CreateFontString(nil, "OVERLAY")
        b.label:SetPoint("CENTER", bar, "CENTER", 0, 5)
        b.label:SetWordWrap(false)
        b.info = bar:CreateFontString(nil, "OVERLAY")
        b.info:SetPoint("CENTER", bar, "CENTER", 0, -7)
        b.info:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
        -- Runs when the secure watch reveals a new member, even in combat.
        b:HookScript("OnShow", function(self)
            if UnitExists(self.token) then paint(self) end
        end)
    end
end

local function layout(cfg)
    if not cfg.raidFrames then
        if enabled then
            grid:Hide()
            for _, b in ipairs(buttons) do UnregisterUnitWatch(b) end
            enabled = false
        end
        return
    end
    if not grid then createGrid() end
    colors, percent, highlight = cfg.raidColors, cfg.raidPercent, cfg.raidTarget
    local gap, w, h = cfg.raidGap, cfg.raidWidth, cfg.raidHeight
    local width, height = 8*w + 7*gap, 5*h + 4*gap
    grid:SetSize(width, height)
    grid:SetScale(math.min(1, UIParent:GetWidth()/width, UIParent:GetHeight()/height))
    grid:ClearAllPoints()
    grid:SetPoint("TOP", UIParent, "TOP", cfg.raidX, -cfg.raidTop)
    for i, b in ipairs(buttons) do
        local x, y = math.floor((i-1)/5), (i-1)%5
        b:SetSize(w, h)
        b:SetPoint("TOPLEFT", grid, "TOPLEFT", x*(w+gap), -y*(h+gap))
        b.label:SetWidth(w - 6)
        b.label:SetFont(STANDARD_TEXT_FONT, math.min(cfg.raidFont,h-18), "OUTLINE")
        if not enabled then RegisterUnitWatch(b) end
    end
    enabled = true
    grid:Show()
    refresh()
end

-- Frames.lua queues its own A.Apply call on PLAYER_REGEN_ENABLED.
local applyFrames = A.Apply
function A.Apply(first)
    applyFrames(first)
    if not InCombatLockdown() then layout(A.db) end
end
