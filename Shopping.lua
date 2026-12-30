local _, ns = ...
local L = ns.L
local function position()
    local m = C_Map.GetBestMapForUnit("player")
    local p = m and C_Map.GetPlayerMapPosition(m,"player")
    if p then
        local x, y = p:GetXY()
        if x >= 0 and y >= 0 and x <= 1 and y <= 1 and x + y > 0 then return {m, x, y} end
    end
end
function ns.Location()
    local ok, p = pcall(position)
    if ok then return p end
end

function ns.IsRecentPrice(e)
    return e.t and e.t >= time() - 90 * 86400
end

function ns.Distance(a, b)
    if not a or not b or not C_Map or not C_Map.GetWorldPosFromMapPos or not CreateVector2D then return end
    local function World(pos)
        return C_Map.GetWorldPosFromMapPos(pos[1], CreateVector2D(pos[2], pos[3]))
    end
    local ca, pa = World(a)
    local cb, pb = World(b)
    if not ca or ca ~= cb or not pa or not pb then return end
    local x, y = pa:GetXY()
    local u, v = pb:GetXY()
    return math.sqrt((x-u)^2 + (y-v)^2)
end

function ns.RouteTip(current, prices)
    ns.destination = nil
    if not current or not ns.DB.hintCheaper then return end
    local totals, n = {}, 0
    for id, item in pairs(ns.Items()) do
        local q = ns.Need(item, id)
        if not item.skip and q > 0 and prices[id] then
            n = n + 1
            for key, e in pairs(ns.DB.prices[id] or {}) do
                if key ~= current.key and ns.IsRecentPrice(e) then
                    local a = totals[key] or {cost = 0, save = 0, count = 0, old = e.t, last = e}
                    totals[key] = a
                    a.cost = a.cost + prices[id] * q
                    a.save = a.save + (prices[id] - e.p) * q
                    a.count = a.count + 1
                    a.old = math.min(a.old, e.t)
                    if e.t > a.last.t then a.last = e end
                end
            end
        end
    end
    local best
    for _, a in pairs(totals) do
        if a.save >= 100 and a.save * 10 >= a.cost then
            local ok, yards = pcall(ns.Distance, current.pos, a.last.pos)
            if ok then a.yards = yards end
            -- Savings first. Prefer the shorter trip for equal savings.
            if not best or a.save > best.save or (a.save == best.save and
                (a.yards or math.huge) < (best.yards or math.huge)) then best = a end
        end
    end
    if best then
        ns.destination = best.last
        local distance = ""
        if best.yards then
            local factor = (GetLocale() == "enUS" or GetLocale() == "enGB") and 1 or 0.9144
            distance = " " .. string.format(L.DISTANCE, math.floor(best.yards * factor + .5))
        end
        return string.format("%s (%s) • -%s (%d%%) • %d/%d • %s%s", best.last.v, best.last.z .. distance,
            ns.Coins(math.floor(best.save)), math.floor(100 * best.save / best.cost+.5),
            best.count, n, ns.Age(best.old), best.last.pos and " • /qs way" or "")
    end
end

local function mark()
    local e = ns.destination
    if not e or not e.pos then return ns.Print(L.NO_LOCATION) end
    local m, x, y = e.pos[1], e.pos[2], e.pos[3]
    ns.Print(string.format("%s (%s) %.1f, %.1f", e.v, e.z, x * 100, y * 100))
    if TomTom and TomTom.AddWaypoint then
        local ok, id = pcall(TomTom.AddWaypoint, TomTom, m, x, y, {title = e.v})
        if ok and id then return end
    end
    pcall(function()
        if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(m) then return end
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(m, x, y))
        if C_SuperTrack then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
end

-- True if the options are only quality tiers of one reagent (Retail). Lowest tier comes first.
local function OnlyTiers(options)
    local get = C_TradeSkillUI.GetItemReagentQualityByItemInfo
    if not get then return false end
    local seen = {}
    for _, option in ipairs(options) do
        local tier = option.itemID and get(option.itemID)
        if not tier or seen[tier] then return false end
        seen[tier] = true
    end
    return seen[1] == true
end

local function ingredients(recipe, choice)
    local list = {}
    local function add(id, q)
        assert(id and id > 0 and q > 0)
        list[id] = (list[id] or 0) + q
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
        local s = C_TradeSkillUI.GetRecipeSchematic(recipe, false)
        for _, slot in ipairs(s.reagentSlotSchematics) do
            if slot.required then
                local options = slot.reagents
                local pick = #options == 1 and 1 or choice
                if not pick then
                    if not OnlyTiers(options) then return nil, true end
                    pick = 1
                end
                local reagent = options[pick]
                -- currencies cannot be bought from a list of items
                if reagent.itemID or not reagent.currencyID then add(reagent.itemID, slot.quantityRequired) end
            end
        end
    else
        local i = GetTradeSkillSelectionIndex()
        assert(i and i > 0)
        for j = 1, GetTradeSkillNumReagents(i) do
            local _, _, q = GetTradeSkillReagentInfo(i, j)
            add(tonumber(GetTradeSkillReagentItemLink(i, j):match("item:(%d+)")), q)
        end
    end
    assert(next(list))
    return list
end

function ns.ShoppingCommand(msg)
    if msg == "way" or msg == "weg" then mark(); return true end
    local cmd, args = msg:match("^%s*(%a+)%s*(.*)$")
    if cmd ~= "recipe" and cmd ~= "rezept" then return false end
    local count, id, option = args:match("^(%d+)%s*(%d*)%s*(%d*)%s*$")
    count = tonumber(count)
    if not count or count < 1 or count > ns.MAX_AMOUNT then ns.Print(L.RECIPE_HELP); return true end
    local ok, list, multi = pcall(ingredients, tonumber(id), tonumber(option))
    if multi then
        ns.Print(string.format(L.VARIANTS, count or 1, tonumber(id) or 0))
    elseif not ok or not list then
        ns.Print(L.RECIPE_HELP)
    else
        for _, q in pairs(list) do
            if q * count > ns.MAX_AMOUNT then ns.Print(L.LIMIT .. ns.MAX_AMOUNT); return true end
        end
        for item, q in pairs(list) do
            local entry = ns.AddItem(item, nil, q * count, "target", true)
            entry.amount = math.max(entry.mode == "target" and entry.amount or 0, q * count)
            entry.mode = "target"
        end
        ns.RefreshAll()
        ns.Print(L.IMPORTED_RECIPE)
    end
    return true
end

-- The profession UI is load-on-demand and varies between game clients.
function ns.AttachRecipeButton()
    local retail = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local parent = retail or TradeSkillFrame
    if not parent or parent.quickStackImport then return end
    local button = ns.NewButton(parent, L.REAGENTS, 170, 24)
    parent.quickStackImport = button
    button:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", -8, 0)
    local count = ns.NewInput(parent, 46, 22, true)
    count:SetPoint("RIGHT", button, "LEFT", -8, 0)
    count:SetText("1")
    button:SetScript("OnClick", function()
        local id = ""
        if retail then
            local form = retail.SchematicForm
            local info = form and form.GetRecipeInfo and form:GetRecipeInfo()
            id = info and info.recipeID
            if not id then return ns.Print(L.RECIPE_HELP) end
        end
        ns.ShoppingCommand("recipe " .. count:GetText() .. " " .. id)
    end)
end
