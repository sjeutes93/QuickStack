local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
package.path = here.."/?.lua;"..package.path
local M = require("mock")
local ns = M.boot(here.."/..")
local fails, passes = 0, 0
local function check(cond, name) if cond then passes=passes+1 else fails=fails+1; io.write("FAIL: ", name, "\n") end end
local function eq(a, b, name) if a==b then passes=passes+1 else fails=fails+1; io.write("FAIL: ", name, " expected ", tostring(b), " got ", tostring(a), "\n") end end

local btn = CreateFrame("Button", "MerchantItem1ItemButton"); btn._id = 1
local function click(i) btn._id = i or 1; M.alt = true; btn._scripts.OnClick(btn, "LeftButton"); M.alt = false end
local function items() return ns.Items() end
local function setItem(id, name, amount, mode, extra)
  items()[id] = { name = name, icon = 1, amount = amount, mode = mode or "click" }
  for k, v in pairs(extra or {}) do items()[id][k] = v end
end
local function reset() M.reset(); wipe(items()); ns.DB.confirmGold = 0; ns.DB.checkBags = true; ns.CancelPurchase() end

-- 1: simple click buy, delivered
reset(); setItem(10, "Water", 5)
M.openVendor({ { id = 10, name = "Water", price = 100, stock = -1 } })
click(); eq(#M.bought, 1, "one purchase issued"); eq(M.bought[1].q, 5, "bought amount 5")
M.settle(); eq(M.bags[10], 5, "bags have 5"); eq(M.money, 100000-500, "money spent")
eq(ns.DB.stats.bought[10] and ns.DB.stats.bought[10].qty, 5, "stats recorded")
M.closeVendor()

-- 2: 45 split into stacks 20/20/5, one request in flight at a time
reset(); setItem(11, "Bread", 45)
M.openVendor({ { id = 11, name = "Bread", price = 10 } })
click(); eq(#M.bought, 1, "first chunk only"); eq(M.bought[1].q, 20, "chunk 20")
click(); eq(#M.bought, 1, "second click ignored while queue runs")
M.settle(); eq(#M.bought, 2, "second chunk after confirmation"); eq(M.bought[2].q, 20, "chunk 20 again")
M.settle(); eq(#M.bought, 3, "third chunk"); eq(M.bought[3].q, 5, "chunk 5")
M.settle(); eq(M.bags[11], 45, "all 45 arrived")
M.closeVendor()

-- 3: timeout when nothing arrives
reset(); setItem(12, "Salt", 5); M.deliver = false
M.openVendor({ { id = 12, name = "Salt", price = 10 } })
click(); eq(#M.bought, 1, "request sent"); M.runTimers()
check(M.printedText():find("topped") or M.printedText():find("STOPPED"), "timeout prints stop message")
M.deliver = true; click(); eq(#M.bought, 2, "queue free again after timeout")
M.settle(); M.closeVendor()

-- 4: price changes between chunks -> stop
reset(); setItem(13, "Thread", 40)
M.openVendor({ { id = 13, name = "Thread", price = 10 } })
click(); M.vendor[1].price = 50; M.settle()
eq(#M.bought, 1, "no second chunk after price change")
M.closeVendor()

-- 5: target mode counts bags
reset(); setItem(14, "Vial", 30, "target"); M.bags[14] = 22
M.openVendor({ { id = 14, name = "Vial", price = 5 } })
click(); eq(M.bought[1] and M.bought[1].q, 8, "top up 8 to reach 30")
M.settle(); M.closeVendor()

-- 6: gold limit
reset(); setItem(15, "Pricey", 10); M.money = 350
M.openVendor({ { id = 15, name = "Pricey", price = 100 } })
click(); eq(M.bought[1] and M.bought[1].q, 3, "limited by gold to 3")
M.settle(); M.closeVendor()

-- 7: bundle (price per 5)
reset(); setItem(16, "Arrows", 12); M.maxStack[16] = 200
M.openVendor({ { id = 16, name = "Arrows", price = 50, bundle = 5 } })
click(); eq(M.bought[1] and M.bought[1].q, 10, "only complete bundles (10 of 12)")
M.settle(); eq(M.money, 100000-100, "bundle price 2x50"); M.closeVendor()

-- 8: extended cost / not purchasable are never bought
reset(); setItem(17, "Token", 5)
M.openVendor({ { id = 17, name = "Token", price = 100, extended = true } })
click(); eq(#M.bought, 0, "extended cost not bought"); M.closeVendor()

-- 9: price limit per item
reset(); setItem(18, "Limited", 5, "click", { maxPrice = 50 })
M.openVendor({ { id = 18, name = "Limited", price = 100 } })
click(); eq(#M.bought, 0, "above max price not bought"); M.closeVendor()

-- 10: bag space limits
reset(); setItem(19, "Bulk", 100); M.freeSlots = 2
M.openVendor({ { id = 19, name = "Bulk", price = 1 } })
click(); eq(M.bought[1] and M.bought[1].q, 20, "first chunk 20"); M.settle()
eq(#M.bought, 2, "second chunk"); M.settle(); eq(#M.bought, 2, "stopped at 40 (2 free slots)")
M.closeVendor()

-- 11: buy-all
reset(); setItem(20, "A", 5); setItem(21, "B", 5); M.money = 1000
M.openVendor({ { id = 20, name = "A", price = 100 }, { id = 21, name = "B", price = 100 } })
ns.BuyAll(); M.settle(); M.settle(); M.settle()
eq(M.bags[20], 5, "buy all item A"); eq(M.bags[21], 5, "buy all item B"); eq(M.money, 0, "buy all spent exactly all")
M.closeVendor()

-- 12: confirmation popup + stale offer
reset(); setItem(22, "Costly", 5); ns.DB.confirmGold = 1
M.openVendor({ { id = 22, name = "Costly", price = 40000 } }); M.money = 1000000
click(); check(M.popup, "popup shown for >1g"); eq(#M.bought, 0, "nothing bought before accept")
M.vendor[1].price = 90000
StaticPopupDialogs["QUICKSTACK_CONFIRM"].OnAccept()
eq(#M.bought, 0, "changed offer cancels purchase after accept")
M.vendor[1].price = 40000
click(); StaticPopupDialogs["QUICKSTACK_CONFIRM"].OnAccept(); eq(#M.bought, 1, "unchanged offer is bought")
M.settle(); M.closeVendor()
-- popup closes with vendor
click(); M.openVendor({ { id = 22, name = "Costly", price = 40000 } }); click(); M.closeVendor(); check(M.popup == nil, "popup hidden on close")

-- 13: modifier not held / right button
reset(); setItem(23, "NoClick", 5); M.openVendor({ { id = 23, name = "NoClick", price = 1 } })
btn._id = 1; btn._scripts.OnClick(btn, "LeftButton"); eq(#M.bought, 0, "no modifier, no purchase")
M.alt = true; btn._scripts.OnClick(btn, "RightButton"); M.alt = false; eq(#M.bought, 0, "right click ignored"); M.closeVendor()

-- 14: auto add of unknown item
reset(); M.openVendor({ { id = 24, name = "Unknown", price = 1 } }); click()
check(items()[24], "unknown item auto-added"); eq(M.bought[1] and M.bought[1].q, 20, "unknown item buys a stack of 20"); M.settle(); M.closeVendor()

io.write(string.format("t1: %d ok, %d failed\n", passes, fails))
os.exit(fails == 0 and 0 or 1)
