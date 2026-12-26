-- Minimal deterministic WoW 3.3.5a event, frame and unit fixtures for Lua 5.1.
Mock = { frames={}, loaded={}, units={}, messages={}, sent={}, versions={}, now=1000 }
local M = Mock
STANDARD_TEXT_FONT, UISpecialFrames, SlashCmdList = "test.ttf", {}, {}
RAID_CLASS_COLORS = {MAGE={r=.41,g=.8,b=.94}, ROGUE={r=1,g=.96,b=.41},
    PRIEST={r=1,g=1,b=1}, WARRIOR={r=.78,g=.61,b=.43}, DRUID={r=1,g=.49,b=.04}}
CLASS_ICON_TCOORDS = { MAGE={.25,.5,0,.25}, ROGUE={.5,.75,0,.25}, PRIEST={.5,.75,.25,.5} }
function wipe(t) for k in pairs(t) do t[k]=nil end return t end
function GetTime() return M.now end
function GetAddOnMetadata(addon,key)
    if key=="Version" then return M.version or M.versions[addon] or "1.0.0" end
end
function IsInGuild() return M.guild end
function SendAddonMessage(prefix,text,channel)
    table.insert(M.sent,{prefix,text,channel})
end
function GetCursorPosition() return M.x or 400,M.y or 330 end
function IsMouseButtonDown() return M.mouse end
function IsAltKeyDown() return M.alt end
function InCombatLockdown() return M.combat end
function IsAddOnLoaded(name) return M.loaded[name] end
function GetNumRaidMembers() return M.raid or 0 end
function GetNumPartyMembers() return M.party or 0 end
function InterfaceOptions_AddCategory(panel) assert(panel.name) end
DEFAULT_CHAT_FRAME = {AddMessage=function(_,msg) table.insert(M.messages,msg) end}
function GetSpellInfo(id)
    return ({[118]="Превращение",[12826]="Превращение",[116]="Ледяная стрела",
        [8177]="Тотем заземления"})[id] or ("Spell"..id), "", "icon"..id
end
M.units.player={guid="P",name="Альта",class="MAGE",friend=true,player=true,hp=15000,max=30000}
local function get(u) return M.units[u] or {} end
function UnitGUID(u) return get(u).guid end
function UnitExists(u) return M.units[u] ~= nil end
function UnitName(u) return get(u).name end
function UnitIsPlayer(u) return get(u).player end
function UnitClass(u) return get(u).class,get(u).class end
function UnitIsFriend(_,u) return get(u).friend end
function UnitIsUnit(a,b) return UnitGUID(a) and UnitGUID(a)==UnitGUID(b) end
function UnitHealth(u) return get(u).hp or 50 end
function UnitHealthMax(u) return get(u).max or 100 end
function UnitPower(u) return get(u).power or 40 end
function UnitPowerMax(u) return get(u).maxPower or 100 end
function UnitIsConnected(u) return not get(u).offline end
function UnitIsDeadOrGhost(u) return get(u).dead end
function UnitAffectingCombat(u) return get(u).combat end
function UnitCastingInfo(u) if get(u).cast then return unpack(get(u).cast) end end
function UnitChannelInfo(u) if get(u).channel then return unpack(get(u).channel) end end
function UnitAura(u, i, filter)
    local list = get(u)[filter=="HARMFUL" and "debuffs" or "buffs"]
    local a = list and list[i]
    if not a then return nil end
    return a.name or GetSpellInfo(a.id), "", a.texture or "icon"..a.id, a.count or 0, a.kind,
        a.duration or 10, a.expires or 0, a.caster, a.stealable, nil, a.id
end

local methods = {}
local meta = {__index=methods}
local function object(kind, name, parent, region)
    local f = setmetatable({_kind=kind,_parent=parent,_name=name,_scripts={},_events={},
        _regions={},_children={},_points={},_alpha=1,_scale=1,_shown=true,
        _width=110,_height=25,_level=1,_lo=0,_hi=1,_value=0},meta)
    if name then assert(not _G[name],name) _G[name]=f end
    if parent then table.insert(region and parent._regions or parent._children,f) end
    if not region then table.insert(M.frames,f) end
    return f
end
function CreateFrame(kind,name,parent) return object(kind,name,parent) end
UIParent,WorldFrame=CreateFrame("Frame","UIParent"),CreateFrame("Frame","WorldFrame")
function methods:CreateTexture(name) return object("Texture",name,self,true) end
function methods:CreateFontString(name) return object("FontString",name,self,true) end
function methods:GetChildren() return unpack(self._children) end
function methods:GetNumChildren() return #self._children end
function methods:GetRegions() return unpack(self._regions) end
function methods:GetNumRegions() return #self._regions end
function methods:GetObjectType() return self._kind end
function methods:GetParent() return self._parent end
function methods:GetName() return self._name end
function methods:GetCenter() return 400,320 end
function methods:SetPoint(...)
    for i,pt in ipairs(self._points) do if pt[1]==(...) then self._points[i]={...} return end end
    table.insert(self._points,{...})
end
function methods:ClearAllPoints() self._points={} end
function methods:GetNumPoints() return #self._points end
function methods:GetPoint(i) return unpack(self._points[i or 1] or {}) end
function methods:SetAllPoints(f) self._all=f or self._parent end
function methods:SetSize(w,h) self._width,self._height=w,h end
function methods:GetSize() return self._width,self._height end
function methods:GetEffectiveScale() return self._scale*(self._parent and self._parent:GetEffectiveScale() or 1) end
for k,p in pairs({Width="width",Height="height",Scale="scale",Alpha="alpha",
    Checked="checked",FrameLevel="level",StatusBarTexture="bar",ID="id"}) do
    methods["Get"..k]=function(self) return self["_"..p] end
    methods["Set"..k]=function(self,value) self["_"..p]=value end
