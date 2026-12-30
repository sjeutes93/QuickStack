-- QuickStack - Menu page: bug report
local ADDON, ns = ...
local BUG_URL = ns.BUG_URL
local Box = ns.Box
local GetMeta = ns.GetMeta
local Items = ns.Items
local L = ns.L
local NewButton = ns.NewButton
local NewMultiline = ns.NewMultiline
local NewText = ns.NewText
local PAGE_W = ns.PAGE_W
local ProfileName = ns.ProfileName
local TPL = ns.TPL

-- addons that commonly interact with vendor windows and tooltips
local KNOWN_ADDONS = {
    "ElvUI", "Bagnon", "Baganator", "AdiBags", "TradeSkillMaster", "Auctionator",
    "Leatrix_Plus", "Details", "WeakAuras", "BugSack", "BugGrabber", "TitanPanel", "Vendor",
}

local function BuildBugPage(page)
    local label = NewText(page, "GameFontNormal")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(L.DESCRIBE)

    local inputBox, input = NewMultiline(page, PAGE_W, 130)
    inputBox:SetPoint("TOPLEFT", 0, -22)

    local create = NewButton(page, L.CREATE_REPORT, 150, 24)
    create:SetPoint("TOPLEFT", 0, -160)
    local clearLog = NewButton(page, L.CLEAR_LOG, 150, 24)
    clearLog:SetPoint("TOPLEFT", 160, -160)
    clearLog:SetScript("OnClick", function()
        wipe(ns.DB.errors)
        wipe(ns.debugLog)
    end)

    local hint = NewText(page, "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 0, -194)
    hint:SetWidth(PAGE_W)
    hint:SetWordWrap(true)
    hint:SetText(L.BUG_HINT .. " " .. L.BUG_AUTO)

    local outBox, output = NewMultiline(page, PAGE_W, 110)
    outBox:SetPoint("TOPLEFT", 0, -244)

    if BUG_URL ~= "" then
        local urlLabel = NewText(page, "GameFontNormalSmall")
        urlLabel:SetPoint("TOPLEFT", 0, -364)
        urlLabel:SetText(L.REPORT_PAGE)
        local url = CreateFrame("EditBox", nil, page, TPL)
        url:SetSize(PAGE_W, 26)
        url:SetPoint("TOPLEFT", 0, -382)
        Box(url)
        url:SetFontObject(ChatFontNormal)
        url:SetAutoFocus(false)
        url:SetTextInsets(8, 8, 0, 0)
        url:SetText(BUG_URL)
        url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        url:SetScript("OnTextChanged", function(self, user) if user then self:SetText(BUG_URL) end end)
    end

    create:SetScript("OnClick", function()
        local wowVersion, build, _, toc = GetBuildInfo()
        local count = 0
        for _ in pairs(Items()) do count = count + 1 end
        local lines = {
            string.format("QuickStack %s", (GetMeta and GetMeta(ADDON, "Version")) or "?"),
            string.format("WoW %s (build %s, interface %s), locale %s",
                tostring(wowVersion), tostring(build), tostring(toc), tostring(GetLocale())),
            string.format("Modifier: %s, auto-add: %s, profile: %s, listed items: %d",
                tostring(ns.DB.modifier), tostring(ns.DB.autoAdd), ProfileName(), count),
        }
        local loaded = {}
        local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
        if isLoaded then
            for _, name in ipairs(KNOWN_ADDONS) do
                if isLoaded(name) then loaded[#loaded + 1] = name end
            end
        end
        if #loaded > 0 then lines[#lines + 1] = "Other addons: " .. table.concat(loaded, ", ") end
        local errors = ns.DB.errors
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Captured errors: " .. #errors
        for _, e in ipairs(errors) do
            lines[#lines + 1] = date("%d.%m. %H:%M", e.t) .. (e.n and ("  (x" .. e.n .. ")") or "") .. "  " .. e.msg
        end
        local log = ns.debugLog
        if #log > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "Debug log (last " .. math.min(15, #log) .. " lines):"
            for i = math.max(1, #log - 14), #log do lines[#lines + 1] = log[i] end
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Problem:"
        lines[#lines + 1] = input:GetText() or ""
        local text = table.concat(lines, "\n")
        output:SetText(text)
        output:SetFocus()
        output:HighlightText()
    end)
end

ns.BuildBugPage = BuildBugPage
