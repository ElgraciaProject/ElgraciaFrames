-- ElgraciaFrames • штатные SecureUnitButton остаются владельцами кликов и меню.
local A = ElgraciaFrames
-- Keep the applied settings stable while a combat-locked change is pending.
local db = {}
local dragHint = "Для переноса включите опцию, зажмите Alt и тяните за полосу здоровья."
A.hint = dragHint

A.pages = {
    {"Рамки",
        {"player", "Игрок", true},
        {"target", "Цель", true},
        {"focus", "Фокус", true},
        {"pet", "Питомец", true},
        {"tot", "Цель цели и фокуса", true},
        {"party", "Группа", true},
        {"arena", "Противники на арене", true},
        {"scale", "Игрок, цель, фокус, %", 100, 70, 160, 5},
        {"partyScale", "Группа, %", 100, 70, 160, 5},
        {"drag", "Перенос рамок по Alt + ЛКМ", false},
    },
    {"Полосы",
        {"dark", "Затемнить обрамление", true},
        {"flat", "Однотонная полоса здоровья", true},
        {"bigHP", "Увеличить полосу здоровья", true},
        {"classColor", "Здоровье по цвету класса", true},
        {"classPortrait", "Класс вместо портрета", true},
        {"combat", "Значок боя", true},
        {"healthText", "Показывать здоровье", true},
        {"healthMode", "Формат здоровья", 3, 1, 4, 1},
        {"powerText", "Показывать ресурс", true},
        {"font", "Размер цифр", 11, 8, 15, 1},
    },
    {"Эффекты",
        {"cc", "Контроль на портрете", not IsAddOnLoaded("LoseControl")},
        {"targetAuras", "Эффекты у цели и фокуса", true},
        {"partyAuras", "Эффекты у группы", false},
        {"purge", "Снимаемые усиления цели и фокуса", false},
        {"auraMode", "Ослабления", 1, 1, 3, 1},
        {"auraSize", "Размер значков", 22, 14, 36, 1},
        {"auraLimit", "Значков в ряду", 5, 1, 10, 1},
        {"incoming", "Входящее лечение (LibHealComm)", false},
        {"shield", "Щиты игрока, цели и фокуса", true},
    },
    {"Заклинания",
        {"castPlayer", "Игрок и питомец", true},
        {"castTarget", "Цель", true},
        {"castFocus", "Фокус", true},
        {"castArena", "Противники на арене", true},
        {"castParty", "Заклинания группы", true},
        {"castTime", "Оставшееся время", true},
        {"castTotal", "Добавить полное время", false},
        {"castColor", "Цвет по типу заклинания", true},
        {"castSize", "Размер таймера", 11, 8, 16, 1},
    },
}
A.presets = {
    pvp = {partyAuras=true, auraMode=3, purge=true, classPortrait=true,
           classColor=true, healthMode=3, castTime=true, castColor=true, castTotal=true},
    pve = {partyAuras=false, auraMode=1, purge=false, classPortrait=false,
           classColor=true, healthMode=4, castTime=true, castColor=true, castTotal=false},
}

local driver = CreateFrame("Frame")
local frames, casts = {}, {}
local ready, pending, dragging
local filters = {"mine", "harmful", "important"}
local function visible(region, show)
    if show then region:Show() else region:Hide() end
end

local function label(parent)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetJustifyH("CENTER")
    return text
end

-- Keep all coordinates in UIParent units, including when a frame is scaled.
local function place(s, x, y)
    local f = s.frame
    local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
    if not s.original then
        s.original = {}
        for i = 1, f:GetNumPoints() do s.original[i] = {f:GetPoint(i)} end
    end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x * ratio, y * ratio)
end

local function geometry(s)
    local f = s.frame
    local key = s.main and "scale" or (s.group == "party" and "partyScale")
    if key and s.enabled and db[key] ~= 100 then
        s.oldScale = s.oldScale or f:GetScale()
        f:SetScale(s.oldScale * db[key] / 100)
    elseif s.oldScale then
        f:SetScale(s.oldScale)
        s.oldScale = nil
    end
    local pos = s.enabled and db.positions and db.positions[s.key]
    if pos then
        place(s, pos[1], pos[2])
    elseif s.original then
        f:ClearAllPoints()
        for _, point in ipairs(s.original) do f:SetPoint(unpack(point)) end
        s.original = nil
    end
