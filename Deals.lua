local addon, ns = ...
local L, coins = ns.L, ns.Coins
local function optional(fn, ...)
    if not fn then return end
    local ok, n = pcall(fn, ...)
    if ok and type(n) == "number" and n >= 0 and n < math.huge then return n end
end

local function quote(id)
    local price, source = ns.Market(id)
    if not price or not (price > 0 and price < math.huge) then return end
    local age
    if source == "Auctionator" then
        age = optional(Auctionator.API.v1.GetAuctionAgeByItemID, addon, id)
    end
    local rate = optional(TSM_API and TSM_API.GetCustomPriceValue, "1000 * dbregionsalerate", "i:" .. id)
    if rate then rate = rate / 1000 end
    if rate and rate > 1 then rate = nil end
    return {price=price, source=source, age=age, rate=rate}
end

local function deal(id, key, e, q)
    if not q or not e.trade or not e.bundle then return end
    local cost = math.floor(e.p * e.bundle + .5)
    local gross = q.price * e.bundle
    local profit = math.floor(gross * .95) - cost
    if cost <= 0 or profit <= 0 or profit < (ns.DB.minProfit or 0) * 10000 then return end
    local pct = profit / cost * 100
    local color = "|cffffcc44"
    if (q.age and q.age > 1) or (q.rate and q.rate < .05) or pct < 10 then
        color = "|cffff7766"
    elseif q.age and pct >= 30 then color = "|cff62ee95" end
    return {id=id, key=key, offer=e, q=q, cost=cost, gross=gross, profit=profit, pct=pct, color=color}
end

local function higher(a,b)
    if a.profit ~= b.profit then return a.profit > b.profit end
    if a.id ~= b.id then return a.id < b.id end
    return tostring(a.key) < tostring(b.key)
end

