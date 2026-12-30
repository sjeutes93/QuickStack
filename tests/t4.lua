-- Regression tests for the 1.15.0 review
local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
package.path = here.."/?.lua;"..package.path
local M = require("mock")
local ns = M.boot(here.."/..")
local fails, passes = 0, 0
local function check(c, n) if c then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, "\n") end end
local function eq(a, b, n) if a==b then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, " expected ", tostring(b), " got ", tostring(a), "\n") end end
local btn = CreateFrame("Button", "MerchantItem1ItemButton"); btn._id = 1
local function click(i) btn._id = i or 1; M.alt = true; btn._scripts.OnClick(btn, "LeftButton"); M.alt = false end
local function item(id, amount, mode, extra)
  local e = { name = "Item"..id, icon = 1, amount = amount, mode = mode or "click" }
  for k, v in pairs(extra or {}) do e[k] = v end
  ns.Items()[id] = e; return e
end
local function reset() M.closeVendor(); M.runTimers(); M.runTimers(); M.reset(); wipe(ns.Items()); wipe(ns.DB.prices); wipe(ns.DB.stats.bought); wipe(ns.DB.stats.sold); ns.DB.confirmGold = 0; ns.DB.budget = 0 end
local function section(name, fn) local ok, err = pcall(fn); if not ok then fails = fails + 1; io.write("ERROR in ", name, ": ", tostring(err), "\n") end end

