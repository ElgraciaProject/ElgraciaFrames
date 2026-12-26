local A = _G[...]
A.version = GetAddOnMetadata(A.name, "Version")
-- The URL is local. Other players can announce only a numeric version.
A.downloadURL = "https://github.com/ElgraciaProject/"..A.name.."/releases/latest/download/"..A.name..".zip"

local function version(value)
    if type(value) ~= "string" or #value > 14 then return end
    local x, y, z = value:match("^(%d+)%.(%d+)%.(%d+)$")
    if not x or #x > 4 or #y > 4 or #z > 4 then return end
    if tostring(tonumber(x)) ~= x or tostring(tonumber(y)) ~= y or tostring(tonumber(z)) ~= z then return end
    return tonumber(x)*100000000 + tonumber(y)*10000 + tonumber(z)
end

local installed = version(A.version)
if not installed then return end
local highest, last = installed, {}
local function joined(channel)
    if channel == "GUILD" then return IsInGuild() end
    if channel == "RAID" then return GetNumRaidMembers() > 0 end
    if channel == "PARTY" then return GetNumRaidMembers() == 0 and GetNumPartyMembers() > 0 end
end

local events = CreateFrame("Frame")
local pending = {}
local function announce(channel, reply)
    if not joined(channel) then return end
    local now = GetTime()
    if last[channel] and now - last[channel] < 120 then
        if reply then
            pending[channel] = last[channel] + 120
            events:Show()
        end
        return
    end
    last[channel], pending[channel] = now, nil
    SendAddonMessage(A.name, A.version, channel)
end

-- Coalesce requests from players who joined during the announcement cooldown.
events:Hide()
events:SetScript("OnUpdate", function(self)
    local now = GetTime()
    for channel, due in pairs(pending) do
        if now >= due then
            pending[channel] = nil
            announce(channel)
        end
    end
    if not next(pending) then self:Hide() end
end)
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("RAID_ROSTER_UPDATE")
events:RegisterEvent("PARTY_MEMBERS_CHANGED")
events:RegisterEvent("CHAT_MSG_ADDON")
events:SetScript("OnEvent", function(_, event, prefix, value, channel)
    if event == "CHAT_MSG_ADDON" then
        if prefix ~= A.name or not joined(channel) then return end
        local n = version(value)
        if not n then return end
        if n >= installed then pending[channel] = nil end
        if n < installed then
            announce(channel, true)
        elseif n > highest then
            if highest == installed then
                A.Print("Другой игрок сообщил о версии "..value..". Введите "..A.command.." и нажмите «Скачать».")
            end
            highest, A.newVersion = n, value
            if A.UpdateNotice then A.UpdateNotice() end
        end
        return
    end
    if event == "PLAYER_GUILD_UPDATE" or event == "PLAYER_ENTERING_WORLD" then announce("GUILD") end
    if event ~= "PLAYER_GUILD_UPDATE" then
        announce(GetNumRaidMembers() > 0 and "RAID" or "PARTY")
    end
end)
