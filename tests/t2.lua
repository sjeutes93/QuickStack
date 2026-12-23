local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
package.path = here.."/?.lua;"..package.path
local M = require("mock")
local ns = M.boot(here.."/..")
local fails, passes = 0, 0
local function check(c, n) if c then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, "\n") end end
local function eq(a, b, n) if a==b then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, " expected ", tostring(b), " got ", tostring(a), "\n") end end
local btn = CreateFrame("Button", "MerchantItem1ItemButton"); btn._id = 1
local function click() M.alt = true; btn._scripts.OnClick(btn, "LeftButton"); M.alt = false end
local function reset() M.reset(); wipe(ns.Items()); ns.DB.confirmGold = 0 end

-- partial delivery stops the queue and records only what arrived
reset(); ns.Items()[30] = { name = "Part", icon = 1, amount = 5, mode = "click" }
M.openVendor({ { id = 30, name = "Part", price = 10 } })
M.partial = true; click(); M.settle()
eq(M.bags[30], 2, "partial: 2 arrived"); eq(ns.DB.stats.bought[30].qty, 2, "partial: stats count 2")
check(M.printedText():find("topped"), "partial: stop message"); M.closeVendor()

-- money changes by something else must not be counted as a purchase
reset(); ns.Items()[31] = { name = "Other", icon = 1, amount = 5, mode = "click" }
M.openVendor({ { id = 31, name = "Other", price = 10 } })
click(); M.money = M.money + 12345; M.bags[999] = 3; M.settle()
check(M.printedText():find("topped") or (M.bags[31] == 5), "foreign changes: handled")
M.closeVendor()

-- prices tracked per vendor, prune of old data
reset(); M.npcID = 2001
M.openVendor({ { id = 40, name = "Wine", price = 200 } }); M.closeVendor()
M.npcID = 2002; M.pos = { map = 85, x = 0.2, y = 0.3 }
M.openVendor({ { id = 40, name = "Wine", price = 100 } }); M.closeVendor()
local n = 0; for _ in pairs(ns.DB.prices[40]) do n = n + 1 end
eq(n, 2, "two vendors recorded for item 40")
ns.DB.prices[40]["2001"].t = M.now - 200 * 86400
ns.CleanPrices(); n = 0; for _ in pairs(ns.DB.prices[40]) do n = n + 1 end
eq(n, 1, "180-day-old quote removed")
ns.DB.prices[40]["2002"].t = M.now - 200 * 86400; ns.CleanPrices()
eq(ns.DB.prices[40], nil, "empty item table removed")

-- route tip and waypoint
reset(); M.npcID = 2001; M.pos = { map = 84, x = 0.5, y = 0.5 }
M.openVendor({ { id = 41, name = "Flour", price = 300 } }); M.closeVendor()
M.npcID = 2002; M.pos = { map = 84, x = 0.6, y = 0.5 }
M.openVendor({ { id = 41, name = "Flour", price = 100 } }); M.closeVendor()
ns.Items()[41] = { name = "Flour", icon = 1, amount = 20, mode = "click" }
M.npcID = 2001; M.pos = { map = 84, x = 0.5, y = 0.5 }
M.clearPrint(); M.openVendor({ { id = 41, name = "Flour", price = 300 } })
check(ns.destination ~= nil, "route tip found a cheaper vendor")
check(M.printedText():find("Flour") or M.printedText() ~= "" , "tip printed something")
M.clearPrint(); SlashCmdList.QUICKSTACK("way")
check(M.printedText():find("60.0, 50.0", 1, true), "waypoint prints coordinates")
M.closeVendor()
ns.destination = nil; M.clearPrint(); SlashCmdList.QUICKSTACK("way"); check(M.printedText() ~= "", "way without target gives a message")

-- recipe command (retail schematic)
reset()
C_TradeSkillUI = { GetRecipeSchematic = function(id)
  return { reagentSlotSchematics = {
    { required = true, quantityRequired = 2, reagents = { { itemID = 50 } } },
    { required = true, quantityRequired = 1, reagents = { { itemID = 51 }, { itemID = 52 } } },
    { required = false, quantityRequired = 1, reagents = { { itemID = 53 } } } } } end }
M.clearPrint(); SlashCmdList.QUICKSTACK("recipe 10 777")
eq(ns.Items()[50], nil, "multi-choice slot: nothing added without choice")
SlashCmdList.QUICKSTACK("recipe 10 777 2")
eq(ns.Items()[50] and ns.Items()[50].amount, 20, "recipe: 2 x 10 of item 50")
eq(ns.Items()[52] and ns.Items()[52].amount, 10, "recipe: chosen variant 52")
eq(ns.Items()[50].mode, "target", "recipe: target mode"); eq(ns.Items()[53], nil, "optional slot ignored")
SlashCmdList.QUICKSTACK("recipe 10 777 2"); eq(ns.Items()[50].amount, 20, "recipe twice does not stack up")
SlashCmdList.QUICKSTACK("recipe 0 777"); SlashCmdList.QUICKSTACK("recipe abc"); SlashCmdList.QUICKSTACK("recipe 5 99999999999999")
C_TradeSkillUI = nil

-- update notification
reset(); ns.DB.newestSeen = nil
ns.OnRemoteVersion("V:|cffff0000evil|r", "GUILD", "A"); eq(ns.DB.newestSeen, nil, "evil version ignored")
ns.OnRemoteVersion("V:1.13.0", "GUILD", "A"); eq(ns.DB.newestSeen, "1.13.0", "newer version accepted")
ns.OnRemoteVersion("V:1.12.5", "GUILD", "B"); eq(ns.DB.newestSeen, "1.13.0", "older newer-version keeps best")
ns.OnRemoteVersion(string.rep("9", 100), "GUILD", "C")

-- slash commands and menu
SlashCmdList.QUICKSTACK("ctrl"); eq(ns.DB.modifier, "ctrl", "modifier set"); SlashCmdList.QUICKSTACK("alt")
local ok, err = pcall(SlashCmdList.QUICKSTACK, ""); check(ok, "menu opens: "..tostring(err))
ok, err = pcall(SlashCmdList.QUICKSTACK, "options"); check(ok, "options: "..tostring(err))

io.write(string.format("t2: %d ok, %d failed\n", passes, fails))
os.exit(fails == 0 and 0 or 1)