end
for _,k in ipairs({"VertexColor","TextColor","StatusBarColor","TexCoord","Font"}) do
    methods["Set"..k]=function(self,...) self["_"..k]={...} end
    methods["Get"..k]=function(self) return unpack(self["_"..k] or {1,1,1,1}) end
end
function methods:SetTexture(t,...) self._texture=t self._rgb={t,...} end
function methods:GetTexture() return self._texture end
function methods:SetText(t) self._text=t and tostring(t) or "" end
function methods:GetText() return self._text end
function methods:SetFormattedText(fmt,...) self:SetText(fmt:format(...)) end
function methods:GetStringWidth() return #(self._text or "")*5 end
function methods:SetMinMaxValues(a,b) self._lo,self._hi=a,b end
function methods:GetMinMaxValues() return self._lo,self._hi end
function methods:SetValue(value)
    local last=self._value
    self._value=math.min(self._hi,math.max(self._lo,value))
    if last ~= self._value and self._scripts.OnValueChanged then self._scripts.OnValueChanged(self,self._value) end
end
function methods:GetValue() return self._value end
function methods:SetScript(event,fn) self._scripts[event]=fn end
function methods:GetScript(event) return self._scripts[event] end
function methods:HookScript(event,fn)
    local old=self._scripts[event]
    self._scripts[event]=function(...) if old then old(...) end fn(...) end
end
function methods:RegisterEvent(event) self._events[event]=true end
function methods:UnregisterEvent(event) self._events[event]=nil end
function methods:IsShown() return self._shown end
function methods:IsVisible() return self._shown and (not self._parent or self._parent:IsVisible()) end
local function notify(f,event)
    if f._scripts[event] then f._scripts[event](f) end
    for _, c in ipairs(f._children) do if c._shown then notify(c,event) end end
end
function methods:Hide()
    local visible=self:IsVisible()
    self._shown=false
    if visible then notify(self,"OnHide") end
end
function methods:Show()
    local visible=self:IsVisible()
    self._shown=true
    if not visible and self:IsVisible() then notify(self,"OnShow") end
end
function methods:Click() self._scripts.OnClick(self,"LeftButton") end
for _,key in ipairs({"SetFrameStrata","SetShadowOffset","SetJustifyH","SetJustifyV","SetWordWrap",
    "EnableMouse","SetClampedToScreen","SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing",
    "SetOrientation","SetThumbTexture","SetValueStep","SetTextInsets","SetAutoFocus","SetMaxLetters",
    "SetFocus","ClearFocus","HighlightText","SetFontObject","SetHighlightTexture","SetBackdrop",
    "SetBackdropColor","SetBackdropBorderColor","SetCursorPosition","SetNormalTexture","SetPushedTexture",
    "SetCheckedTexture","SetGradientAlpha","SetShadowColor","Raise"}) do
    methods[key]=function() end
end
function M.fire(event,...)
    for i=1,#M.frames do
        local f=M.frames[i]
        if f._events[event] then f._scripts.OnEvent(f,event,...) end
    end
end
function M.tick(dt)
    M.now=M.now+dt
    for i=1,#M.frames do
        local f=M.frames[i]
        if f._scripts.OnUpdate and f:IsVisible() then f._scripts.OnUpdate(f,dt) end
    end
end
UIParent:SetSize(1280,768)
function SetPortraitTexture(texture,unit) texture:SetTexture("portrait-"..unit) end
function methods:RegisterForClicks(...) self._clicks={...} end
function methods:SetAttribute(key,v)
    assert(not M.combat,"protected attribute update in combat")
    self._attrs=self._attrs or {}
    self._attrs[key]=v
end
function methods:GetAttribute(key) return self._attrs and self._attrs[key] end
function RegisterUnitWatch(frame)
    assert(not M.combat)
    frame._watch=true
    if UnitExists(frame:GetAttribute("unit")) then frame:Show() else frame:Hide() end
end
function UnregisterUnitWatch(frame) assert(not M.combat) frame._watch=nil end

-- The game passes the same private namespace to every file in a manifest.
function M.loadAddon(name, path)
    assert(_VERSION=="Lua 5.1")
    local dir = (path or ".").."/"
    local namespace, seen, interface, saved = {}, {}
    for line in io.lines(dir..name..".toc") do
        line = line:gsub("^\239\187\191",""):match("^%s*(.-)%s*$")
        if line:match("^## Interface:") then
            interface = line:match("^## Interface:%s*(%d+)$")
        elseif line:match("^## Version:") then
            M.versions[name] = line:match("^## Version:%s*(%S+)$")
        elseif line:match("^## SavedVariables:") then
            saved = line:match("^## SavedVariables:%s*(%w+)$")
        elseif line ~= "" and line:sub(1,1) ~= "#" then
            assert(line:match("^[%w_]+%.lua$") and not seen[line], line)
            seen[line] = true
            assert(loadfile(dir..line))(name,namespace)
        end
    end
    assert(interface=="30300" and saved==name.."DB" and M.versions[name] and _G[name], "Invalid "..name..".toc")
    M.loaded[name] = true
    M.fire("ADDON_LOADED",name)
end
