local A, M = ElgraciaFrames, Mock
assert(A.version == M.versions[A.name])
local major, minor = A.version:match("^(%d+)%.(%d+)%.")
local newer = major.."."..(tonumber(minor)+1)..".0"
local latest = major.."."..(tonumber(minor)+10)..".0"
local count = #M.messages
local function receive(v,channel,prefix)
    M.fire("CHAT_MSG_ADDON",prefix or A.name,v,channel or "GUILD","Ирина")
end

M.guild, M.party, M.raid, M.sent = false,0,0,{}
M.now = M.now+121
M.fire("PLAYER_ENTERING_WORLD")
receive(newer)
assert(#M.sent==0 and not A.newVersion)
M.guild,M.party=true,3
M.fire("PLAYER_ENTERING_WORLD")
for i=1,20 do M.fire("PARTY_MEMBERS_CHANGED") end
assert(#M.sent==2 and M.sent[1][3]=="GUILD" and M.sent[2][3]=="PARTY")
assert(M.sent[1][1]==A.name and M.sent[1][2]==A.version)
M.party,M.raid=0,12
M.fire("RAID_ROSTER_UPDATE")
assert(#M.sent==3 and M.sent[3][3]=="RAID")
receive(A.version)
receive("0.0.1")
receive(newer,"PARTY")
receive(newer,"WHISPER")
receive(newer,"GUILD","OtherAddon")
for _,bad in ipairs({"1.5", "10.1.0-beta", "9.0.1|Hspell:17|h", "https://example.org", "9.01.0", "99999.0.0"}) do
    receive(bad)
end
assert(#M.messages==count and #M.sent==3 and not A.newVersion)
receive("0.0.1","RAID")
M.raid=0
M.tick(120.5)
assert(#M.sent==4 and M.sent[4][3]=="GUILD","only reply if still in the channel")
M.raid=12
receive(newer)
receive(newer)
receive(latest,"RAID")
receive(newer)
assert(A.newVersion==latest and #M.messages==count+1)
assert(M.messages[#M.messages]:find(A.command,1,true))
M.now=M.now+121
receive("0.0.1")
receive("0.0.1")
assert(#M.sent==5 and M.sent[5][3]=="GUILD")
