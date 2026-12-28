local addon, ns = ...
local L = ns.L

function ns.Market(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, p = pcall(api.GetAuctionPriceByItemID, addon, id)
        if ok and type(p) == "number" and p > 0 then return p, "Auctionator" end
    end
    if TSM_API and TSM_API.GetCustomPriceValue then
        local ok, p = pcall(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. id)
        if ok and type(p) == "number" and p > 0 then return p, "TSM DBMarket" end
    end
end

function ns.MarketText(id, price)
    local p, source = ns.Market(id)
    if not p then return "" end
    return (p < price and "|cff63dd96" or "|cffcccccc") .. source .. " " .. ns.Coins(p) .. "|r"
end

function ns.SpecKey()
    local get = GetSpecialization or (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization)
    local spec = get and get()
    if not spec and GetActiveTalentGroup then spec = GetActiveTalentGroup() end
    if spec and spec > 0 then return ns.CharKey() .. "#" .. spec end
end

function ns.SwitchSpec()
    if not ns.DB then return end
    local key = ns.SpecKey()
    local name = key and ns.DB.specs[key]
    if name and ns.DB.profiles[name] and ns.ProfileName() ~= name then
        ns.DB.chars[ns.CharKey()] = name
        ns.RefreshAll()
    end
end

-- Pick the cheapest observed offer for each item, then visit nearby stops first.
function ns.Route()
    local groups, route = {}, {}
    for id, item in pairs(ns.Items()) do
        local q = ns.Need(item, id)
        if q > 0 and not item.skip then
            local best, vendor
            for key, e in pairs(ns.DB.prices[id] or {}) do
                if ns.IsRecentPrice(e) and (not item.maxPrice or e.p <= item.maxPrice)
                    and (not best or e.p < best.p or (e.p == best.p and e.t > best.t)) then
                    best, vendor = e, key
                end
            end
            local k = vendor or false
            local group = groups[k] or { offer = best, names = {}, cost = 0 }
            groups[k] = group
            group.names[#group.names + 1] = item.name .. " ×" .. q
            if best then group.cost = group.cost + best.p * q end
        end
    end
    local pos = ns.Location()
    while next(groups) ~= nil do
        local key, nearest, distance
        for k, g in pairs(groups) do
            local ok, d = pcall(ns.Distance, pos, g.offer and g.offer.pos)
            d = ok and d or math.huge
            if not nearest or (g.offer and not nearest.offer) or d < distance or
                (d == distance and g.offer and nearest.offer and g.offer.v < nearest.offer.v) then
                key, nearest, distance = k, g, d
            end
        end
        table.sort(nearest.names)
        route[#route + 1] = nearest
        pos = nearest.offer and nearest.offer.pos or pos
        groups[key] = nil
    end
    return route
end

function ns.Dashboard(tt)
    local total, ready, cost, unknown = 0, 0, 0, 0
    for id, item in pairs(ns.Items()) do
        if item.mode == "target" then
            local q = ns.Need(item, id)
            total = total + 1
            if q == 0 then ready = ready + 1 else
                local low
                for _, e in pairs(ns.DB.prices[id] or {}) do
                    if ns.IsRecentPrice(e) and (not low or e.p < low) then low = e.p end
                end
                if low then cost = cost + low * q else unknown = unknown + 1 end
            end
        end
    end
    if total > 0 then
        tt:AddDoubleLine(L.TOP_UP, ready .. "/" .. total, 1,.8,.2, .5,1,.6)
        tt:AddDoubleLine(L.TOTAL, "~" .. ns.Coins(cost) .. (unknown > 0 and " + ?" or ""), 1,.8,.2, 1,1,1)
    end
end

function ns.Suggestions()
    local list = {}
    for id, e in pairs(ns.DB.stats.bought) do
        if not ns.Items()[id] and e.qty > 0 then
            list[#list + 1] = { id = id, name = e.name or ns.GetName(id), qty = e.qty,
                amount = math.min(ns.MAX_AMOUNT, e.lastAmount or math.min(20, e.qty)), last = e.last or 0 }
        end
    end
    table.sort(list, function(a,b)
        if a.last ~= b.last then return a.last > b.last end
        return a.qty > b.qty
    end)
    return list
end

function ns.Theme()
    if not ns.menu then return end
    if ns.DB.dark then
        ns.menu:SetBackdropColor(.045,.065,.09,1)
        ns.menu:SetBackdropBorderColor(.36,.52,.65,1)
    else
        ns.menu:SetBackdropColor(.78,.68,.58,.97)
        ns.menu:SetBackdropBorderColor(1,.86,.58,1)
    end
end

function ns.BuildCartPage(page)
    local mode, rows = 1, {}
    local function button(parent, text, x, y, w, fn)
        local b = ns.NewButton(parent, text, w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetScript("OnClick", fn)
        return b
    end
    local tabs = {}
    for i, label in ipairs({L.CART, L.SUGGEST, L.ROUTE}) do
        tabs[i] = button(page, label, (i-1)*184, 0, 179, function()
            mode = i
            ns.RefreshCart()
        end)
    end
    ns.ResetCartTab = function() mode = 1 end
    local budget = ns.NewInput(page, 62, 22, true)
    budget:SetPoint("TOPLEFT", 6, -34)
    local label = ns.NewText(page)
    label:SetPoint("LEFT", budget, "RIGHT", 7, 0)
    label:SetText(L.BUDGET)
    budget:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    budget:SetScript("OnEditFocusLost", function(self)
        local n = tonumber(self:GetText())
        if n and n >= 0 and n <= 99999 then ns.DB.budget = math.floor(n) end
        self:SetText(tostring(ns.DB.budget))
        ns.RefreshPanel()
        ns.RefreshCart()
    end)
    local compact = ns.NewCheck(page, L.COMPACT, function() return ns.DB.compact end,
        function(v) ns.DB.compact = v; ns.RefreshPanel() end)
    compact:SetPoint("TOPLEFT", 305, -32)
    local dark = ns.NewCheck(page, L.DARK, function() return ns.DB.dark end,
        function(v) ns.DB.dark = v; ns.Theme() end)
    dark:SetPoint("TOPLEFT", 435, -32)
    local hint = ns.NewText(page,"GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 0, -66)
    hint:SetWidth(545)
    local scroll = ns.NewScroll(page, 550, 344)
    scroll:SetPoint("TOPLEFT", 0, -102)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(546, 1)
    scroll:SetScrollChild(content)
    local total = ns.NewText(page,"GameFontNormal")
    total:SetPoint("TOPLEFT", 0, -467)
    local buy = button(page, L.BUY_ALL, 376, -460, 166, function() ns.BuyAll() end)

    local function makeRow()
        local r = ns.NewFrame(content)
        r:SetSize(544, 64)
        ns.Box(r)
        r.icon = ns.NewIcon(r, 36)
        r.icon:SetPoint("TOPLEFT", 12, -13)
        r.title = ns.NewText(r, "GameFontNormal")
        r.title:SetPoint("TOPLEFT", 60, -10)
        r.title:SetWordWrap(false)
        r.detail = ns.NewText(r, "GameFontHighlightSmall")
        r.detail:SetPoint("TOPLEFT", 60, -30)
        r.detail:SetWidth(470)
        r.detail:SetWordWrap(true)
        r.action = button(r, "", 410, -5, 125, function()
            if mode == 1 then
                r.item.skip = not r.item.skip
            elseif mode == 2 then
                ns.AddItem(r.data.id, nil, r.data.amount, "target")
            elseif r.data.offer then
                ns.destination = r.data.offer
                ns.ShoppingCommand("way")
                return
            end
            ns.RefreshAll()
        end)
        r.star = button(r, "*", 278, -5, 36, function()
            r.item.favorite = not r.item.favorite
            ns.RefreshAll()
        end)
        r.auto = button(r, "Auto", 316, -5, 92, function()
            if r.item.mode ~= "target" then ns.Print(L.AUTO_HINT); return end
            r.item.auto = not r.item.auto
            ns.RefreshCart()
        end)
        return r
    end

    ns.RefreshCart = function()
        if not page:IsShown() then return end
        for i,b in ipairs(tabs) do ns.SetSelected(b, i == mode) end
        compact:Refresh()
        dark:Refresh()
        if not budget.HasFocus or not budget:HasFocus() then budget:SetText(tostring(ns.DB.budget)) end
        local list, sum, plans = {}, 0, {}
        if mode == 1 then
            hint:SetText(L.AUTO_HINT)
            if ns.atMerchant then local _, cost, _, _, map = ns.BuildOrder(); sum, plans = cost, map end
            for id, item in pairs(ns.Items()) do list[#list+1] = {id=id, item=item} end
            table.sort(list, function(a,b)
                if (not not a.item.favorite) ~= (not not b.item.favorite) then return a.item.favorite end
                return a.item.name < b.item.name
            end)
        elseif mode == 2 then list = ns.Suggestions(); hint:SetText(L.SUGGEST_HINT)
        else list = ns.Route(); hint:SetText(L.ROUTE_HINT) end
        local y = 0
        for i, data in ipairs(list) do
            local r = rows[i] or makeRow()
            rows[i], r.data, r.item = r, data, data.item
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r.title:SetWidth(mode == 1 and 210 or 342)
            r.icon:SetTexture(data.id and ns.GetIcon(data.id) or "Interface\\Icons\\INV_Misc_Map_01")
            r.star:Hide(); r.auto:Hide(); r.action:Show()
            local height = 64
            if mode == 1 then
                local e, p = data.item, plans[data.id]
                r.title:SetText(e.name)
                r.star:Show()
                r.star:SetText(e.favorite and "|cffffcc00*|r" or "-")
                ns.SetSelected(r.star, e.favorite)
                if e.mode == "target" then
                    r.auto:Show()
                    r.auto:SetText(e.auto and "Auto +" or "Auto -")
                    ns.SetSelected(r.auto, e.auto)
                end
                r.action:SetText(e.skip and "[  ] " .. L.CART or "[x] " .. L.CART)
                r.detail:SetText((e.mode == "target" and L.TOP_UP or L.PER_CLICK) .. " " .. e.amount ..
                    "   |cff88ddaa" .. (p and ("×" .. p.amount .. "  " .. ns.Coins(p.cost)) or "—") .. "|r")
            elseif mode == 2 then
                r.title:SetText(data.name)
                r.action:SetText("+ " .. data.amount)
                r.detail:SetText(L.BOUGHT_LINE:format(data.qty, ns.Coins(ns.DB.stats.bought[data.id].spent)))
            else
                local e = data.offer
                r.title:SetText(e and (i .. ". " .. e.v .. " (" .. (e.z or "") .. ")") or L.NO_LOCATION)
                r.action:SetText("/qs way")
                if not e or not e.pos then r.action:Hide() end
                r.detail:SetText(table.concat(data.names, ", ") .. (e and ("  ~" .. ns.Coins(data.cost)) or ""))
                if r.detail.GetStringHeight then height = math.max(64, 42 + r.detail:GetStringHeight()) end
            end
            r:SetHeight(height); r:Show()
            y = y + height + 4
        end
        for i=#list+1,#rows do rows[i]:Hide() end
        content:SetHeight(math.max(1,y))
        total:SetText(mode == 1 and (L.TOTAL .. " " .. ns.Coins(sum) ..
            (ns.DB.budget > 0 and ("   /   " .. ns.Coins(ns.Remaining())) or "")) or "")
        if mode == 1 and sum > 0 then buy:Show() else buy:Hide() end
    end
end

-- Estimate only. The merchant's actual coin price always wins.
function ns.ReputationHint()
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local tip = C_TooltipInfo.GetUnit("npc")
        for i,line in ipairs(tip and tip.lines or {}) do
            if i > 1 and line.leftText then lines[line.leftText] = true end
        end
    elseif GameTooltip and GameTooltip.GetUnit and GameTooltip.NumLines then
        local _,unit = GameTooltip:GetUnit()
        if not unit or not UnitIsUnit(unit, "npc") then return end
        for i=2,GameTooltip:NumLines() do
            local line = _G["GameTooltipTextLeft"..i]
            if line and line:GetText() then lines[line:GetText()] = true end
        end
    end
    if not next(lines) then return end
    local count = C_Reputation and C_Reputation.GetNumFactions or GetNumFactions
    for i=1,(count and count() or 0) do
        local name,rank
        if C_Reputation and C_Reputation.GetFactionDataByIndex then
            local data = C_Reputation.GetFactionDataByIndex(i)
            if data then name,rank = data.name,data.reaction end
        elseif GetFactionInfo then
            local n,_,r = GetFactionInfo(i)
            name,rank = n,r
        end
        if lines[name] and rank and rank >= 5 and rank <= 8 then
            local pct = (rank - 4) * 5
            if WOW_PROJECT_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC then
                pct = rank >= 6 and 10 or 0
            end
            if pct > 0 then return L.REP .. " ~" .. pct .. "%" end
        end
    end
end
