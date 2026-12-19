-- QuickStack - Menu page: statistics
local ADDON, ns = ...
local L, Coins, GetIcon, QUESTION = ns.L, ns.Coins, ns.GetIcon, ns.QUESTION
local Box, NewButton, NewFrame, NewIcon, NewScroll, NewText = ns.Box, ns.NewButton, ns.NewFrame, ns.NewIcon, ns.NewScroll, ns.NewText
local PAGE_W = ns.PAGE_W

local function BuildStatsPage(page)
    local MAX_LINES = 3
    local LINE_H = 14
    local rows = {}

    local totals = NewText(page, "GameFontHighlight")
    totals:SetPoint("TOPLEFT", 0, 0)
    totals:SetWidth(PAGE_W)

    local since = NewText(page, "GameFontHighlightSmall")
    since:SetPoint("TOPLEFT", 0, -22)
    since:SetWidth(PAGE_W)
    since:SetWordWrap(true)

    local sortButton = NewButton(page, L.SORT_SPENT, 190, 24)
    sortButton:SetPoint("TOPLEFT", 0, -62)
    local reset = NewButton(page, L.RESET_STATS, 190, 24)
    reset:SetPoint("TOPLEFT", 200, -62)

    local scroll = NewScroll(page, PAGE_W, 380)
    scroll:SetPoint("TOPLEFT", 0, -98)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(PAGE_W, 1)
    scroll:SetScrollChild(content)

    local empty = NewText(page, "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 6, -112)
    empty:SetWidth(PAGE_W - 12)
    empty:SetWordWrap(true)
    empty:SetText(L.NO_STATS)

    local function CreateRow()
        local row = NewFrame(content)
        row:SetWidth(PAGE_W - 4)
        Box(row)
        row.icon = NewIcon(row, 28)
        row.icon:SetPoint("TOPLEFT", 12, -8)
        row.name = NewText(row, "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
        row.name:SetWidth(230)
        row.name:SetWordWrap(false)
        row.bought = NewText(row, "GameFontHighlight")
        row.bought:SetPoint("TOPRIGHT", -12, -9)
        row.bought:SetJustifyH("RIGHT")
        row.avg = NewText(row, "GameFontHighlightSmall")
        row.avg:SetPoint("TOPLEFT", 52, -24)
        row.avg:SetWidth(200)
        row.sold = NewText(row, "GameFontHighlightSmall")
        row.sold:SetPoint("TOPRIGHT", -12, -25)
        row.sold:SetJustifyH("RIGHT")
        row.left, row.right = {}, {}
        for i = 1, MAX_LINES do
            local l = NewText(row, "GameFontHighlightSmall")
            l:SetPoint("TOPLEFT", 52, -(44 + (i - 1) * LINE_H))
            l:SetWidth(PAGE_W - 200)
            l:SetWordWrap(false)
            local r = NewText(row, "GameFontHighlightSmall")
            r:SetPoint("TOPRIGHT", -12, -(44 + (i - 1) * LINE_H))
            r:SetJustifyH("RIGHT")
            row.left[i], row.right[i] = l, r
        end
        return row
    end

    ns.RefreshStats = function()
        local st = ns.DB.stats
        sortButton:SetText(ns.DB.statsSort == "name" and L.SORT_NAME or L.SORT_SPENT)

        -- combine bought and sold per item
        local byId, spentTotal, earnedTotal = {}, 0, 0
        for id, e in pairs(st.bought) do
            byId[id] = byId[id] or { id = id }
            byId[id].b = e
            byId[id].name = e.name
            spentTotal = spentTotal + e.spent
        end
        for id, e in pairs(st.sold) do
            byId[id] = byId[id] or { id = id }
            byId[id].s = e
            byId[id].name = byId[id].name or e.name
            earnedTotal = earnedTotal + e.earned
        end
        local list = {}
        for _, it in pairs(byId) do list[#list + 1] = it end
        if ns.DB.statsSort == "name" then
            table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
        else
            table.sort(list, function(a, b)
                local sa, sb = a.b and a.b.spent or 0, b.b and b.b.spent or 0
                if sa ~= sb then return sa > sb end
                return (a.name or "") < (b.name or "")
            end)
        end

        local balance = earnedTotal - spentTotal
        local color = balance >= 0 and "|cff40ff40" or "|cffff6060"
        totals:SetText(string.format("|cffffd200%s:|r %s    |cffffd200%s:|r %s    |cffffd200%s:|r %s%s|r",
            L.SPENT, Coins(spentTotal), L.SOLD_VENDOR, Coins(earnedTotal), L.BALANCE, color,
            (balance < 0 and "-" or "") .. Coins(math.abs(balance))))
        since:SetText(string.format(L.SINCE, date("%d.%m.%Y", st.since or time())) .. "  -  " .. L.STATS_NOTE)

        local y = 0
        for i, it in ipairs(list) do
            local row = rows[i]
            if not row then row = CreateRow(); rows[i] = row end
            local vendors = {}
            if it.b then
                for _, v in pairs(it.b.vendors) do vendors[#vendors + 1] = v end
                table.sort(vendors, function(a, b)
                    if a.spent ~= b.spent then return a.spent > b.spent end
                    return (a.v or "") < (b.v or "")
                end)
            end
            local n = math.min(MAX_LINES, #vendors)
            local h = 46 + n * LINE_H + 8
            row:SetHeight(h)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            local dbItem = ns.Items()[it.id]
            row.icon:SetTexture((dbItem and dbItem.icon) or GetIcon(it.id) or QUESTION)
            row.name:SetText(it.name or ("Item " .. it.id))
            if it.b then
                row.bought:SetText(string.format(L.BOUGHT_LINE, it.b.qty, Coins(it.b.spent)))
                row.avg:SetText(string.format(L.AVG_LINE, Coins(it.b.spent / math.max(1, it.b.qty))))
            else
                row.bought:SetText("")
                row.avg:SetText("")
            end
            if it.s then
                row.sold:SetText("|cff40ff40" .. string.format(L.SOLD_LINE, it.s.qty, Coins(it.s.earned)) .. "|r")
            else
                row.sold:SetText("")
            end
            for li = 1, MAX_LINES do
                local v = vendors[li]
                if li <= n and v then
                    local left = v.v or "?"
                    if v.z and v.z ~= "" then left = left .. " (" .. v.z .. ")" end
                    row.left[li]:SetText(left)
                    row.right[li]:SetText(string.format(L.VENDOR_LINE, v.qty, Coins(v.spent)))
                    row.left[li]:Show(); row.right[li]:Show()
                else
                    row.left[li]:Hide(); row.right[li]:Hide()
                end
            end
            row:Show()
            y = y + h + 4
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, y))
        if #list == 0 then empty:Show() else empty:Hide() end
    end

    sortButton:SetScript("OnClick", function()
        ns.DB.statsSort = (ns.DB.statsSort == "name") and "spent" or "name"
        ns.RefreshStats()
    end)

    local confirming = false
    reset:SetScript("OnClick", function(self)
        if not confirming then
            confirming = true
            self:SetText(L.RESET_CONFIRM)
            if C_Timer and C_Timer.After then
                C_Timer.After(5, function() confirming = false; self:SetText(L.RESET_STATS) end)
            end
            return
        end
        confirming = false
        self:SetText(L.RESET_STATS)
        wipe(ns.DB.stats.bought)
        wipe(ns.DB.stats.sold)
        ns.DB.stats.since = time()
        ns.RefreshStats()
    end)
end

ns.BuildStatsPage = BuildStatsPage