end

local function dragStart(handle, button)
    if button ~= "LeftButton" or InCombatLockdown() or not IsAltKeyDown() then return end
    local s = handle.owner
    local x, y = s.frame:GetCenter()
    if not x then return end
    local mx, my = GetCursorPosition()
    local scale = s.frame:GetEffectiveScale()
    s.dx, s.dy = x * scale - mx, y * scale - my
    dragging = s
end

local function dragUpdate()
    local s = dragging
    if not s then return end
    if InCombatLockdown() or not IsAltKeyDown() or not IsMouseButtonDown("LeftButton")
        or not s.frame:IsVisible() then
        dragging = nil
        return
    end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    local w, h = UIParent:GetWidth()/2, UIParent:GetHeight()/2
    x = math.max(24-w, math.min(w-24, (x+s.dx)/scale-w))
    y = math.max(24-h, math.min(h-24, (y+s.dy)/scale-h))
    db.positions[s.key] = {x, y}
    place(s, x, y)
end

local function handles(blocked)
    local allow = not blocked and db.drag and IsAltKeyDown() and not InCombatLockdown()
    for _, s in ipairs(frames) do
        if s.handle then
            visible(s.handle, allow and s.enabled and s.frame:IsVisible() and s.frame:GetAlpha() > 0)
        end
    end
    if not allow then dragging = nil end
end

local function makeHandle(s)
    -- Separate from the secure button, so combat can always remove the handle.
    local handle = CreateFrame("Frame", nil, UIParent)
    handle:SetFrameStrata("DIALOG")
    handle:SetSize(s.main and 112 or 64, 34)
    handle:SetPoint("CENTER", s.hp, "CENTER", 0, 3)
    handle:EnableMouse(true)
    handle.owner = s
    local bg = handle:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(0.06, 0.35, 0.48, 0.85)
    local text = label(handle)
    text:SetPoint("CENTER")
    text:SetText("Перенос")
    handle:SetScript("OnMouseDown", dragStart)
    handle:SetScript("OnMouseUp", function() dragging = nil end)
    handle:Hide()
    s.handle = handle
end

local function refreshAuras(s)
    local unit = s.unit
    if not s.enabled or not s.frame:IsVisible() or not unit or not UnitExists(unit) then
        if s.cc then s.cc:Clear() end
        if s.shield then s.shield:Clear() end
        if s.row then s.row:Clear() end
        if s.purge then s.purge:Clear() end
        return
    end
    if s.cc then
        if db.cc then
            s.cc:Update(unit, "cc", 1, s.ccSize)
        else s.cc:Clear() end
    end
    if s.shield then
        if db.shield then s.shield:Update(unit, "shield", 1, 18)
        else s.shield:Clear() end
    end
    if s.row then
        local party = s.group == "party"
        if (party and db.partyAuras) or (not party and db.targetAuras) then
            s.row:Update(unit, filters[db.auraMode], db.auraLimit, db.auraSize)
        else s.row:Clear() end
    end
    if s.purge then
        if db.purge then s.purge:Update(unit, "purge", db.auraLimit, db.auraSize)
        else s.purge:Clear() end
    end
end

local function identify(s, unit, guid)
    s.unit, s.guid = unit, guid
    s.nextHeal = nil
    local class
    if UnitIsPlayer(unit) then class = select(2, UnitClass(unit)) end
    s.color = class and db.classColor and RAID_CLASS_COLORS[class]
    if s.icon then
        local coords = class and db.classPortrait and CLASS_ICON_TCOORDS[class]
        if coords then s.icon:SetTexCoord(unpack(coords)) end
        visible(s.icon, coords)
    end
    refreshAuras(s)
end

local function colorCast(b, shield, channel)
    if shield then b:SetStatusBarColor(.55, .57, .60)
    elseif channel then b:SetStatusBarColor(.1, .84, .83)
    else b:SetStatusBarColor(1, .66, .16) end
