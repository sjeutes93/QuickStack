-- QuickStack - Menu page: items
local ADDON, ns = ...
local AddItem = ns.AddItem
local Box = ns.Box
local CountItem = ns.CountItem
local GetIcon = ns.GetIcon
local GetName = ns.GetName
local Items = ns.Items
local L = ns.L
local MAX_AMOUNT = ns.MAX_AMOUNT
local MAX_SLIDER = ns.MAX_SLIDER
local NewButton = ns.NewButton
local NewDeleteButton = ns.NewDeleteButton
local NewFrame = ns.NewFrame
local NewIcon = ns.NewIcon
local NewInput = ns.NewInput
local NewScroll = ns.NewScroll
local NewSlider = ns.NewSlider
local NewText = ns.NewText
local PAGE_W = ns.PAGE_W
local QUESTION = ns.QUESTION
local TPL = ns.TPL

-- copper -> text in gold with up to 4 decimals ("" for no limit)
local function FormatGold(copper)
    if not copper then return "" end
    local text = string.format("%.4f", copper / 10000)
    text = text:gsub("0+$", ""):gsub("%.$", "")
    return text
end

local function BuildItemsPage(page)
    local ROW_H = 76
    local ROW_GAP = 4
    local rows = {}

    local hint = NewText(page, "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 0, 0)
    hint:SetWidth(PAGE_W)
    hint:SetWordWrap(true)
    hint:SetText(L.HINT_ITEMS)

    local drop = CreateFrame("Button", nil, page, TPL)
    drop:SetSize(PAGE_W, 34)
    drop:SetPoint("TOPLEFT", 0, -50)
    Box(drop)
    local plus = drop:CreateTexture(nil, "ARTWORK")
    plus:SetTexture("Interface\\Buttons\\UI-PlusButton-Up")
    plus:SetSize(20, 20)
    local dropText = NewText(drop, "GameFontNormal")
    dropText:SetPoint("CENTER", 12, 0)
    dropText:SetText(L.DROP)
    plus:SetPoint("RIGHT", dropText, "LEFT", -6, 0)
    drop:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local function AddFromCursor()
        local kind, id, link = GetCursorInfo()
        if kind == "item" and id then
            AddItem(id, link)
            ClearCursor()
            ns.RefreshItems()
        end
    end
    drop:SetScript("OnReceiveDrag", AddFromCursor)
    drop:SetScript("OnClick", AddFromCursor)

    local search = NewInput(page, 180, 22, false)
    search:SetPoint("TOPLEFT", 6, -92)
    local hintSearch = NewText(search, "GameFontDisableSmall")
    hintSearch:SetPoint("LEFT", search, "LEFT", 5, 0)
    hintSearch:SetText(L.SEARCH)
    local sort = NewButton(page, L.SORT_NAME, 150, 22)
    sort:SetPoint("TOPLEFT", 197, -92)
    local group = NewButton(page, L.ALL_ITEMS, 190, 22)
    group:SetPoint("TOPLEFT", 355, -92)
    local groups = { L.ALL_ITEMS, L.POTIONS, L.FOOD, L.MATERIALS, L.OTHER }
    local selected, byNeed = 1, false
    local function Category(id)
        local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        if not get then return 5 end
        local _, _, _, _, _, class, sub = get(id)
        if class == 7 then return 4 end
        if class == 0 then
            if sub == 5 then return 3 end
            if sub == 1 or sub == 2 or sub == 3 then return 2 end
        end
        return 5
    end
    local scroll = NewScroll(page, PAGE_W, 376)
    local function Filter()
        scroll:SetVerticalScroll(0)
        hintSearch:SetText(search:GetText() == "" and L.SEARCH or "")
        ns.RefreshItems()
    end
    sort:SetScript("OnClick", function()
        byNeed = not byNeed
        sort:SetText(byNeed and L.NEED or L.SORT_NAME)
        Filter()
    end)
    group:SetScript("OnClick", function()
        selected = selected % #groups + 1
        group:SetText(groups[selected])
        Filter()
    end)
    search:SetScript("OnTextChanged", Filter)
    scroll:SetPoint("TOPLEFT", 0, -122)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(PAGE_W, 1)
    scroll:SetScrollChild(content)

    local empty = NewText(page, "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 6, -134)
    empty:SetWidth(PAGE_W - 12)
    empty:SetWordWrap(true)
    empty:SetText(L.NO_ITEMS)

    local function SetRowAmount(row, amount)
        row.updating = true
        row.slider:SetValue(math.min(MAX_SLIDER, amount))
        row.edit:SetText(tostring(amount))
        row.updating = false
    end

    local function SetModeText(row, entry)
        row.mode:SetText(entry.mode == "target" and L.TOP_UP or L.PER_CLICK)
    end

    local function CreateRow()
        local row = NewFrame(content)
        row:SetSize(PAGE_W - 4, ROW_H)
        Box(row)

        row.icon = NewIcon(row, 38)
        row.icon:SetPoint("TOPLEFT", 12, -10)

        row.name = NewText(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 1)
        row.name:SetWidth(230)
        row.name:SetWordWrap(false)

        row.owned = NewText(row, "GameFontHighlightSmall")
        row.owned:SetPoint("TOPLEFT", row.icon, "BOTTOMRIGHT", 10, 12)
        row.owned:SetWidth(90)

        row.maxLabel = NewText(row, "GameFontHighlightSmall")
        row.maxLabel:SetPoint("TOPLEFT", 157, -34)
        row.maxLabel:SetWidth(119)
        row.maxLabel:SetWordWrap(false)
        row.maxLabel:SetText(L.MAX_PRICE)
        row.maxEdit = NewInput(row, 56, 20, false)
        row.maxEdit:SetPoint("LEFT", row.maxLabel, "RIGHT", 10, 0)
        row.maxEdit:SetMaxLetters(8)
        row.maxEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        row.maxEdit:SetScript("OnEditFocusLost", function(self)
            local e = row.itemID and Items()[row.itemID]
            if not e then return end
            local text = (self:GetText() or ""):gsub(",", ".")
            local g = text:match("^%d*%.?%d*$") and tonumber(text)
            if text == "" or g == 0 then
                e.maxPrice = nil
            elseif g and g >= 0.0001 then
                e.maxPrice = math.floor(g * 10000 + 0.5)
            end
            self:SetText(FormatGold(e.maxPrice))
            ns.UpdateSupply()
            ns.RefreshPanel()
        end)

        row.del = NewDeleteButton(row)
        row.del:SetPoint("TOPRIGHT", -8, -8)
        row.del:SetScript("OnClick", function()
            if row.itemID then
                Items()[row.itemID] = nil
                ns.RefreshItems()
                ns.UpdateSupply()
                ns.RefreshPanel()
            end
        end)

        row.edit = NewInput(row, 48, 20, true)
        row.edit:SetPoint("TOPRIGHT", -44, -10)
        local function Commit(self)
            local e = row.itemID and Items()[row.itemID]
            if not e then return end
            local v = tonumber(self:GetText()) or e.amount or 1
            v = math.max(1, math.min(MAX_AMOUNT, math.floor(v)))
            e.amount = v
            SetRowAmount(row, v)
            ns.UpdateSupply()
            ns.RefreshPanel()
        end
        row.edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        row.edit:SetScript("OnEditFocusLost", Commit)

        row.mode = NewButton(row, L.PER_CLICK, 104, 22)
        row.mode:SetPoint("TOPRIGHT", -100, -9)
        row.mode:SetScript("OnClick", function()
            local e = row.itemID and Items()[row.itemID]
            if not e then return end
            e.mode = (e.mode == "target") and "click" or "target"
            if e.mode ~= "target" then e.auto = nil end
            SetModeText(row, e)
            ns.UpdateSupply()
            ns.RefreshPanel()
        end)

        row.slider = NewSlider(row, PAGE_W - 4 - 54 - 20)
        row.slider:SetPoint("BOTTOMLEFT", 54, 8)
        row.slider:SetScript("OnValueChanged", function(self, v)
            if row.updating or not row.itemID then return end
            local e = Items()[row.itemID]
            if not e then return end
            v = math.floor(v + 0.5)
            e.amount = v
            row.edit:SetText(tostring(v))
            ns.UpdateSupply()
            ns.RefreshPanel()
        end)
        return row
    end

    ns.RefreshOwned = function()
        if byNeed then return ns.RefreshItems() end
        for _, row in ipairs(rows) do
            if row:IsShown() then row.owned:SetText(string.format(L.IN_BAGS, CountItem(row.itemID))) end
        end
    end

    ns.RefreshItems = function()
        local items = Items()
        local list = {}
        local query = (strlower or string.lower)(search:GetText())
        for id, e in pairs(items) do
            if type(e.name) ~= "string" or e.name:match("^Item %d+$") then e.name = GetName(id) end
            if not e.icon then e.icon = GetIcon(id) end
            if (selected == 1 or selected == Category(id)) and
                ((strlower or string.lower)(e.name):find(query, 1, true) or tostring(id):find(query, 1, true)) then
                list[#list + 1] = { id = id, e = e, need = byNeed and ns.Need(e, id) }
            end
        end
        table.sort(list, function(a, b)
            if (not not a.e.favorite) ~= (not not b.e.favorite) then return a.e.favorite end
            if byNeed and a.need ~= b.need then return a.need > b.need end
            if a.e.name == b.e.name then return a.id < b.id end
            return a.e.name < b.e.name
        end)

        for i, it in ipairs(list) do
            local row = rows[i]
            if not row then row = CreateRow(); rows[i] = row end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * (ROW_H + ROW_GAP))
            row.itemID = nil -- avoid writing slider updates to the previous item
            local amount = math.max(1, math.min(MAX_AMOUNT, it.e.amount or MAX_SLIDER))
            it.e.amount = amount
            row.icon:SetTexture(it.e.icon or QUESTION)
            row.name:SetText((it.e.favorite and "|cffffcc00* |r" or "") .. it.e.name)
            row.owned:SetText(string.format(L.IN_BAGS, CountItem(it.id)))
            row.maxEdit:SetText(FormatGold(it.e.maxPrice))
            SetRowAmount(row, amount)
            SetModeText(row, it.e)
            row.itemID = it.id
            row:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, #list * (ROW_H + ROW_GAP)))
        empty:SetText(next(items) and L.NO_MATCH or L.NO_ITEMS)
        if #list == 0 then empty:Show() else empty:Hide() end
    end
end

ns.BuildItemsPage = BuildItemsPage
