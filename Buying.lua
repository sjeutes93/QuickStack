-- QuickStack - Buying logic and vendor click handling
local ADDON, ns = ...
local AddItem = ns.AddItem
local Coins = ns.Coins
local Debug = ns.Debug
local Items = ns.Items
local L = ns.L
local MAX_SLIDER = ns.MAX_SLIDER
local MODIFIERS = ns.MODIFIERS
local Need = ns.Need
local Print = ns.Print

----------------------------------------------------------------------
-- Buying
----------------------------------------------------------------------
local function GetItemData(index)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(index)
        if not info then return end
        return info.name, info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
    end
    local name, _, price, quantity, numAvailable, _, extendedCost = GetMerchantItemInfo(index)
    return name, price, quantity, numAvailable, extendedCost
end

-- buys in chunks of at most one stack per purchase
local function DoBuy(plan)
    local amount = plan.amount
    local maxStack = math.max(1, plan.maxStack or 1)
    while amount > 0 do
        local q = math.min(amount, maxStack)
        BuyMerchantItem(plan.index, q)
        amount = amount - q
    end
    if ns.RecordPurchase then ns.RecordPurchase(plan) end
end

local pending
if StaticPopupDialogs then
    StaticPopupDialogs["QUICKSTACK_CONFIRM"] = {
        text = "%s",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            if pending and ns.atMerchant then
                if pending.batch then
                    for _, plan in ipairs(pending.batch) do DoBuy(plan) end
                    if pending.summary then Print(pending.summary) end
                else
                    DoBuy(pending)
                end
            end
            pending = nil
        end,
        OnCancel = function() pending = nil end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

-- Free slots in all bags. Specialty and reagent bags are included, so a warning only
-- appears when a purchase cannot fit at all.
local GetFreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
local function FreeBagSlots()
    if not GetFreeSlots then return nil end
    local last = NUM_BAG_SLOTS or 4
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
        last = math.max(last, Enum.BagIndex.ReagentBag)
    end
    local total = 0
    for bag = 0, last do total = total + (GetFreeSlots(bag) or 0) end
    return total
end

local function NewBagBudget()
    if not ns.DB.checkBags then return nil end
    local free = FreeBagSlots()
    return free and { free = free } or nil
end

-- Works out what to buy for one vendor slot. Returns a plan table, or nil plus a reason
-- ("have", "gold", "price", "bags"). "quiet" suppresses chat messages (used by "Buy all").
local function Plan(index, moneyLeft, quiet, autoAdd, bags)
    local name, price, bundleSize, numAvailable, hasExtendedCost = GetItemData(index)
    if not name then return end

    local link = GetMerchantItemLink(index)
    local id = link and tonumber(link:match("item:(%d+)"))
    local maxStack = GetMerchantItemMaxStack(index) or 1
    bundleSize = (bundleSize and bundleSize > 0) and bundleSize or 1

    local items = Items()
    local entry = id and items[id]
    if not entry and id and autoAdd and ns.DB.autoAdd then
        entry = AddItem(id, link, math.min(maxStack, MAX_SLIDER), "click")
    end

    -- price limit per item
    if entry and entry.maxPrice and not hasExtendedCost and price and price > 0 then
        local unitPrice = price / bundleSize
        if unitPrice > entry.maxPrice then
            Debug("above price limit", name, "price", unitPrice, "limit", entry.maxPrice)
            if not quiet then
                Print(string.format(L.TOO_EXPENSIVE, name, Coins(unitPrice), Coins(entry.maxPrice)))
            end
            return nil, "price"
        end
    end

    local amount
    if entry then
        local have
        amount, have = Need(entry, id)
        if amount < 1 then
            if not quiet then Print(string.format(L.HAVE_ENOUGH, have or 0, name)) end
            return nil, "have"
        end
    else
        amount = math.min(maxStack, MAX_SLIDER)
    end

    -- Limit by vendor stock (-1 = unlimited)
    if numAvailable and numAvailable >= 0 then
        amount = math.min(amount, numAvailable * bundleSize)
    end
    -- Limit by gold (only computable for pure gold prices)
    if not hasExtendedCost and price and price > 0 then
        amount = math.min(amount, math.floor(moneyLeft / price) * bundleSize)
    end

    if amount < 1 then
        Debug("not enough gold or stock", name, "stock", numAvailable, "price", price)
        if not quiet then Print(string.format(L.NOT_ENOUGH, name)) end
        return nil, "gold"
    end

    -- Limit by free bag space
    if bags then
        local slots = math.ceil(amount / maxStack)
        if slots > bags.free then
            local cap = bags.free * maxStack
            if cap < 1 then
                Debug("bags full", name)
                if not quiet then Print(string.format(L.BAGS_FULL, name)) end
                return nil, "bags"
            end
            amount = math.min(amount, cap)
            if not quiet then Print(string.format(L.BAGS_LIMIT, amount, name)) end
        end
        bags.free = bags.free - math.ceil(amount / maxStack)
    end

    local cost = (not hasExtendedCost and price) and (price * amount / bundleSize) or 0
    Debug("plan", name, "id", id, "amount", amount, "maxStack", maxStack, "stock", numAvailable, "price", price)
    return { index = index, id = id, amount = amount, maxStack = maxStack, name = name, cost = cost }
end

local function NeedsConfirm(cost)
    return (ns.DB.confirmGold or 0) > 0 and cost >= ns.DB.confirmGold * 10000 and StaticPopup_Show
end

local function BuyStack(index)
    local plan = Plan(index, GetMoney(), false, true, NewBagBudget())
    if not plan then return end
    if NeedsConfirm(plan.cost) then
        pending = plan
        StaticPopup_Show("QUICKSTACK_CONFIRM", string.format(L.CONFIRM, plan.amount, plan.name, Coins(plan.cost)))
        return
    end
    DoBuy(plan)
end

-- Buys every listed item this vendor sells (up to your amounts, your gold, your bag space)
-- and prints a short summary.
local function BuyAll()
    if not ns.atMerchant then return end
    local items = Items()
    local ids = {}
    for id in pairs(items) do
        if ns.currentIndex[id] then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return (items[a].name or "") < (items[b].name or "") end)
    local money, bags = GetMoney(), NewBagBudget()
    local plans, total = {}, 0
    local skipped = { price = 0, bags = 0 }
    for _, id in ipairs(ids) do
        local plan, reason = Plan(ns.currentIndex[id], money, true, false, bags)
        if plan then
            plans[#plans + 1] = plan
            money = money - plan.cost
            total = total + plan.cost
        elseif skipped[reason] then
            skipped[reason] = skipped[reason] + 1
        end
    end
    local parts = {}
    if skipped.price > 0 then parts[#parts + 1] = string.format(L.SKIP_PRICE, skipped.price) end
    if skipped.bags > 0 then parts[#parts + 1] = string.format(L.SKIP_BAGS, skipped.bags) end
    local skipText = #parts > 0 and (" " .. string.format(L.SKIPPED, table.concat(parts, ", "))) or ""
    if #plans == 0 then
        Print(L.NOTHING_TO_BUY .. skipText)
        return
    end
    local summary = string.format(L.SUMMARY, #plans, Coins(total)) .. skipText
    Debug("buy all", #plans, "items, cost", total)
    if NeedsConfirm(total) then
        pending = { batch = plans, summary = summary }
        StaticPopup_Show("QUICKSTACK_CONFIRM", string.format(L.CONFIRM_ALL, #plans, Coins(total)))
        return
    end
    for _, plan in ipairs(plans) do DoBuy(plan) end
    Print(summary)
end

local function OnItemClick(self, button)
    if button ~= "LeftButton" then return end
    local check = MODIFIERS[ns.DB.modifier]
    if not (check and check()) then return end
    local index = self:GetID()
    if index and index > 0 then BuyStack(index) end
end

local function HookButtons()
    for i = 1, (MERCHANT_ITEMS_PER_PAGE or 10) do
        local btn = _G["MerchantItem" .. i .. "ItemButton"]
        if btn and not btn.quickStackHooked then
            btn:HookScript("OnClick", OnItemClick)
            btn.quickStackHooked = true
        end
    end
end

ns.GetItemData = GetItemData
ns.HookButtons = HookButtons
ns.BuyAll = BuyAll
