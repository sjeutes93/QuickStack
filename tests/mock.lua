-- Minimal WoW API mock for QuickStack tests (Lua 5.1 like the game, or newer)
local M = {}
local printed = {}
M.printed = printed
_G.print = function(...) local t={} for i=1,select('#',...) do t[i]=tostring((select(i,...))) end printed[#printed+1]=table.concat(t," ") end

-- generic frame ------------------------------------------------------
local Frame = {}
local function newFrame(parent)
  local f = setmetatable({_scripts={}, _shown=true, _parent=parent, _text=""}, Frame)
  return f
end
local retSelf = { CreateFontString=1, CreateTexture=1, GetThumbTexture=1, GetFontString=1, GetNormalTexture=1,
  GetHighlightTexture=1, GetParent=1, GetScrollChild=1, CreateAnimationGroup=1, CreateAnimation=1 }
Frame.__index = function(f, k)
  if type(k) ~= "string" or k:match("^[%l_]") then return nil end
  if retSelf[k] then return function(self) return newFrame(self) end end
  return function(self, ...)
    if k == "SetScript" then local n, fn = ...; self._scripts[n]=fn
    elseif k == "HookScript" then local n, fn = ...; self._scripts[n]=fn
    elseif k == "Show" then self._shown=true elseif k == "Hide" then self._shown=false
    elseif k == "IsShown" then return self._shown
    elseif k == "SetText" then self._text=... elseif k == "GetText" then return self._text
    elseif k == "GetID" then return self._id or 0 elseif k == "SetID" then self._id=...
    elseif k:match("^Get") or k:match("^Is") then return 0 end
  end
end
function _G.CreateFrame(kind, name, parent) local f=newFrame(parent); if name then _G[name]=f end; return f end
_G.UIParent = newFrame(); _G.Minimap = newFrame(); _G.GameTooltip = newFrame(); _G.MerchantFrame = newFrame()
_G.wipe = function(t) for k in pairs(t) do t[k]=nil end return t end
_G.strsplit = function(sep, s) local r={} for p in (s..sep):gmatch("(.-)"..sep:gsub("%p","%%%0")) do r[#r+1]=p end return (table.unpack or unpack)(r) end
_G.date = os.date
_G.tinsert, _G.tremove, _G.format, _G.strtrim = table.insert, table.remove, string.format, function(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
_G.YES, _G.NO = "Yes", "No"
_G.GetLocale = function() return "enUS" end
_G.UnitName = function() return "Tester" end
_G.GetRealmName = function() return "Realm" end
_G.GetZoneText = function() return "Stormwind" end
_G.UnitGUID = function() return "Creature-0-1-2-3-"..(M.npcID or 1000).."-0" end
_G.IsAltKeyDown = function() return M.alt end
_G.IsControlKeyDown = function() return false end
_G.IsShiftKeyDown = function() return false end
_G.NUM_BAG_SLOTS = 4
_G.UISpecialFrames = {}
_G.MERCHANT_ITEMS_PER_PAGE = 10
_G.Enum = { BagIndex = { ReagentBag = 5 }, TooltipDataType = {} }
_G.bit = { band = function(a,b) local r, p = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + p end a, b, p = math.floor(a/2), math.floor(b/2), p * 2 end return r end }

-- timers: run only when the test says so --------------------------------
M.timers = {}
_G.C_Timer = { After = function(sec, fn) M.timers[#M.timers+1] = { sec=sec, fn=fn } end }
function M.runTimers() local t=M.timers; M.timers={}; for _,x in ipairs(t) do x.fn() end end
_G.time = function() return M.now end
M.now = 1800000000

-- game state -----------------------------------------------------------
M.money = 100000
M.bags = {}          -- itemID -> count
M.freeSlots = 20
M.reagentSlots = 0
M.sell, M.reagent = {}, {}
M.maxStack = {}      -- itemID -> stack size
M.vendor = {}        -- list of {id,name,price,bundle,stock,extended,purchasable}
M.bought = {}        -- log of BuyMerchantItem calls
M.deliver = true     -- false: purchase is accepted by the game but nothing arrives
M.pos = { map = 84, x = 0.5, y = 0.5 }

_G.GetMoney = function() return M.money end
_G.C_Item = {
  GetItemCount = function(id) return M.bags[id] or 0 end,
  GetItemIconByID = function() return 1 end,
  GetItemInfo = function(id)
    return "Item"..id, nil, 1, 1, 1, "", "", M.maxStack[id] or 20, "", 1, M.sell[id] or 0, 0, 0, 0, 0, nil, M.reagent[id] or false end,
  GetItemMaxStackSizeByID = function(id) return M.maxStack[id] or 20 end,
  GetItemFamily = function() return 0 end,
}
_G.C_Container = {
  GetContainerNumFreeSlots = function(bag)
    if bag == 0 then return M.freeSlots, 0 elseif bag == 5 then return M.reagentSlots, 0 end return 0, 0 end,
  GetContainerNumSlots = function(bag) if bag ~= 0 then return 0 end local n = 0 for _ in pairs(M.bags) do n = n + 1 end return n end,
  -- one slot per item is enough for counting
  GetContainerItemInfo = function(bag, slot)
    local ids = {} for id in pairs(M.bags) do ids[#ids+1] = id end table.sort(ids)
    local id = ids[slot]; if not id or M.bags[id] < 1 then return nil end
    return { itemID = id, stackCount = M.bags[id] } end,
}
_G.C_MerchantFrame = { GetItemInfo = function(i)
  local v = M.vendor[i]; if not v then return nil end
  return { name=v.name, price=v.price, stackCount=v.bundle or 1, numAvailable=v.stock or -1,
           hasExtendedCost=v.extended or false, isPurchasable = v.purchasable ~= false } end }
_G.GetMerchantNumItems = function() return #M.vendor end
_G.GetMerchantItemLink = function(i) local v=M.vendor[i]; return v and ("|cffffffff|Hitem:"..v.id..":0|h["..v.name.."]|h|r") end
_G.GetMerchantItemMaxStack = function(i) local v=M.vendor[i]; return v and (M.maxStack[v.id] or 20) end
M.inflight = {}
_G.BuyMerchantItem = function(i, q)
  local v = M.vendor[i]; M.bought[#M.bought+1] = { index=i, q=q, id=v and v.id }
  if v and M.deliver then M.inflight[#M.inflight+1] = { v=v, q=q, partial=M.partial } end
end
-- the server answers later: apply the purchases, then fire the events
local function deliverAll()
  local list = M.inflight; M.inflight = {}
  for _, r in ipairs(list) do
    local q = r.partial and math.floor(r.q / 2) or r.q
    M.money = M.money - r.v.price * q / (r.v.bundle or 1)
    M.bags[r.v.id] = (M.bags[r.v.id] or 0) + q
    if r.v.stock and r.v.stock >= 0 then r.v.stock = r.v.stock - q / (r.v.bundle or 1) end
  end
end
_G.C_Map = { GetBestMapForUnit = function() return M.pos and M.pos.map end,
  GetPlayerMapPosition = function() return M.pos and { GetXY = function() return M.pos.x, M.pos.y end } end,
  GetWorldPosFromMapPos = function(map, v) return 0, { GetXY = function() return v.x*1000, v.y*1000 end } end }
_G.CreateVector2D = function(x, y) return { x=x, y=y, GetXY=function(s) return s.x, s.y end } end
_G.StaticPopupDialogs = {}
M.popup = nil
M.sent = {}
_G.StaticPopup_Show = function(name, text) if M.noPopup then return nil end M.popup = { name=name, text=text }; return M.popup end
_G.StaticPopup_Hide = function() M.popup = nil end
_G.SlashCmdList = {}
_G.seterrorhandler = function() end; _G.geterrorhandler = function() end
_G.C_AddOns = { GetAddOnMetadata = function() return "1.12.0" end }
_G.C_ChatInfo = { RegisterAddonMessagePrefix=function() end, SendAddonMessage=function(p, t, c, who) M.sent[#M.sent+1]={text=t, channel=c, who=who} end }
_G.GetCoinTextureString = function(c) return c.."c" end
_G.Settings = nil
_G.LibStub = nil

-- load the addon in TOC order ---------------------------------------------
function M.load(dir)
  local ns = {}
  for line in io.lines(dir.."/QuickStack.toc") do
    if line:match("%.lua%s*$") then
      local path = dir.."/"..line:gsub("\\","/"):gsub("%s+$","")
      local chunk, err = loadfile(path)
      assert(chunk, err)
      chunk("QuickStack", ns)
    end
  end
  M.ns = ns
  return ns
end

-- fire an event through the addon's frame -----------------------------------
local createdFrames = {}
local origCreate = _G.CreateFrame
_G.CreateFrame = function(...) local f = origCreate(...); createdFrames[#createdFrames+1]=f; return f end
function M.fire(event, ...)
  for _, f in ipairs(createdFrames) do
    local fn = f._scripts.OnEvent
    if fn then fn(f, event, ...) end
  end
end
function M.boot(dir)
  QuickStackDB = nil
  local ns = M.load(dir)
  M.fire("ADDON_LOADED", "QuickStack")
  M.fire("PLAYER_LOGIN")
  return ns
end
-- Simulates the game events that follow a delivered purchase
function M.settle() deliverAll(); M.fire("PLAYER_MONEY"); M.fire("BAG_UPDATE_DELAYED") end
function M.openVendor(list) M.vendor = list; M.fire("MERCHANT_SHOW") end
function M.closeVendor() M.fire("MERCHANT_CLOSED") end
function M.clearPrint() for i=#printed,1,-1 do printed[i]=nil end end
function M.printedText() return table.concat(printed, "\n") end
function M.reset()
  M.money=100000; M.bags={}; M.freeSlots=20; M.maxStack={}; M.vendor={}; M.bought={}; M.deliver=true
  M.reagentSlots=0; M.sell={}; M.reagent={}; M.noPopup=nil; M.sent={}
  M.popup=nil; M.timers={}; M.inflight={}; M.partial=nil; M.clearPrint()
end
return M