local function tradable(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not info then return false end
    local name, _, quality, _, _, _, _, _, _, _, _, class, _, bind = info(id)
    if not name then return nil end
    return quality ~= 7 and class ~= 12 and class ~= 18 and (bind == 0 or bind == 2 or bind == 3)
end

function ns.ScanDeals(vendor)
    local list = {}
    -- Keep the price history, but retire tips for stock no longer offered.
    for _,offers in pairs(ns.DB.prices) do
        local old = offers[vendor.key]
        if old then old.trade = false end
    end
    vendor.waiting = {}
    for id, index in pairs(ns.currentIndex) do
        local e = ns.DB.prices[id] and ns.DB.prices[id][vendor.key]
        if e then
            local _, _, bundle, stock, _, canBuy = ns.GetItemData(index)
            e.bundle = math.max(1, bundle or 1)
            if canBuy ~= false and stock ~= 0 then
                local eligible = tradable(id)
                if eligible == nil then vendor.waiting[id] = true end
                e.trade = eligible == true
                if e.trade then
                    local d = deal(id, vendor.key, e, quote(id))
                    if d then list[#list+1] = d end
                end
            end
        end
    end
    table.sort(list, higher)
    vendor.deals = list
    if ns.RefreshDeals then ns.RefreshDeals() end
end

local function history(currentOnly)
    local list, vendor = {}, ns.GetCurrentVendor()
    if vendor and ns.atMerchant then
        for _,d in ipairs(vendor.deals or {}) do list[#list+1] = d end
    end
    if currentOnly and vendor then return list end
    for id, offers in pairs(ns.DB.prices) do
        local q
        for key,e in pairs(offers) do
            if (not vendor or vendor.key ~= key) and e.trade and ns.IsRecentPrice(e) then
                if q == nil then q = quote(id) or false end
                local d = deal(id,key,e,q)
                if d then list[#list+1] = d end
            end
        end
    end
    table.sort(list,higher)
    return list
end

function ns.ValidDeal(d)
    local vendor = ns.GetCurrentVendor()
    local index = ns.currentIndex[d.id]
    if not ns.atMerchant or not vendor or vendor.key ~= d.key or not index or not tradable(d.id) then return end
    local _, price, bundle, stock, extended, allowed = ns.GetItemData(index)
    if extended or allowed == false or stock == 0 or price ~= d.cost or (bundle or 1) ~= d.offer.bundle then return end
    local now = deal(d.id,d.key,d.offer,quote(d.id))
    if now and now.profit >= d.profit then return index end
end

local function ageText(q)
    if not q.age then return L.AGE_UNKNOWN end
    return (q.age > 1 and "|cffff7766! " or "") .. math.floor(q.age) .. "d|r"
end

function ns.DealTitle(d)
    return d.color .. "+" .. coins(d.profit) .. string.format(" (%.0f%%)|r",d.pct)
end

function ns.BuildDeals(page)
    local function label(parent,x,y,w,font)
        local t=ns.NewText(parent,font or "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT",x,y)
        t:SetWidth(w)
        t:SetWordWrap(false)
        return t
    end
    local function button(parent,x,y,w,title,click)
        local b=ns.NewButton(parent,title,w,23)
        b:SetPoint("TOPLEFT",x,y)
        b:SetScript("OnClick",click)
        return b
    end
    local heading=label(page,0,-6,190,"GameFontNormal")
    label(page,200,-7,260):SetText(L.MIN_PROFIT)
    local input=ns.NewInput(page,72,22,true)
    input:SetPoint("TOPRIGHT",-8,-1)
    input:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    label(page,0,-32,550):SetText(L.DEAL_NOTE)
    local empty=label(page,0,-100,550)
    empty:SetText(L.NO_DEALS)
    local rows, n, list = {}, 1, {}
    local number=label(page,252,-473,90)
    local function render()
        local pages=math.max(1,math.ceil(#list/6))
        n=math.max(1,math.min(pages,n))
        number:SetText(n.." / "..pages)
        if #list==0 then empty:Show() else empty:Hide() end
        for i,r in ipairs(rows) do
            local d=list[(n-1)*6+i]
            r.d=d
            if d then
                local e,q=d.offer,d.q
                r.item:SetText(e.bundle.." × "..e.n)
                r.net:SetText(ns.DealTitle(d))
                r.prices:SetText(coins(d.cost).."  →  "..coins(d.gross).."   "..q.source.."  "..ageText(q)
                    .. (q.rate and ("   "..L.RATE..string.format(" %.1f%%",100*q.rate)) or ""))
                r.vendor:SetText(e.v.."  "..(e.z or "").."  ·  "..math.floor((time()-e.t)/86400).."d")
                local here=ns.GetCurrentVendor()
                if ns.atMerchant and here and here.key==d.key then r.buy:Show() else r.buy:Hide() end
                r:Show()
            else r:Hide() end
        end
    end
    for i=1,6 do
        local r=CreateFrame("Frame",nil,page)
        r:SetSize(550,64)
        r:SetPoint("TOPLEFT",0,-54-(i-1)*68)
        r.item=label(r,5,-2,270,"GameFontNormal")
        r.net=label(r,280,-2,265)
        r.prices=label(r,5,-22,540)
        r.vendor=label(r,5,-42,390)
        r.buy=button(r,400,-38,145,L.BUY_PACK,function()
            if r.d and r.d == r.pressed then ns.BuyDeal(r.d) end
            r.pressed = nil
        end)
        r.buy:SetScript("OnMouseDown", function() r.pressed = r.d end)
        rows[i]=r
    end
    button(page,4,-466,50,"<",function() n=n-1; render() end)
    button(page,494,-466,50,">",function() n=n+1; render() end)
    local currentOnly
    function ns.RefreshDeals(here)
        if ns.menu.currentTab~="deals" or not ns.menu:IsShown() then return end
        if here ~= nil then currentOnly, n = here, 1 end
        if not ns.atMerchant or not ns.GetCurrentVendor() then currentOnly = false end
        if not input.HasFocus or not input:HasFocus() then input:SetText(tostring(ns.DB.minProfit or 0)) end
        heading:SetText(currentOnly and ns.GetCurrentVendor().name or L.DEALS)
        list=history(currentOnly)
        render()
    end
    input:SetScript("OnEditFocusLost",function(self)
        ns.DB.minProfit=math.min(99999,tonumber(self:GetText()) or 0)
        n=1
        if ns.atMerchant then ns.ScanDeals(ns.GetCurrentVendor()); ns.RefreshPanel() else ns.RefreshDeals() end
    end)
end
