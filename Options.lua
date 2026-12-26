local A = _G[...]
local db, window, preview, status = A.db
local tabs, panels, slots, sync = {}, {}, {}, {}
local current, updating, confirm = 1, false
local choices = {
    healthMode = {"Проценты", "Число", "Число и %", "Тек. / макс."},
    auraMode = {"Мои и важные", "Все", "Важные и контроль"},
}
local function box(parent, width, height, x, y)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    f:SetPoint("TOPLEFT", x, -y)
    return f
end

local function fill(f, layer, r, g, b, a)
    local t = f:CreateTexture(nil, layer)
    t:SetAllPoints()
    t:SetTexture(r, g, b, a or 1)
    return t
end

local function text(f, value, x, y, size)
    local s = f:CreateFontString(nil, "OVERLAY")
    s:SetPoint("LEFT", f, "TOPLEFT", x, -y)
    s:SetFont(STANDARD_TEXT_FONT, size or 13)
    s:SetTextColor(.86, .9, .95)
    s:SetText(value)
    return s
end

local function button(f, title, x, y, w, run)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(w, 27)
    b:EnableMouse(true)
    b:SetPoint("TOPLEFT", x, -y)
    local bg = fill(b, "BACKGROUND", .12, .17, .23)
    fill(b, "HIGHLIGHT", .38, .82, .81, .21)
    local titleText = text(b, title, 0, 0, w < 100 and 12 or 13)
    titleText:ClearAllPoints()
    titleText:SetPoint("CENTER")
    function b:Select(on)
        if on then
            bg:SetTexture(.10, .36, .38, 1)
            titleText:SetTextColor(.8, 1, .95)
        else
            bg:SetTexture(.12, .17, .23, 1)
            titleText:SetTextColor(.86, .9, .95)
        end
    end
    b:SetScript("OnClick", run)
    return b
end

local function input(f, id, x, y, width, limit)
    local edit = CreateFrame("EditBox", A.name..id, f)
    edit:SetPoint("TOPLEFT", x, -y)
    edit:SetSize(width, 28)
    edit:SetFont(STANDARD_TEXT_FONT, 13)
    edit:SetTextColor(.83, .97, .98)
    edit:SetTextInsets(7, 7, 0, 0)
    edit:SetMaxLetters(limit)
    edit:SetAutoFocus(false)
    edit:EnableMouse(true)
    edit:SetScript("OnEscapePressed", edit.ClearFocus)
    edit:SetScript("OnHide", edit.ClearFocus)
    fill(edit, "BACKGROUND", .03, .055, .085)
    return edit
end

local function inform(message)
    status:SetText(message or A.hint or "Изменения сохраняются в выбранном профиле.")
end

local function refresh(message)
    confirm = nil
    updating = true
    for slot, b in pairs(slots) do b:Select(A.active == slot) end
    for _, fn in ipairs(sync) do fn() end
    updating = false
    A.Preview(true, preview)
    inform(message)
end

local function apply(message)
    A.Refresh()
    refresh(message)
end

local function selectTab(index)
    current = index
    for i, panel in ipairs(panels) do
        tabs[i]:Select(i == index)
        if i == index then panel:Show() else panel:Hide() end
    end
    refresh()
end

