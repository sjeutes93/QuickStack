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
        return info.name, info.price, info.stackCount, info.numAvailable, info.hasExtendedCost, info.isPurchasable
    end
    local name, _, price, quantity, numAvailable, purchasable, extendedCost = GetMerchantItemInfo(index)
    return name, price, quantity, numAvailable, extendedCost, purchasable
end

-- One request in flight. Only matching bag and money changes confirm it.
local queue, waiting, pending
local spent = 0
function ns.BeginVisit()
    spent = 0
end
function ns.Remaining()
    local limit = (ns.DB.budget or 0) * 10000
    return limit > 0 and math.max(0, limit - spent) or GetMoney()
end
local function Funds()
    return math.min(GetMoney(), ns.Remaining())
end
local function StopQueue()
    waiting, queue = nil, nil
    Print(L.STOPPED)
end

local function Advance()
    local plan = queue.plans[queue.index]
    if not plan then
        local summary = queue.summary
        queue = nil
        if summary then Print(summary) end
        return
    end
    local name, price, bundle, stock, extended, purchasable = GetItemData(plan.index)
    local link = GetMerchantItemLink(plan.index)
    local amount = math.min(plan.amount, plan.maxStack)
    local cost = amount * plan.price / plan.bundle
    local entry = Items()[plan.id]
    if (queue.batch and entry and entry.skip) or not ns.atMerchant or not name or purchasable == false or extended or price ~= plan.price
        or (bundle or 1) ~= plan.bundle or not link or tonumber(link:match("item:(%d+)")) ~= plan.id
        or Funds() < cost or (stock and stock >= 0 and stock * plan.bundle < amount)
        or (entry and ((not plan.deal and Need(entry, plan.id) < amount) or (entry.maxPrice and price > entry.maxPrice * plan.bundle)))
        or (plan.listed and entry ~= plan.listed) then return StopQueue() end
    local request = { id = plan.id, name = name, amount = amount, cost = cost,
        ordered = plan.ordered, before = ns.BagCount(plan.id), money = GetMoney() }
    waiting = request
    spent = spent + cost -- keep uncertain requests reserved until the vendor closes
    local ok = pcall(BuyMerchantItem, plan.index, amount)
    if not ok then return StopQueue() end
    if C_Timer and C_Timer.After then
        C_Timer.After(4, function() if waiting == request then StopQueue() end end)
    end
end

function ns.CheckPurchase(closing)
    local r = waiting
    if not r then return end
    local gained = ns.BagCount(r.id) - r.before
    local paid = r.money - GetMoney()
    if gained <= 0 or paid <= 0 then return end
    if gained > r.amount or paid * r.amount ~= r.cost * gained then return StopQueue() end
    waiting = nil
    local plan = queue.plans[queue.index]
    local requestAmount = r.amount
    local partial = gained < requestAmount
    r.amount, r.cost = gained, paid
    ns.RecordPurchase(r)
    if partial then spent = spent - (plan.price * (requestAmount - gained) / plan.bundle); return StopQueue() end
    plan.amount = plan.amount - gained
    if plan.amount == 0 then queue.index = queue.index + 1 end
    if not closing then Advance() end
end

function ns.PurchasePending() return waiting ~= nil end

local function Start(order)
    if queue then return end
    queue = { batch = order.batch ~= nil, plans = order.batch or { order }, index = 1, summary = order.summary }
    for _, plan in ipairs(queue.plans) do plan.ordered = plan.amount end
    Advance()
end

local ValidatePurchase

-- Asks before buying. If the game cannot open the dialog, the order is dropped instead of
-- blocking every later purchase.
local function Ask(order, text)
    ns.CancelPurchase()
    pending = order
    if not StaticPopup_Show("QUICKSTACK_CONFIRM", text) then pending = nil end
end

function ns.CancelPurchase()
    pending, queue, waiting = nil, nil, nil
    if StaticPopup_Hide then StaticPopup_Hide("QUICKSTACK_CONFIRM") end
end

