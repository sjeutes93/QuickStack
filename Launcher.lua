-- QuickStack - Minimap button / LibDataBroker launcher
local ADDON, ns = ...
local L = ns.L
local defaults = ns.defaults

----------------------------------------------------------------------
-- Minimap button (draggable along the minimap edge; round and square minimaps)
----------------------------------------------------------------------
local mmButton, broker, badge
-- "Top up to" items below their target, sorted by name. Skipped items are left out.
local function LowItems()
    local low = {}
    for id, entry in pairs(ns.Items()) do
        if entry.mode == "target" and not entry.skip then
            local need, have = ns.Need(entry, id)
            if need > 0 then
                low[#low + 1] = { name = entry.name or ("Item " .. id), have = have or 0, amount = entry.amount }
            end
        end
    end
    table.sort(low, function(a, b) return a.name < b.name end)
    return low
end

local MAX_TOOLTIP = 12
local function SupplyTooltip(tt)
    ns.Dashboard(tt)
    local low = LowItems()
    for i = 1, math.min(MAX_TOOLTIP, #low) do
        tt:AddDoubleLine(low[i].name, low[i].have .. "/" .. low[i].amount, 1, .8, .3, 1, .5, .2)
    end
    if #low > MAX_TOOLTIP then tt:AddLine("+" .. (#low - MAX_TOOLTIP), .7, .7, .7) end
end

-- One chat line per session with the items that are running low
function ns.RestockReminder()
    if not (ns.DB and ns.DB.remindRestock) then return end
    local low = LowItems()
    if #low == 0 then return end
    local parts = {}
    for i = 1, math.min(5, #low) do
        parts[i] = string.format("%s %d/%d", low[i].name, low[i].have, low[i].amount)
    end
    if #low > 5 then parts[#parts + 1] = "+" .. (#low - 5) end
    ns.Print(string.format(L.RESTOCK_REMINDER, table.concat(parts, ", ")))
end

function ns.UpdateSupply()
    if not ns.DB then return end
    local low = false
    for id, entry in pairs(ns.Items()) do
        if entry.mode == "target" and not entry.skip and ns.Need(entry, id) > 0 then low = true; break end
    end
    if badge then badge:SetText(low and "|cffff6600!|r" or "") end
    if broker then broker.icon = low and "Interface\\Icons\\INV_Misc_Bag_10" or "Interface\\Icons\\INV_Misc_Coin_01" end
end
local atan2 = math.atan2 or math.atan
local SHAPES = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local function UpdateMinimapPosition()
    if not mmButton then return end
    local angle = math.rad(ns.DB.minimapAngle or 215)
    local x, y = math.cos(angle), math.sin(angle)
    local q = 1
    if x < 0 then q = q + 1 end
    if y > 0 then q = q + 2 end
    local shape = (GetMinimapShape and GetMinimapShape()) or "ROUND"
    local quad = SHAPES[shape] or SHAPES.ROUND
    local w = (Minimap:GetWidth() / 2) + 5
    local h = (Minimap:GetHeight() / 2) + 5
    if quad[q] then
        x, y = x * w, y * h
    else
        local dw = math.sqrt(2 * w * w) - 10
        local dh = math.sqrt(2 * h * h) - 10
        x = math.max(-w, math.min(x * dw, w))
        y = math.max(-h, math.min(y * dh, h))
    end
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local ldbIcon -- LibDBIcon-1.0, if available

local function UpdateMinimapVisibility()
    if ldbIcon then
        ns.DB.minimap.hide = not ns.DB.showMinimap
        if ns.DB.showMinimap then ldbIcon:Show(ADDON) else ldbIcon:Hide(ADDON) end
        return
    end
    if not mmButton then return end
    if ns.DB.showMinimap then mmButton:Show() else mmButton:Hide() end
end

local function ResetMinimapPosition()
    ns.DB.minimapAngle = defaults.minimapAngle
    if ldbIcon then
        ns.DB.minimap.minimapPos = defaults.minimapAngle
        ldbIcon:Refresh(ADDON, ns.DB.minimap)
    else
        UpdateMinimapPosition()
    end
end


local function CreateMinimapButton()
    local b = CreateFrame("Button", "QuickStackMinimapButton", Minimap)
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(19, 19)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetPoint("TOPLEFT", 6, -5)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    local function OnUpdate()
        local mx, my = Minimap:GetCenter()
        local scale = Minimap:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        cx, cy = cx / scale, cy / scale
        ns.DB.minimapAngle = math.deg(atan2(cy - my, cx - mx))
        UpdateMinimapPosition()
    end
    b:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", OnUpdate)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function() ns.ToggleMenu() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("QuickStack", 1, 0.82, 0)
        GameTooltip:AddLine(L.MM_LEFT, 1, 1, 1)
        GameTooltip:AddLine(L.MM_DRAG, 0.7, 0.7, 0.7)
        SupplyTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    badge = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    badge:SetPoint("TOPRIGHT", 0, 0)
    mmButton = b
    UpdateMinimapPosition()
    UpdateMinimapVisibility()
end

-- Uses LibDataBroker / LibDBIcon when another addon provides them (then the button
-- also shows up in minimap button bags and broker displays); otherwise own button.
local function SetupLauncher()
    local stub = LibStub
    local ldb = stub and stub("LibDataBroker-1.1", true)
    if not ldb then
        CreateMinimapButton()
        return
    end
    local obj = ldb:GetDataObjectByName(ADDON) or ldb:NewDataObject(ADDON, {
        type = "launcher",
        text = "QuickStack",
        icon = "Interface\\Icons\\INV_Misc_Coin_01",
        OnClick = function() ns.ToggleMenu() end,
        OnTooltipShow = function(tt)
            tt:AddLine("QuickStack", 1, 0.82, 0)
            SupplyTooltip(tt)
            tt:AddLine(L.MM_LEFT, 1, 1, 1)
            tt:AddLine(L.MM_DRAG, 0.7, 0.7, 0.7)
        end,
    })
    local icon = stub("LibDBIcon-1.0", true)
    if not (obj and icon) then
        if not mmButton then CreateMinimapButton() end
        return
    end
    ns.DB.minimap = ns.DB.minimap or {}
    ns.DB.minimap.minimapPos = ns.DB.minimap.minimapPos or ns.DB.minimapAngle
    ns.DB.minimap.hide = not ns.DB.showMinimap
    broker = obj
    ldbIcon = icon
    if not icon:IsRegistered(ADDON) then icon:Register(ADDON, obj, ns.DB.minimap) end
    UpdateMinimapVisibility()
end

function ns.RefreshMinimap()
    if ldbIcon then ldbIcon:Refresh(ADDON, ns.DB.minimap) else UpdateMinimapPosition() end
    UpdateMinimapVisibility()
end
ns.ResetMinimapPosition = ResetMinimapPosition
ns.SetupLauncher = SetupLauncher
ns.UpdateMinimapVisibility = UpdateMinimapVisibility