end

local function showTime(timer, remaining, total)
    if not db.castTime then timer:Hide(); return end
    if db.castTotal then
        timer:SetFormattedText("%.1f / %.1f", remaining, total)
    else timer:SetFormattedText("%.1f", remaining) end
    timer:Show()
end

-- PartyMemberFrame has no casting bar. Keep ours below the optional aura row.
local function partyCast(s)
    local bar = s.cast
    if not db.castParty then bar:Hide(); return end
    local name, _, _, texture, start, finish, _, _, shield = UnitCastingInfo(s.unit)
    local channel = not name
    if channel then
        name, _, _, texture, start, finish, _, shield = UnitChannelInfo(s.unit)
    end
    if not name or not finish or not start or finish <= start then bar:Hide(); return end
    local remaining, total = finish / 1000 - GetTime(), (finish - start) / 1000
    if remaining <= 0 then bar:Hide(); return end
    bar:SetValue(channel and remaining / total or 1 - remaining / total)
    if db.castColor then colorCast(bar, shield, channel)
    else bar:SetStatusBarColor(.9, .7, .25) end
    bar.icon:SetTexture(texture)
    bar.title:SetText(name)
    showTime(bar.timer, remaining, total)
    bar:Show()
end

local function hideText(s, text, hide)
    if not text then return end
    if hide then
        if not s.hidden[text] then
            s.hidden[text] = text:GetAlpha()
            text:SetAlpha(0)
        end
    elseif s.hidden[text] then
        text:SetAlpha(s.hidden[text])
        s.hidden[text] = nil
    end
end

local function replaceText(s, active)
    hideText(s, s.hp.TextString, active and s.hp:IsShown() and db.healthText)
    if s.mp then hideText(s, s.mp.TextString, active and s.mp:IsShown() and db.powerText and not s.compact) end
end

-- HealComm reports heals known to participating clients, not every cast.
local healComm
local function findHealComm()
    local lib = db.incoming and LibStub and LibStub("LibHealComm-4.0", true)
    healComm = lib and lib.ALL_HEALS and lib.GetHealAmount and lib
    A.hint = db.incoming and not healComm and
        "Для прогноза лечения нужна LibHealComm-4.0. Она входит в HealBot." or dragHint
end

local function forecast(s, hp, maximum)
    local now = GetTime()
    if not s.nextHeal or now >= s.nextHeal then
        s.nextHeal = now + .2
        local amount = healComm:GetHealAmount(s.guid, healComm.ALL_HEALS, now + 3) or 0
        if amount > 0 and healComm.GetHealModifier then
            amount = amount * (healComm:GetHealModifier(s.guid) or 1)
        end
        s.heal = amount
    end
    if s.heal <= 0 then return false end
    local width = s.hp:GetWidth()
    local left = width * hp / maximum
    local right = width * math.min(1, (hp + s.heal) / maximum)
    if right <= left then return false end
    if left ~= s.left or right ~= s.right then
        s.incoming:SetPoint("TOPLEFT", s.fill, "TOPLEFT", left, 0)
        s.incoming:SetPoint("BOTTOMRIGHT", s.fill, "BOTTOMLEFT", right, 0)
        s.left, s.right = left, right
    end
    return true
end

