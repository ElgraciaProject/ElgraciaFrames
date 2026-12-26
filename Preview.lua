-- Unprotected sample using the anchors and texture crop of PlayerFrame.xml.
local A = ElgraciaFrames
local sample

local function label(parent, x, y)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
    return f
end

local function bar(parent, y, height, percent)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetSize(119, height)
    b:SetPoint("TOPLEFT", 106, -y)
    b:SetStatusBarTexture(A.BarTexture(false))
    b:SetMinMaxValues(0, 100)
    b:SetValue(percent)
    local background = b:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetTexture(.055, .065, .08, 1)
    b.number = b:CreateFontString(nil, "OVERLAY")
    b.number:SetPoint("CENTER")
    return b
end

local function create(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(232, 100)
    f:SetPoint("CENTER", -14, -4)
    f.portrait = f:CreateTexture(nil, "BACKGROUND")
    f.portrait:SetSize(64, 64)
    f.portrait:SetPoint("TOPLEFT", 42, -12)
    f.border = f:CreateTexture(nil, "ARTWORK")
    f.border:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame")
    f.border:SetTexCoord(1, .09375, 0, .78125)
    f.border:SetAllPoints()
    local name = label(f, 166, 31)
    name:SetText(UnitName("player"))
    name:SetTextColor(1, .83, .4)
    label(f, 53, 66):SetText("80")
    f.mp = bar(f, 53, 11, 58)
    f.mp:SetStatusBarColor(.15, .41, .96)
    f.hp = bar(f, 41, 12, 72)
    f.combat = f:CreateTexture(nil, "OVERLAY")
    f.combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    f.combat:SetTexCoord(.5, 1, 0, .5)
    f.combat:SetSize(16, 16)
    f.combat:SetPoint("TOPLEFT", 212, -22)
    return f
end

function A.Preview(show, parent)
    if not show then if sample then sample:Hide() end return end
    if not sample then sample = create(parent) end
    local f, db = sample, A.db
    local on = db.player
    local class = select(2, UnitClass("player"))
    local coords, color = CLASS_ICON_TCOORDS[class], RAID_CLASS_COLORS[class]
    f:SetScale(on and math.min(db.scale/100, 1.24) or 1)
    if on and db.classPortrait and coords then
        f.portrait:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        f.portrait:SetTexCoord(unpack(coords))
    else
        f.portrait:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(f.portrait, "player")
    end
    if on and db.dark then f.border:SetVertexColor(.32, .32, .34)
    else f.border:SetVertexColor(1, 1, 1) end
    if on and db.combat then f.combat:Show() else f.combat:Hide() end
    if on and db.classColor and color then f.hp:SetStatusBarColor(color.r, color.g, color.b)
    else f.hp:SetStatusBarColor(0, .85, .15) end
    local big = on and db.bigHP
    f.hp:SetHeight(big and 17 or 12)
    f.hp:SetPoint("TOPLEFT", 106, big and -38 or -41)
    f.hp:SetStatusBarTexture(A.BarTexture(on and db.flat))
    f.hp.number:SetFont(STANDARD_TEXT_FONT, math.min(db.font, big and 15 or 11), "OUTLINE")
    f.hp.number:SetText(on and db.healthText and A.Health(21600, 30000, db.healthMode) or "")
    f.mp.number:SetFont(STANDARD_TEXT_FONT, math.min(db.font, 9), "OUTLINE")
    f.mp.number:SetText(on and db.powerText and "5800" or "")
    f:Show()
end
