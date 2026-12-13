local ADDON, T = ...

-- Travel Infobar: the next two boats, zeppelins, airships and the Deeprun Tram on the info bar - the destination and how long
-- it is until it leaves. Works as an element of the OneForAll info bar (through OneForAll_API, see API.md) and on its own band
-- when OneForAll is not loaded.
-- How it picks them:
-- - only stops on the continent you are on (the topmost parent map of your zone),
-- - only your faction's docks, plus the neutral ones; a stop of the other faction is dropped without a word,
-- - from the nearest stops every destination their vessels reach: the nearest stop fills the line first, its own destinations by
--   soonest departure, the other stops only add what is still missing. A destination served by two docks or by both tram tracks
--   shows once, with its shortest wait.
-- The times come from the loops of the vessels: each one follows the server's millisecond counter, which wraps every 49.7 days;
-- its place in its loop is the time since the last wrap, modulo the length of the loop. No ride and no sync needed.

local KEY = "travelinfobar"
local floor, max, min, fmt, abs = math.floor, math.max, math.min, string.format, math.abs
local WRAP = 4294967.296 -- 2^32 ms in seconds (the counter the vessels follow)
local CANDIDATES = 4 -- how many stops to look at before the two soonest are picked from them
local YD_PCT = 50 -- yards of one percent of a map, when the map's size is not known
local FAR = 1e9 -- below this come the stops of the player's own map, above it the ones by their list order

local function N(s) return s end -- a text we show as it is (this addon ships no translations)

-- ------------------------------------------------------------------ settings

local function db() return type(TravelInfobarDB) == "table" and TravelInfobarDB or nil end
local function enabled()
  local d = db()
  return not d or d.enabled ~= false
end
local function howMany()
  local d = db()
  return max(1, min(3, floor(tonumber(d and d.two) or 2)))
end
local function setMany(n)
  local d = db()
  if d then d.two = n end
  T:Refresh()
end

-- ------------------------------------------------------------------ the world around the player

local function currentMap()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local ok, id = pcall(function() return C_Map.GetBestMapForUnit("player") end)
  return ok and id or nil
end

local anc = {}
local function continentOf(id) -- the topmost parent map = the continent
  local c = anc[id]
  if c then return c end
  local cur = id
  for _ = 1, 8 do
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(cur)
    local p = info and info.parentMapID
    if not p or p == 0 or p == cur then break end
    cur = p
  end
  anc[id] = cur
  return cur
end

local function letter()
  if not UnitFactionGroup then return nil end
  local _, f = UnitFactionGroup("player")
  if f == "Horde" then return "H" elseif f == "Alliance" then return "A" end
  return nil
end
local function mine(sides) -- "AH" answers for both; a race we cannot read keeps every stop
  if not sides or sides == "AH" then return true end
  local l = letter()
  return not l or sides:find(l, 1, true) ~= nil
end

local pos, sizes = {}, {}
local function playerXY(mapID) -- 0..1 on that map, or nil
  local p = pos[mapID]
  if p ~= nil then return p[1], p[2] end
  p = {}
  if C_Map and C_Map.GetPlayerMapPosition then
    local ok, at = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if ok and at and at.GetXY then
      local x, y = at:GetXY()
      if x and y and (x > 0 or y > 0) then p[1], p[2] = x, y end
    end
  end
  pos[mapID] = p
  return p[1], p[2]
end

-- A point of a map in world yards, with the continent's own map ID the client gives with it (the first answer of
-- GetWorldPosFromMapPos). Positions of different zones are only comparable here - on the maps themselves every zone has its
-- own 0..1, so Felwood's 65 % is something else than Ashenvale's 65 %. Same shape Proximity.lua uses.
local wCont, wPoint = {}, {}
local function worldContinent(mapID)
  local c = wCont[mapID]
  if c ~= nil then return c or nil end
  c = false
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local ok, cont = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0.5, 0.5))
    if ok and type(cont) == "number" then c = cont end
  end
  wCont[mapID] = c
  return c or nil
end
local function worldAt(mapID, x, y) -- x and y in 0..1 -> { x =, y = } in yards, or nil
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, _, at = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if not (ok and at and at.x) then return nil end
  return { x = at.x, y = at.y }
