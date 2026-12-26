-- Populate the same fields as UnitFrame_Initialize in 30300.
local M = Mock
local function unitFrame(name, unit)
    local f = CreateFrame("Button", name, UIParent)
    f.unit = unit
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 12, -30)
    f.portrait = f:CreateTexture()
    f.portrait:SetSize(40,40)
    f.borderTexture = f:CreateTexture()
    f.borderTexture:SetVertexColor(.85,.7,.5)
    for _, key in ipairs({"healthbar","manabar"}) do
        local bar = CreateFrame("StatusBar", nil, f)
        bar.TextString = f:CreateFontString()
        bar.TextString:SetAlpha(.8)
        f[key] = bar
    end
    return f
end
local player = unitFrame("PlayerFrame", "player")
local party = unitFrame("PartyMemberFrame1", "party1")
local spell = CreateFrame("StatusBar", "TargetFrameSpellBar", UIParent)
spell:SetStatusBarColor(1,.7,0)
spell:Hide()

return function()
    local A = ElgraciaFrames
    A.Switch("standard", true)
    A.db.cc = true
    A.Refresh()
    local _,_,overlay = player:GetChildren()
    local fill,labels = overlay:GetChildren()
    local health,power = labels:GetRegions()
    assert(fill:GetValue() == UnitHealth("player") / UnitHealthMax("player"))
    assert(fill:GetStatusBarColor() == RAID_CLASS_COLORS.MAGE.r)
    assert(player.healthbar.TextString:GetAlpha() == 0)
    assert(health:GetText() == A.Health(UnitHealth("player"),UnitHealthMax("player"),3))
    local cc,shield = labels:GetChildren()
    M.units.player.buffs = {{id=53601}, {id=48066, expires=M.now+15}}
    M.fire("UNIT_AURA", "player")
    assert(shield:IsShown() and shield.cells[1].texture:GetTexture()=="icon48066")
    M.units.player.buffs = {{id=53601}}
    M.fire("UNIT_AURA", "player")
    assert(not shield:IsShown(), "passive Sacred Shield is not an absorb proc")
    M.units.player.buffs = nil
    local oldDebuffs = M.units.player.debuffs
    M.units.player.debuffs = {{id=12826, expires=M.now+10}}
    M.fire("UNIT_AURA", "player")
    assert(cc:IsShown() and cc.cells[1].texture:GetTexture() == "icon12826")
    M.units.player.debuffs = nil
    M.fire("UNIT_AURA", "player")
    assert(not cc:IsShown())
    M.units.player.debuffs = oldDebuffs
    player.manabar:Hide()
    M.tick(.11)
    assert(power:GetText() == "" and player.manabar.TextString:GetAlpha() == .8)
    player.manabar:Show()
    player:Hide()
    assert(not overlay:IsShown() and player.healthbar.TextString:GetAlpha() == .8)
    player:Show()
    assert(overlay:IsVisible() and player.healthbar.TextString:GetAlpha() == 0)

    -- Optional LibHealComm-4.0: no data, late load, modifier, overheal and cancellation.
    local _,incoming = fill:GetRegions()
    local originalLibStub, calls, amount = LibStub, 0, 6000
    A.db.incoming = true
    A.Refresh()
    assert(not incoming:IsShown() and A.hint:find("LibHealComm",1,true))
    local lib = {ALL_HEALS=23}
    function lib:GetHealAmount(guid, mask, deadline)
        calls = calls + 1
        assert(guid == UnitGUID("player") and mask == self.ALL_HEALS)
        assert(deadline == M.now + 3)
        return amount
    end
    function lib:GetHealModifier(guid)
        assert(guid == UnitGUID("player"))
        return .5
    end
    LibStub = function(name, silent)
        assert(name == "LibHealComm-4.0" and silent)
        return lib
    end
    M.fire("ADDON_LOADED", "HealBot")
    M.tick(.11)
    local width = player.healthbar:GetWidth()
    assert(incoming:IsShown() and select(4,incoming:GetPoint(1)) == width * .5)
    assert(select(4,incoming:GetPoint(2)) == width * .6)
    M.tick(.11)
    assert(calls == 1)
    amount = 100000
    M.tick(.11)
    assert(select(4,incoming:GetPoint(2)) == width)
    amount = nil
    M.tick(.21)
    assert(not incoming:IsShown())
    A.db.incoming, LibStub = false, originalLibStub
    A.Refresh()

    -- Geometry is deferred in combat and original anchors survive disabling the group.
    A.db.drag = true
    A.Refresh()
    local handle
    for _, widget in ipairs({UIParent:GetChildren()}) do
        if widget.owner and widget.owner.frame == player then handle = widget end
    end
    M.alt, M.mouse = true, true
    M.fire("MODIFIER_STATE_CHANGED")
    assert(handle and handle:IsShown())
    handle:GetScript("OnMouseDown")(handle,"LeftButton")
    M.tick(.11)
    assert(player:GetPoint() == "CENTER" and A.db.positions.player)
    M.combat = true
    M.fire("PLAYER_REGEN_DISABLED")
    assert(not handle:IsShown())
    M.alt, M.mouse = nil, nil
    A.db.scale = 125
    A.db.positions.player = {44,55}
    A.Refresh()
    M.tick(.11)
    assert(player:GetScale() == 1 and select(4,player:GetPoint()) ~= 44)
    M.combat = false
    M.fire("PLAYER_REGEN_ENABLED")
    assert(player:GetScale() == 1.25 and select(4,player:GetPoint()) == 44 / 1.25)
    A.db.player = false
    A.Refresh()
    assert(not overlay:IsShown() and player:GetScale() == 1 and player:GetPoint() == "TOPLEFT")
    assert(player.healthbar.TextString:GetAlpha() == .8 and player.borderTexture:GetVertexColor() == .85)

    local oldParty = M.units.party1
    local start = M.now * 1000
    M.units.party1 = {guid="ALLY",class="PRIEST",player=true,friend=true,
        cast={"Heal","","Heal","icon",start,start+2000,false,1,false}}
    M.fire("PARTY_MEMBERS_CHANGED")
    local _,_,po = party:GetChildren()
    local _,_,_,bar = po:GetChildren()
    assert(bar:IsVisible() and bar.title:GetText() == "Heal")
    M.tick(.5)
    assert(math.abs(bar:GetValue() - .25) < .001)
    M.units.party1.cast = nil
    M.units.party1.channel = {"Hymn","","Hymn","icon",start,start+2000,false,true}
    M.tick(.5)
    assert(math.abs(bar:GetValue() - .5) < .001 and bar:GetStatusBarColor() == .55)
    M.units.party1.dead = true
    M.tick(.11)
    assert(not bar:IsShown())
    M.units.party1 = oldParty

    spell.casting, spell.value, spell.maxValue, spell.fadeOut = 1, .7, 2, 0
    spell:Show()
    M.tick(.11)
    local time = spell:GetRegions()
    assert(time:IsShown() and time:GetText() == "1.3")
    spell.casting, spell.fadeOut = nil, 1
    spell:SetStatusBarColor(0,1,0)
    M.tick(.11)
    assert(not time:IsShown() and spell:GetStatusBarColor() == 0)
    spell:Hide()

    -- Blizzard_ArenaUI is load-on-demand and can first appear during combat.
    local arena = unitFrame("ArenaEnemyFrame1", "arena1")
    arena.classPortrait, arena.portrait = arena.portrait, nil
    local oldOpponent = M.units.arena1
    M.units.arena1 = {guid="ENEMY",class="ROGUE",player=true}
    M.combat = true
    M.fire("ADDON_LOADED", "Blizzard_ArenaUI")
    assert(arena:GetNumChildren() == 2)
    M.combat = false
    M.fire("PLAYER_REGEN_ENABLED")
    local _,_,ao = arena:GetChildren()
    local arenaHP = ao:GetChildren()
    assert(arenaHP:IsVisible() and arenaHP:GetStatusBarColor() == RAID_CLASS_COLORS.ROGUE.r)
    arena.healthbar.lockColor = true
    M.tick(.11)
    assert(not arenaHP:IsShown() and arena.healthbar.TextString:GetAlpha() == .8)
    arena:Hide()
    M.units.arena1 = oldOpponent
    A.Switch("standard", true)
    A.Refresh()
end