section("same item listed twice", function()
  reset(); item(60, 5); M.npcID = 3001
  M.openVendor({ { id=60, name="Dup", price=10 }, { id=60, name="Dup", price=100, bundle=5 } })
  for _ = 1, 4 do M.fire("MERCHANT_UPDATE"); M.runTimers() end
  local e = ns.DB.prices[60]["3001"]
  eq(e.p, 10, "duplicate listing: cheapest price recorded"); eq(#e.history, 1, "duplicate listing: no fake price changes")
  eq(ns.currentIndex[60], 1, "duplicate listing: buy all uses the cheap slot")
end)

section("suggested amount", function()
  reset(); item(61, 45)
  M.openVendor({ { id=61, name="Bread", price=1 } }); click(); M.settle(); M.settle(); M.settle()
  eq(M.bags[61], 45, "45 bought"); ns.Items()[61] = nil
  eq(ns.Suggestions()[1].amount, 45, "suggestion uses the whole order, not the last stack")
end)

section("popup cannot open", function()
  reset(); item(62, 5); ns.DB.confirmGold = 1; M.money = 9999999; M.noPopup = true
  M.openVendor({ { id=62, name="Costly", price=40000 } }); click()
  M.noPopup = nil; click(); check(M.popup, "buying is not blocked after a popup failed to open")
end)

section("sale while buying", function()
  -- plain sale right after a purchase, within the same check interval
  reset(); item(63, 5); M.bags[900] = 10; M.sell[900] = 50
  M.openVendor({ { id=63, name="Water", price=60 } })
  click(); M.settle(); M.bags[900] = nil; M.money = M.money + 500; M.fire("BAG_UPDATE_DELAYED"); M.runTimers(); M.runTimers()
  eq(ns.DB.stats.sold[900] and ns.DB.stats.sold[900].earned, 500, "sale next to a purchase is counted")
  eq(ns.DB.stats.sold[63], nil, "purchase is not counted as a sale")
  -- money that arrives after leaving the vendor is no sale
  M.bags[901] = 1; M.sell[901] = 70; M.closeVendor(); M.openVendor({}); M.closeVendor()
  M.bags[901] = nil; M.money = M.money + 70; M.closeVendor()
  eq(ns.DB.stats.sold[901], nil, "second close event does not invent a sale")
end)

section("reagent bag", function()
  reset(); item(64, 40); M.freeSlots = 1; M.reagentSlots = 3
  M.openVendor({ { id=64, name="Food", price=1 } })
  local plans = ns.BuildOrder(); eq(plans[1].amount, 20, "reagent bag is not counted for normal items")
  M.reagent[64] = true; plans = ns.BuildOrder(); eq(plans[1].amount, 40, "reagent bag is counted for reagents")
end)

section("recipes", function()
  reset()
  C_TradeSkillUI = { GetItemReagentQualityByItemInfo = function(id) return ({ [71]=1, [72]=2 })[id] end,
    GetRecipeSchematic = function() return { reagentSlotSchematics = {
      { required=true, quantityRequired=3, reagents={ { itemID=71 }, { itemID=72 } } },
      { required=true, quantityRequired=9, reagents={ { currencyID=5 } } },
      { required=true, quantityRequired=1, reagents={ { itemID=73 } } } } } end }
  SlashCmdList.QUICKSTACK("recipe 2 5")
  eq(ns.Items()[71] and ns.Items()[71].amount, 6, "quality tiers: lowest tier without asking")
  eq(ns.Items()[73] and ns.Items()[73].amount, 2, "currency reagent does not break the import")
  wipe(ns.Items()); SlashCmdList.QUICKSTACK("recipe 2 5 2"); eq(ns.Items()[72] and ns.Items()[72].amount, 6, "explicit tier is respected")
  C_TradeSkillUI = nil
end)

section("versions", function()
  reset(); ns.DB.newestSeen = nil
  M.fire("CHAT_MSG_ADDON", "QuickStack", "V:9999.0.0", "GUILD", "Troll"); eq(ns.DB.newestSeen, nil, "absurd version ignored")
  M.fire("CHAT_MSG_ADDON", "QuickStack", "V:v2.0.0", "GUILD", "Friend"); eq(ns.DB.newestSeen, "v2.0.0", "next major version accepted")
  ns.DB.newestSeen = nil
  -- group finder raid: there is only an instance group, RAID would raise a chat error
  LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
  IsInGuild = function() return false end
  IsInGroup = function(c) return c ~= 1 end; IsInRaid = function(c) return c ~= 1 end
  M.now = M.now + 100; M.sent = {}; ns.BroadcastVersion()
  eq(#M.sent, 1, "instance group: one message"); eq(M.sent[1] and M.sent[1].channel, "INSTANCE_CHAT", "instance group: right channel")
  IsInGroup, IsInRaid, IsInGuild = nil, nil, nil
end)

section("errors", function()
  wipe(ns.DB.errors); ns.LogError("other"); for _ = 1, 20 do ns.LogError("same") end
  eq(#ns.DB.errors, 2, "repeated errors stored once"); eq(ns.DB.errors[2].n, 20, "with a counter")
end)

section("restricted unit names", function()
  reset(); local secret = {}; issecretvalue = function(v) return v == secret end
  local n, g = UnitName, UnitGUID; UnitName = function(u) if u == "player" then return n(u) end return secret end; UnitGUID = function() return secret end
  M.openVendor({ { id=65, name="X", price=1 } })
  eq(ns.currentIndex[65], 1, "vendor still usable"); eq(ns.DB.prices[65], nil, "no price stored for an unknown vendor")
  M.closeVendor(); UnitName, UnitGUID, issecretvalue = n, g, nil
end)

section("config", function()
  reset(); item(66, 7, "target", { auto = true, favorite = true })
  ns.DB.minimap = { minimapPos = 77 }; ns.DB.remindRestock = false
  local text = ns.ExportConfig(); local data = ns.ReadConfig(text)
  check(data, "export can be read back"); eq(data.settings.minimapAngle, 77, "LibDBIcon position exported"); eq(data.settings.remindRestock, false, "reminder setting exported")
  eq(data.profiles.Default.items[66].amount, 7, "items exported"); ns.DB.minimap = nil; ns.DB.remindRestock = true
  local old = "QSC1:111111001100:alt:0:0:100:spent:215:44656661756c74;P:44656661756c74;I:66:7:1:0:0:0:0;END"
  data = ns.ReadConfig(old); check(data, "1.13 export still readable")
  eq(data and data.settings.remindRestock, true, "missing setting falls back to its default"); eq(data and data.settings.highCut, false, "missing fee setting falls back")
end)

section("menu pages", function()
  reset(); item(67, 30, "target", { auto = true }); item(68, 5)
  Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() return 5000 end, GetAuctionAgeByItemID = function() return 0 end } },
    Database = { GetPriceHistory = function() return { { available = 3 } } end } }
  M.openVendor({ { id=67, name="Vial", price=100 }, { id=68, name="Thread", price=40, bundle=5 } })
  check(#ns.GetCurrentVendor().deals > 0, "resale tip found")
  ns.OpenDeals(true); ns.OpenCart(); ns.OpenDeals()
  M.closeVendor(); ns.OpenCart(); SlashCmdList.QUICKSTACK(" CART "); eq(ns.menu.currentTab, "cart", "command with spaces")
  SlashCmdList.QUICKSTACK("ah "); eq(ns.menu.currentTab, "deals", "ah with a trailing space")
  Auctionator = nil
end)

io.write(string.format("t4: %d ok, %d failed\n", passes, fails)); os.exit(fails == 0 and 0 or 1)