-- Preserve the Blizzard status bars and their mouse handlers. The extra height
-- uses the space between the name and the centre of the power bar.
local function update(s)
    local f = s.frame
    local unit = f.unit or s.key
    local guid = UnitGUID(unit)
    if not guid then
        s.guid, s.unit = nil, nil
        if s.overlay:IsShown() then refreshAuras(s) end
        replaceText(s, false)
        s.overlay:Hide()
        if s.icon then s.icon:Hide() end
        return
    end
    if s.guid ~= guid or s.unit ~= unit then identify(s, unit, guid) end
    s.overlay:Show()
    visible(s.combat, db.combat and UnitAffectingCombat(unit))
    local hp, max = UnitHealth(unit), UnitHealthMax(unit)
    local alive = max > 0 and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit)
        and not s.hp.lockColor and not s.hp.forceHideText
    replaceText(s, alive)
    if s.cast then
        if alive then partyCast(s) else s.cast:Hide() end
    end
    local useBar = alive and s.hp:IsShown()
    local predict = useBar and healComm and hp < max and UnitIsFriend("player", unit)
    if not predict then s.nextHeal = nil end
    local incoming = predict and forecast(s, hp, max)
    visible(s.incoming, incoming)
    if useBar and (s.color or db.flat or s.big or incoming) then
        local r, g, b = s.hp:GetStatusBarColor()
        if s.color then r, g, b = s.color.r, s.color.g, s.color.b end
        s.fill:SetStatusBarColor(r, g, b)
        s.fill:SetValue(hp / max)
        s.fill:Show()
    else s.fill:Hide() end
    if db.healthText then
        local mode = s.compact and 1 or db.healthMode
        local text = alive and s.hp:IsShown() and A.Health(hp, max, mode) or ""
        s.health:SetText(text)
        if text ~= "" and s.health:GetStringWidth() > s.hp:GetWidth() - 2 then
            s.health:SetText(A.Health(hp, max, 1))
        end
    end
    if db.powerText and s.mp and not s.compact then
        local total = UnitPowerMax(unit)
        s.power:SetText(alive and s.mp:IsShown() and total > 0 and A.Health(UnitPower(unit), total, 2) or "")
    end
end

local function style(s)
    s.enabled = db[s.group]
    geometry(s)
    if s.border then
        if s.enabled and db.dark then
            s.tint = s.tint or {s.border:GetVertexColor()}
            s.border:SetVertexColor(.32, .32, .34)
        elseif s.tint then
            s.border:SetVertexColor(unpack(s.tint))
            s.tint = nil
        end
    end
    replaceText(s, false)
    s.guid, s.unit = nil, nil
    s.overlay:Hide()
    if s.icon then s.icon:Hide() end
    if not s.enabled then refreshAuras(s); return end
    s.big = s.main and db.bigHP
    s.fill:SetStatusBarTexture(A.BarTexture(db.flat))
    s.fill:ClearAllPoints()
    s.fill:SetPoint("TOPLEFT", s.hp, "TOPLEFT", 0, s.big and 3 or 0)
    s.fill:SetPoint("BOTTOMRIGHT", s.hp, "BOTTOMRIGHT", 0, s.big and -2 or 0)
    s.health:SetFont(STANDARD_TEXT_FONT, s.compact and 8 or math.min(db.font, s.main and (s.big and 15 or 11) or 9), "OUTLINE")
    visible(s.health, db.healthText)
    if s.mp then
        s.power:SetFont(STANDARD_TEXT_FONT, math.min(db.font, s.main and 9 or 8), "OUTLINE")
        s.power:SetPoint("CENTER", s.mp, "CENTER", 0, s.big and -1 or 0)
        visible(s.power, db.powerText and not s.compact)
    end
    if s.row then
        local x = s.group == "party" and 66 or 6
        s.row:SetPoint("TOPLEFT", s.frame, "RIGHT", x, db.auraSize + 2)
        if s.purge then s.purge:SetPoint("TOPLEFT", s.frame, "RIGHT", x, -2) end
    end
    if s.cast then s.cast.timer:SetFont(STANDARD_TEXT_FONT, db.castSize, "OUTLINE") end
    if s.frame:IsVisible() then update(s) else refreshAuras(s) end
end

