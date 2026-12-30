-- QuickStack - Price tracking, price table and tooltip prices
local ADDON, ns = ...
local Age = ns.Age
local BuyAll = ns.BuyAll
local Coins = ns.Coins
local LogError = ns.LogError
local DIALOG_BACKDROP = ns.DIALOG_BACKDROP
local GetItemData = ns.GetItemData
local Items = ns.Items
local L = ns.L
local MAX_VENDORS_PER_ITEM = ns.MAX_VENDORS_PER_ITEM
local Need = ns.Need
local NewButton = ns.NewButton
local NewFrame = ns.NewFrame
local NewIcon = ns.NewIcon
local NewText = ns.NewText
local Print = ns.Print
local QUESTION = ns.QUESTION

----------------------------------------------------------------------
-- Price tracking (recorded whenever a vendor window opens)
----------------------------------------------------------------------
local currentVendor
local currentItems = {} -- itemID -> price per single item at the open vendor
local currentIndex = {} -- itemID -> merchant slot of the open vendor

-- Current clients hide unit names and IDs in some situations. Such values cannot be read or compared.
local function Readable(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function GetVendorInfo()
    local name = Readable(UnitName("npc")) or Readable(UnitName("target"))
    local guid = Readable(UnitGUID("npc"))
    local unknown = not name and not guid -- prices without a vendor are useless
    name = name or "?"
    local npcID
    if guid and strsplit then npcID = select(6, strsplit("-", guid)) end
    local zone = (GetZoneText and GetZoneText()) or ""
    local key = (npcID and npcID ~= "") and npcID or (name .. "@" .. zone)
    return { unknown = unknown, pos = ns.Location(), key = key, name = name, zone = zone }
end

local function RecordPrice(id, vendor, unitPrice, itemName)
    local t = ns.DB.prices[id]
    if not t then t = {}; ns.DB.prices[id] = t end
    local previous = t[vendor.key]
    local history = previous and previous.history or {}
    if previous and #history == 0 then history[1] = previous.p end
    if history[#history] ~= unitPrice then
        history[#history + 1] = unitPrice
        if #history > 12 then table.remove(history, 1) end
    end
    t[vendor.key] = { history = history, pos = vendor.pos, p = unitPrice, v = vendor.name, z = vendor.zone, t = vendor.seen, n = itemName }
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    while count > MAX_VENDORS_PER_ITEM do
        local oldestKey, oldest
        for key, e in pairs(t) do
            if key ~= vendor.key and (not oldest or e.t < oldest) then oldestKey, oldest = key, e.t end
        end
        if not oldestKey then break end
        t[oldestKey] = nil
        count = count - 1
    end
end

function ns.CleanPrices()
    local cutoff = time() - 180 * 86400
    for id, offers in pairs(ns.DB.prices) do
        for key, offer in pairs(offers) do
            if (offer.t or 0) < cutoff then offers[key] = nil end
        end
        if not next(offers) then ns.DB.prices[id] = nil end
    end
end

local function ScanMerchant()
    if not ns.atMerchant or not ns.DB then return end
    local vendor = currentVendor or GetVendorInfo()
    if not vendor.pos and currentVendor then vendor.pos = ns.Location() end
    if not vendor.seen and ns.ReputationHint then
        local ok, rep = pcall(ns.ReputationHint)
        if ok then vendor.rep = rep end
    end
    vendor.seen = vendor.seen or time()
    currentVendor = vendor
    wipe(currentItems)
    wipe(currentIndex)
    local offers = {}
    for i = 1, (GetMerchantNumItems() or 0) do
        local name, price, bundle, stock, hasExtendedCost, purchasable = GetItemData(i)
        local link = GetMerchantItemLink(i)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id and name and price and price > 0 and not hasExtendedCost then
            local unit = price / ((bundle and bundle > 0) and bundle or 1)
            local available = purchasable ~= false and stock ~= 0
            local best = offers[id]
            -- A vendor can list an item more than once. Prefer what is in stock, then the lowest price.
            if not best or (available and not best.available)
                or (available == best.available and unit < best.unit) then
                offers[id] = { index = i, unit = unit, name = name, available = available }
            end
        end
    end
    for id, offer in pairs(offers) do
        currentItems[id], currentIndex[id] = offer.unit, offer.index
        local old = ns.DB.prices[id] and ns.DB.prices[id][vendor.key]
        if not vendor.unknown and (not old or old.p ~= offer.unit or old.t ~= vendor.seen or old.pos ~= vendor.pos) then
            RecordPrice(id, vendor, offer.unit, offer.name)
        end
    end
    if ns.ScanDeals then ns.ScanDeals(vendor) end
end

local function BestElsewhere(id, hereKey)
    local best
    for key, e in pairs(ns.DB.prices[id] or {}) do
        if key ~= hereKey and ns.IsRecentPrice(e) and (not best or e.p < best.p) then best = e end
    end
    return best
end

local function Where(e)
    local name = e.v or "?"
    return e.z and e.z ~= "" and (name .. " (" .. e.z .. ")") or name
end

local function CompareText(id, unit, hereKey, need)
    local best = BestElsewhere(id, hereKey)
    if not best then return L.NO_OTHER end
    local diff = (unit - best.p) / best.p * 100
    if diff >= 1 then
        local saved = (unit - best.p) * math.max(1, need or 1)
        return string.format(L.CHEAPER, math.floor(diff + 0.5), Where(best),
            Coins(best.p), Age(best.t), Coins(saved))
    elseif diff <= -1 then
        return string.format(L.BEST, math.floor(-diff + 0.5), Where(best))
    end
    return L.SAME
end

-- Price table next to the vendor window ------------------------------
local panel
local panelRows = {}
local PANEL_W = 390
local PANEL_ROW_H = 64
local DEAL_HEIGHT = 70
local MAX_PANEL_ROWS = 10

local function BuildPanel()
    panel = NewFrame(MerchantFrame, "QuickStackPricePanel")
    panel:SetWidth(PANEL_W)
    panel:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 0, -22)
    panel:SetBackdrop(DIALOG_BACKDROP)
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 22, -20)
    title:SetText(L.PANEL_TITLE)
    panel.title = title
    panel.cart = NewButton(panel, L.CART, 113, 22)
    panel.cart:SetPoint("TOPRIGHT", -20, -14)
    panel.cart:SetScript("OnClick", ns.OpenCart)
    panel.deals = {}
    for i=1,3 do
        local b = NewButton(panel, "", PANEL_W-40, DEAL_HEIGHT-2)
        b:SetNormalFontObject("GameFontNormalSmall")
        b:SetPoint("TOPLEFT", 20, -44-(i-1)*DEAL_HEIGHT)
        b:SetScript("OnClick", function() ns.OpenDeals(true) end)
        panel.deals[i] = b
    end
    panel.tip = NewButton(panel, "", PANEL_W-40, 42)
    panel.tip:SetPoint("BOTTOMLEFT", 20, 46)
    panel.tip:SetScript("OnClick",function() ns.ShoppingCommand("way") end)
    panel.total = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.total:SetPoint("BOTTOMLEFT", 22, 23)
    panel.buyAll = NewButton(panel, L.BUY_ALL, 120, 22)
    panel.buyAll:SetPoint("BOTTOMRIGHT", -22, 18)
    panel.buyAll:SetScript("OnClick", function() BuyAll() end)
end

local function GetPanelRow(i)
    local row = panelRows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, panel)
    row:SetSize(PANEL_W - 40, PANEL_ROW_H - 4)
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -(44 + (i - 1) * PANEL_ROW_H))
    row.icon = NewIcon(row, 24)
    row.icon:SetPoint("TOPLEFT", 6, -4)
    row.name = NewText(row, "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 1)
    row.name:SetWidth(170)
    row.name:SetWordWrap(false)
    row.price = NewText(row, "GameFontHighlight")
    row.price:SetPoint("TOPRIGHT", 0, -2)
    row.price:SetJustifyH("RIGHT")
    row.info = NewText(row, "GameFontHighlightSmall")
    row.info:SetPoint("TOPLEFT", row, "TOPLEFT", 44, -18)
    row.info:SetWidth(PANEL_W - 40 - 48)
    row.info:SetHeight(26)
    row.info:SetJustifyV("TOP")
    row.info:SetWordWrap(true)
    row.market = NewText(row, "GameFontHighlightSmall")
    row.market:SetPoint("TOPLEFT", 44, -44)
    panelRows[i] = row
    return row
end

local currentTip
ns.RefreshPanel = function()
    if not ns.DB or not ns.atMerchant then return end
    if ns.RefreshCart then ns.RefreshCart() end
    local tip = ns.RouteTip(currentVendor, currentItems)
    currentTip = tip
    if not (ns.DB.showPanel and MerchantFrame) then
        if panel then panel:Hide() end
        return
    end
    local order, total, _, ids, byId = ns.BuildOrder()
    local deals = currentVendor and currentVendor.deals or {}
    local count = math.min(3,#deals)
    if #ids == 0 and count == 0 then
        if panel then panel:Hide() end
        return
    end
    if not panel then BuildPanel() end
    local dark = ns.DB.dark
    panel:SetBackdropColor(dark and .045 or .78, dark and .065 or .68, dark and .09 or .58, .98)
    panel.title:SetText(L.PANEL_TITLE .. (currentVendor.rep and ("  " .. currentVendor.rep) or ""))
    local rowHeight = ns.DB.compact and 32 or PANEL_ROW_H
    local items = Items()
    for i,b in ipairs(panel.deals) do
        local d = deals[i]
        if d then
            b:SetText(ns.DealSummary(d))
            b:Show()
        else b:Hide() end
    end
    local shown = math.min(#ids, MAX_PANEL_ROWS - math.ceil(count*DEAL_HEIGHT/rowHeight))
    local anyNeed = #order > 0
    panel.total:SetText(anyNeed and (L.TOTAL .. " " .. Coins(total)) or "")
    for i = 1, shown do
        local id = ids[i]
        local entry, unit, plan = items[id], currentItems[id], byId[id]
        local row = GetPanelRow(i)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, -(44 + count*DEAL_HEIGHT + (i - 1) * rowHeight))
        row:SetHeight(rowHeight - 4)
        if ns.DB.compact then row.info:Hide(); row.market:Hide()
        else
            row.info:Show()
            row.market:SetText(ns.MarketText(id, unit))
            row.market:Show()
        end
        row.icon:SetTexture(entry.icon or QUESTION)
        row.name:SetText(entry.name or ("Item " .. id))
        if entry.maxPrice and unit > entry.maxPrice then
            row.price:SetText("|cffff6060" .. L.OVER_LIMIT .. "|r")
        elseif plan then
            row.price:SetText(string.format("x%d  %s", plan.amount, Coins(plan.cost)))
        elseif Need(entry, id) > 0 then
            row.price:SetText("|cffffaa00—|r")
        else
            row.price:SetText("|cff40ff40" .. L.OK .. "|r")
        end
        row.info:SetText(CompareText(id, unit, currentVendor and currentVendor.key, plan and plan.amount or 0))
        row:Show()
    end
    for i = shown + 1, #panelRows do panelRows[i]:Hide() end
    if tip then
        panel.tip:SetPoint("BOTTOMLEFT", 20, anyNeed and 46 or 16)
        panel.tip:SetText((tip:gsub(" • ","\n",1)))
        panel.tip:Show()
    else panel.tip:Hide() end
    panel:SetHeight((tip and 46 or 0) + 44 + count*DEAL_HEIGHT + shown * rowHeight + 16 + (anyNeed and 30 or 0))
    if anyNeed then panel.buyAll:Show() else panel.buyAll:Hide() end
    panel:Show()
end

-- One chat line when a listed item is clearly cheaper at another vendor you know
local function CheaperHint()
    if not (ns.DB and ns.DB.hintCheaper and currentVendor) then return end
    local tip = currentTip
    if tip then
        Print(tip)
        if RaidNotice_AddMessage and RaidWarningFrame then
            RaidNotice_AddMessage(RaidWarningFrame,tip,{r=1,g=.82,b=0})
        end
        return
    end
    local found = {}
    for id, e in pairs(Items()) do
        local unit = currentItems[id]
        if unit and not e.skip and Need(e, id) > 0 then
            local best = BestElsewhere(id, currentVendor.key)
            if best then
                local diff = (unit - best.p) / best.p * 100
                if diff >= 15 then
                    found[#found + 1] = { name = e.name or ("Item " .. id), pct = math.floor(diff + 0.5), where = Where(best) }
                end
            end
        end
    end
    if #found == 0 then return end
    table.sort(found, function(a, b) return a.pct > b.pct end)
    local parts = {}
    for i = 1, math.min(3, #found) do
        local f = found[i]
        parts[#parts + 1] = string.format("%s (+%d%%, %s)", f.name, f.pct, f.where)
    end
    Print(string.format(L.CHEAPER_HINT, table.concat(parts, "; ")))
end

-- Price lines in item tooltips ---------------------------------------
local function AddPriceLines(tooltip, id)
    if not (ns.DB and ns.DB.showTooltip and id) then return end
    local t = ns.DB.prices[id]
    if not t then return end
    local list = {}
    for _, e in pairs(t) do list[#list + 1] = e end
    if #list == 0 then return end
    table.sort(list, function(a, b) return a.p < b.p end)
    tooltip:AddLine(" ")
    tooltip:AddLine(L.TT_TITLE, 1, 0.82, 0)
    for i = 1, math.min(4, #list) do
        local e = list[i]
        local left = e.v or "?"
        if e.z and e.z ~= "" then left = left .. " (" .. e.z .. ")" end
        left = left .. "  |cff888888" .. Age(e.t) .. "|r"
        local r, g, b = 0.8, 0.8, 0.8
        if i == 1 then r, g, b = 0.25, 1, 0.25 end
        tooltip:AddDoubleLine(left, Coins(e.p), r, g, b, 1, 1, 1)
    end
    tooltip:Show()
end

local function SafeAddPriceLines(tooltip, id)
    local ok, err = pcall(AddPriceLines, tooltip, id)
    if not ok then LogError(err) end
end

local function HookTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
            if tt ~= GameTooltip or not data then return end
            SafeAddPriceLines(tt, data.id)
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", function(tt)
            local _, link = tt:GetItem()
            local id = link and tonumber(link:match("item:(%d+)"))
            SafeAddPriceLines(tt, id)
        end)
    end
end

local function GetCurrentVendor() return currentVendor end

local function OnMerchantClosed()
    currentVendor, currentTip = nil, nil
    wipe(currentItems)
    wipe(currentIndex)
    if ns.RefreshDeals then ns.RefreshDeals() end
    if panel then panel:Hide() end
end

ns.HookTooltips = HookTooltips
ns.OnMerchantClosed = OnMerchantClosed
ns.ScanMerchant = ScanMerchant
ns.currentIndex = currentIndex
ns.CheaperHint = CheaperHint
ns.GetCurrentVendor = GetCurrentVendor
