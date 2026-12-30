-- Portable settings and profiles. Never evaluate imported text.
local _, ns = ...
local flags = {"autoAdd","showMinimap","showPanel","showTooltip","pricesMine","notifyUpdate",
    "debug","countBank","checkBags","hintCheaper","compact","dark","highCut","remindRestock"}
local function encode(s)
    return (s:gsub(".",function(c) return string.format("%02x",string.byte(c)) end))
end
local function decode(s)
    assert(#s > 0 and #s <= 192 and #s%2 == 0 and not s:find("[^%x]"))
    local name = s:gsub("%x%x",function(c) return string.char(tonumber(c,16)) end)
    assert(not name:find("[%c|]"))
    return name
end
function ns.ExportConfig()
    local d, bits = ns.DB, ""
    for _,k in ipairs(flags) do bits = bits .. (d[k] and "1" or "0") end
    local out = {table.concat({"QSC1",bits,d.modifier,d.budget,d.confirmGold,
        math.floor((d.menuScale or 1)*100+.5),d.statsSort,math.floor((d.minimap and d.minimap.minimapPos or d.minimapAngle)%360),
        encode(ns.ProfileName()),d.minProfit or 0},":")}
    for _,name in ipairs(ns.SortedProfileNames()) do
        out[#out+1] = "P:" .. encode(name)
        for id,e in pairs(d.profiles[name].items) do
            out[#out+1] = table.concat({"I",id,e.amount,e.mode == "target" and 1 or 0,
                e.maxPrice or 0,e.favorite and 1 or 0,e.skip and 1 or 0,e.auto and 1 or 0},":")
        end
    end
    for i=1,5 do
        local name = d.specs[ns.CharKey() .. "#" .. i]
        if name and d.profiles[name] then out[#out+1] = "S:" .. i .. ":" .. encode(name) end
    end
    return table.concat(out,";") .. ";END"
end

local function number(s,lo,hi)
    local n = tonumber(s)
    assert(n and n >= lo and n <= hi and n == math.floor(n))
    return n
end
local function parse(text)
    assert(#text < 500000)
    local header,body = text:match("^%s*([^;]+);(.+);END%s*$")
    local minimum = "0"
    if select(2,header:gsub(":","")) == 9 then
        header,minimum = header:match("^(.*):(%d+)$")
    end
    local bits,mod,budget,confirm,scale,sort,angle,active = header:match(
        "^QSC1:([01]+):(%a+):(%d+):(%d+):(%d+):(%a+):(%d+):(%x+)$")
    -- exports of older versions have fewer switches: use the default for the rest
    assert(#bits >= 12)
    while #bits < #flags do bits = bits .. (ns.defaults[flags[#bits+1]] and "1" or "0") end
    assert(#bits == #flags and (mod=="alt" or mod=="ctrl" or mod=="shift"))
    assert(sort=="name" or sort=="spent")
    local d = {minProfit=number(minimum,0,99999),modifier=mod,budget=number(budget,0,99999),confirmGold=number(confirm,0,99999),
        menuScale=number(scale,70,120)/100,statsSort=sort,minimapAngle=number(angle,0,359)}
    for i,k in ipairs(flags) do d[k] = bits:sub(i,i)=="1" end
    local profiles, specs, items = {}, {}
    for part in (body..";"):gmatch("(.-);") do
        if part:sub(1,2)=="P:" then
            local name = decode(part:sub(3))
            assert(not profiles[name])
            items = {}
            profiles[name] = {items=items}
        elseif part:sub(1,2)=="S:" then
            local i,name = part:match("^S:([1-5]):(%x+)$")
            name = decode(name)
            assert(profiles[name])
            specs[ns.CharKey().."#"..i] = name
        else
            local id,q,t,p,f,x,a = part:match("^I:(%d+):(%d+):([01]):(%d+):([01]):([01]):([01])$")
            id = number(id,1,2147483647)
            assert(items and not items[id])
            p = number(p,0,999999999999)
            items[id] = {name=ns.GetName(id),icon=ns.GetIcon(id),amount=number(q,1,ns.MAX_AMOUNT),
                mode=t=="1" and "target" or "click",maxPrice=p>0 and p or nil,
                favorite=f=="1",skip=x=="1",auto=a=="1" and t=="1"}
        end
    end
    active = decode(active)
    assert(profiles[active] and profiles.Default)
    return {settings=d,profiles=profiles,specs=specs,active=active}
end

function ns.ReadConfig(text)
    local ok, data = pcall(parse,text)
    if ok then return data end
end

function ns.ApplyConfig(data)
    local db = ns.DB
    if ns.atMerchant then return end
    for k,v in pairs(data.settings) do db[k]=v end
    for name,p in pairs(data.profiles) do db.profiles[name]=p end
    for i=1,5 do
        local key = ns.CharKey().."#"..i
        db.specs[key] = data.specs[key]
    end
    db.chars[ns.CharKey()] = data.active
    if db.minimap then db.minimap.minimapPos = db.minimapAngle end
    ns.RefreshMinimap()
    if ns.menu then ns.menu:SetScale(db.menuScale); ns.Theme() end
    ns.RefreshAll()
end

function ns.ConfigButtons(page, edit)
    local out = ns.NewButton(page, ns.L.CONFIG_OUT, 258, 24)
    out:SetPoint("TOPLEFT", 0, -350)
    out:SetScript("OnClick",function()
        edit:SetText(ns.ExportConfig()); edit:SetFocus(); edit:HighlightText()
    end)
    local input = ns.NewButton(page, ns.L.CONFIG_IN, 258, 24)
    input:SetPoint("TOPLEFT", 270, -350)
    local hint = ns.NewText(page,"GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 0, -384)
    hint:SetWidth(534)
    hint:SetText(ns.L.CONFIG_HINT)
    local armed
    input:SetScript("OnClick",function()
        local text = edit:GetText()
        local data = ns.ReadConfig(text)
        if not data or ns.atMerchant then ns.Print(ns.L.IMPORT_FAIL); return end
        if armed ~= text then
            armed = text
            input:SetText(ns.L.RESET_CONFIRM)
            if C_Timer and C_Timer.After then C_Timer.After(8,function()
                armed = nil; input:SetText(ns.L.CONFIG_IN)
            end) end
            return
        end
        armed = nil
        input:SetText(ns.L.CONFIG_IN)
        ns.ApplyConfig(data)
        ns.Print(ns.L.OK)
    end)
    local spec = ns.NewButton(page, "", 528, 24)
    spec:SetPoint("TOPLEFT", 0, -442)
    local function refresh()
        local key = ns.SpecKey()
        if key then
            spec:SetText(ns.L.SPEC .. "  " .. (ns.DB.specs[key] or "—"))
            spec:Show()
        else spec:Hide() end
    end
    spec:SetScript("OnClick", function()
        local key = ns.SpecKey()
        if not key then return end
        if ns.DB.specs[key] == ns.ProfileName() then ns.DB.specs[key]=nil
        else ns.DB.specs[key]=ns.ProfileName() end
        refresh()
    end)
    ns.RefreshSpec = refresh
    refresh()
end
