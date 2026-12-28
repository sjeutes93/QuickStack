-- QuickStack - Menu page: prices
local ADDON, ns = ...
local Age = ns.Age
local unpack = unpack or table.unpack
local Box = ns.Box
local Coins = ns.Coins
local GetIcon = ns.GetIcon
local Items = ns.Items
local L = ns.L
local NewCheck = ns.NewCheck
local NewFrame = ns.NewFrame
local NewIcon = ns.NewIcon
local NewScroll = ns.NewScroll
local NewText = ns.NewText
local PAGE_W = ns.PAGE_W
local QUESTION = ns.QUESTION

local function BuildPricesPage(page)
    local MAX_LINES = 4
    local LINE_H = 14
    local rows = {}

    local hint = NewText(page, "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 0, 0)
    hint:SetWidth(PAGE_W)
    hint:SetWordWrap(true)
    hint:SetText(L.HINT_PRICES)

    local only = NewCheck(page, L.ONLY_MINE,
        function() return ns.DB.pricesMine end,
        function(v) ns.DB.pricesMine = v; ns.RefreshPrices() end)
    only:SetPoint("TOPLEFT", 0, -44)
    page.onlyCheck = only

    local scroll = NewScroll(page, PAGE_W, 416)
    scroll:SetPoint("TOPLEFT", 0, -78)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(PAGE_W, 1)
    scroll:SetScrollChild(content)

    local empty = NewText(page, "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 6, -92)
    empty:SetWidth(PAGE_W - 12)
    empty:SetWordWrap(true)
    empty:SetText(L.NO_PRICES)

    local function CreateRow()
        local row = NewFrame(content)
        row:SetWidth(PAGE_W - 4)
        Box(row)
        row.icon = NewIcon(row, 28)
        row.icon:SetPoint("TOPLEFT", 12, -8)
        row.name = NewText(row, "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
        row.name:SetWidth(300)
        row.name:SetWordWrap(false)
        row.best = NewText(row, "GameFontHighlight")
        row.best:SetPoint("TOPRIGHT", -12, -12)
        row.best:SetJustifyH("RIGHT")
        row.market = NewText(row,"GameFontHighlightSmall")
        row.market:SetPoint("BOTTOMLEFT", 12, 9)
        row.trend = NewText(row,"GameFontHighlightSmall")
        row.trend:SetPoint("BOTTOMRIGHT", -122, 9)
        row.bars = {}
        row.left, row.right = {}, {}
        for i = 1, MAX_LINES do
            local l = NewText(row, "GameFontHighlightSmall")
            l:SetPoint("TOPLEFT", 52, -(34 + (i - 1) * LINE_H))
            l:SetWidth(340)
            l:SetWordWrap(false)
            local r = NewText(row, "GameFontHighlightSmall")
            r:SetPoint("TOPRIGHT", -12, -(34 + (i - 1) * LINE_H))
            r:SetJustifyH("RIGHT")
            row.left[i], row.right[i] = l, r
        end
        return row
    end

    ns.RefreshPrices = function()
        local items = Items()
        local list = {}
        for id, t in pairs(ns.DB.prices) do
            if not ns.DB.pricesMine or items[id] then
                local vendors = {}
                for _, e in pairs(t) do vendors[#vendors + 1] = e end
                if #vendors > 0 then
                    table.sort(vendors, function(a, b) return a.p < b.p end)
                    local name = (items[id] and items[id].name) or vendors[1].n or ("Item " .. id)
                    list[#list + 1] = { id = id, name = name, vendors = vendors }
                end
            end
        end
        table.sort(list, function(a, b) return a.name < b.name end)

        local y = 0
        for i, it in ipairs(list) do
            local row = rows[i]
            if not row then row = CreateRow(); rows[i] = row end
            local n = math.min(MAX_LINES, #it.vendors)
            local h = 38 + n * LINE_H + 30
            row:SetHeight(h)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row.icon:SetTexture((items[it.id] and items[it.id].icon) or GetIcon(it.id) or QUESTION)
            row.name:SetText(it.name)
            local best = it.vendors[1]
            row.best:SetText(Coins(best.p))
            row.market:SetText(ns.MarketText(it.id, best.p))
            local points = best.history or { best.p }
            local lo, hi = math.min(unpack(points)), math.max(unpack(points))
            row.trend:SetText(L.HISTORY .. "  " .. Coins(points[1]) .. " > " .. Coins(best.p))
            for j=1,math.max(#points,#row.bars) do
                local bar = row.bars[j]
                if not bar then
                    bar = row:CreateTexture(nil, "ARTWORK")
                    bar:SetPoint("BOTTOMRIGHT", -12 - (12-j)*8, 8)
                    bar:SetColorTexture(.9,.68,.26,.95)
                    row.bars[j] = bar
                end
                if points[j] then
                    bar:SetSize(6, 4 + 16*(points[j]-lo)/math.max(1,hi-lo))
                    bar:Show()
                else bar:Hide() end
            end
            for li = 1, MAX_LINES do
                local e = it.vendors[li]
                if li <= n and e then
                    local left = e.v or "?"
                    if e.z and e.z ~= "" then left = left .. " (" .. e.z .. ")" end
                    left = left .. "  |cff888888" .. Age(e.t) .. "|r"
                    local right = Coins(e.p)
                    if li == 1 then
                        left = "|cff40ff40" .. left .. "|r"
                    else
                        local pct = math.floor((e.p - best.p) / best.p * 100 + 0.5)
                        if pct >= 1 then right = right .. " |cffff6060+" .. pct .. "%|r" end
                    end
                    row.left[li]:SetText(left)
                    row.right[li]:SetText(right)
                    row.left[li]:Show()
                    row.right[li]:Show()
                else
                    row.left[li]:Hide()
                    row.right[li]:Hide()
                end
            end
            row:Show()
            y = y + h + 4
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, y))
        if #list == 0 then empty:Show() else empty:Hide() end
        page.onlyCheck:Refresh()
    end
end

ns.BuildPricesPage = BuildPricesPage