end
local function dockAt(i, e) -- the rows stay where they are: worked out once
  local w = wPoint[i]
  if w ~= nil then return w or nil end
  w = worldAt(e[1], e[2] / 100, e[3] / 100) or false
  wPoint[i] = w
  return w or nil
end

local function sizeYards(mapID) -- { width, height } in yards, or nil
  local s = sizes[mapID]
  if s ~= nil then return s[1] and s or nil end
  s = {}
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local ok1, _, a = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
    local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
    -- the world's x runs north = the map's height, its y west = the map's width
    if ok1 and ok2 and a and b and a.x and b.x then s = { abs(b.y - a.y), abs(b.x - a.x) } end
  end
  sizes[mapID] = s
  return s[1] and s or nil
end

-- ------------------------------------------------------------------ when the vessel leaves

local function clock(s)
  s = max(0, floor(s + 0.5))
  return fmt("%d:%02d", floor(s / 60), s % 60)
end

-- OneForAll's own timer (MapLandmarks.lua): the same loops, read the same way, so its numbers and ours are one number.
-- It takes the soonest trip of a destination itself and answers "dock"/"away", the seconds and how far the estimate can be off.
local function ofaTime(mapID, dest)
  local F = _G.FLT
  if type(F) ~= "table" or type(F.TransportTime) ~= "function" then return nil end
  local ok, state, secs, q = pcall(F.TransportTime, mapID, dest)
  if not ok or not state then return nil end
  return state, secs, secs, q
end

-- the lines that serve one destination from one dock: the trip that leaves first
local function nextFrom(key, since)
  local TR = T.TRANSPORT
  local list = TR and TR.at[key]
  if not list then return nil end
  local state, secs, leave, worst
  for _, h in ipairs(list) do
    local r = TR.routes[h[1]]
    local d = r and r[h[2]]
    if d then
      local t = since % r.period
      local stay = (d[2] - d[1]) % r.period
      local into = (t - d[1]) % r.period
      local back = (d[1] - t) % r.period
      local st, se, lv
      if into <= stay then st, se, lv = "dock", stay - into, stay - into
      else st, se, lv = "away", back, back + stay end
      if not leave or lv < leave then state, secs, leave = st, se, lv end
      if r.q and (not worst or r.q > worst) then worst = r.q end
    end
  end
  return state, secs, leave, worst
end

local function place(name) return name and (name:gsub(",.*$", "")) or "?" end

-- the two states of a vessel, the same colours OneForAll's map pins use: at the dock and leaving (green) | still on its way (grey)
local COL = {
  dock = { hex = "|cff73ff73", r = 0.45, g = 1, b = 0.45, label = N("leaves in %s") },
  away = { hex = "|cffbfbfbf", r = 0.75, g = 0.75, b = 0.75, label = N("arrives in %s") },
}

-- ------------------------------------------------------------------ what to show

local cache -- the last { line, entries, shown, worst } and the second it was worked out for (see text())
local staleAt = 0