local function attach(name, key, group)
    local f = _G[name]
    if not f or not f.healthbar then return end
    group = group or key
    local s = {
        frame=f, key=key, group=group, hp=f.healthbar, mp=f.manabar, hidden={},
        border=f.borderTexture or _G[name.."TextureFrameTexture"] or _G[name.."Texture"],
        main=group=="player" or group=="target" or group=="focus",
        compact=group=="tot" or group=="pet",
    }
    frames[#frames+1] = s
    local overlay = CreateFrame("Frame", nil, f)
    s.overlay = overlay
    overlay:SetAllPoints()
    overlay:SetFrameLevel(f:GetFrameLevel()+5)
    local fill = CreateFrame("StatusBar", nil, overlay)
    s.fill = fill
    fill:SetMinMaxValues(0, 1)
    local bg = fill:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(.055, .065, .08, 1)
    s.incoming = fill:CreateTexture(nil, "OVERLAY")
    s.incoming:SetTexture(.23, .95, .63, .7)
    s.incoming:Hide()
    local textFrame = CreateFrame("Frame", nil, overlay)
    textFrame:SetFrameLevel(fill:GetFrameLevel()+1)
    textFrame:SetAllPoints()
    s.health = label(textFrame)
    s.health:SetPoint("CENTER", fill)
    if s.mp then s.power = label(textFrame) end
    local portrait = f.portrait or f.classPortrait
    s.combat = textFrame:CreateTexture(nil, "OVERLAY")
    s.combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    s.combat:SetTexCoord(.5, 1, 0, .5)
    s.combat:SetSize(16, 16)
    s.combat:SetPoint("BOTTOMRIGHT", s.hp, "TOPRIGHT", 3, 0)
    if portrait then
        if not f.classPortrait then
            s.icon = f:CreateTexture(nil, "OVERLAY")
            s.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            s.icon:SetAllPoints(portrait)
        end
        s.ccSize = math.floor((portrait:GetWidth() or 40) * .70)
        if s.ccSize < 14 then s.ccSize = 14 end
        s.cc = A.NewAuras(textFrame)
        s.cc:SetPoint("CENTER", portrait, "CENTER")
        if s.main then
            s.shield = A.NewAuras(textFrame)
            if group == "player" then
                s.shield:SetPoint("TOPLEFT", portrait, "BOTTOMRIGHT", -12, 12)
            else
                s.shield:SetPoint("TOPRIGHT", portrait, "BOTTOMLEFT", 12, 12)
            end
        end
    end
    if group == "target" or group == "focus" or group == "party" then
        s.row = A.NewAuras(overlay)
        if group ~= "party" then s.purge = A.NewAuras(overlay) end
    end
    if group == "party" then
        local b = CreateFrame("StatusBar", nil, overlay)
        s.cast = b
        b:SetSize(122, 14)
        b:SetPoint("TOPLEFT", f, "RIGHT", 82, -2)
        b:SetStatusBarTexture(A.BarTexture(true))
        b:SetMinMaxValues(0, 1)
        local backdrop = b:CreateTexture(nil, "BACKGROUND")
        backdrop:SetAllPoints()
        backdrop:SetTexture(.04, .05, .07, .95)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("RIGHT", b, "LEFT", -2, 0)
        b.title = label(b)
        b.title:SetSize(118, 14)
        b.title:SetPoint("CENTER")
        b.timer = label(b)
        b.timer:SetPoint("LEFT", b, "RIGHT", 4, 0)
        b:Hide()
    end
    if s.main or group == "party" or group == "pet" then makeHandle(s) end
    f:HookScript("OnHide", function()
        s.guid, s.unit = nil, nil
        replaceText(s, false)
        if s.handle then s.handle:Hide() end
        if s.icon then s.icon:Hide() end
        s.overlay:Hide()
        refreshAuras(s)
    end)
    f:HookScript("OnShow", function()
        if s.enabled then update(s) end
        handles()
    end)
end

-- Let the stock casting bar handle delays, interrupted casts, channels and CVars.
-- Do not re-enable or redraw the player's bar if Dominos replaced it.
local function addCast(name, group, option)
    local bar = _G[name]
    if not bar then return end
    local timer = label(bar)
    timer:SetPoint("LEFT", bar, "RIGHT", 9, 0)
    timer:Hide()
    casts[#casts+1] = {bar=bar, timer=timer, group=group, option=option,
                      shield=_G[name.."BorderShield"]}
end

local function updateCast(c)
    local b = c.bar
    local active = db[c.group] and db[c.option] and b:IsVisible()
        and (b.casting or b.channeling) and b.value and b.maxValue and (not b.fadeOut or b.fadeOut == 0)
    if active then
        local remaining = math.max(0, b.channeling and b.value or b.maxValue-b.value)
        showTime(c.timer, remaining, b.maxValue)
    else c.timer:Hide() end

    if active and db.castColor then
        if not c.previous then c.previous = {b:GetStatusBarColor()} end
        colorCast(b, c.shield and c.shield:IsShown(), b.channeling)
        c.r, c.g, c.b = b:GetStatusBarColor()
    elseif c.previous then
        -- Blizzard sets its own failure/success colour during fade-out.
        local r, g, blue = b:GetStatusBarColor()
        if r == c.r and g == c.g and blue == c.b then
            b:SetStatusBarColor(unpack(c.previous))
        end
        c.previous = nil
    end
end

local attached, arenaAttached
local function discover()
    if not attached then
        attached = true
        attach("PlayerFrame", "player")
        attach("PetFrame", "pet")
        attach("TargetFrame", "target")
        attach("FocusFrame", "focus")
        attach("TargetFrameToT", "targettarget", "tot")
        attach("FocusFrameToT", "focustarget", "tot")
        for i = 1, 4 do attach("PartyMemberFrame"..i, "party"..i, "party") end
        if not IsAddOnLoaded("Dominos_Cast") then
            addCast("CastingBarFrame", "player", "castPlayer")
        end
        addCast("PetCastingBarFrame", "pet", "castPlayer")
        addCast("TargetFrameSpellBar", "target", "castTarget")
        addCast("FocusFrameSpellBar", "focus", "castFocus")
    end
    if not arenaAttached and ArenaEnemyFrame1 then
        arenaAttached = true
        for i = 1, 5 do
            attach("ArenaEnemyFrame"..i, "arena"..i, "arena")
            addCast("ArenaEnemyFrame"..i.."CastingBar", "arena", "castArena")
        end
    end
end

function A.Apply(first)
    if InCombatLockdown() then
        if not pending then A.Print("Настройки рамок вступят в силу после боя.") end
        pending = true
        return
    end
    pending, dragging = false, nil
    for key, value in pairs(A.db) do db[key] = value end
    findHealComm()
    if not db.positions then
        db.positions = {}
        A.db.positions = db.positions
    end
    discover()
    for _, s in ipairs(frames) do style(s) end
    for _, c in ipairs(casts) do
        c.timer:SetFont(STANDARD_TEXT_FONT, db.castSize, "OUTLINE")
        updateCast(c)
    end
    handles()
    ready = true
end

for _, event in ipairs({"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ADDON_LOADED",
    "UNIT_AURA", "MODIFIER_STATE_CHANGED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "PLAYER_ENTERING_WORLD", "ARENA_OPPONENT_UPDATE", "PARTY_MEMBERS_CHANGED"}) do
    driver:RegisterEvent(event)
end

driver:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then A.Apply(false) end
        if ready then handles() end
    elseif not ready then return
    elseif event == "ADDON_LOADED" then
        if db.incoming and not healComm then findHealComm() end
        if arg == "Blizzard_ArenaUI" then A.Apply(false) end
    elseif event == "MODIFIER_STATE_CHANGED" or event == "PLAYER_REGEN_DISABLED" then
        handles(event == "PLAYER_REGEN_DISABLED")
    elseif event == "UNIT_AURA" then
        for _, s in ipairs(frames) do
            if s.enabled and s.unit and (s.unit == arg or UnitIsUnit(s.unit, arg)) then
                refreshAuras(s)
            end
        end
    else
        for _, s in ipairs(frames) do
            if s.enabled and s.frame:IsVisible() then
                s.guid = nil
                update(s)
            end
        end
    end
end)

-- ToT, vehicles and arena units can change without PLAYER_TARGET_CHANGED.
local elapsed = 0
driver:SetScript("OnUpdate", function(_, dt)
    if not ready then return end
    dragUpdate()
    elapsed = elapsed + dt
    if elapsed < .1 then return end
    elapsed = 0
    for _, s in ipairs(frames) do
        if s.enabled and s.frame:IsVisible() then update(s) end
    end
    for _, c in ipairs(casts) do updateCast(c) end
end)
