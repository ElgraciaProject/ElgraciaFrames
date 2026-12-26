-- Run from the repository root. An optional first argument points to an
-- extracted release folder containing the .toc and its Lua files.
local path, tests = ...
tests = tests or "tests/"
dofile(tests.."mock.lua")
local M = Mock
local name = "ElgraciaFrames"
local frameTest = dofile(tests.."frames.lua")
local playerCast = CreateFrame("StatusBar", "CastingBarFrame", UIParent)
M.loaded.Dominos_Cast, M.loaded.LoseControl = true, true
_G[name.."DB"] = {active="pve",profiles={pve={scale=120,starred="123",ignored={},font=900}}}
M.loadAddon(name,path)
M.fire("PLAYER_LOGIN")
local A = _G[name]
assert(A.active=="pve" and A.db.scale==120 and A.db.ignored=="" and A.db.starred=="123")
A.Switch("standard",true)
A.Refresh()
assert(not A.db.cc, "LoseControl owns the portrait by default")
assert(playerCast:GetNumRegions()==0, "Dominos_Cast owns the player castbar")
frameTest()
dofile(tests.."raid.lua")
local check = dofile(tests.."checks.lua")
local download = check(A, "123")
dofile(tests.."update.lua")
download(A)
print("PASS "..name)
