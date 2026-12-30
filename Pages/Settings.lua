-- QuickStack - Menu page: settings
local ADDON, ns = ...
local L = ns.L
local NewButton = ns.NewButton
local NewCheck = ns.NewCheck
local NewInput = ns.NewInput
local NewText = ns.NewText
local PAGE_W = ns.PAGE_W
local Print = ns.Print
local RefreshAll = ns.RefreshAll
local ResetMinimapPosition = ns.ResetMinimapPosition
local ScanMerchant = ns.ScanMerchant
local SetSelected = ns.SetSelected
local UpdateMinimapVisibility = ns.UpdateMinimapVisibility

local function BuildSettingsPage(page)
    local label = NewText(page, "GameFontNormal")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(L.MODIFIER)

    local modButtons = {}
    local x = 0
    for _, key in ipairs({ "alt", "ctrl", "shift" }) do
        local b = NewButton(page, key:sub(1, 1):upper() .. key:sub(2), 90, 24)
        b:SetPoint("TOPLEFT", x, -22)
        b:SetScript("OnClick", function()
            ns.DB.modifier = key
            ns.RefreshSettings()
        end)
        modButtons[key] = b
        x = x + 96
    end

    local note = NewText(page, "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", 0, -56)
    note:SetWidth(PAGE_W)
    note:SetWordWrap(true)
    note:SetText(L.MODIFIER_NOTE)

    local c1 = NewCheck(page, L.AUTO_ADD,
        function() return ns.DB.autoAdd end, function(v) ns.DB.autoAdd = v end)
    c1:SetPoint("TOPLEFT", 0, -92)
    local c2 = NewCheck(page, L.SHOW_PANEL,
        function() return ns.DB.showPanel end,
        function(v) ns.DB.showPanel = v; ns.RefreshPanel() end)
    c2:SetPoint("TOPLEFT", 0, -122)
    local c3 = NewCheck(page, L.SHOW_TOOLTIP,
        function() return ns.DB.showTooltip end, function(v) ns.DB.showTooltip = v end)
    c3:SetPoint("TOPLEFT", 0, -152)
    local c4 = NewCheck(page, L.SHOW_MINIMAP,
        function() return ns.DB.showMinimap end,
        function(v) ns.DB.showMinimap = v; UpdateMinimapVisibility() end)
    c4:SetPoint("TOPLEFT", 0, -182)
    local c5 = NewCheck(page, L.NOTIFY_UPDATE,
        function() return ns.DB.notifyUpdate end, function(v) ns.DB.notifyUpdate = v end)
    c5:SetPoint("TOPLEFT", 0, -212)
    local c6 = NewCheck(page, L.DEBUG_MODE,
        function() return ns.DB.debug end, function(v) ns.DB.debug = v end)
    c6:SetPoint("TOPLEFT", 0, -242)
    local c7 = NewCheck(page, L.COUNT_BANK,
        function() return ns.DB.countBank end,
        function(v) ns.DB.countBank = v; ns.UpdateSupply(); ns.RefreshPanel() end)
    c7:SetPoint("TOPLEFT", 0, -272)
    local c8 = NewCheck(page, L.HINT_CHEAPER,
        function() return ns.DB.hintCheaper end, function(v)
            ns.DB.hintCheaper = v
            ns.destination = nil
            ns.RefreshPanel()
        end)
    c8:SetPoint("TOPLEFT", 0, -302)
    local c9 = NewCheck(page, L.CHECK_BAGS,
        function() return ns.DB.checkBags end, function(v) ns.DB.checkBags = v; ns.RefreshPanel() end)
    c9:SetPoint("TOPLEFT", 0, -332)

    local c10 = NewCheck(page, L.REMIND_RESTOCK,
        function() return ns.DB.remindRestock end, function(v) ns.DB.remindRestock = v end)
    c10:SetPoint("TOPLEFT", 0, -362)

    local confirmLabel = NewText(page, "GameFontHighlight")
    confirmLabel:SetPoint("TOPLEFT", 0, -400)
    confirmLabel:SetWidth(380)
    confirmLabel:SetText(L.CONFIRM_LABEL)
    local confirmInput = NewInput(page, 60, 22, true)
    confirmInput:SetPoint("TOPLEFT", 396, -396)
    confirmInput:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    confirmInput:SetScript("OnEditFocusLost", function(self)
        ns.DB.confirmGold = math.max(0, math.floor(tonumber(self:GetText()) or 0))
        self:SetText(tostring(ns.DB.confirmGold))
    end)

    local scale = NewButton(page, "", 76, 24)
    scale:SetPoint("TOPRIGHT", 0, -22)
    local function ShowScale()
        scale:SetText("UI " .. math.floor((ns.DB.menuScale or 1) * 100 + .5) .. "%")
    end
    scale:SetScript("OnClick", function()
        local percent = math.floor((ns.DB.menuScale or 1) * 100 + .5)
        ns.DB.menuScale = (percent >= 120 and 70 or percent + 10) / 100
        ns.menu:SetScale(ns.DB.menuScale)
        ShowScale()
    end)
    ShowScale()

    local reset = NewButton(page, L.RESET_MINIMAP, 240, 24)
    reset:SetPoint("TOPLEFT", 0, -430)
    reset:SetScript("OnClick", ResetMinimapPosition)
    local clear = NewButton(page, L.CLEAR_PRICES, 240, 24)
    clear:SetPoint("TOPLEFT", 250, -430)
    clear:SetScript("OnClick", function()
        wipe(ns.DB.prices)
        ns.destination = nil
        if ns.atMerchant then ScanMerchant() end
        RefreshAll()
        Print(L.PRICES_CLEARED)
    end)

    local info = NewText(page, "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", 0, -462)
    info:SetWidth(PAGE_W)
    info:SetWordWrap(true)
    info:SetText(L.UNLISTED)

    ns.RefreshSettings = function()
        ShowScale()
        for key, b in pairs(modButtons) do SetSelected(b, ns.DB.modifier == key) end
        c1:Refresh(); c2:Refresh(); c3:Refresh(); c4:Refresh(); c5:Refresh(); c6:Refresh(); c7:Refresh(); c8:Refresh(); c9:Refresh(); c10:Refresh()
        confirmInput:SetText(tostring(ns.DB.confirmGold or 0))
    end
end

ns.BuildSettingsPage = BuildSettingsPage
