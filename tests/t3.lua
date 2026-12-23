local here = (arg and arg[0] or ""):match("^(.*)/[^/]*$") or "."
package.path = here.."/?.lua;"..package.path
local M = require("mock")
local ns = M.boot(here.."/..")
local fails, passes = 0, 0
local function check(c, n) if c then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, "\n") end end
local function eq(a, b, n) if a==b then passes=passes+1 else fails=fails+1; io.write("FAIL: ", n, " expected ", tostring(b), " got ", tostring(a), "\n") end end
M.reset(); local items = ns.Items(); wipe(items)
items[1] = { name = "Water", icon = 1, amount = 20, mode = "target" }
items[2] = { name = "Bread", icon = 1, amount = 20, mode = "target" }
items[3] = { name = "Click", icon = 1, amount = 20, mode = "click" }
M.bags[1] = 5; M.bags[2] = 20
-- reminder fires once, ten seconds after entering the world
M.fire("PLAYER_ENTERING_WORLD"); M.fire("PLAYER_ENTERING_WORLD")
local n = 0; for _, t in ipairs(M.timers) do if t.sec == 10 then n = n + 1 end end
eq(n, 1, "reminder scheduled once per session")
M.clearPrint(); M.runTimers()
local text = M.printedText()
check(text:find("Water 5/20", 1, true), "low item listed"); check(not text:find("Bread"), "full item not listed")
check(not text:find("Click"), "click-mode item not listed")
-- nothing low -> silent; setting off -> silent
M.bags[1] = 20; M.clearPrint(); ns.RestockReminder(); eq(M.printedText(), "", "silent when nothing is low")
M.bags[1] = 0; ns.DB.remindRestock = false; ns.RestockReminder(); eq(M.printedText(), "", "silent when switched off")
-- more than five
ns.DB.remindRestock = true; for i = 10, 18 do items[i] = { name = "I"..i, icon = 1, amount = 5, mode = "target" } end
M.clearPrint(); ns.RestockReminder(); check(M.printedText():find("+5", 1, true), "overflow counter")
-- settings page builds and refreshes
local ok, err = pcall(function() ns.ToggleMenu(); if ns.RefreshSettings then ns.RefreshSettings() end end); check(ok, "settings page: "..tostring(err))
io.write(string.format("t3: %d ok, %d failed\n", passes, fails)); os.exit(fails == 0 and 0 or 1)
