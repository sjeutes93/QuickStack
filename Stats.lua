-- QuickStack - Statistics: purchases and (estimated) sales to vendors
local ADDON, ns = ...
local GetName = ns.GetName

-- Purchases are recorded when QuickStack buys. Sales to vendors are detected from the change in
-- your bags and your gold while a vendor window is open. Auction house sales are not included.

local function InitStats()
    local st = ns.DB.stats
    st.bought = st.bought or {}
    st.sold = st.sold or {}
    st.since = st.since or time()
end

local baseBags, baseMoney -- bags and gold at the last check, see "Sale detection"

local function RecordPurchase(plan)
    if not (ns.DB and plan.id and plan.cost and plan.cost > 0) then return end
    -- our own purchases must not hide sales made at the same time
    if baseBags then
        baseMoney = baseMoney - plan.cost
        baseBags[plan.id] = (baseBags[plan.id] or 0) + plan.amount
    end
    local st = ns.DB.stats
    local e = st.bought[plan.id]
    if not e then
        e = { name = plan.name, qty = 0, spent = 0, vendors = {} }
        st.bought[plan.id] = e
    end
    e.name = plan.name or e.name
    e.lastAmount = plan.ordered or plan.amount -- the whole order, not just this stack
    e.qty = e.qty + plan.amount
    e.spent = e.spent + plan.cost
    e.last = time()
    local v = ns.GetCurrentVendor and ns.GetCurrentVendor()
    if v then
        local ve = e.vendors[v.key]
        if not ve then
            ve = { v = v.name, z = v.zone, qty = 0, spent = 0 }
            e.vendors[v.key] = ve
        end
        ve.qty = ve.qty + plan.amount
        ve.spent = ve.spent + plan.cost
    end
end

local function RecordSale(id, count, copper)
    local st = ns.DB.stats
    local e = st.sold[id]
    if not e then
        e = { name = GetName(id), qty = 0, earned = 0 }
        st.sold[id] = e
    end
    e.qty = e.qty + count
    e.earned = e.earned + copper
    e.last = time()
end

-- Sale detection ------------------------------------------------------
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetSlotInfo = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo

local bagCounts, occupied
function ns.InvalidateBags()
    bagCounts, occupied = nil, nil
end

local function SnapshotBags()
    if bagCounts then return bagCounts end
    local snap = {}
    if not (GetNumSlots and GetSlotInfo) then return snap end
    occupied = {}
    for bag = 0, ns.LastBag() do
        for slot = 1, (GetNumSlots(bag) or 0) do
            local a, b, _, _, _, _, link, _, _, id = GetSlotInfo(bag, slot)
            local itemID, count
            if type(a) == "table" then -- current clients return a table
                itemID, count = a.itemID, a.stackCount
            else -- older clients return several values
                count = b
                itemID = id or (link and tonumber(link:match("item:(%d+)")))
            end
            if itemID then
                snap[itemID] = (snap[itemID] or 0) + (count or 1)
                occupied[itemID] = (occupied[itemID] or 0) + 1
            end
        end
    end
    bagCounts = snap
    return snap
end

function ns.StackRoom(id, stack)
    if stack <= 1 then return 0 end
    local snap = SnapshotBags()
    if not occupied then return (-ns.BagCount(id)) % stack end
    return math.max(0, (occupied[id] or 0) * stack - (snap[id] or 0))
end

local function SellPrice(id)
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not getInfo then return nil end
    return (select(11, getInfo(id)))
end

local function SetBaseline()
    baseBags, baseMoney = {}, GetMoney()
    for id, count in pairs(SnapshotBags()) do baseBags[id] = count end
end

local function Baseline()
    ns.InvalidateBags()
    SetBaseline()
end

-- Compares bags and gold with the last baseline. Items that left the bags while the gold rose
-- by about their vendor value count as sold.
local function Reconcile(force)
    if not (ns.DB and baseBags) then return end
    if not (ns.atMerchant or force) then return end
    local now, money = SnapshotBags(), GetMoney()
    local gained = money - (baseMoney or money)
    if gained > 0 then
        local cands, expected = {}, 0
        for id, before in pairs(baseBags) do
            local after = now[id] or 0
            if after < before then
                local price = SellPrice(id)
                if price and price > 0 then
                    local n = before - after
                    cands[#cands + 1] = { id = id, n = n, value = price * n }
                    expected = expected + price * n
                end
            end
        end
        if expected > 0 and math.abs(gained - expected) <= math.max(expected * 0.2, 5) then
            for _, c in ipairs(cands) do RecordSale(c.id, c.n, c.value) end
        end
    end
    if force then baseBags = nil else SetBaseline() end -- force: the vendor window closed
end

local scheduled = false
local ScheduleReconcile
ScheduleReconcile = function()
    if scheduled then return end
    scheduled = true
    local function run()
        scheduled = false
        -- wait while a purchase is on its way: bags and gold may be half updated
        if C_Timer and ns.PurchasePending() and ns.atMerchant then return ScheduleReconcile() end
        Reconcile(false)
    end
    -- short delay: the gold update can arrive a moment after the bag update
    if C_Timer and C_Timer.After then C_Timer.After(0.6, run) else run() end
end

ns.InitStats = InitStats
ns.RecordPurchase = RecordPurchase
ns.StatsBaseline = Baseline
ns.StatsReconcile = Reconcile
ns.StatsSchedule = ScheduleReconcile
