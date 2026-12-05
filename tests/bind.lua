-- Classification tests: Bind.Classify with mocked item data.
local M = dofile("tests/support/mocks.lua")
M.Install()
local ns = M.Load({ "Bind.lua" })
local Bind, Equal = ns.Bind, M.Equal

local function Link(id) return "|cff1eff00|Hitem:" .. id .. "::::::::60:::::|h[Item " .. id .. "]|h|r" end

local function Classify(item)
    local state, pending = Bind.Classify(item)
    return tostring(state) .. (pending and " pending" or "")
end

-- Bound items.
M.items[Link(1)] = 1
Equal(Classify({ link = Link(1), isBound = true }), "soulbound", "BoP, bound")
M.items[Link(2)] = 2
Equal(Classify({ link = Link(2), isBound = true }), "soulbound", "BoE that was equipped")
M.items[Link(3)] = 4
Equal(Classify({ link = Link(3), isBound = true }), "soulbound", "quest item")
M.items[Link(4)] = 0
Equal(Classify({ link = Link(4), isBound = true }), "soulbound", "bound with no bind type")

-- Unbound, tradeable items.
Equal(Classify({ link = Link(2), isBound = false }), "boe", "BoE, not bound")
M.items[Link(5)] = 3
Equal(Classify({ link = Link(5), isBound = false }), "bou", "BoU, not bound")
Equal(Classify({ link = Link(4), isBound = false }), "nil", "reagent: nothing")

-- Account-bound, whatever isBound says.
M.items[Link(7)] = 7
Equal(Classify({ link = Link(7), isBound = true }), "account", "account bound")
M.items[Link(8)] = 8
Equal(Classify({ link = Link(8), isBound = false }), "account", "bnet account bound")
M.items[Link(9)] = 9
Equal(Classify({ link = Link(9), isBound = false }), "account", "warbound until equipped")

-- Offline (Bagnon cached) items: unknown isBound.
Equal(Classify({ link = Link(1) }), "soulbound", "offline BoP")
Equal(Classify({ link = Link(3) }), "soulbound", "offline quest item")
Equal(Classify({ link = Link(2) }), "nil", "offline BoE: can't tell")
Equal(Classify({ link = Link(4) }), "nil", "offline reagent")

-- Item data not loaded yet: bound is still known; unbound falls back to tooltip data, else pending.
Equal(Classify({ link = Link(50), isBound = true }), "soulbound", "unloaded, bound")
M.tooltips["0:1"] = { lines = { { leftText = "Item 51" }, { leftText = "Binds when equipped" } } }
Equal(Classify({ link = Link(51), isBound = false, bag = 0, slot = 1 }), "boe", "unloaded, tooltip says BoE")
M.tooltips["0:2"] = { lines = { { leftText = "Item 52" }, { leftText = "Account Bound" } } }
Equal(Classify({ link = Link(52), isBound = false, bag = 0, slot = 2 }), "account", "unloaded, tooltip says account")
Equal(Classify({ link = Link(53), isBound = false, bag = 0, slot = 3 }), "nil pending", "unloaded, no tooltip")
Equal(Classify({ link = Link(54) }), "nil pending", "unloaded offline")

-- Once the item loads, the answer is cached per item string (name/colour don't matter).
M.items[Link(53)] = 2
Equal(Classify({ link = Link(53), isBound = false, bag = 0, slot = 3 }), "boe", "loaded later")
M.items[Link(53)] = nil
Equal(Classify({ link = Link(53), isBound = false }), "boe", "cached bind type")
Bind.ClearCache()
Equal(Classify({ link = Link(53), isBound = false }), "nil pending", "cache cleared")

-- Secret values and junk never error.
Equal(Classify({ link = { secret = true }, isBound = true }), "nil", "secret link")
Equal(Classify({ link = Link(1), isBound = { secret = true } }), "soulbound", "secret isBound → unknown → BoP")
Equal(Classify(nil), "nil", "no item")
Equal(Classify({ isBound = true }), "nil", "no link")
M.tooltips["0:4"] = { lines = { { leftText = { secret = true } } } }
Equal(Classify({ link = Link(55), isBound = false, bag = 0, slot = 4 }), "nil pending", "secret tooltip line")

-- No Enum on the client: same numbers.
_G.Enum = nil
local plain = M.Load({ "Bind.lua" })
Equal(tostring(plain.Bind.Classify({ link = Link(2), isBound = false })), "boe", "no Enum")

print("bind: ok")
