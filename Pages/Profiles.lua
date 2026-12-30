-- QuickStack - Menu page: profiles, export and import
local ADDON, ns = ...
local CharKey = ns.CharKey
local GetIcon = ns.GetIcon
local GetName = ns.GetName
local Items = ns.Items
local L = ns.L
local MAX_AMOUNT = ns.MAX_AMOUNT
local NewButton = ns.NewButton
local NewInput = ns.NewInput
local NewMultiline = ns.NewMultiline
local NewText = ns.NewText
local PAGE_W = ns.PAGE_W
local Print = ns.Print
local ProfileName = ns.ProfileName
local RefreshAll = ns.RefreshAll
local SortedProfileNames = ns.SortedProfileNames

-- Export / import --------------------------------------------------------
local function ExportItems()
    local ids = {}
    for id in pairs(Items()) do ids[#ids + 1] = id end
    table.sort(ids)
    local parts = { "QS2" }
    for _, id in ipairs(ids) do
        local e = Items()[id]
        parts[#parts + 1] = id .. ":" .. (e.amount or 1) .. ":" .. ((e.mode == "target") and "t" or "c") .. ":" .. (e.maxPrice or 0)
    end
    return table.concat(parts, ";")
end

local function ImportItems(text)
    text = (text or ""):gsub("%s+", "")
    local version = text:sub(1, 4)
    if version ~= "QS1;" and version ~= "QS2;" then return nil end
    local entries = {}
    local pattern = version == "QS2;" and "^(%d+):(%d+):([ct]):(%d+)$" or "^(%d+):(%d+):([ct])$"
    for row in (text:sub(5) .. ";"):gmatch("(.-);") do
        local id, amount, mode, extra = row:match(pattern)
        id = tonumber(id)
        if not id or id < 1 or id > 2147483647 or (extra and tonumber(extra) == math.huge) then return nil end
        entries[#entries + 1] = { id, tonumber(amount), mode, tonumber(extra) }
    end
    for _, row in ipairs(entries) do
        local id, amount, mode, limit = row[1], row[2], row[3], row[4]
        local e = Items()[id]
        if not e then
            e = { name = GetName(id), icon = GetIcon(id) }
            Items()[id] = e
        end
        e.auto = nil
        e.amount = math.max(1, math.min(MAX_AMOUNT, amount))
        e.mode = (mode == "t") and "target" or "click"
        if version == "QS2;" then
            e.maxPrice = (limit and limit > 0) and limit or nil
        end
    end
    return #entries
end

local function BuildProfilesPage(page)
    local label = NewText(page, "GameFontNormal")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(L.PROFILE_FOR)

    local prev = NewButton(page, "<", 30, 24)
    prev:SetPoint("TOPLEFT", 0, -22)
    local nameText = NewText(page, "GameFontHighlightLarge")
    nameText:SetPoint("TOPLEFT", 40, -26)
    nameText:SetWidth(220)
    local nextB = NewButton(page, ">", 30, 24)
    nextB:SetPoint("TOPLEFT", 270, -22)

    local function Cycle(step)
        local names = SortedProfileNames()
        local cur = ProfileName()
        local idx = 1
        for i, n in ipairs(names) do if n == cur then idx = i end end
        idx = ((idx - 1 + step) % #names) + 1
        ns.DB.chars[CharKey()] = names[idx]
        RefreshAll()
    end
    prev:SetScript("OnClick", function() Cycle(-1) end)
    nextB:SetScript("OnClick", function() Cycle(1) end)

    local newLabel = NewText(page, "GameFontHighlightSmall")
    newLabel:SetPoint("TOPLEFT", 0, -62)
    newLabel:SetText(L.NEW_NAME)
    local nameInput = NewInput(page, 220, 24, false)
    nameInput:SetPoint("TOPLEFT", 6, -78)
    nameInput:SetMaxLetters(24)

    local function CreateProfile(copy)
        local name = (nameInput:GetText() or ""):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if name == "" then return end
        if ns.DB.profiles[name] then Print(L.PROFILE_EXISTS) return end
        local items = {}
        if copy then
            for id, e in pairs(Items()) do
                items[id] = { name = e.name, icon = e.icon, amount = e.amount, mode = e.mode, maxPrice = e.maxPrice, favorite = e.favorite, skip = e.skip }
            end
        end
        ns.DB.profiles[name] = { items = items }
        ns.DB.chars[CharKey()] = name
        nameInput:SetText("")
        nameInput:ClearFocus()
        Print(string.format(L.PROFILE_CREATED, name))
        RefreshAll()
    end
    local create = NewButton(page, L.CREATE, 100, 24)
    create:SetPoint("TOPLEFT", 240, -78)
    create:SetScript("OnClick", function() CreateProfile(false) end)
    local dup = NewButton(page, L.DUPLICATE, 110, 24)
    dup:SetPoint("TOPLEFT", 346, -78)
    dup:SetScript("OnClick", function() CreateProfile(true) end)

    local del = NewButton(page, L.DELETE_PROFILE, 220, 24)
    del:SetPoint("TOPLEFT", 0, -114)
    del:SetScript("OnClick", function()
        local cur = ProfileName()
        if cur == "Default" then return end
        ns.DB.profiles[cur] = nil
        for k,v in pairs(ns.DB.specs) do if v == cur then ns.DB.specs[k] = nil end end
        for key, n in pairs(ns.DB.chars) do
            if n == cur then ns.DB.chars[key] = nil end
        end
        RefreshAll()
    end)
    page.deleteButton = del

    local exLabel = NewText(page, "GameFontHighlightSmall")
    exLabel:SetPoint("TOPLEFT", 0, -158)
    exLabel:SetText(L.EXPORT_LABEL)
    local box, edit = NewMultiline(page, PAGE_W, 130)
    box:SetPoint("TOPLEFT", 0, -176)

    local export = NewButton(page, L.EXPORT, 120, 24)
    export:SetPoint("TOPLEFT", 0, -314)
    export:SetScript("OnClick", function()
        edit:SetText(ExportItems())
        edit:SetFocus()
        edit:HighlightText()
    end)
    local import = NewButton(page, L.IMPORT, 120, 24)
    import:SetPoint("TOPLEFT", 130, -314)
    import:SetScript("OnClick", function()
        local n = ImportItems(edit:GetText())
        if n then
            Print(string.format(L.IMPORTED, n))
            RefreshAll()
        else
            Print(L.IMPORT_FAIL)
        end
    end)

    if ns.ConfigButtons then ns.ConfigButtons(page, edit) end
    ns.RefreshProfiles = function()
        if ns.RefreshSpec then ns.RefreshSpec() end
        nameText:SetText(ProfileName())
        if ProfileName() == "Default" then del:Disable() else del:Enable() end
    end
end

ns.BuildProfilesPage = BuildProfilesPage