local function control(panel, spec, index)
    local key, title, default, lo, hi, step = unpack(spec)
    local x, y = math.floor(index/5)*322, (index%5)*48
    if type(default) == "boolean" then
        local b = button(panel, "", x, y+5, 306, function()
            db[key] = not db[key]
            apply()
        end)
        local tick = text(b, "", 10, 13, 14)
        text(b, title, 36, 13, 13)
        sync[#sync+1] = function()
            tick:SetText(db[key] and "|cff72f3cc+|r" or "|cff88929c–|r")
            b:Select(db[key])
        end
    else
        local values = choices[key]
        local caption = values and title:gsub(" %(.*%)$", "") or title
        text(panel, caption, x+4, y+10, 12)
        local value = text(panel, "", 0, 0, 12)
        value:ClearAllPoints()
        value:SetPoint("RIGHT", panel, "TOPLEFT", x+302, -y-10)
        value:SetTextColor(.5, .95, .88)
        local slider = CreateFrame("Slider", A.name.."Slider"..key, panel)
        slider:EnableMouse(true)
        slider:SetOrientation("HORIZONTAL")
        slider:SetPoint("TOPLEFT", x+3, -y-19)
        slider:SetSize(300, 17)
        slider:SetMinMaxValues(lo, hi)
        slider:SetValueStep(step or 1)
        local line = slider:CreateTexture(nil, "BACKGROUND")
        line:SetPoint("LEFT")
        line:SetPoint("RIGHT")
        line:SetHeight(3)
        line:SetTexture(.28, .38, .45, 1)
        slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        slider:SetScript("OnValueChanged", function(self, v)
            if updating then return end
            local unit = step or 1
            v = lo + math.floor((v-lo)/unit+.5)*unit
            if v ~= db[key] then db[key] = v apply() end
        end)
        sync[#sync+1] = function()
            slider:SetValue(db[key])
            value:SetText(values and values[db[key]] or db[key])
        end
    end
end

local function filters(panel)
    text(panel, "Важные ослабления", 0, 10, 14)
    text(panel, "Золотая рамка и приоритет показа", 225, 10, 12)
    local starred = input(panel, "Starred", 0, 26, 628, 512)
    text(panel, "Скрытые эффекты", 0, 72, 14)
    text(panel, "Скрываются даже из списка важных", 225, 72, 12)
    local ignored = input(panel, "Ignored", 0, 88, 628, 512)
    local npc
    if not A.frames then
        text(panel, "Скрытые NPC", 0, 134, 14)
        text(panel, "Включите скрытие на вкладке «Цели»", 225, 134, 12)
        npc = input(panel, "NPC", 0, 150, 628, 512)
    end
    text(panel, "ID через запятую, например 118, 853. Пустое поле очищает список.", 0, 190, 12)
    local function save()
        local a, b = A.ParseIDs(starred:GetText()), A.ParseIDs(ignored:GetText())
        local c = npc and A.ParseIDs(npc:GetText(), 16777215)
        if not a or not b or (npc and not c) then
            inform("Проверьте ID. Допустимы только целые числа, пробелы и запятые.")
            return
        end
        db.starred, db.ignored = a, b
        if npc then
            db.npcIDs = c
            npc:ClearFocus()
        end
        starred:ClearFocus()
        ignored:ClearFocus()
        apply("Списки сохранены.")
    end
    button(panel, "Сохранить списки", 0, 204, 180, save)
    starred:SetScript("OnEnterPressed", save)
    ignored:SetScript("OnEnterPressed", save)
    if npc then npc:SetScript("OnEnterPressed", save) end
    sync[#sync+1] = function()
        starred:SetText(db.starred)
        ignored:SetText(db.ignored)
        if npc then npc:SetText(db.npcIDs) end
    end
end

local function transfer(panel)
    text(panel, "Обмен настройками", 0, 14, 16)
    text(panel, "Скопируйте свой код или вставьте код другого профиля этого аддона.", 0, 43)
    local note = "Импорт заменит настройки текущего профиля."
    text(panel, A.frames and note.." Позиции рамок сохранятся." or note, 0, 62)
    local edit = input(panel, "Transfer", 0, 85, 628, 4096)
    button(panel, "Получить код", 0, 124, 152, function()
        edit:SetText(A.Export())
        edit:SetFocus()
        edit:HighlightText()
        inform("Нажмите Ctrl+C, чтобы скопировать выделенный код.")
    end)
    button(panel, "Импортировать", 163, 124, 166, function()
        if not A.Import(edit:GetText()) then inform("Код не подходит. Настройки не изменены.") return end
        edit:ClearFocus()
        apply("Настройки импортированы.")
    end)
    text(panel, "Профили общие для всех персонажей этой учётной записи.", 0, 179)
    sync[#sync+1] = function() edit:SetText("") end
end

local function build()
    window = CreateFrame("Frame", A.name.."Options", UIParent)
    window:Hide()
    window:SetSize(680, 542)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    table.insert(UISpecialFrames, window:GetName())
    fill(window, "BACKGROUND", .035, .06, .095, .99)
    fill(box(window, 680, 3, 0, 0), "BACKGROUND", .28, .83, .74)
    text(window, A.title, 24, 29, 19):SetTextColor(.48, .96, .84)
    text(window, "Профиль", 266, 30, 12)
    for i, slot in ipairs({"standard", "pvp", "pve"}) do
        local label = ({"Обычный", "PvP", "PvE"})[i]
        slots[slot] = button(window, label, 338+(i-1)*88, 16, 84, function()
            if A.active ~= slot then A.Switch(slot) apply() end
        end)
    end
    button(window, "X", 625, 16, 33, function() window:Hide() end)
    preview = box(window, 632, 110, 24, 56)
    fill(preview, "BACKGROUND", .055, .098, .144)
    text(preview, "Пример", 12, 14, 11):SetTextColor(.53, .68, .75)
    for i = 1, #A.pages + 2 do
        local page = A.pages[i]
        local title = page and page[1] or (i == #A.pages+1 and "Фильтры" or "Обмен")
        local w = math.floor(636 / (#A.pages + 2))
        tabs[i] = button(window, title, 24+(i-1)*w, 178, w-4, function() selectTab(i) end)
        local panel = box(window, 632, 236, 26, 221)
        panels[i] = panel
        if page then
            for j=2,#page do control(panel, page[j], j-2) end
        elseif i == #A.pages+1 then filters(panel) else transfer(panel) end
        panel:Hide()
    end
    status = text(window, "", 24, 474, 12)
    status:SetTextColor(.96,.81,.55)
    button(window, "Сбросить профиль", 24, 498, 164, function()
        if not confirm or confirm < GetTime() then
            confirm = GetTime()+6
            inform("Нажмите ещё раз в течение 6 секунд, чтобы сбросить текущий профиль.")
        else
            A.Switch(A.active, true)
            apply("Восстановлены исходные настройки этого профиля.")
        end
    end)
    if A.frames then
        button(window, "Вернуть рамки на место", 198, 498, 198, function()
            db.positions = {}
            apply("Позиции рамок сброшены.")
        end)
    end
    local installed = text(window, A.version, 195, 30, 12)
    installed:SetTextColor(.6, .77, .81)
    local link = box(window, 632, 110, 24, 56)
    link:Hide()
    fill(link, "BACKGROUND", .055, .098, .144)
    local caption = text(link, "", 12, 17, 14)
    local url = input(link, "Download", 12, 36, 608, 255)
    text(link, "Скопируйте ссылку с Ctrl+C и вставьте её в браузер.", 12, 86, 13)
    local function closeLink()
        link:Hide()
        preview:Show()
    end
    button(link, "К просмотру", 505, 73, 115, closeLink)
    url:SetScript("OnEscapePressed", closeLink)
    local download = button(window, "Скачать", 406, 498, 126, function()
        preview:Hide()
        link:Show()
        url:SetText(A.downloadURL)
        url:SetFocus()
        url:HighlightText()
    end)
    function A.UpdateNotice()
        installed:SetText(A.newVersion and "|cffffd170"..A.newVersion.."!|r" or A.version)
        download:Select(A.newVersion ~= nil)
        local note = "Установлена версия "..A.version.."."
        if A.newVersion then note = note.." Другой игрок сообщил о версии "..A.newVersion.."." end
        caption:SetText(note)
    end
    A.UpdateNotice()
    button(window, "Готово", 542, 498, 114, function() window:Hide() end)
    window:SetScript("OnShow", function() selectTab(current) end)
    window:SetScript("OnHide", function() closeLink() A.Preview(false, preview) end)
end

function A.RegisterOptions()
    local key = A.name:upper()
    _G["SLASH_"..key.."1"] = A.command
    _G["SLASH_"..key.."2"] = "/"..A.name:lower()
    local function toggle()
        if not window then build() end
        if window:IsShown() then window:Hide() else window:Show() window:Raise() end
    end
    SlashCmdList[key] = toggle
    local entry = CreateFrame("Frame", A.name.."Category", InterfaceOptionsFramePanelContainer)
    entry.name = A.title
    entry:Hide()
    text(entry, A.title, 16, 22, 18)
    text(entry, "Открыть настройки можно и командой "..A.command..".", 16, 53)
    button(entry, "Открыть настройки", 16, 74, 188, toggle)
    InterfaceOptions_AddCategory(entry)
end
