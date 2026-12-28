-- QuickStack - Main menu window and tabs
local ADDON, ns = ...
local DIALOG_BACKDROP = ns.DIALOG_BACKDROP
local GetMeta = ns.GetMeta
local L = ns.L
local NewButton = ns.NewButton
local NewFrame = ns.NewFrame
local SetSelected = ns.SetSelected

local pages, tabs = {}, {}
local PAGE_W = 552

local function ShowTab(key, here)
    for k, page in pairs(pages) do
        if k == key then page:Show() else page:Hide() end
    end
    for k, tab in pairs(tabs) do SetSelected(tab, k == key) end
    ns.menu.currentTab = key
    if key == "deals" then ns.RefreshDeals(here == true) end
    if key == "cart" then ns.RefreshCart() end
    if key == "items" and ns.RefreshItems then ns.RefreshItems() end
    if key == "prices" and ns.RefreshPrices then ns.RefreshPrices() end
    if key == "stats" and ns.RefreshStats then ns.RefreshStats() end
    if key == "profiles" and ns.RefreshProfiles then ns.RefreshProfiles() end
    if key == "settings" and ns.RefreshSettings then ns.RefreshSettings() end
end


local function BuildMenu()
    if ns.menu then return end
    ns.menu = NewFrame(UIParent, "QuickStackMenu")
    ns.menu:SetScale(ns.DB.menuScale or 1)
    ns.menu:SetSize(600, 620)
    ns.menu:SetPoint("CENTER")
    ns.menu:SetFrameStrata("DIALOG")
    ns.menu:SetMovable(true)
    ns.menu:EnableMouse(true)
    ns.menu:SetClampedToScreen(true)
    ns.menu:RegisterForDrag("LeftButton")
    ns.menu:SetScript("OnDragStart", ns.menu.StartMoving)
    ns.menu:SetScript("OnDragStop", ns.menu.StopMovingOrSizing)
    ns.menu:SetBackdrop(DIALOG_BACKDROP)
    ns.Theme()
    tinsert(UISpecialFrames, "QuickStackMenu")
    ns.menu:Hide()

    local header = ns.menu:CreateTexture(nil, "ARTWORK")
    header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
    header:SetSize(300, 64)
    header:SetPoint("TOP", 0, 12)
    local title = ns.menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", header, "TOP", 0, -14)
    title:SetText("QuickStack")

    local ver = ns.menu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", 26, 14)
    local version = (GetMeta and GetMeta(ADDON, "Version")) or ""
    ver:SetText("v" .. version:gsub("^v", ""))

    ns.menu.update = ns.menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ns.menu.update:SetPoint("BOTTOMRIGHT", -26, 14)
    ns.menu.update:SetJustifyH("RIGHT")

    -- close button: hides the menu explicitly and sits above everything else
    local close = CreateFrame("Button", nil, ns.menu, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetFrameLevel(ns.menu:GetFrameLevel() + 20)
    close:SetScript("OnClick", function() ns.menu:Hide() end)

    local tabDefs = {
        { key = "items", label = L.ITEMS },
        { key = "prices", label = L.PRICES },
        { key = "stats", label = L.STATS },
        { key = "profiles", label = L.PROFILES },
        { key = "settings", label = L.SETTINGS },
        { key = "bug", label = L.BUGREPORT },
    }
    for i, def in ipairs(tabDefs) do
        local t = NewButton(ns.menu, def.label, 88, 24)
        t:SetNormalFontObject("GameFontNormalSmall")
        t:SetHighlightFontObject("GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", 24 + (i - 1) * 92, -56)
        t:SetScript("OnClick", function() ShowTab(def.key) end)
        tabs[def.key] = t

        local page = CreateFrame("Frame", nil, ns.menu)
        page:SetPoint("TOPLEFT", 24, -92)
        page:SetPoint("BOTTOMRIGHT", -24, 28)
        page:Hide()
        pages[def.key] = page
    end

    local cart = NewButton(ns.menu, L.CART, 135, 23)
    cart:SetPoint("TOPLEFT", 24, -23)
    cart:SetScript("OnClick", function() ShowTab("cart") end)
    tabs.cart = cart
    pages.cart = CreateFrame("Frame", nil, ns.menu)
    pages.cart:SetPoint("TOPLEFT", 24, -92)
    pages.cart:SetPoint("BOTTOMRIGHT", -24, 28)
    pages.cart:Hide()
    ns.BuildCartPage(pages.cart)
    local deals = NewButton(ns.menu, L.DEALS, 138, 23)
    deals:SetPoint("TOPRIGHT", -36, -23)
    deals:SetScript("OnClick", function() ShowTab("deals") end)
    tabs.deals = deals
    pages.deals = CreateFrame("Frame", nil, ns.menu)
    pages.deals:SetPoint("TOPLEFT", 24, -92)
    pages.deals:SetPoint("BOTTOMRIGHT", -24, 28)
    pages.deals:Hide()
    ns.BuildDeals(pages.deals)
    ns.BuildItemsPage(pages.items)
    ns.BuildPricesPage(pages.prices)
    ns.BuildStatsPage(pages.stats)
    ns.BuildProfilesPage(pages.profiles)
    ns.BuildSettingsPage(pages.settings)
    ns.BuildBugPage(pages.bug)
    if ns.UpdateBanner then ns.UpdateBanner() end
end

ns.ToggleMenu = function()
    BuildMenu()
    if ns.menu:IsShown() then
        ns.menu:Hide()
    else
        ns.menu:Show()
        ShowTab(ns.menu.currentTab or "items")
    end
end

function ns.OpenDeals(here)
    BuildMenu()
    ns.menu:Show()
    ShowTab("deals", here)
end

function ns.OpenCart()
    BuildMenu()
    ns.menu:Show()
    ns.ResetCartTab()
    ShowTab("cart")
end

ns.PAGE_W = PAGE_W
