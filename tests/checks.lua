local M = Mock
local function button(f, label)
    for _, child in ipairs(f._children) do
        if child:IsVisible() then
            if child:GetObjectType() == "Button" then
                for _, t in ipairs(child._regions) do
                    if t:GetObjectType()=="FontString" and t:GetText()==label then return child end
                end
            end
            local nested=button(child,label)
            if nested then return nested end
        end
    end
end

local function options(A, savedStarred)
    local id = A.name
    local toggle = assert(SlashCmdList[id:upper()])
    assert(_G["SLASH_"..id:upper().."1"]==A.command)
    toggle()
    local win = assert(_G[id.."Options"])
    assert(win:IsVisible())
    local function click(title)
        assert(button(win,title), title):Click()
    end
    local orig=A.Export()
    for _,page in ipairs(A.pages) do
        assert(page[1]:find("[\208\209]"), page[1])
        click(page[1])
        for i=2,#page do
            local key,title,default,lo,hi=unpack(page[i])
            assert(title:find("[\208\209]"), title)
            local old = A.db[key]
            if type(default)=="boolean" then
                click(title)
                assert(A.db[key]==not old, key)
                click(title)
            else
                local slider=assert(_G[id.."Slider"..key])
                assert(slider:IsVisible())
                slider:SetValue(lo)
                assert(A.db[key]==lo,key)
                slider:SetValue(hi)
                assert(A.db[key]==hi,key)
                slider:SetValue(old)
            end
            assert(A.db[key]==old,key)
        end
    end
    assert(A.Export()==orig)
    click("PvP")
    assert(A.active=="pvp")
    click("Фильтры")
    _G[id.."Starred"]:SetText("118, 853,118")
    _G[id.."Ignored"]:SetText("no")
    click("Сохранить списки")
    assert(A.db.starred=="")
    _G[id.."Ignored"]:SetText("339")
    click("Сохранить списки")
    assert(A.db.starred=="118,853" and A.db.ignored=="339")
    click("Обмен")
    click("Получить код")
    local code=_G[id.."Transfer"]:GetText()
    assert(code==A.Export() and #code<4096)
    click("PvE")
    assert(A.active=="pve" and A.db.starred==savedStarred)
    _G[id.."Transfer"]:SetText(code)
    click("Импортировать")
    assert(A.Export()==code)
    assert(not A.Import(code..";scale=150"))
    assert(not A.Import(code:gsub("scale=%d+", "scale=0")))
    assert(not A.Import(code:sub(1,20)))
    assert(not A.Import("EF1;scale=12;bad()"))
    assert(A.Export()==code)
    click("Сбросить профиль")
    assert(A.Export()==code)
    click("Сбросить профиль")
    assert(A.db.starred=="")
    click("PvP")
    assert(A.Export()==code)
    click("Обычный")
    assert(A.Export()==orig and _G[id.."DB"].profiles.standard==A.db)
    click("Готово")
    assert(not win:IsShown())
    toggle()
    toggle()
    assert(not win:IsShown())
end

local function filters(A)
    assert(A.Health(0,0,1)=="" and A.Health(1,4,1)=="25%" and A.Health(5,10,4)=="5 / 10")
    assert(A.IsCC(12826,"Превращение"))
    local row = A.NewAuras(UIParent)
    local subject={guid="test", debuffs={{id=501,caster="player"}, {id=502,caster="other"},
        {id=503,caster="other"}, {id=118,expires=M.now+1,count=2}},
        buffs={{id=600},{id=601,kind="Magic"},{id=602,stealable=true}}}
    M.units.test = subject
    A.SetFilters("502", "503")
    assert(row:Update("test","mine",3,20))
    assert(row.used==3 and row:GetWidth()==66)
    assert(row.cells[1].texture:GetTexture()=="icon118" and row.cells[1].count:GetText()=="2")
    assert(row.cells[2].texture:GetTexture()=="icon502")
    assert(row.cells[3].texture:GetTexture()=="icon501")
    row:Update("test","important",5,15,true)
    assert(row.used==2 and row.cells[1]:GetPoint()=="RIGHT")
    M.tick(1.1)
    assert(not row.cells[1]:IsShown() and row.cells[2]:IsShown())
    assert(not row:Update("test","cc",1,22))
    assert(row:Update("test","purge",4,22) and row.used==2)
    assert(row.cells[1].texture:GetTexture()=="icon601")
    M.units.test=nil
    assert(not row:Update("test","helpful",3,22) and row.used==0)
    A.Refresh()
end

local function download(A)
    local win, field = _G[A.name.."Options"], _G[A.name.."Download"]
    local toggle = SlashCmdList[A.name:upper()]
    toggle()
    local selected,focused
    field.HighlightText=function() selected=true end
    field.SetFocus=function() focused=true end
    assert(not field:IsVisible())
    button(win,"Скачать"):Click()
    assert(field:IsVisible() and selected and focused)
    local url="https://github.com/ElgraciaProject/"..A.name.."/releases/latest/download/"..A.name..".zip"
    assert(field:GetText()==url)
    button(win,"К просмотру"):Click()
    assert(not field:IsVisible())
    toggle()
end

return function(A, savedStarred)
    options(A, savedStarred)
    filters(A)
    assert(not A.newVersion)
    download(A)
    return download
end