function T.Gather(now)
  -- the vessels follow the server's clock (GetServerTime), exactly like OneForAll's TransportTime; GetTime() would be a
  -- different zero point and give a different place in the loop
  now = now or (GetServerTime and GetServerTime()) or (GetTime and GetTime()) or 0
  local here = currentMap()
  if not here then return nil end
  -- in a city the game often has no position yet right after login; the stops of that city are then still the right answer
  local px, py = playerXY(here)
  local at = px and worldAt(here, px, py) or nil
  local cont = worldContinent(here) or continentOf(here)
  local since = now - floor((now - 1) / WRAP) * WRAP

  local near = {}
  for i, e in ipairs(T.DOCKS or {}) do
    local mapID = e[1]
    if mapID and mine(e[4]) then
      local on = worldContinent(mapID) or continentOf(mapID)
      if on == cont then
        local w = dockAt(i, e)
        local d
        if w and at then
          local dx, dy = at.x - w.x, at.y - w.y
          d = dx * dx + dy * dy
        elseif mapID == here and px then
          local s = sizeYards(mapID)
          local dx, dy = e[2] / 100 - px, e[3] / 100 - py
          d = s and ((dx * s[1]) ^ 2 + (dy * s[2]) ^ 2) or ((dx * 100) ^ 2 + (dy * 100) ^ 2) * YD_PCT * YD_PCT
        else
          d = FAR + i -- nothing to measure with: the rows keep their order, the ones of this map came first
          if mapID == here then d = i end
        end
        near[#near + 1] = { mapID = mapID, dest = e, d = d }
      end
    end
  end
  if #near == 0 then return nil end
  table.sort(near, function(a, b) return a.d < b.d end)

  -- the nearest stop fills the line first, its own destinations by soonest departure; the other stops only add what is still
  -- missing. Standing on a dock, that dock's boat comes before a zeppelin tower somewhere else in the zone.
  local keep = howMany()
  local out, seen = {}, {}
  local function put(o)
    local at = seen[o.name]
    if not at then
      if #out >= keep then return end
      at = #out + 1; seen[o.name] = at; out[at] = o
    elseif o.leave < out[at].leave then -- the same destination from another stop: the shorter wait wins, its place stays
      out[at].state, out[at].secs, out[at].leave = o.state, o.secs, o.leave
      if o.q and (not out[at].q or o.q > out[at].q) then out[at].q = o.q end
    end
  end
  for i = 1, min(CANDIDATES, #near) do
    local n = near[i]
    local list = {}
    for j = 5, #n.dest do
      local name = n.dest[j]
      local state, secs, lv, q = ofaTime(n.mapID, name)
      if not state then state, secs, lv, q = nextFrom(tostring(n.mapID) .. ":" .. name, since) end
      if state then list[#list + 1] = { name = name, mapID = n.mapID, state = state, secs = secs, leave = lv, q = q } end
    end
    table.sort(list, function(a, b) return a.leave < b.leave end)
    for _, o in ipairs(list) do put(o) end
  end
  if #out == 0 then return nil end

  local worst, parts = nil, {}
  local shown = min(keep, #out)
  for i = 1, shown do
    local o = out[i]
    parts[i] = fmt("%s  %s%s|r", place(o.name), (COL[o.state] or COL.away).hex, clock(o.secs))
    if o.q and (not worst or o.q > worst) then worst = o.q end
  end
  return { line = table.concat(parts, "   "), entries = out, shown = shown, worst = worst }
end

-- ------------------------------------------------------------------ the element's three parts

local function gather() -- worked out again when the last one is older than a second or a refresh forced it
  local now = GetTime and GetTime() or 0
  if cache and staleAt > now then return cache end
  cache = T.Gather()
  staleAt = now + 1
  pos = {} -- where the player stands may have moved on
  return cache
end

local function text()
  if not enabled() then return "" end
  local g = gather()
  return g and g.line or ""
end

local function tooltip(tt)
  if not tt or not enabled() then return end
  local g = gather()
  if not g then return end
  tt:AddLine(N("Next transports"), 1, 0.82, 0)
  for i = 1, g.shown do
    local o = g.entries[i]
    local c = COL[o.state] or COL.away
    tt:AddDoubleLine(o.name, fmt(c.label, clock(o.secs)), 1, 1, 1, c.r, c.g, c.b)
  end
  if g.worst then tt:AddLine(fmt(N("Estimated times, up to about %d s off."), g.worst), 0.6, 0.6, 0.6) end
  tt:AddLine(N("Click: show the destination on the map."), 0.4, 0.8, 1)
end

-- the destination of the first entry; the map it is on comes from the route data
local function jump()
  local TR = T.TRANSPORT
  local g = cache
  if not (TR and g and g.entries[1]) then return nil end
  local o = g.entries[1]
  local at = TR.at[tostring(o.mapID) .. ":" .. o.name]
  return at and at.map
end

local function onClick()
  if InCombatLockdown and InCombatLockdown() then return end
  local map = jump()
  if not (map and WorldMapFrame and WorldMapFrame.SetMapID) then return end
  pcall(function()
    if not WorldMapFrame:IsShown() and ToggleWorldMap then ToggleWorldMap() end
    WorldMapFrame:SetMapID(map)
  end)
end

local function menu() -- OneForAll asks for it at every opening (up to 30 entries)
  local n = howMany()
  return {
    { text = N("Travel Infobar"), header = true },
    { text = N("One stop"), checked = n == 1, onClick = function() setMany(1) end },
    { text = N("Two stops"), checked = n == 2, onClick = function() setMany(2) end },
    { text = N("Three stops"), checked = n == 3, onClick = function() setMany(3) end },
    { text = N("Refresh now"), onClick = function() staleAt = 0; T:Refresh() end },
  }
end

-- ------------------------------------------------------------------ its own band, without OneForAll

local band, label
local function ownBand()
  if band then return band end
  band = CreateFrame("Frame", "TravelInfobarBand", UIParent)
  band:SetSize(280, 22)
  band:SetPoint("TOP", UIParent, "TOP", 0, -2)
  band:SetFrameStrata("MEDIUM")
  band:SetClampedToScreen(true)
  band:SetMovable(true)
  band:EnableMouse(true)
  band:RegisterForDrag("LeftButton")
  band:SetScript("OnDragStart", function(self) self:StartMoving() end)
  band:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local d = db()
    if d and self.GetPoint then
      local p1, _, p2, x, y = self:GetPoint()
      if p1 then d.pos = { p1, p2, floor((x or 0) + 0.5), floor((y or 0) + 0.5) } end
    end
  end)
  local bg = band:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.55)
  label = band:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  label:SetPoint("LEFT", band, "LEFT", 8, 0)
  label:SetJustifyH("LEFT")
  label:SetTextColor(1, 0.82, 0.25)
  band:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    tooltip(GameTooltip)
    GameTooltip:Show()
  end)
  band:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  local d = db()
  if d and type(d.pos) == "table" and d.pos[1] then
    band:ClearAllPoints()
    band:SetPoint(d.pos[1], UIParent, d.pos[2] or d.pos[1], d.pos[3] or 0, d.pos[4] or -2)
  end
  return band
end

local function showOwn()
  local f = ownBand()
  local s = text()
  label:SetText(s)
  f:SetWidth(max(120, (label.GetStringWidth and label:GetStringWidth() or 120) + 16))
  f:SetShown(enabled() and s ~= "")
end

-- ------------------------------------------------------------------ refreshes

local api, ticker, withAPI
local function refresh()
  if not enabled() then
    if band then band:Hide() end
    return
  end
  staleAt = 0
  if api then api.RefreshInfoBarElement(KEY) else showOwn() end
end
function T:Refresh() refresh() end

-- one second between the looks, so the countdown reads like the clock elements next to it
local EVERY = 1
local function startTicker()
  if ticker or not (C_Timer and C_Timer.NewTicker) then return end
  ticker = C_Timer.NewTicker(EVERY, function() refresh() end)
end

local function register()
  local a = OneForAll_API
  if not (a and a.version and a.version >= 1 and a.RegisterInfoBarElement) then a = nil end
  local wants = a and true or false
  if withAPI ~= nil and withAPI == wants then return end -- the same state as the last event: nothing to do
  withAPI = wants
  api = a
  anc = {}; pos = {}; sizes = {}; wCont = {}; wPoint = {}; cache = nil; staleAt = 0
  if api then
    api.RegisterInfoBarElement({
      addon = "Travel Infobar",
      key = KEY,
      label = N("Travel times"),
      icon = "Interface\\Minimap\\Tracking\\FlightMaster",
      text = text,
      tooltip = tooltip,
      onClick = onClick,
      menu = menu,
    })
    if band then band:Hide() end
  end
  refresh()
  startTicker()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ADDON_LOADED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 and arg1 ~= ADDON then return end
  if event == "ZONE_CHANGED_NEW_AREA" then anc = {}; pos = {}; sizes = {}; wCont = {}; wPoint = {}; cache = nil; staleAt = 0 end -- the stops of the new zone
  pcall(register)
  if event == "ZONE_CHANGED_NEW_AREA" then pcall(refresh) end -- five seconds may pass until the next tick
end)

-- /travelinfo on | off | 1 - 3 stops
SLASH_TRAVELINFOBAR1 = "/travelinfo"
if SlashCmdList then
  SlashCmdList["TRAVELINFOBAR"] = function(msg)
    local d = db()
    local m = type(msg) == "string" and (msg:gsub("^%s*(.-)%s*$", "%1")) or ""
    if d then
      if m == "on" or m == "off" then d.enabled = m == "on" and true or false
      elseif tonumber(m) then setMany(tonumber(m)) end
    end
    refresh()
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
      DEFAULT_CHAT_FRAME:AddMessage(fmt("Travel Infobar: %s - %d stop(s)", enabled() and "on" or "off", howMany()))
    end
  end
end
