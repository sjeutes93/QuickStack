-- Every language needs the same keys and the same placeholders as English,
-- and every text used in the code has to exist.
local ns, bad = {}, 0
local function fail(...) bad = bad + 1; print("FAIL:", ...) end
local function read(path) local f = assert(io.open(path)); local s = f:read("*a"); f:close(); return s end
local langs = { "enUS", "deDE", "frFR", "esES", "ruRU" }
for _, l in ipairs(langs) do assert(loadfile("../Locales/" .. l .. ".lua"))("QuickStack", ns) end
local en = ns.locales.enUS
local function spec(s)
  local r = {}
  for x in s:gsub("%%%%", ""):gmatch("%%[%d%.]*%a") do r[#r + 1] = x end
  return table.concat(r, ",")
end
for _, l in ipairs(langs) do
  local t = ns.locales[l]
  for k, v in pairs(en) do
    if t[k] == nil then fail(l, "missing", k) elseif spec(v) ~= spec(t[k]) then fail(l, "placeholders", k) end
  end
  for k in pairs(t) do if en[k] == nil then fail(l, "unknown key", k) end end
end
local count = 0
for file in read("../QuickStack.toc"):gmatch("[%w\\_]+%.lua") do
  assert(loadfile("../" .. (file:gsub("\\", "/")))) -- syntax
  for k in read("../" .. file:gsub("\\", "/")):gmatch("[^%w_]L%.([%u_%d]+)") do
    count = count + 1
    if en[k] == nil then fail("undefined text", k, file) end
  end
end
print(string.format("locales: %d uses, %d failed", count, bad))
os.exit(bad == 0 and 0 or 1)