if StaticPopupDialogs then
    StaticPopupDialogs["QUICKSTACK_CONFIRM"] = {
        text = "%s",
        button1 = YES,
        button2 = NO,
        OnAccept = function()
            if pending and ns.atMerchant then
                if not ValidatePurchase(pending) then
                    pending = nil
                    Print(L.PURCHASE_CHANGED)
                    return
                end
                Start(pending)
            end
            pending = nil
        end,
        OnCancel = function() pending = nil end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

local FreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
local ItemFamily = (C_Item and C_Item.GetItemFamily) or GetItemFamily
local band = (bit or bit32 or {}).band
local function NewBagBudget()
    if not ns.DB.checkBags or not FreeSlots then return end
    local bags = { free = 0, reagent = 0, special = {} }
    local normal = NUM_BAG_SLOTS or 4
    for i = 0, ns.LastBag() do
        local free, family = FreeSlots(i)
        if free and free > 0 then
            if i > normal then
                bags.reagent = bags.reagent + free -- holds crafting reagents only
            elseif not family or family == 0 then
                bags.free = bags.free + free
            else
                bags.special[family] = (bags.special[family] or 0) + free
            end
        end
    end
    return bags
end

-- Works out what to buy for one vendor slot. Returns a plan table, or nil plus a reason
-- ("have", "gold", "price", "bags"). "quiet" suppresses chat messages (used by "Buy all").
local function Plan(index, moneyLeft, quiet, autoAdd, bags, expectedID, resale)
    local name, price, bundleSize, numAvailable, hasExtendedCost, purchasable = GetItemData(index)
    if not name then return end
    if hasExtendedCost or not price or price <= 0 then
        if not quiet then Print(L.GOLD_ONLY) end
        return
    end

    if purchasable == false then return end
    local link = GetMerchantItemLink(index)
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id or (expectedID and id ~= expectedID) then return end
    local maxStack = math.max(1, GetMerchantItemMaxStack(index) or 1)
    bundleSize = (bundleSize and bundleSize > 0) and bundleSize or 1

    local items = Items()
    local entry = items[id]
    if not entry and autoAdd and ns.DB.autoAdd then
        entry = AddItem(id, link, math.min(maxStack, MAX_SLIDER), "click")
    end

    -- price limit per item
    if entry and entry.maxPrice then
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
    if resale then
        amount = bundleSize
    elseif entry then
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
    amount = math.min(amount, math.floor(moneyLeft / price) * bundleSize)

    if amount < 1 then
        Debug("not enough gold or stock", name, "stock", numAvailable, "price", price)
        if not quiet then Print(string.format(L.NOT_ENOUGH, name)) end
        return nil, "gold"
    end

    -- Only buy complete bundles. Never round a target up.
    amount = math.floor(amount / bundleSize) * bundleSize
    maxStack = math.floor(maxStack / bundleSize) * bundleSize
    if amount == 0 or maxStack == 0 then
        if not quiet then Print(L.BUNDLE) end
        return nil, "have"
    end
    if bags then
        local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local stack = C_Item and C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(id)
        stack = stack or (info and select(8, info(id))) or maxStack
        stack = math.max(1, stack)
        local room = ns.StackRoom(id, stack)
        local family = ItemFamily and ItemFamily(id) or 0
        local reagent = info and select(17, info(id)) == true
        local capacity = room + (bags.free + (reagent and bags.reagent or 0)) * stack
        for mask, free in pairs(bags.special) do
            if band and band(mask, family) ~= 0 then capacity = capacity + free * stack end
        end
        if amount > capacity then
            amount = math.floor(capacity / bundleSize) * bundleSize
            if amount < 1 then
                if not quiet then Print(string.format(L.BAGS_FULL, name)) end
                return nil, "bags"
            end
            if not quiet then Print(string.format(L.BAGS_LIMIT, amount, name)) end
        end
        local slots = math.max(0, math.ceil((amount - room) / stack))
        for mask, free in pairs(bags.special) do
            if band and band(mask, family) ~= 0 then
                local used = math.min(slots, free)
                bags.special[mask] = free - used
                slots = slots - used
            end
        end
        if reagent then
            local used = math.min(slots, bags.reagent)
            bags.reagent = bags.reagent - used
            slots = slots - used
        end
        bags.free = bags.free - slots
    end

    local cost = price * amount / bundleSize
    Debug("plan", name, "id", id, "amount", amount, "maxStack", maxStack, "stock", numAvailable, "price", price)
    return { index = index, id = id, listed = entry, price = price, bundle = bundleSize, amount = amount, maxStack = maxStack, name = name, cost = cost }
end

-- Check the whole order before buying anything. Slots and bag counts can change.
ValidatePurchase = function(order)
    ns.InvalidateBags()
    local money, bags = Funds(), NewBagBudget()
    for _, old in ipairs(order.batch or { order }) do
        if order.batch and (not Items()[old.id] or Items()[old.id].skip) then return false end
        if old.deal and ns.ValidDeal(old.deal) ~= old.index then return false end
        local plan = Plan(old.index, money, true, false, bags, old.id, old.deal)
        if not plan or plan.listed ~= old.listed or not old.id or plan.id ~= old.id or plan.amount ~= old.amount
            or plan.cost ~= old.cost then return false end
        money = money - plan.cost
    end
    return true
end

local function NeedsConfirm(cost)
    return (ns.DB.confirmGold or 0) > 0 and cost >= ns.DB.confirmGold * 10000 and StaticPopup_Show
end

local function BuyStack(index, deal)
    if queue or pending then return end
    ns.InvalidateBags()
    local plan = Plan(index, Funds(), false, not deal, NewBagBudget(), deal and deal.id, deal)
    if not plan then return end
    plan.deal = deal
    if NeedsConfirm(plan.cost) then
        Ask(plan, string.format(L.CONFIRM, plan.amount, plan.name, Coins(plan.cost)))
        return
    end
    Start(plan)
end

-- Buys every listed item this vendor sells (up to your amounts, your gold, your bag space)
-- and prints a short summary.
local function BuildOrder(auto)
    local items = Items()
    local ids = {}
    for id in pairs(items) do
        local e = items[id]
        if ns.currentIndex[id] and not e.skip and (not auto or (e.auto and e.mode == "target")) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids, function(a, b)
        if (not not items[a].favorite) ~= (not not items[b].favorite) then return items[a].favorite end
        local left, right = items[a].name or "", items[b].name or ""
        if left == right then return a < b end
        return left < right
    end)
    local money, bags = Funds(), NewBagBudget()
    local plans, total, byId = {}, 0, {}
    local skipped = { price = 0, bags = 0 }
    for _, id in ipairs(ids) do
        local plan, reason = Plan(ns.currentIndex[id], money, true, false, bags, id)
        if plan then
            plans[#plans + 1] = plan
            byId[id] = plan
            money = money - plan.cost
            total = total + plan.cost
        elseif skipped[reason] then
            skipped[reason] = skipped[reason] + 1
        end
    end
    return plans, total, skipped, ids, byId
end

ns.BuildOrder = BuildOrder
local function BuyAll(auto)
    if not ns.atMerchant or queue or pending then return end
    if MerchantFrame and MerchantFrame.selectedTab == 2 then return end
    ns.InvalidateBags()
    local plans, total, skipped = BuildOrder(auto == true)
    local parts = {}
    if skipped.price > 0 then parts[#parts + 1] = string.format(L.SKIP_PRICE, skipped.price) end
    if skipped.bags > 0 then parts[#parts + 1] = string.format(L.SKIP_BAGS, skipped.bags) end
    local skipText = #parts > 0 and (" " .. string.format(L.SKIPPED, table.concat(parts, ", "))) or ""
    if #plans == 0 then
        if auto == true then return end
        Print(L.NOTHING_TO_BUY .. skipText)
        return
    end
    local summary = string.format(L.SUMMARY, #plans, Coins(total)) .. skipText
    Debug("buy all", #plans, "items, cost", total)
    if NeedsConfirm(total) then
        Ask({ batch = plans, summary = summary }, string.format(L.CONFIRM_ALL, #plans, Coins(total)))
        return
    end
    Start({ batch = plans, summary = summary })
end

local function OnItemClick(self, button)
    if not ns.atMerchant or button ~= "LeftButton" then return end
    if MerchantFrame and MerchantFrame.selectedTab == 2 then return end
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

function ns.BuyDeal(deal)
    local index = ns.ValidDeal(deal)
    if index then BuyStack(index, deal) else Print(L.CHANGED_DEAL) end
end

ns.GetItemData = GetItemData
ns.HookButtons = HookButtons
ns.BuyAll = BuyAll
