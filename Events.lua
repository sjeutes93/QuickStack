-- QuickStack - Events and slash command
local ADDON, ns = ...
local CheaperHint = ns.CheaperHint
local InitStats = ns.InitStats
local StatsBaseline = ns.StatsBaseline
local StatsReconcile = ns.StatsReconcile
local StatsSchedule = ns.StatsSchedule
local InstallErrorCapture = ns.InstallErrorCapture
local BroadcastVersion = ns.BroadcastVersion
local CompareVersions = ns.CompareVersions
local CreateOptionsPanel = ns.CreateOptionsPanel
local HookButtons = ns.HookButtons
local HookTooltips = ns.HookTooltips
local L = ns.L
local MODIFIERS = ns.MODIFIERS
local NotifyUpdate = ns.NotifyUpdate
local OnMerchantClosed = ns.OnMerchantClosed
local OnRemoteVersion = ns.OnRemoteVersion
local OpenOptions = ns.OpenOptions
local OwnVersion = ns.OwnVersion
local PREFIX = ns.PREFIX
local ParseVersion = ns.ParseVersion
local Print = ns.Print
local ScanMerchant = ns.ScanMerchant
local SetupLauncher = ns.SetupLauncher
local defaults = ns.defaults

----------------------------------------------------------------------
-- Events & slash command
----------------------------------------------------------------------
local scheduled
local function UpdateMerchant()
    scheduled = nil
    if not ns.atMerchant then return end
    ScanMerchant()
    ns.RefreshPanel()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
pcall(frame.RegisterEvent, frame, "PLAYER_SPECIALIZATION_CHANGED")
pcall(frame.RegisterEvent, frame, "ACTIVE_TALENT_GROUP_CHANGED")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_MONEY")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        QuickStackDB = QuickStackDB or {}
        ns.DB = QuickStackDB
        -- migrate the item list of versions before 1.3 into the "Default" profile
        if ns.DB.items and not ns.DB.profiles then
            ns.DB.profiles = { Default = { items = ns.DB.items } }
        end
        ns.DB.items = nil
        for k, v in pairs(defaults) do
            if ns.DB[k] == nil then
                if type(v) == "table" then ns.DB[k] = {} else ns.DB[k] = v end
            end
        end
        if not ns.DB.profiles.Default then ns.DB.profiles.Default = { items = {} } end
        if not MODIFIERS[ns.DB.modifier] then ns.DB.modifier = "alt" end
        InitStats()
        ns.CleanPrices()
        if not ParseVersion(ns.DB.newestSeen) then ns.DB.newestSeen = nil end
        HookTooltips()
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        elseif RegisterAddonMessagePrefix then
            RegisterAddonMessagePrefix(PREFIX)
        end
        -- forget an old update hint once the addon has been updated
        local own, seen = ParseVersion(OwnVersion()), ParseVersion(ns.DB.newestSeen)
        if own and seen and CompareVersions(seen, own) <= 0 then
            ns.DB.newestSeen, ns.DB.notifiedVersion = nil, nil
        end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" or (event == "PLAYER_SPECIALIZATION_CHANGED" and arg1 == "player") then
        ns.SwitchSpec()
    elseif event == "PLAYER_LOGIN" then
        if ns.DB then
            ns.SwitchSpec()
            SetupLauncher()
            ns.AttachRecipeButton()
            ns.UpdateSupply()
            InstallErrorCapture()
            CreateOptionsPanel()
        end
    elseif event == "ADDON_LOADED" and ns.DB then
        ns.AttachRecipeButton()
    elseif event == "PLAYER_MONEY" then
        ns.CheckPurchase()
    elseif event == "MERCHANT_SHOW" then
        ns.CancelPurchase()
        OnMerchantClosed() -- forget the previous vendor if its close event never came
        ns.BeginVisit()
        ns.atMerchant = true
        HookButtons()
        StatsBaseline()
        ScanMerchant()
        ns.RefreshPanel()
        CheaperHint()
        if not (InCombatLockdown and InCombatLockdown()) then ns.BuyAll(true) end
        if ns.menu and ns.menu:IsShown() and ns.menu.currentTab == "prices" then ns.RefreshPrices() end
    elseif event == "MERCHANT_UPDATE" or event == "GET_ITEM_INFO_RECEIVED" then
        if event == "GET_ITEM_INFO_RECEIVED" then
            local vendor = ns.GetCurrentVendor()
            if not arg2 or not vendor or not vendor.waiting or not vendor.waiting[arg1] then return end
        end
        if ns.atMerchant and not scheduled then
            scheduled = true
            if C_Timer and C_Timer.After then C_Timer.After(0.1, UpdateMerchant) else UpdateMerchant() end
        end
    elseif event == "MERCHANT_CLOSED" then
        ns.InvalidateBags()
        ns.CheckPurchase(true)
        StatsReconcile(true)
        ns.atMerchant = false
        ns.CancelPurchase()
        OnMerchantClosed()
        if ns.RefreshCart then ns.RefreshCart() end
        if ns.menu and ns.menu:IsShown() and ns.menu.currentTab == "prices" then ns.RefreshPrices() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if ns.DB then
            NotifyUpdate()
            if not ns.reminded and C_Timer and C_Timer.After then
                ns.reminded = true
                C_Timer.After(10, ns.RestockReminder)
            end
            if C_Timer and C_Timer.After then C_Timer.After(8, BroadcastVersion) else BroadcastVersion() end
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if ns.DB then BroadcastVersion() end
    elseif event == "CHAT_MSG_ADDON" then
        if arg1 == PREFIX and ns.DB then OnRemoteVersion(arg2, arg3, arg4) end
    elseif event == "BAG_UPDATE_DELAYED" then
        if not ns.DB then return end
        ns.InvalidateBags()
        ns.CheckPurchase()
        ns.UpdateSupply()
        if ns.menu and ns.menu:IsShown() and ns.menu.currentTab == "items" then ns.RefreshOwned() end
        if ns.atMerchant then
            ns.RefreshPanel()
            StatsSchedule()
        end
    end
end)

-- /qs opens the menu; /qs alt | ctrl | shift sets the modifier directly
SLASH_QUICKSTACK1 = "/qs"
SLASH_QUICKSTACK2 = "/quickstack"
SlashCmdList["QUICKSTACK"] = function(msg)
    if not ns.DB then return end
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "ah" then ns.OpenDeals(); return end
    if msg == "cart" or msg == "warenkorb" then ns.OpenCart(); return end
    if ns.ShoppingCommand(msg) then return end
    if MODIFIERS[msg] then
        ns.DB.modifier = msg
        if ns.RefreshSettings then ns.RefreshSettings() end
        Print(string.format(L.MOD_SET, msg:upper()))
    elseif msg == "options" or msg == "config" then
        OpenOptions()
    else
        ns.ToggleMenu()
    end
end
