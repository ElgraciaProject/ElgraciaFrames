local A, M = ElgraciaFrames, Mock
assert(not A.db.raidFrames and not ElgraciaFramesRaidGrid)
local oldTarget, oldSize = M.units.target, M.raid
M.raid = 3
M.units.raid1 = {guid="R1",name="Дарья",class="MAGE",hp=700,max=1000}
M.units.raid2 = {guid="R2",name="Пёс",class="ROGUE",dead=true}
M.units.raid3 = {guid="R3",name="Юлия",class="PRIEST",offline=true}
M.units.target = M.units.raid1
M.combat = true
M.fire("PLAYER_REGEN_DISABLED")
A.db.raidFrames = true
A.Refresh()
assert(not ElgraciaFramesRaidGrid)
M.combat = false
M.fire("PLAYER_REGEN_ENABLED")
local grid = assert(ElgraciaFramesRaidGrid)
local buttons = {grid:GetChildren()}
assert(grid:IsShown() and #buttons == 40)
for i,b in ipairs(buttons) do
    assert(b._watch and b:GetAttribute("unit") == "raid"..i)
    assert(b._clicks[1] == "LeftButtonUp" and b:GetAttribute("*type1") == "target")
    assert(b:IsVisible() == (i <= 3))
    local _,_,_,x,y = b:GetPoint()
    assert(x == math.floor((i-1)/5)*(A.db.raidWidth+A.db.raidGap))
    assert(y == -((i-1)%5)*(A.db.raidHeight+A.db.raidGap))
end
local first = buttons[1]
assert(first.label:GetText()=="Дарья" and first.info:GetText()=="70%")
assert(first.health:GetValue()==.7 and first.edge:GetTexture()==1)
assert(buttons[2].info:GetText()=="Мёртв" and buttons[3].info:GetText()=="Не в сети")

M.combat = true
M.fire("PLAYER_REGEN_DISABLED")
local previousWidth = first:GetWidth()
A.db.raidWidth = 100
A.db.raidPercent = false
A.Refresh()
M.units.raid1.hp = 300
M.units.target = nil
M.tick(.17)
assert(first:GetWidth()==previousWidth and first.info:GetText()=="30%")
assert(first.edge:GetTexture() ~= 1)
M.combat = false
M.fire("PLAYER_REGEN_ENABLED")
assert(first:GetWidth()==100 and first.info:GetText()=="")
M.combat = true
M.fire("PLAYER_REGEN_DISABLED")
A.db.raidFrames = false
A.Refresh()
assert(grid:IsShown() and first._watch)
M.combat = false
M.fire("PLAYER_REGEN_ENABLED")
assert(not grid:IsShown() and not first._watch)
M.units.raid1, M.units.raid2, M.units.raid3 = nil,nil,nil
M.units.target, M.raid = oldTarget, oldSize
A.Switch("standard",true)
A.Refresh()
