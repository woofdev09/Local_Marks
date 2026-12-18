-- Local Marks  (v1.12, lightweight)
-- Put symbols above raid/party members (or your target). Only you can see them.
-- Derived from the local-marker part of Mazrim Raid Frames (MIT licence, see LICENSE.txt).
-- Folder name must be exactly: Local_Marks
local api = require("api")

local ADDON_ID = "Local_Marks"
local addon = {
  name = "Local Marks",
  author = "Woof & Mazrim",   -- derived from Mazrim Raid Frames (MIT), see LICENSE.txt
  version = "1.12",
  -- keep author and desc short: the Addons list shows each on one line and long text overlaps
  desc = "Private marks above raid members. Type 'marks' in chat."
}

local MAX_MARKS = 50
local MAX_CUSTOM = 100        -- how many drawn marks can be saved
local GRID = 11               -- built-in marks are GRID x GRID pixels
local DRAW_GRID = 15          -- marks you draw can be up to DRAW_GRID x DRAW_GRID
local PX = 3                  -- screen pixels per mark pixel
-- Lua allows at most 200 locals in this file's main chunk, so related constants live in tables.
local TUNE = {
  ROSTER_MS = 2000,           -- roster re-read interval (also re-read instantly when the group changes)
  TOKEN_RECHECK_MS = 750,     -- how long a verified raid slot is trusted
  PER_FRAME = 10,             -- max marks re-positioned per frame
  IDLE_VISITS = 3,            -- off-screen marks are checked this many cycles less often
}
local RISE = { MIN = 30, MAX = 250, STEP = 6, DEFAULT = 90 }           -- mark height above the player
local SCALE = { MIN = 50, MAX = 250, STEP = 10, DEFAULT = 100, px = PX } -- mark size in % of PX; px = current

-- ========================= MARK SHAPES =========================
-- id: unique name | code: 2-letter name used in shared messages (unique) | label: shown in the panel
-- shape: up to 11 rows of 11 chars, "." = empty
-- single colour mark : use "#" and set  colour={r,g,b}  (0-1)
-- multi colour mark  : use letters and set  palette={a={r,g,b}, b={r,g,b}, ...}
-- (Or skip all this and use the Draw button in the panel.)
local BUILTIN
do
local RAINBOW = {
  r = {1, 0.15, 0.15},
  o = {1, 0.55, 0.1},
  y = {1, 0.9, 0.15},
  g = {0.2, 0.85, 0.25},
  b = {0.25, 0.5, 1},
  p = {0.65, 0.3, 0.95},
}
-- Built-in marks: k = black outline, l/h = light accent, m = main colour, d/e = shade.
local RAINBOW_K = { k = {0, 0, 0} }
for ch, c in pairs(RAINBOW) do RAINBOW_K[ch] = c end
BUILTIN = {
  {id="star", code="st", label="Star", palette={k={0,0,0}, l={1,0.929,0.549}, m={1,0.859,0.098}, d={0.6,0.514,0.059}},
   shape={"....klk....","...klmlk...","kkkkmmmkkkk","llllmmmllll","kdmmmmmmmdk",".kmmmmmmmk.",".kmmmdmmmk.",".kmmdkdmmk.","klmdk.kdmlk","kddk...kddk",".kk.....kk."}},
  {id="heart", code="he", label="Heart", palette={k={0,0,0}, l={1,0.624,0.698}, m={1,0.247,0.4}, d={0.6,0.149,0.239}},
   shape={"klllk.klllk","lmmmlklmmml","mmmmmlmmmmm","dmmmmmmmmmd","kdmmmmmmmdk",".kdmmmmmdk.","..kdmmmdk..","...kdmdk...","....kdk....",".....k....."}},
  {id="diamond", code="di", label="Diamond", palette={k={0,0,0}, l={0.749,0.8,1}, m={0.498,0.6,1}, d={0.298,0.357,0.6}},
   shape={"....klk....","...klmlk...","..klmmmlk..",".klmmmmmlk.","klmmmmmmmlk","lmmmmmmmmml","kdmmmmmmmdk",".kdmmmmmdk.","..kdmmmdk..","...kdmdk...","....kdk...."}},
  {id="cross", code="cr", label="Cross", palette={k={0,0,0}, l={0.647,1,0.749}, m={0.298,1,0.498}, d={0.176,0.6,0.298}},
   shape={"...klllk...","...kmmmk...","...kmmmk...","kkkkmmmkkkk","llllmmmllll","mmmmmmmmmmm","ddddmmmdddd","kkkkmmmkkkk","...kmmmk...","...kmmmk...","...kdddk..."}},
  {id="circle", code="ci", label="Circle", palette={k={0,0,0}, l={0.6,0.922,1}, m={0.2,0.847,1}, d={0.118,0.51,0.6}},
   shape={".kklllllkk.","kllmmmmmllk","kmmmmmmmmmk","lmmmmmmmmml","mmmmmmmmmmm","mmmmmmmmmmm","mmmmmmmmmmm","dmmmmmmmmmd","kmmmmmmmmmk","kddmmmmmddk",".kkdddddkk."}},
  {id="triangle", code="tr", label="Triangle", palette={k={0,0,0}, l={1,0.773,0.573}, m={1,0.549,0.149}, d={0.6,0.329,0.086}},
   shape={"....klk....","...klmlk...","...kmmmk...","..klmmmlk..","..kmmmmmk..",".klmmmmmlk.",".kmmmmmmmk.","klmmmmmmmlk","kmmmmmmmmmk","lmmmmmmmmml","ddddddddddd"}},
  {id="crown", code="cw", label="Crown (Leader)", palette={k={0,0,0}, l={1,0.922,0.549}, m={1,0.847,0.098}, d={0.6,0.51,0.059}},
   shape={"lk..klk..kl","mlk.kmk.klm","mmlklmlklmm","mmmlmmmlmmm","mmmmmmmmmmm","mmmmmmmmmmm","ddddddddddd","kkkkkkkkkkk"}},
  {id="skull", code="sk", label="Skull (Kill)", palette={k={0,0,0}, m={0.949,0.949,0.898}, d={0.659,0.678,0.737}, e={0.039,0.039,0.047}},
   shape={".kmmmmmmmk.","kmmmmmmmmmk","mmmmmmmmmmd","mmeemmmeemd","mmeemmmeemd","mmmmmemmmmd","kmmmmmmmmmd",".kmmmmmmmdk",".kmemememk.",".kmkmkmkmk.","..k.k.k.k.."}},
  {id="alert", code="al", label="Alert (!)", palette={k={0,0,0}, l={1,0.624,0.6}, m={1,0.247,0.2}, d={0.6,0.149,0.118}},
   shape={"..klllllk..","..kdmmmdk..","...kmmmk...","...kmmmk...","...kmmmk...","...kmmmk...","...kdddk...","....kkk....","...klllk...","...kdddk...","....kkk...."}},
  {id="bolt", code="bo", label="Lightning (CC)", palette={k={0,0,0}, l={0.647,0.949,1}, m={0.298,0.898,1}, d={0.176,0.537,0.6}},
   shape={".....kllllk","....klmmdk.","...klmmmkk.","..klmmmmllk",".klddmmmdk.","..kkkmmdk..","...klmdk...","..klmdk....","..kddk.....",".klkk......","..k........"}},
  {id="revive", code="rv", label="Revive (Ankh)", palette=RAINBOW_K,
   shape={"..krrrrrk..",".krrkkkrrk.",".kookkkook.","kkkoooookkk","yyyyyyyyyyy","yyyyyyyyyyy","kkkkgggkkkk","...kgggk...","...kbbbk...","...kbbbk...","...kpppk..."}},
  {id="butterfly_pink", code="bp", label="Butterfly (Pink)", palette={k={0,0,0}, l={1,0.776,0.918}, m={1,0.447,0.749}, d={0.8,0.247,0.549}, e={0.498,0.078,0.318}},
   shape={".klk.k.klk.",".kklkeklkk.","klmmkekmmlk","lmmmkekmmml","mmmmkekmmmm","kmmmkekmmmk",".kddkekddk.","kdddkekdddk","kddkkekkddk",".kk..k..kk."}},
  {id="butterfly_white", code="bu", label="Butterfly (White)", palette={k={0,0,0}, m={1,1,1}, d={0.698,0.757,0.898}, e={0.376,0.427,0.6}},
   shape={".kmk.k.kmk.",".kkmkekmkk.","kmmmkekmmmk","mmmmkekmmmm","mmmmkekmmmm","kmmmkekmmmk",".kddkekddk.","kdddkekdddk","kddkkekkddk",".kk..k..kk."}},
  {id="butterfly_black", code="bk", label="Butterfly (Black)", palette={w={1,1,1}, l={0.42,0.42,0.478}, h={0.749,0.749,0.8}, m={0.098,0.098,0.118}, d={0.02,0.02,0.027}},
   shape={".wlw.w.wlw.",".wwlwhwlww.","wlmmwhwmmlw","lmmmwhwmmml","mmmmwhwmmmm","wmmmwhwmmmw",".wddwhwddw.","wdddwhwdddw","wddwwhwwddw",".ww..w..ww."}},
  {id="rainbow", code="rb", label="Rainbow", palette=RAINBOW_K,
   shape={"..krrrrrk..",".krooooork.","krooyyyoork","rooygggyoor","roygbbbgyor","roygbkbgyor","roygbkbgyor","kkkkk.kkkkk"}},
}
end

-- Colours offered in the Draw window. Each gets a letter (a, b, c ...) in saved shapes.
local BRUSHES = {
  {name="Red",        c={1, 0.15, 0.15}},
  {name="Orange",     c={1, 0.55, 0.1}},
  {name="Yellow",     c={1, 0.86, 0.1}},
  {name="Green",      c={0.2, 0.85, 0.25}},
  {name="Mint",       c={0.3, 1, 0.5}},
  {name="Cyan",       c={0.2, 0.85, 1}},
  {name="Blue",       c={0.25, 0.5, 1}},
  {name="Periwinkle", c={0.5, 0.6, 1}},
  {name="Purple",     c={0.65, 0.3, 0.95}},
  {name="Pink",       c={1, 0.45, 0.75}},
  {name="Rose",       c={1, 0.25, 0.4}},
  {name="Brown",      c={0.55, 0.33, 0.15}},
  {name="White",      c={1, 1, 1}},
  {name="Grey",       c={0.55, 0.55, 0.55}},
  {name="Dark grey",  c={0.25, 0.25, 0.25}},
  {name="Black",      c={0, 0, 0}},
}
local BRUSH_LETTERS = "abcdefghijklmnop"
local NAME_MAX = 10           -- max length of a drawn mark's name (it goes into chat messages)
local CHAT_LIMIT = 157        -- max characters in one chat message
-- ===============================================================

-- ---------- tiny helpers ----------
local function finite(v) return type(v) == "number" and v == v and v > -1/0 and v < 1/0 end
local function call(obj, key, ...)
  local fn = obj and obj[key]
  if type(fn) ~= "function" then return false end
  return pcall(fn, obj, ...)
end
local function info(msg) call(api.Log, "Info", "Local Marks: " .. tostring(msg)) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function clamp01(v) v = tonumber(v) or 0 if v < 0 then return 0 elseif v > 1 then return 1 end return v end
local function nowMs()          -- nil if the game clock can't be read
  local ok, t = call(api.Time, "GetUiMsec")
  if ok and finite(t) then return t end
end
-- Mark names in chat messages: spaces become "_", matching ignores case.
local function nameKey(s) return trim((tostring(s or ""):lower():gsub("_", " "))) end
local function cleanName(s)     -- strip characters the message format uses, cap the length
  s = tostring(s or ""):gsub("[%c:@_=%[%]]", " "):gsub("%s+", " ")
  return trim(trim(s):sub(1, NAME_MAX))
end

-- Cached engine functions for the per-frame path (no table lookups / varargs).
local unitApi, fGetId, fGetPos, fGetName
local function bindApi()
  unitApi = api.Unit
  if unitApi then
    fGetId, fGetPos, fGetName = unitApi.GetUnitId, unitApi.GetUnitScreenPosition, unitApi.GetUnitNameById
  end
end
local function unitId(token)
  if fGetId then
    local ok, id = pcall(fGetId, unitApi, token)
    if ok then return id end
  end
end
local function unitName(id)
  if fGetName then
    local ok, name = pcall(fGetName, unitApi, id)
    if ok and name then return name end
  end
  return "Unknown"
end
local function screenPos(token)
  local ok, x, y, z = pcall(fGetPos, unitApi, token)
  if ok and type(x) == "number" and type(y) == "number" and x == x and y == y then
    -- z < 0 means off screen
    return x, y, (type(z) == "number" and z == z) and z or 0
  end
end
local function anchor(o, point, parent, rel, x, y)
  local ok, v = call(o, "AddAnchor", point, parent, rel, x, y)
  if not ok or v == false then ok = call(o, "AddAnchor", point, parent, x, y) end
  return ok
end
local function placePart(part, parent, x, y, w, h)
  call(part, "SetExtent", w, h)
  call(part, "RemoveAllAnchors")
  anchor(part, "TOPLEFT", parent, "TOPLEFT", x, y)
end
local function place(widget, parent, x, y)
  call(widget, "RemoveAllAnchors")
  anchor(widget, "TOPLEFT", parent, "TOPLEFT", x, y)
end

-- ---------- shapes -> merged rectangles (fewer widgets) ----------
local function inkFor(def, ch)
  if def.palette and def.palette[ch] then return def.palette[ch] end
  if ch == "#" then return def.colour end
end

local function buildRects(def)
  local rects, open = {}, {}
  for y, line in ipairs(def.shape) do
    local nextOpen = {}
    local x = 1
    while x <= #line do
      local ch = line:sub(x, x)
      if ch ~= "." and inkFor(def, ch) then
        local first = x
        while x <= #line and line:sub(x, x) == ch do x = x + 1 end
        local key = first .. ":" .. (x - first) .. ":" .. ch
        local r = open[key]
        if r then
          r.h = r.h + 1                      -- same run as the row above: grow it
        else
          r = { x = first, y = y, w = x - first, h = 1, ink = inkFor(def, ch) }
          rects[#rects + 1] = r
        end
        nextOpen[key] = r
      else
        x = x + 1
      end
    end
    open = nextOpen
  end
  def.rects = rects
end

-- size = grid the mark was drawn on (11 or 15). Marks are centred over the player and
-- grow upward (bigger drawings or a bigger scale), so their bottom edge always sits
-- where an unscaled 11x11 mark's does.
local function setSize(def, size)
  def.size = size
  def.extent = math.ceil(size * SCALE.px) + 4
  def.half = math.floor(def.extent / 2)
  def.lift = math.floor(size * SCALE.px + 0.5) - GRID * PX
end

local BUILTIN_IDS = {}
for _, d in ipairs(BUILTIN) do
  d.key = d.id          -- paint cache key; custom marks get a new key every time they change
  BUILTIN_IDS[d.id] = true
  setSize(d, GRID)
  buildRects(d)
end

-- ALL = built-in marks followed by your drawn ones (rebuilt whenever those change)
local ALL, DEF_BY_ID = {}, {}
local NAME_TO_DEF = {}      -- nameKey(name) -> def; built-in ids and labels win over drawn names

-- Draw a mark's rectangles into a holder {parts, inks, nparts, key}, reusing drawables.
-- ox/oy = top-left offset inside parent, px = size of one mark pixel.
local function paintRects(h, parent, def, ox, oy, px, layer)
  if h.key == def.key then return true end
  local rects, parts, inks = def.rects, h.parts, h.inks
  for i = 1, #rects do
    local r = rects[i]
    local ink = r.ink
    local part = parts[i]
    if not part then
      local ok, p = call(parent, "CreateColorDrawable", ink[1], ink[2], ink[3], 1, layer)
      if not ok or not p then return false end
      part = p
      parts[i] = part
      inks[i] = ink
    elseif inks[i] ~= ink then
      call(part, "SetColor", ink[1], ink[2], ink[3], 1)
      inks[i] = ink
    end
    -- round the edges, not the sizes, so neighbouring rectangles never gap at odd scales
    local x0, y0 = math.floor((r.x - 1) * px + 0.5), math.floor((r.y - 1) * px + 0.5)
    local x1, y1 = math.floor((r.x - 1 + r.w) * px + 0.5), math.floor((r.y - 1 + r.h) * px + 0.5)
    placePart(part, parent, ox + x0, oy + y0, x1 - x0, y1 - y0)
    call(part, "Show", true)
  end
  for n = #rects + 1, h.nparts do call(parts[n], "Show", false) end
  h.nparts = #rects
  h.key = def.key
  return true
end

-- ---------- state ----------
local loaded = false
local settings = {}
local clock, frameNo = 0, 0               -- ms / frames since load
local roster, rosterTimer, rosterVersion = {}, 0, 0   -- roster: unit id -> team token
local marks, order, cursor = {}, {}, 1    -- marks[id] = {id, symbol, name, surface, token...}
-- Marks waiting for a raid member the game hasn't loaded yet (out of render range):
-- pending[lower-case name] = {name, symbol}. Placed as soon as they come into view.
local pending, npending = {}, 0
local pool, free = {}, {}                 -- on-screen mark windows
local ui = {}
local lastErrorLog = -100000
local targetFrame, targetCached
local customRev = 0

-- Settings live in this addon's own file, Local_Marks/.data/settings.txt, not in the
-- client's shared addon_settings file. File paths are relative to the Addon folder.
-- File:Write does not create folders, so the .data folder ships with the addon
-- (with a blank settings.txt, which triggers a one-time copy from addon_settings).
local DATA_PATH = ADDON_ID .. "/.data/settings.txt"
local SAVED_KEYS = { "rise", "scale", "accept", "btnPos", "custom", "customSeq" }
local saveWarned = false

-- Only our own keys, copied, so nothing else ends up in (or aliases) the file.
local function settingsPayload()
  local out = {}
  for _, k in ipairs(SAVED_KEYS) do out[k] = settings[k] end
  return out
end

local function saveSettings()
  local ok = pcall(function() api.File:Write(DATA_PATH, settingsPayload()) end)
  if not ok and not saveWarned then
    saveWarned = true
    info("could not save to " .. DATA_PATH .. " - is the Local_Marks/.data folder missing?")
  end
end

-- A saved drawing from the settings file -> clean {id, label, shape, palette}, or nil.
local function sanitizeCustom(c)
  if type(c) ~= "table" or type(c.id) ~= "string" or c.id == "" or type(c.shape) ~= "table" then return nil end
  -- drawings saved before the 15x15 grid have no size and stay 11x11
  local size = (tonumber(c.size) == DRAW_GRID) and DRAW_GRID or GRID
  local shape = {}
  for i = 1, size do
    local row = c.shape[i]
    if type(row) ~= "string" then break end
    row = row:sub(1, size)
    shape[i] = row .. string.rep(".", size - #row)
  end
  if #shape == 0 then return nil end
  local palette = {}
  if type(c.palette) == "table" then
    for k, v in pairs(c.palette) do
      if type(k) == "string" and #k == 1 and k ~= "." and type(v) == "table"
         and tonumber(v[1]) and tonumber(v[2]) and tonumber(v[3]) then
        palette[k] = { clamp01(v[1]), clamp01(v[2]), clamp01(v[3]) }
      end
    end
  end
  local label = trim(c.label)
  if label == "" then label = "Custom" end
  return { id = c.id, label = label:sub(1, 20), size = size, shape = shape, palette = palette }
end

local function rebuildDefs()
  ALL, DEF_BY_ID, NAME_TO_DEF = {}, {}, {}
  for _, d in ipairs(BUILTIN) do
    ALL[#ALL + 1] = d
    DEF_BY_ID[d.id] = d
    NAME_TO_DEF[nameKey(d.id)] = d
    NAME_TO_DEF[nameKey(d.label)] = d
    if d.code then NAME_TO_DEF[nameKey(d.code)] = d end
  end
  for _, c in ipairs(settings.custom) do
    customRev = customRev + 1
    local d = { id = c.id, label = c.label, shape = c.shape, palette = c.palette,
                custom = true, key = c.id .. "#" .. customRev }
    setSize(d, c.size)
    buildRects(d)
    ALL[#ALL + 1] = d
    DEF_BY_ID[d.id] = d
    local k = nameKey(d.label)
    if not NAME_TO_DEF[k] then NAME_TO_DEF[k] = d end
  end
end

-- The name a mark goes by in chat messages.
local function msgName(def)
  if def.custom then return (def.label:gsub("%s", "_")) end
  return def.code or def.id
end

local function loadSettings()
  local ok, s = pcall(function() return api.File:Read(DATA_PATH) end)
  -- A blank (or unreadable) settings.txt means we haven't saved here yet.
  -- (The game's Lua has no global `next`, so check for any key with pairs.)
  local hasData = false
  if ok and type(s) == "table" then
    for _ in pairs(s) do hasData = true break end
  end
  local migrate = not hasData
  if migrate then
    -- One-time copy of what older versions saved in addon_settings. After this,
    -- addon_settings is never read or written again (its old entry is left alone).
    local okE, e = pcall(api.GetSettings, ADDON_ID)
    s = {}
    if okE and type(e) == "table" then
      for _, k in ipairs(SAVED_KEYS) do s[k] = e[k] end
    end
  end
  settings = s
  local rise = tonumber(settings.rise)
  if not rise or rise < RISE.MIN or rise > RISE.MAX then rise = RISE.DEFAULT end
  settings.rise = rise
  local scale = tonumber(settings.scale)
  if not scale or scale < SCALE.MIN or scale > SCALE.MAX then scale = SCALE.DEFAULT end
  settings.scale = scale
  SCALE.px = PX * scale / 100
  for _, d in ipairs(BUILTIN) do setSize(d, GRID) end
  local a = settings.accept
  settings.accept = not (a == false or a == 0 or a == "false")   -- read shared messages (default on)
  local bp = settings.btnPos
  local bx = type(bp) == "table" and tonumber(bp[1]) or nil
  local by = type(bp) == "table" and tonumber(bp[2]) or nil
  if not bx or not by then
    local okw, w = call(api.Interface, "GetScreenWidth")
    bx = (okw and finite(w)) and (w / 2 - 30) or 600
    by = 60
  end
  settings.btnPos = { bx, by }

  local list, seen = {}, {}
  if type(settings.custom) == "table" then
    for _, c in ipairs(settings.custom) do
      local clean = sanitizeCustom(c)
      if clean and not seen[clean.id] and not BUILTIN_IDS[clean.id] and #list < MAX_CUSTOM then
        seen[clean.id] = true
        list[#list + 1] = clean
      end
    end
  end
  settings.custom = list
  local seq = tonumber(settings.customSeq) or 0
  for _, c in ipairs(list) do
    local n = tonumber(c.id:match("^custom_(%d+)$"))
    if n and n > seq then seq = n end
  end
  settings.customSeq = seq
  rebuildDefs()
  if migrate then saveSettings() end
end

-- ---------- mark windows ----------
local function newSurface()
  local ok, root = call(api.Interface, "CreateEmptyWindow", "lm_mark_" .. (#pool + 1))
  if not ok or not root then return nil end
  call(root, "EnablePick", false)
  call(root, "Clickable", false)
  call(root, "SetExtent", 0, 0)
  call(root, "Show", false)
  local s = { root = root, parts = {}, inks = {}, nparts = 0, shown = false }
  pool[#pool + 1] = s
  return s
end

local function paintSurface(s, def)
  if s.extent ~= def.extent then
    call(s.root, "SetExtent", def.extent, def.extent)
    s.extent = def.extent
  end
  return paintRects(s, s.root, def, 2, 2, SCALE.px, "background")
end

local function moveSurface(s, x, y)
  x, y = math.floor(x), math.floor(y)
  if s.x == x and s.y == y then return end
  call(s.root, "RemoveAllAnchors")
  anchor(s.root, "TOPLEFT", "UIParent", "TOPLEFT", x, y)
  s.x, s.y = x, y
end

local function acquireSurface(mark)
  if mark.surface then return mark.surface end
  local s = table.remove(free) or newSurface()
  if s then mark.surface = s end
  return s
end

local function hideMark(mark)
  local s = mark.surface
  if s and s.shown then
    call(s.root, "Show", false)
    s.shown = false
  end
end

local function releaseSurface(mark)
  local s = mark.surface
  if s then
    call(s.root, "Show", false)
    s.shown = false
    free[#free + 1] = s
    mark.surface = nil
  end
end

local function removeMark(id)
  local mark = marks[id]
  if not mark then return false end
  releaseSurface(mark)
  marks[id] = nil
  for i = 1, #order do
    if order[i] == id then
      table.remove(order, i)
      if i < cursor then cursor = cursor - 1 end
      break
    end
  end
  if cursor > #order or cursor < 1 then cursor = 1 end
  return true
end

local function clearAll()
  while #order > 0 do removeMark(order[#order]) end
  cursor = 1
  pending, npending = {}, 0
end

local function removeMarksUsing(defId)
  for i = #order, 1, -1 do
    local m = marks[order[i]]
    if m and m.symbol == defId then removeMark(m.id) end
  end
  for key, q in pairs(pending) do
    if q.symbol == defId then pending[key] = nil npending = npending - 1 end
  end
end

local function unqueue(name)
  local key = type(name) == "string" and name:lower()
  if key and pending[key] then pending[key] = nil npending = npending - 1 end
end

local function queueMark(name, defId)
  local key = name:lower()
  if not pending[key] then npending = npending + 1 end
  pending[key] = { name = name, symbol = defId }
end

-- name: the player's name, so the mark can follow them by name (raid members)
local function addMark(id, defId, name)
  local existing = marks[id]
  if existing then
    existing.symbol = defId
    existing.idle = 0
    existing.tokenUntil = 0
  else
    if #order >= MAX_MARKS then removeMark(order[1]) end
    existing = { id = id, symbol = defId, idle = 0, tokenUntil = 0 }
    marks[id] = existing
    order[#order + 1] = id
  end
  if name then
    existing.name = name
    unqueue(name)
  end
end

local function hideAllSurfaces()
  for i = 1, #pool do
    local s = pool[i]
    call(s.root, "Show", false)
    s.shown = false
  end
end

-- ---------- roster ----------
-- Raid/party slot of a player by name (1-50), from the team list, so it works even
-- when the game hasn't loaded that player (out of render range). nil = not in your group.
local function memberIndex(name)
  if type(name) ~= "string" or name == "" or name == "Unknown" then return nil end
  local ok, idx = call(api.Team, "GetMemberIndexByName", name)
  idx = ok and tonumber(idx) or nil
  if idx and idx >= 1 and idx <= 50 then return idx end
end

-- Unit id of a raid member by name, or nil while the game can't see them.
local function memberUnit(name)
  local idx = memberIndex(name)
  if idx then return unitId("team" .. idx), idx end
end

-- Marks follow raid members by name: queued marks are placed once the member is in
-- view, and a mark moves over if its member comes back under a new unit id.
local function syncByName()
  if npending > 0 then
    for key, q in pairs(pending) do
      local id, idx = memberUnit(q.name)
      if id then
        addMark(id, q.symbol, q.name)
        roster[id] = "team" .. idx
      end
    end
  end
  for i = 1, #order do
    local m = marks[order[i]]
    if m and m.name and not roster[m.id] then
      local id, idx = memberUnit(m.name)
      if id and id ~= m.id and not marks[id] then
        marks[m.id] = nil
        m.id = id
        marks[id] = m
        order[i] = id
        m.token, m.tokenUntil, m.idle = nil, 0, 0
        roster[id] = "team" .. idx
      end
    end
  end
end

local function refreshRoster()
  local map = {}
  for i = 1, 50 do
    local token = "team" .. i
    local id = unitId(token)
    if id then map[id] = token end
  end
  local pid = unitId("player")
  if pid then map[pid] = "player" end
  roster = map
  syncByName()
end

-- ---------- per-frame update ----------
local function currentTargetId()
  if targetFrame ~= frameNo then
    targetFrame = frameNo
    targetCached = unitId("target")
  end
  return targetCached
end

-- A raid slot is verified once and trusted for TUNE.TOKEN_RECHECK_MS.
-- "target" is never cached because the target can change any frame.
local function resolveToken(mark)
  local token = roster[mark.id]
  if token then
    if unitId(token) == mark.id then
      mark.token, mark.tokenVer, mark.tokenUntil = token, rosterVersion, clock + TUNE.TOKEN_RECHECK_MS
      return token
    end
    rosterTimer = TUNE.ROSTER_MS          -- roster looks stale: re-read it next frame
  elseif currentTargetId() == mark.id then
    mark.token = "target"
    return "target"
  end
  mark.token = nil
  return nil
end

local function updateMark(mark)
  local def = DEF_BY_ID[mark.symbol]
  if not def then hideMark(mark) return end
  local token = mark.token
  if not token or token == "target" or mark.tokenVer ~= rosterVersion or clock >= mark.tokenUntil then
    token = resolveToken(mark)
  end
  local x, y, z
  if token then x, y, z = screenPos(token) end
  if not x or z < 0 then
    hideMark(mark)
    mark.idle = TUNE.IDLE_VISITS
    return
  end
  local s = acquireSurface(mark)
  if not s or not paintSurface(s, def) then return end
  moveSurface(s, x - def.half, y - settings.rise - def.lift)
  if not s.shown then
    call(s.root, "Show", true)
    s.shown = true
  end
  mark.idle = 0
end

local function sample()
  local n = #order
  for _ = 1, (n < TUNE.PER_FRAME) and n or TUNE.PER_FRAME do
    if cursor > n then cursor = 1 end
    local mark = marks[order[cursor]]
    cursor = cursor + 1
    if mark then
      local idle = mark.idle
      if idle and idle > 0 then
        mark.idle = idle - 1            -- off-screen mark: skip this visit
      else
        updateMark(mark)
      end
    end
  end
end

local function onUpdateInner(dt)
  if not loaded or (#order == 0 and npending == 0) then return end   -- nothing marked = nothing to do
  frameNo = frameNo + 1
  clock = clock + (finite(dt) and dt or 0)
  rosterTimer = rosterTimer + (finite(dt) and dt or 0)
  if rosterTimer >= TUNE.ROSTER_MS then
    rosterTimer = 0
    refreshRoster()
  end
  sample()
end

-- If anything throws, hide marks and keep going instead of freezing with stale marks.
local function onUpdate(dt)
  local ok, err = pcall(onUpdateInner, dt)
  if not ok then
    pcall(hideAllSurfaces)
    if clock - lastErrorLog > 5000 then
      lastErrorLog = clock
      info("update error (recovered): " .. tostring(err))
    end
  end
end

-- ---------- actions ----------

local function setMark(defId)
  local def = DEF_BY_ID[defId]
  if not def then return end
  local id = unitId("target")
  if not id then info("Select a target first.") return end
  local name = unitName(id)
  local member = memberIndex(name)
  addMark(id, defId, (member or roster[id]) and name ~= "Unknown" and name or nil)
  refreshRoster()
  rosterTimer = 0
  local where = (roster[id] or member) and "" or " (not in your group, so it only shows while targeted)"
  info("Marked " .. name .. " with " .. def.label .. where)
end

local function clearTarget()
  local id = unitId("target")
  if not id then info("Select a target first.") return end
  if removeMark(id) then info("Cleared mark on " .. unitName(id)) else info("That target has no mark.") end
end

local function changeRise(delta)
  settings.rise = math.max(RISE.MIN, math.min(RISE.MAX, settings.rise + delta))
  for i = 1, #pool do pool[i].x, pool[i].y = nil, nil end
  saveSettings()
  info("Mark height: " .. settings.rise)
end

-- Mark size bar in the panel: one segment per step, lit up to the current size.
function ui.refreshSize()
  if ui.sizeLbl then ui.sizeLbl:SetText("Mark size: " .. settings.scale .. "%   (click, drag or scroll)") end
  for _, seg in ipairs(ui.sizeSegs or {}) do
    if seg.fill then
      if seg.v == settings.scale then call(seg.fill, "SetColor", 1, 0.86, 0.52, 1)
      elseif seg.v < settings.scale then call(seg.fill, "SetColor", 0.78, 0.66, 0.42, 1)
      else call(seg.fill, "SetColor", 0.16, 0.18, 0.22, 1) end
    end
  end
end

function SCALE.set(scale)
  scale = tonumber(scale) or settings.scale
  scale = SCALE.MIN + math.floor((scale - SCALE.MIN) / SCALE.STEP + 0.5) * SCALE.STEP
  scale = math.max(SCALE.MIN, math.min(SCALE.MAX, scale))
  if scale == settings.scale then return end
  settings.scale = scale
  SCALE.px = PX * scale / 100
  for _, d in ipairs(ALL) do setSize(d, d.size) end
  for i = 1, #pool do
    local s = pool[i]
    s.x, s.y, s.key = nil, nil, nil          -- repaint and re-place at the new size
  end
  saveSettings()
  ui.refreshSize()
end

-- ---------- UI ----------
-- Only the small toggle button exists at load. The panel (and its previews) and the
-- Draw window are built the first time you open them, so they cost nothing until then.
local GRIDL = { COLS = 5, BTN = 40, GAP = 4 }   -- panel mark grid: columns, button size, gap

local function skin(btn) pcall(ApplyButtonSkin, btn, BUTTON_BASIC.DEFAULT) end
local function buttonText(btn, text, size)
  btn:SetText(text)
  btn.style:SetFontSize(size or 12)
  local c = FONT_COLOR.DEFAULT
  btn:SetTextColor(unpack(c))
  btn:SetHighlightTextColor(unpack(c))
  btn:SetPushedTextColor(unpack(c))
  btn:SetDisabledTextColor(unpack(c))
end
local function makeLabel(id, parent, x, y, w, size, text)
  local label = api.Interface:CreateWidget("label", id, parent)
  label:SetExtent(w, size + 4)
  label:AddAnchor("TOPLEFT", parent, "TOPLEFT", x, y)
  label.style:SetFontSize(size)
  label.style:SetAlign(ALIGN.LEFT)
  label.style:SetColor(0.93, 0.96, 0.98, 1)
  label:SetText(text or "")
  label:Show(true)
  pcall(function() label:EnablePick(false) end)
  return label
end
local function makeTextButton(id, parent, x, y, w, h, text, onClick, size)
  local b = api.Interface:CreateWidget("button", id, parent)
  skin(b)
  buttonText(b, text, size or 12)
  b:SetExtent(w, h)
  b:AddAnchor("TOPLEFT", parent, "TOPLEFT", x, y)
  b:SetHandler("OnClick", function() onClick() end)
  b:Show(true)
  return b
end
-- A flat, unskinned button (one colour block). Used for canvas cells, swatches, mini previews.
local function makeFlatButton(id, parent, x, y, w, h)
  local b = api.Interface:CreateWidget("button", id, parent)
  b:SetExtent(w, h)
  b:AddAnchor("TOPLEFT", parent, "TOPLEFT", x, y)
  pcall(function() b:SetText("") end)
  b:Show(true)
  return b
end
local function addBackground(win)
  local ok, bg = call(win, "CreateColorDrawable", 0.05, 0.07, 0.10, 0.94, "background")
  if ok and bg then
    anchor(bg, "TOPLEFT", win, "TOPLEFT", 0, 0)
    anchor(bg, "BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
  end
end

-- ---------- scrolling mark grids ----------
-- A grid shows `vis` rows of `cols` marks; state.row is the first row shown, so the marks
-- on screen are ALL[first + 1 .. first + vis * cols]. The mouse wheel moves one row at a time.
-- A thin bar on the right shows where you are (only when there is more than fits).
local scroller = { W = 6, SPACE = 8 }      -- bar width / room reserved for it beside the grid
function scroller.clamp(state, cols, vis)
  local total = math.max(1, math.ceil(#ALL / cols))
  local maxRow = math.max(0, total - vis)
  local r = math.floor(tonumber(state.row) or 0)
  if r > maxRow then r = maxRow elseif r < 0 then r = 0 end
  state.row = r
  return r, maxRow, r * cols, total
end
-- Lets the mouse wheel over `widget` scroll the grid.
function scroller.wheel(widget, sc)
  pcall(function() widget:SetHandler("OnWheelUp", function() sc.scroll(-1) end) end)
  pcall(function() widget:SetHandler("OnWheelDown", function() sc.scroll(1) end) end)
end
function scroller.make(prefix, parent, state, cols, vis, relayout)
  local sc = { cols = cols, vis = vis }
  function sc.scroll(d)
    local before = tonumber(state.row) or 0
    state.row = before + d
    scroller.clamp(state, sc.cols, sc.vis)
    if state.row ~= before then relayout() end
  end
  local track = makeFlatButton(prefix .. "_track", parent, 0, 0, scroller.W, 10)
  local okb, bg = call(track, "CreateColorDrawable", 0.16, 0.18, 0.22, 1, "background")
  local okt, thumb = call(track, "CreateColorDrawable", 0.78, 0.66, 0.42, 1, "overlay")
  sc.track, sc.bg, sc.thumb = track, okb and bg or nil, okt and thumb or nil
  scroller.wheel(track, sc)
  scroller.wheel(parent, sc)
  return sc
end
-- x, y, h = where the bar goes beside the grid
function scroller.place(sc, parent, x, y, h, row, maxRow, vis, total)
  if not sc then return end
  local show = maxRow > 0
  call(sc.track, "Show", show)
  if not show then return end
  call(sc.track, "SetExtent", scroller.W, h)
  place(sc.track, parent, x, y)
  if sc.bg then placePart(sc.bg, sc.track, 0, 0, scroller.W, h) end
  if sc.thumb then
    local th = math.max(12, math.floor(h * vis / total))
    local ty = math.floor((h - th) * row / maxRow + 0.5)
    placePart(sc.thumb, sc.track, 0, ty, scroller.W, th)
  end
end

-- ===================== DRAW WINDOW =====================
local ed = { grid = {}, brush = 1, editingId = nil, cells = {}, swatches = {}, loaders = {}, row = 0, first = 0 }
for y = 1, DRAW_GRID do
  ed.grid[y] = {}
  for x = 1, DRAW_GRID do ed.grid[y][x] = 0 end
end

-- Draw window layout (EDG.LB/EDG.LP and EDG.ED_W are shared with the Share window)
local EDG = { CELL = 14, PITCH = 15, SW = 20, SP = 22,      -- canvas cell size / pitch, swatch size / pitch
              LB = 32, LP = 34, ED_X = 10, ED_Y = 32,         -- load-button size / pitch, canvas top-left
              ED_HINT = "Click or Shift + sweep to paint.",
              EMPTY_A = {0.17, 0.18, 0.20}, EMPTY_B = {0.23, 0.24, 0.26} }
EDG.CANVAS = DRAW_GRID * EDG.PITCH - 1
EDG.PAL_X = EDG.ED_X + EDG.CANVAS + 10
EDG.ED_W = EDG.PAL_X + 2 * EDG.SP - 2 + 10
ed.cols = math.floor((EDG.ED_W - 20 - scroller.SPACE + (EDG.LP - EDG.LB)) / EDG.LP)
ed.vis = 3                                -- rows shown in the load grid
ed.per = ed.cols * ed.vis

local function edMsg(text) if ed.msg then ed.msg:SetText(text or EDG.ED_HINT) end end

local function refreshInfo()
  if not ed.info then return end
  ed.info:SetText("Brush: " .. (ed.brush > 0 and BRUSHES[ed.brush].name or "Eraser"))
  local d = ed.editingId and DEF_BY_ID[ed.editingId]
  ed.mode:SetText(d and ("Editing: " .. d.label) or "New mark (not saved yet)")
end

-- y positions of the rows under the canvas (shared by build and layout)
local function edRows()
  local r = {}
  r.info = EDG.ED_Y + math.max(EDG.CANVAS, 9 * EDG.SP) + 6
  r.mode = r.info + 16
  r.name = r.mode + 22
  r.btn = r.name + 28
  r.loadLbl = r.btn + 30
  r.load = r.loadLbl + 18
  return r
end

local function cellColour(x, y)
  local idx = ed.grid[y][x]
  if idx > 0 then return BRUSHES[idx].c end
  return ((x + y) % 2 == 0) and EDG.EMPTY_A or EDG.EMPTY_B
end

local function setCell(x, y, idx)
  if ed.grid[y][x] == idx then return end
  ed.grid[y][x] = idx
  local cell = ed.cells[y] and ed.cells[y][x]
  if cell then
    local c = cellColour(x, y)
    call(cell.fill, "SetColor", c[1], c[2], c[3], 1)
  end
end

local function nearestBrush(ink)
  local best, bestD = 1, 1e9
  for i, b in ipairs(BRUSHES) do
    local dr, dg, db = ink[1] - b.c[1], ink[2] - b.c[2], ink[3] - b.c[3]
    local d = dr * dr + dg * dg + db * db
    if d < bestD then best, bestD = i, d end
  end
  return best
end

-- Smaller (11x11) marks land in the middle of the 15x15 canvas.
local function loadDefIntoGrid(def)
  local off = math.floor((DRAW_GRID - (def.size or GRID)) / 2)
  for y = 1, DRAW_GRID do
    local line = def.shape[y - off] or ""
    for x = 1, DRAW_GRID do
      local ch = (x > off) and line:sub(x - off, x - off) or ""
      local ink = (ch ~= "" and ch ~= ".") and inkFor(def, ch) or nil
      setCell(x, y, ink and nearestBrush(ink) or 0)
    end
  end
end

local function clearGrid()
  for y = 1, DRAW_GRID do
    for x = 1, DRAW_GRID do setCell(x, y, 0) end
  end
end

-- 15x15 grid of brush indices -> shape rows + palette (nil if the grid is empty)
local function gridToShape(grid)
  local shape, palette, any = {}, {}, false
  for y = 1, DRAW_GRID do
    local row = {}
    for x = 1, DRAW_GRID do
      local idx = grid[y][x]
      if idx > 0 then
        local letter = BRUSH_LETTERS:sub(idx, idx)
        local c = BRUSHES[idx].c
        palette[letter] = { c[1], c[2], c[3] }
        row[x] = letter
        any = true
      else
        row[x] = "."
      end
    end
    shape[y] = table.concat(row)
  end
  if not any then return nil end
  local blank = string.rep(".", DRAW_GRID)
  while #shape > 1 and shape[#shape] == blank do shape[#shape] = nil end
  return shape, palette
end

local function getName()
  if not ed.nameEdit then return "" end
  local ok, t = call(ed.nameEdit, "GetText")
  return ok and trim(t) or ""
end
local function setName(text)
  if ed.nameEdit then call(ed.nameEdit, "SetText", text or "") end
end

local function selectBrush(i)
  ed.brush = i
  for n, sw in ipairs(ed.swatches) do
    local on = (n == i)
    call(sw.frame, "SetColor", on and 1 or 0, on and 1 or 0, on and 1 or 0, 1)
  end
  refreshInfo()
end

-- --- painting input ---
-- Click always paints one cell. Holding Shift while moving over cells paints them.
-- Click-and-drag also paints if the game reports mouse down/up on buttons.
local function shiftDown()
  local ok, v = call(api.Input, "IsShiftKeyDown")
  return ok and v and true or false
end
local function stopDrag() ed.dragging = false end

local layoutEditor, onCustomsChanged  -- forward

local function newDrawing()
  ed.confirmDelete = nil
  clearGrid()
  ed.editingId = nil
  setName("")
  refreshInfo()
  edMsg()
end

local function loadForEditing(def)
  ed.confirmDelete = nil
  loadDefIntoGrid(def)
  if def.custom then
    ed.editingId = def.id
    setName(def.label)
    edMsg("Editing \"" .. def.label .. "\". Save overwrites it.")
  else
    ed.editingId = nil
    setName("")
    edMsg("Copied " .. def.label .. ". Save makes a new mark.")
  end
  refreshInfo()
end

local function findCustom(id)
  for i, c in ipairs(settings.custom) do
    if c.id == id then return c, i end
  end
end
local function customByName(label)
  local key = nameKey(label)
  for _, c in ipairs(settings.custom) do
    if nameKey(c.label) == key then return c end
  end
end

-- Names must be unique and can't clash with built-in marks or message words.
local function nameProblem(label, exceptId)
  local key = nameKey(label)
  local d = NAME_TO_DEF[key]
  if d and not d.custom then return "\"" .. label .. "\" is a built-in mark's name." end
  for _, c in ipairs(settings.custom) do
    if c.id ~= exceptId and nameKey(c.label) == key then
      return "You already have a mark named \"" .. c.label .. "\"."
    end
  end
end

local function saveDrawing()
  ed.confirmDelete = nil
  local shape, palette = gridToShape(ed.grid)
  if not shape then edMsg("Draw something first.") return end
  local name = cleanName(getName())
  local rec = ed.editingId and findCustom(ed.editingId)
  if not rec and #settings.custom >= MAX_CUSTOM then
    edMsg("Max " .. MAX_CUSTOM .. " drawn marks. Delete one first.")
    return
  end
  if name == "" then
    if rec then
      name = rec.label
    else
      local n = settings.customSeq
      repeat n = n + 1 name = "Custom " .. n until not nameProblem(name)
    end
  end
  local problem = nameProblem(name, rec and rec.id)
  if problem then edMsg(problem) return end
  if rec then
    rec.size, rec.shape, rec.palette, rec.label = DRAW_GRID, shape, palette, name
  else
    settings.customSeq = settings.customSeq + 1
    rec = { id = "custom_" .. settings.customSeq, label = name,
            size = DRAW_GRID, shape = shape, palette = palette }
    settings.custom[#settings.custom + 1] = rec
    ed.editingId = rec.id
  end
  saveSettings()
  onCustomsChanged()
  setName(rec.label)
  edMsg("Saved \"" .. rec.label .. "\". It's in the Marks panel.")
  info("Saved custom mark \"" .. rec.label .. "\".")
end

local function deleteDrawing()
  local id = ed.editingId
  local rec, index = nil, nil
  if id then rec, index = findCustom(id) end
  if not rec then
    ed.confirmDelete = nil
    edMsg("Load one of your drawn marks to delete it.")
    return
  end
  local t = nowMs() or 0
  if ed.confirmDelete ~= id or t > (ed.confirmUntil or 0) then
    ed.confirmDelete, ed.confirmUntil = id, t + 4000
    edMsg("Click Delete again to remove \"" .. rec.label .. "\".")
    return
  end
  ed.confirmDelete = nil
  table.remove(settings.custom, index)
  removeMarksUsing(id)
  saveSettings()
  newDrawing()
  onCustomsChanged()
  edMsg("Deleted \"" .. rec.label .. "\".")
  info("Deleted custom mark \"" .. rec.label .. "\".")
end

local function makeEdit(id, parent, x, y, w, h, maxLen)
  local edit
  if W_CTRL and W_CTRL.CreateEdit then
    local ok, e = pcall(W_CTRL.CreateEdit, id, parent)
    if ok then edit = e end
  end
  if not edit and parent.CreateChildWidget then
    local ok, e = pcall(parent.CreateChildWidget, parent, "edit", id, 0, true)
    if ok then edit = e end
  end
  if not edit then return nil end
  call(edit, "SetExtent", w, h)
  call(edit, "RemoveAllAnchors")
  anchor(edit, "TOPLEFT", parent, "TOPLEFT", x, y)
  call(edit, "SetMaxTextLength", maxLen or NAME_MAX)
  call(edit, "SetText", "")
  call(edit, "Show", true)
  return edit
end

local function newLoader(i)
  local b = makeFlatButton("lm_ed_load_" .. i, ed.window, 0, 0, EDG.LB, EDG.LB)
  local okb, back = call(b, "CreateColorDrawable", 0.5, 0.52, 0.55, 1, "background")
  if okb and back then placePart(back, b, 0, 0, EDG.LB, EDG.LB) end
  local l = { btn = b, parts = {}, inks = {}, nparts = 0 }
  scroller.wheel(b, ed.scroll)
  b:SetHandler("OnClick", function() stopDrag() local d = ALL[ed.first + i] if d then loadForEditing(d) end end)
  b:SetHandler("OnEnter", function() local d = ALL[ed.first + i] if d then edMsg("Load: " .. d.label) end end)
  b:SetHandler("OnLeave", function() edMsg() end)
  ed.loaders[i] = l
  return l
end

-- Places everything below the canvas; the load grid shows ed.vis rows and scrolls.
function layoutEditor()
  local win = ed.window
  if not win then return end
  local r = edRows()
  local loadY = r.load
  local cols = ed.cols
  local row, maxRow, first, total = scroller.clamp(ed, cols, ed.vis)
  ed.first = first
  local count = math.min(ed.per, #ALL - first)
  local rows = math.min(total, ed.vis)
  scroller.place(ed.scroll, win, EDG.ED_W - 10 - scroller.W, loadY, rows * EDG.LP - (EDG.LP - EDG.LB), row, maxRow, ed.vis, total)
  for i = 1, count do
    local def = ALL[first + i]
    local l = ed.loaders[i] or newLoader(i)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    place(l.btn, win, EDG.ED_X + col * EDG.LP, loadY + row * EDG.LP)
    local off = math.floor((EDG.LB - def.size * 2) / 2)    -- 2px per mark pixel, centred
    paintRects(l, l.btn, def, off, off, 2, "overlay")
    call(l.btn, "Show", true)
  end
  for i = count + 1, #ed.loaders do call(ed.loaders[i].btn, "Show", false) end
  local msgY = loadY + rows * EDG.LP + 4
  place(ed.msg, win, 10, msgY)
  call(win, "SetExtent", EDG.ED_W, msgY + 22)
end

local function buildEditor()
  local win = api.Interface:CreateEmptyWindow("lm_editor")
  win:SetExtent(EDG.ED_W, 400)
  pcall(function() win:Clickable(true) end)
  pcall(function() win:EnablePick(true) end)
  addBackground(win)
  ed.window = win
  -- releasing the mouse over the window ends a drag (if the game reports it)
  pcall(function() win:SetHandler("OnMouseUp", stopDrag) end)

  makeLabel("lm_ed_title", win, 10, 8, 150, 14, "Draw a Mark")
  makeTextButton("lm_ed_close", win, EDG.ED_W - 36, 5, 24, 20, "x", function() ui.setEditorOpen(false) end)

  -- canvas: dark backing shows through the 1px gaps as grid lines
  local okc, back = call(win, "CreateColorDrawable", 0.02, 0.02, 0.03, 1, "background")
  if okc and back then placePart(back, win, EDG.ED_X - 1, EDG.ED_Y - 1, EDG.CANVAS + 2, EDG.CANVAS + 2) end
  for y = 1, DRAW_GRID do
    ed.cells[y] = {}
    for x = 1, DRAW_GRID do
      local b = makeFlatButton("lm_ed_cell_" .. y .. "_" .. x, win,
        EDG.ED_X + (x - 1) * EDG.PITCH, EDG.ED_Y + (y - 1) * EDG.PITCH, EDG.CELL, EDG.CELL)
      local c = cellColour(x, y)
      local okf, fill = call(b, "CreateColorDrawable", c[1], c[2], c[3], 1, "background")
      if okf and fill then placePart(fill, b, 0, 0, EDG.CELL, EDG.CELL) end
      ed.cells[y][x] = { btn = b, fill = fill }
      local cx, cy = x, y
      b:SetHandler("OnClick", function() setCell(cx, cy, ed.brush) stopDrag() end)
      b:SetHandler("OnEnter", function()
        if ed.dragging or shiftDown() then setCell(cx, cy, ed.brush) end
      end)
      pcall(function() b:SetHandler("OnMouseDown", function() ed.dragging = true setCell(cx, cy, ed.brush) end) end)
      pcall(function() b:SetHandler("OnMouseUp", stopDrag) end)
    end
  end

  -- colour swatches (2 columns) + eraser
  for i, brush in ipairs(BRUSHES) do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local b = makeFlatButton("lm_ed_sw_" .. i, win, EDG.PAL_X + col * EDG.SP, EDG.ED_Y + row * EDG.SP, EDG.SW, EDG.SW)
    local okr, frame = call(b, "CreateColorDrawable", 0, 0, 0, 1, "background")
    if okr and frame then placePart(frame, b, 0, 0, EDG.SW, EDG.SW) end
    local c = brush.c
    local okf, fill = call(b, "CreateColorDrawable", c[1], c[2], c[3], 1, "overlay")
    if okf and fill then placePart(fill, b, 3, 3, EDG.SW - 6, EDG.SW - 6) end
    ed.swatches[i] = { btn = b, frame = frame }
    b:SetHandler("OnClick", function() stopDrag() selectBrush(i) end)
    b:SetHandler("OnEnter", function() edMsg(brush.name) end)
    b:SetHandler("OnLeave", function() edMsg() end)
  end
  makeTextButton("lm_ed_erase", win, EDG.PAL_X, EDG.ED_Y + 8 * EDG.SP, 2 * EDG.SP - 2, EDG.SW, "Erase",
    function() stopDrag() selectBrush(0) end, 11)

  local rows = edRows()
  local nameY, btnY = rows.name, rows.btn
  ed.info = makeLabel("lm_ed_info", win, 10, rows.info, EDG.ED_W - 20, 12, "")
  ed.mode = makeLabel("lm_ed_mode", win, 10, rows.mode, EDG.ED_W - 20, 12, "")

  makeLabel("lm_ed_name_lbl", win, 10, nameY + 3, 40, 12, "Name")
  local editX, editW = 52, EDG.ED_W - 62
  local okp, plate = call(win, "CreateColorDrawable", 0.14, 0.16, 0.20, 1, "background")
  if okp and plate then placePart(plate, win, editX - 3, nameY - 1, editW + 6, 24) end
  ed.nameEdit = makeEdit("lm_ed_name", win, editX, nameY, editW, 22)

  local bw = math.floor((EDG.ED_W - 20 - 8) / 3)
  makeTextButton("lm_ed_new", win, 10, btnY, bw, 24, "New", function() stopDrag() newDrawing() end)
  makeTextButton("lm_ed_save", win, 14 + bw, btnY, bw, 24, "Save", function() stopDrag() saveDrawing() end)
  makeTextButton("lm_ed_delete", win, 18 + 2 * bw, btnY, bw, 24, "Delete", function() stopDrag() deleteDrawing() end)

  makeLabel("lm_ed_load_lbl", win, 10, rows.loadLbl, EDG.ED_W - 20, 12, "Load a mark to edit or copy (scroll for more):")
  ed.scroll = scroller.make("lm_ed_sc", win, ed, ed.cols, ed.vis, layoutEditor)
  ed.msg = makeLabel("lm_ed_msg", win, 10, 0, EDG.ED_W - 20, 11, EDG.ED_HINT)

  selectBrush(ed.brush)
  layoutEditor()
  win:Show(false)
end

-- Put the Draw / Share window beside the panel (left side if it would go off screen).
local function positionSide(win, w)
  local panel = ui.panel
  if not win or not panel then return end
  call(win, "RemoveAllAnchors")
  local okw, sw = call(api.Interface, "GetScreenWidth")
  local right = (settings.btnPos[1] or 0) + (ui.panelW or 0) + 4 + w
  if okw and finite(sw) and right > sw then
    anchor(win, "TOPRIGHT", panel, "TOPLEFT", -4, 0)
  else
    anchor(win, "TOPLEFT", panel, "TOPRIGHT", 4, 0)
  end
end
local function positionEditor() positionSide(ed.window, EDG.ED_W) end

-- ===================== SHARING =====================
-- Messages (you paste them into chat yourself; everyone with Local Marks reads them).
-- "LM1;" is found anywhere in the chat line, so whatever the game puts around it is fine.
--   LM1;1/2;Bob=sk;Sue=Shield   raid marks by player name, in parts. Part 1 clears the
--                               receiver's marks first, so they end up matching yours.
--                               Built-in marks use their 2-letter code (same codes as the
--                               friend's v1.4 add-on), drawn marks their name (spaces = _).
--   LM1;d;Shield;00hh3...       a drawn mark's design (receivers get a Save popup)
--
-- Design code: x y w h k c1..ck data, one character each from ALPHA except data.
--   x,y = top-left of the drawing's bounding box on the 15x15 grid (0-14)
--   w,h = bounding box size, k = number of colours, c = brush index (0-15)
--   data = the pixels row by row as one big base-(k+1) number (0 = empty, n = colour n),
--          written in base 32, most significant digit first.
-- ALPHA has no vowels (and no l/y) so the chat filter can't find words in a code.
local defToGrid, encodeGrid, decodeCode
do
local ALPHA = "0123456789bcdfghjkmnpqrstvwxzBCD"
local ALPHA_VAL = {}
for i = 1, 32 do ALPHA_VAL[ALPHA:sub(i, i)] = i - 1 end
local function a32(n) return ALPHA:sub(n + 1, n + 1) end

local function emptyGrid()
  local g = {}
  for y = 1, DRAW_GRID do
    g[y] = {}
    for x = 1, DRAW_GRID do g[y][x] = 0 end
  end
  return g
end

-- A mark -> 15x15 grid of brush indices, placed the way it shows on screen
-- (an 11x11 mark sits centred and at the bottom, see setSize).
function defToGrid(def)
  local size = def.size or GRID
  local ox, oy = math.floor((DRAW_GRID - size) / 2), DRAW_GRID - size
  local g = emptyGrid()
  for y, line in ipairs(def.shape) do
    if y > size then break end
    for x = 1, math.min(#line, size) do
      local ch = line:sub(x, x)
      local ink = (ch ~= ".") and inkFor(def, ch) or nil
      if ink then g[y + oy][x + ox] = nearestBrush(ink) end
    end
  end
  return g
end

function encodeGrid(g)
  local x0, y0, x1, y1 = DRAW_GRID + 1, DRAW_GRID + 1, 0, 0
  for y = 1, DRAW_GRID do
    for x = 1, DRAW_GRID do
      if g[y][x] > 0 then
        if x < x0 then x0 = x end
        if x > x1 then x1 = x end
        if y < y0 then y0 = y end
        if y > y1 then y1 = y end
      end
    end
  end
  if x1 == 0 then return nil end
  local cols, slot = {}, {}
  for y = y0, y1 do
    for x = x0, x1 do
      local b = g[y][x]
      if b > 0 and not slot[b] then
        cols[#cols + 1] = b
        slot[b] = #cols
      end
    end
  end
  local base, num = #cols + 1, {}     -- num = base-32 digits, least significant first
  for y = y0, y1 do
    for x = x0, x1 do
      local b = g[y][x]
      local carry = (b > 0) and slot[b] or 0
      for i = 1, #num do
        local t = num[i] * base + carry
        num[i] = t % 32
        carry = math.floor(t / 32)
      end
      while carry > 0 do
        num[#num + 1] = carry % 32
        carry = math.floor(carry / 32)
      end
    end
  end
  local out = { a32(x0 - 1), a32(y0 - 1), a32(x1 - x0 + 1), a32(y1 - y0 + 1), a32(#cols) }
  for _, b in ipairs(cols) do out[#out + 1] = a32(b - 1) end
  if #num == 0 then out[#out + 1] = "0" end
  for i = #num, 1, -1 do out[#out + 1] = a32(num[i]) end
  return table.concat(out)
end

-- code -> 15x15 grid, or nil if it isn't a valid code
function decodeCode(code)
  if type(code) ~= "string" or #code < 7 or #code > 260 then return nil end
  local v = {}
  for i = 1, #code do
    local n = ALPHA_VAL[code:sub(i, i)]
    if not n then return nil end
    v[i] = n
  end
  local x0, y0, w, h, k = v[1], v[2], v[3], v[4], v[5]
  if w < 1 or h < 1 or k < 1 or k > #BRUSHES then return nil end
  if x0 + w > DRAW_GRID or y0 + h > DRAW_GRID or #v < 6 + k then return nil end
  local cols = {}
  for i = 1, k do
    cols[i] = v[5 + i] + 1
    if cols[i] > #BRUSHES then return nil end
  end
  local num = {}
  for i = #v, 6 + k, -1 do num[#num + 1] = v[i] end
  local base, total, px = k + 1, w * h, {}
  for n = total, 1, -1 do                 -- the last pixel is the least significant digit
    local rem = 0
    for i = #num, 1, -1 do
      local t = rem * 32 + num[i]
      num[i] = math.floor(t / base)
      rem = t % base
    end
    while #num > 0 and num[#num] == 0 do num[#num] = nil end
    px[n] = rem
  end
  if #num > 0 then return nil end         -- digits left over: not a real code
  local g, any = emptyGrid(), false
  for n = 1, total do
    local c = px[n]
    if c > 0 then
      g[y0 + 1 + math.floor((n - 1) / w)][x0 + 1 + (n - 1) % w] = cols[c]
      any = true
    end
  end
  return any and g or nil
end
end -- codec

local function playerName()
  local pid = unitId("player")
  return pid and unitName(pid) or nil
end

-- ---------- building messages ----------
-- returns line or nil, reason
local function designLine(def)
  if not def.custom then return nil, "Everyone has the built-in marks already." end
  if #def.label > NAME_MAX then
    return nil, "Rename it to " .. NAME_MAX .. " characters or fewer first (in Draw)."
  end
  local code = encodeGrid(defToGrid(def))
  if not code then return nil, "That mark is empty." end
  local line = "LM1;d;" .. msgName(def) .. ";" .. code
  if #line > CHAT_LIMIT then
    return nil, "This mark is too complex to share. Use fewer colours or a smaller drawing."
  end
  return line
end

-- Every Local Mark on a raid/party member as LM1;i/n;Name=code;... parts.
-- With no marks it is one empty part, which clears everyone's marks.
local function raidLines()
  refreshRoster()
  rosterTimer = 0
  local entries, skipped = {}, 0
  local function add(name, def)
    if name and name ~= "Unknown" and def and not name:find("[;=%s]") then
      entries[#entries + 1] = name .. "=" .. msgName(def)
    else
      skipped = skipped + 1
    end
  end
  for _, id in ipairs(order) do
    local m = marks[id]
    local name = unitName(id)
    if name == "Unknown" then name = m and m.name end
    local inGroup = roster[id] or memberIndex(name)
    add(inGroup and name or nil, m and DEF_BY_ID[m.symbol])
  end
  for _, q in pairs(pending) do add(q.name, DEF_BY_ID[q.symbol]) end
  local budget = CHAT_LIMIT - #"LM1;99/99;"
  local bodies, cur = {}, ""
  for _, e in ipairs(entries) do
    local try = (cur == "") and e or (cur .. ";" .. e)
    if #try > budget and cur ~= "" then
      bodies[#bodies + 1] = cur
      cur = e
    else
      cur = try
    end
  end
  bodies[#bodies + 1] = cur
  local lines = {}
  for i, body in ipairs(bodies) do lines[i] = "LM1;" .. i .. "/" .. #bodies .. ";" .. body end
  return lines, #entries, skipped
end

-- ---------- Share window ----------
local sh = { loaders = {}, lines = {}, page = 1, first = 0 }
sh.SH_W = 300
sh.cols = math.floor((sh.SH_W - 20 - scroller.SPACE + (EDG.LP - EDG.LB)) / EDG.LP)
sh.vis = 3                                -- rows shown in the pick grid
sh.per = sh.cols * sh.vis
sh.grid = { row = 0 }                     -- scroll state for the pick grid

local function shMsg(text) if sh.msg then sh.msg:SetText(text or "") end end

local function showPage()
  local n = #sh.lines
  call(sh.edit, "SetText", sh.lines[sh.page] or "")
  if sh.pageLbl then
    sh.pageLbl:SetText(n > 1 and ("Part " .. sh.page .. " of " .. n .. " - paste each in order") or "Message")
  end
  if n > 0 then              -- ready to copy, if the game supports these
    call(sh.edit, "SetFocus")
    call(sh.edit, "SelectAll")
  end
end

local function showLines(lines)
  sh.lines, sh.page = lines or {}, 1
  local show = #sh.lines > 1
  call(sh.prev, "Show", show)
  call(sh.next, "Show", show)
  showPage()
end

local function turnPage(d)
  local n = #sh.lines
  if n < 2 then return end
  sh.page = ((sh.page - 1 + d) % n) + 1
  showPage()
end

local function selectedDef() return sh.selected and DEF_BY_ID[sh.selected] or nil end

local function refreshSelection()
  for i, l in ipairs(sh.loaders) do
    local d = ALL[sh.first + i]
    local on = d and d.id == sh.selected
    if l.back then call(l.back, "SetColor", on and 1 or 0.5, on and 0.86 or 0.52, on and 0.1 or 0.55, 1) end
  end
  local d = selectedDef()
  if sh.sel then sh.sel:SetText(d and ("Selected: " .. d.label) or "Design: click a drawn mark above") end
end

local function shareDesign()
  local d = selectedDef()
  if not d then shMsg("Pick one of your drawn marks first.") return end
  local line, why = designLine(d)
  if not line then showLines({}) shMsg(why) return end
  showLines({ line })
  shMsg("Others get a popup to save \"" .. d.label .. "\".")
end

local function shareRaid()
  local lines, count, skipped = raidLines()
  showLines(lines)
  if count == 0 then
    shMsg("No marks on raid members: this CLEARS everyone's marks.")
  elseif skipped > 0 then
    shMsg(skipped .. " mark(s) skipped (only raid/party members can be shared).")
  else
    shMsg("Receivers' marks are replaced with yours.")
  end
end

local function newShareLoader(i)
  local b = makeFlatButton("lm_sh_load_" .. i, sh.window, 0, 0, EDG.LB, EDG.LB)
  local okb, back = call(b, "CreateColorDrawable", 0.5, 0.52, 0.55, 1, "background")
  if okb and back then placePart(back, b, 0, 0, EDG.LB, EDG.LB) end
  local l = { btn = b, back = okb and back or nil, parts = {}, inks = {}, nparts = 0 }
  scroller.wheel(b, sh.scroll)
  b:SetHandler("OnClick", function()
    local d = ALL[sh.first + i]
    if d then sh.selected = d.id refreshSelection() end
  end)
  sh.loaders[i] = l
  return l
end

local function layoutShare()
  local win = sh.window
  if not win then return end
  local gridY = 50
  local cols = sh.cols
  local row, maxRow, first, total = scroller.clamp(sh.grid, cols, sh.vis)
  sh.first = first
  local count = math.min(sh.per, #ALL - first)
  local rows = math.min(total, sh.vis)
  scroller.place(sh.scroll, win, sh.SH_W - 10 - scroller.W, gridY, rows * EDG.LP - (EDG.LP - EDG.LB), row, maxRow, sh.vis, total)
  for i = 1, count do
    local def = ALL[first + i]
    local l = sh.loaders[i] or newShareLoader(i)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    place(l.btn, win, 10 + col * EDG.LP, gridY + row * EDG.LP)
    local off = math.floor((EDG.LB - def.size * 2) / 2)
    paintRects(l, l.btn, def, off, off, 2, "overlay")
    call(l.btn, "Show", true)
  end
  for i = count + 1, #sh.loaders do call(sh.loaders[i].btn, "Show", false) end
  if sh.selected and not DEF_BY_ID[sh.selected] then sh.selected = nil end

  local selY = gridY + rows * EDG.LP + 4
  local btnY = selY + 20
  local pageY = btnY + 32
  local editY = pageY + 22
  local hintY = editY + 30
  local msgY = hintY + 18
  place(sh.sel, win, 10, selY)
  local bw = math.floor((sh.SH_W - 20 - 8) / 2)
  place(sh.bDesign, win, 10, btnY)
  place(sh.bRaid, win, 18 + bw, btnY)
  place(sh.pageLbl, win, 10, pageY + 2)
  place(sh.prev, win, sh.SH_W - 62, pageY)
  place(sh.next, win, sh.SH_W - 34, pageY)
  if sh.plate then placePart(sh.plate, win, 7, editY - 1, sh.SH_W - 14, 24) end
  if sh.edit then place(sh.edit, win, 10, editY) end
  place(sh.hint, win, 10, hintY)
  place(sh.msg, win, 10, msgY)
  call(win, "SetExtent", sh.SH_W, msgY + 22)
  refreshSelection()
end

local function buildShare()
  local win = api.Interface:CreateEmptyWindow("lm_share")
  win:SetExtent(sh.SH_W, 300)
  pcall(function() win:Clickable(true) end)
  pcall(function() win:EnablePick(true) end)
  addBackground(win)
  sh.window = win

  makeLabel("lm_sh_title", win, 10, 8, 150, 14, "Share")
  makeTextButton("lm_sh_close", win, sh.SH_W - 36, 5, 24, 20, "x", function() ui.setShareOpen(false) end)
  makeLabel("lm_sh_pick", win, 10, 32, sh.SH_W - 20, 12, "Pick a mark (scroll for more):")
  sh.scroll = scroller.make("lm_sh_sc", win, sh.grid, sh.cols, sh.vis, function() layoutShare() end)
  sh.sel = makeLabel("lm_sh_sel", win, 10, 0, sh.SH_W - 20, 12, "")

  local bw = math.floor((sh.SH_W - 20 - 8) / 2)
  sh.bDesign = makeTextButton("lm_sh_design", win, 0, 0, bw, 24, "Share design", shareDesign, 11)
  sh.bRaid = makeTextButton("lm_sh_raid", win, 0, 0, bw, 24, "Share raid marks", shareRaid, 11)

  sh.pageLbl = makeLabel("lm_sh_page", win, 0, 0, sh.SH_W - 80, 12, "Message")
  sh.prev = makeTextButton("lm_sh_prev", win, 0, 0, 24, 20, "<", function() turnPage(-1) end)
  sh.next = makeTextButton("lm_sh_next", win, 0, 0, 24, 20, ">", function() turnPage(1) end)
  local okp, plate = call(win, "CreateColorDrawable", 0.14, 0.16, 0.20, 1, "background")
  if okp and plate then sh.plate = plate end
  sh.edit = makeEdit("lm_sh_edit", win, 10, 0, sh.SH_W - 20, 22, 200)
  sh.hint = makeLabel("lm_sh_hint", win, 10, 0, sh.SH_W - 20, 11,
    "Click the box, press Ctrl+A, Ctrl+C, then paste it in chat.")
  sh.msg = makeLabel("lm_sh_msg", win, 10, 0, sh.SH_W - 20, 11, "")

  showLines({})
  layoutShare()
  win:Show(false)
end

-- ---------- receiving a shared design: Save popup ----------
local pop = { queue = {}, n = 0 }
pop.POP_W = 240

local function popupShowNext()
  local e = table.remove(pop.queue, 1)
  pop.cur = e
  if not e then
    if pop.window then pop.window:Show(false) end
    return
  end
  pop.from:SetText(e.from .. " shared \"" .. e.label .. "\"")
  paintRects(pop.art, pop.window, e.def, pop.artX, pop.artY, PX, "overlay")
  if customByName(e.label) then
    buttonText(pop.save, "Replace")
    pop.note:SetText("Replaces your mark with the same name.")
  else
    buttonText(pop.save, "Save")
    pop.note:SetText(#settings.custom >= MAX_CUSTOM
      and ("You have " .. MAX_CUSTOM .. " drawn marks. Delete one first.") or "Save it to your Marks panel?")
  end
  pop.window:Show(true)
  pcall(function() pop.window:Raise() end)
end

local function popupSave()
  local e = pop.cur
  if not e then return end
  local shape, palette = gridToShape(e.grid)
  local rec = customByName(e.label)
  if rec then
    rec.size, rec.shape, rec.palette = DRAW_GRID, shape, palette
  else
    if #settings.custom >= MAX_CUSTOM then
      pop.note:SetText("Full (" .. MAX_CUSTOM .. " drawn marks). Delete one first.")
      return
    end
    settings.customSeq = settings.customSeq + 1
    rec = { id = "custom_" .. settings.customSeq, label = e.label,
            size = DRAW_GRID, shape = shape, palette = palette }
    settings.custom[#settings.custom + 1] = rec
  end
  saveSettings()
  onCustomsChanged()
  info("Saved \"" .. e.label .. "\" from " .. e.from .. ".")
  popupShowNext()
end

local function buildPopup()
  local win = api.Interface:CreateEmptyWindow("lm_popup")
  pcall(function() win:Clickable(true) end)
  pcall(function() win:EnablePick(true) end)
  addBackground(win)
  anchor(win, "TOP", "UIParent", "TOP", 0, 160)
  pop.window = win
  makeLabel("lm_pop_title", win, 10, 8, pop.POP_W - 20, 14, "Local Marks: shared mark")
  pop.from = makeLabel("lm_pop_from", win, 10, 30, pop.POP_W - 20, 12, "")
  local pv = DRAW_GRID * PX + 6
  local pvX, pvY = math.floor((pop.POP_W - pv) / 2), 52
  local okb, back = call(win, "CreateColorDrawable", 0.5, 0.52, 0.55, 1, "background")
  if okb and back then placePart(back, win, pvX, pvY, pv, pv) end
  pop.artX, pop.artY = pvX + 3, pvY + 3
  pop.art = { parts = {}, inks = {}, nparts = 0 }
  pop.note = makeLabel("lm_pop_note", win, 10, pvY + pv + 6, pop.POP_W - 20, 11, "")
  local by = pvY + pv + 26
  local half = math.floor((pop.POP_W - 28) / 2)
  pop.save = makeTextButton("lm_pop_save", win, 10, by, half, 24, "Save", popupSave)
  makeTextButton("lm_pop_no", win, 18 + half, by, half, 24, "No", popupShowNext)
  win:SetExtent(pop.POP_W, by + 34)
  win:Show(false)
end

local function receiveDesign(sender, name, code)
  if not settings.accept then return end
  -- your own messages count too (handy for pasting a code to yourself);
  -- a mark you already have with the same drawing is skipped below
  local label = cleanName((name:gsub("_", " ")))
  if label == "" then return end
  local g = decodeCode(code)
  if not g then info("Couldn't read the mark \"" .. label .. "\" from " .. sender .. ".") return end
  local key = nameKey(label)
  local d = NAME_TO_DEF[key]
  if d and not d.custom then
    info(sender .. " shared a mark named \"" .. label .. "\", which is a built-in name. Ignored.")
    return
  end
  local canon = encodeGrid(g)
  if d and encodeGrid(defToGrid(d)) == canon then return end   -- you already have it
  for _, q in ipairs(pop.queue) do
    if nameKey(q.label) == key and q.code == canon then return end
  end
  if pop.cur and nameKey(pop.cur.label) == key and pop.cur.code == canon then return end
  if #pop.queue >= 5 then return end
  local shape, palette = gridToShape(g)
  pop.n = pop.n + 1
  local def = { key = "share#" .. pop.n, shape = shape, palette = palette }
  setSize(def, DRAW_GRID)
  buildRects(def)
  pop.queue[#pop.queue + 1] = { from = sender, label = label, grid = g, code = canon, def = def }
  if not pop.window then
    local ok, err = pcall(buildPopup)
    if not ok then info("could not build the popup: " .. tostring(err)) pop.queue = {} return end
  end
  if not pop.cur then popupShowNext() end
end

-- ---------- receiving raid marks:  LM1;i/n;Name=code;Name=code ----------
local function teamNames()
  local map = {}
  for i = 1, 50 do
    local id = unitId("team" .. i)
    local n = id and unitName(id)
    if n and n ~= "Unknown" then map[n:lower()] = id end
  end
  local pid = unitId("player")
  local n = pid and unitName(pid)
  if n and n ~= "Unknown" then map[n:lower()] = pid end
  return map
end

local function receiveRaid(sender, part, total, body)
  local me = playerName()
  local own = me and sender:lower() == me:lower()             -- your own paste
  if not own and not settings.accept then return end
  refreshRoster()
  local names = teamNames()
  if not own and not names[sender:lower()] and not memberIndex(sender) then
    info("Ignored shared marks from " .. sender .. " (not in your group).")
    return
  end
  -- The message replaces everyone's marks, yours included, so the whole group ends up
  -- with the same marks. Group members out of view are queued until they load.
  if part == 1 then clearAll() end
  local applied, queued, notHere, missing = 0, 0, 0, {}
  for entry in body:gmatch("[^;]+") do
    local who, code = entry:match("^([^=]+)=(.+)$")
    if who then
      local def = NAME_TO_DEF[nameKey(code)]
      local id = names[who:lower()]
      local idx
      if not id then id, idx = memberUnit(who) end
      if not def then
        local label = code:gsub("_", " ")
        if not missing[label] then
          missing[label] = true
          info("You are missing the mark named \"" .. label .. "\".")
        end
      elseif id then
        addMark(id, def.id, who)
        applied = applied + 1
      elseif idx then                                  -- in your group, not loaded yet
        queueMark(who, def.id)
        queued = queued + 1
      else
        notHere = notHere + 1
      end
    end
  end
  refreshRoster()
  rosterTimer = 0
  local t = own and "Your marks" or (sender .. " shared marks")
  if total > 1 then t = t .. " (part " .. part .. " of " .. total .. ")" end
  t = t .. ": " .. applied .. " applied"
  if queued > 0 then t = t .. ", " .. queued .. " waiting until they're in view" end
  if notHere > 0 then t = t .. ", " .. notHere .. " not in your group" end
  info(t .. ".")
end

-- Finds an LM1; message anywhere in a chat line (the game may add text around it).
local function handleShared(sender, message)
  local name, code = message:match("LM1;d;([^;%s]+);(%w+)")
  if name then receiveDesign(sender, name, code) return end
  local part, total, body = message:match("LM1;(%d+)/(%d+);(%S*)")
  part, total = tonumber(part), tonumber(total)
  if part and total then receiveRaid(sender, part, total, body) end
end

-- ===================== MAIN PANEL =====================
local function newPicker(i)
  local b = api.Interface:CreateWidget("button", "lm_pick_" .. i, ui.panel)
  skin(b)
  b:SetExtent(GRIDL.BTN, GRIDL.BTN)
  -- pixel preview inside the button (2px per shape pixel on a grey backing, sized in layoutPanel)
  local ok, back = call(b, "CreateColorDrawable", 0.5, 0.52, 0.55, 1, "overlay")
  local p = { btn = b, back = ok and back or nil, parts = {}, inks = {}, nparts = 0 }
  scroller.wheel(b, ui.scroll)
  b:SetHandler("OnClick", function() local d = ALL[(ui.first or 0) + i] if d then setMark(d.id) end end)
  b:SetHandler("OnEnter", function() local d = ALL[(ui.first or 0) + i] ui.hover:SetText(d and d.label or "") end)
  b:SetHandler("OnLeave", function() ui.hover:SetText("") end)
  ui.pickers[i] = p
  return p
end

-- Lays out the visible rows of the mark grid (ui.VIS rows, scrolls) and the rows below it.
ui.VIS = 5                                -- rows of marks shown in the panel
ui.PER = GRIDL.COLS * ui.VIS
ui.row = 0
ui.W = GRIDL.COLS * GRIDL.BTN + (GRIDL.COLS - 1) * GRIDL.GAP + 16 + scroller.SPACE
local function layoutPanel()
  local panel = ui.panel
  if not panel then return end
  local row, maxRow, first, total = scroller.clamp(ui, GRIDL.COLS, ui.VIS)
  ui.first = first
  local count = math.min(ui.PER, #ALL - first)
  local rows = math.min(total, ui.VIS)
  local gridW = GRIDL.COLS * GRIDL.BTN + (GRIDL.COLS - 1) * GRIDL.GAP
  local gridH = rows * GRIDL.BTN + (rows - 1) * GRIDL.GAP
  local W = ui.W
  local gridY = 30
  local hoverY = gridY + gridH + 4
  local row1Y = hoverY + 22
  local row2Y = row1Y + 28
  local row3Y = row2Y + 28                 -- size label; the size bar sits 18px below it
  local row4Y = row3Y + 38
  local row5Y = row4Y + 28
  local hintY = row5Y + 30
  local H = hintY + 22
  local half = math.floor((W - 24) / 2)

  for i = 1, count do
    local def = ALL[first + i]
    local p = ui.pickers[i] or newPicker(i)
    local col, row = (i - 1) % GRIDL.COLS, math.floor((i - 1) / GRIDL.COLS)
    place(p.btn, panel, 8 + col * (GRIDL.BTN + GRIDL.GAP), gridY + row * (GRIDL.BTN + GRIDL.GAP))
    local art = def.size * 2                          -- 22px for 11x11, 30px for 15x15
    local off = math.floor((GRIDL.BTN - art) / 2)
    if p.back then placePart(p.back, p.btn, off - 3, off - 3, art + 6, art + 6) end
    paintRects(p, p.btn, def, off, off, 2, "overlay")
    p.btn:Show(true)
  end
  for i = count + 1, #ui.pickers do ui.pickers[i].btn:Show(false) end

  local r = ui.rows
  place(ui.hover, panel, 10, hoverY)
  scroller.place(ui.scroll, panel, W - 8 - scroller.W, gridY, gridH, row, maxRow, ui.VIS, total)
  place(r.clearTarget, panel, 8, row1Y)
  place(r.clearAll, panel, 16 + half, row1Y)
  place(r.higher, panel, 8, row2Y)
  place(r.lower, panel, 16 + half, row2Y)
  place(ui.sizeLbl, panel, 10, row3Y)
  local segs = ui.sizeSegs or {}
  local pitch = math.floor((W - 16) / math.max(1, #segs))
  local x0 = 8 + math.floor((W - 16 - (#segs * pitch - 2)) / 2)
  for i, seg in ipairs(segs) do
    call(seg.btn, "SetExtent", pitch - 2, 12)
    place(seg.btn, panel, x0 + (i - 1) * pitch, row3Y + 18)
    if seg.fill then placePart(seg.fill, seg.btn, 0, 0, pitch - 2, 12) end
  end
  place(r.share, panel, 8, row4Y)
  place(r.draw, panel, 16 + half, row4Y)
  place(r.receive, panel, 8, row5Y)
  place(ui.hint, panel, 10, hintY)
  panel:SetExtent(W, H)
  ui.panelW = W
end

local function buildPanel()
  local btn = ui.button
  local W = ui.W
  local half = math.floor((W - 24) / 2)

  local panel = api.Interface:CreateEmptyWindow("lm_panel")
  panel:SetExtent(W, 100)
  panel:AddAnchor("TOPLEFT", btn, "BOTTOMLEFT", 0, 4)
  pcall(function() panel:Clickable(true) end)
  pcall(function() panel:EnablePick(true) end)
  addBackground(panel)
  ui.panel = panel
  ui.pickers = {}

  makeLabel("lm_title", panel, 10, 8, 120, 14, "Local Marks")
  makeTextButton("lm_close", panel, W - 36, 5, 24, 20, "x", function() ui.setOpen(false) end)
  ui.hover = makeLabel("lm_hover", panel, 10, 0, W - 20, 12, "")
  ui.scroll = scroller.make("lm_sc", panel, ui, GRIDL.COLS, ui.VIS, function() layoutPanel() end)

  ui.rows = {
    clearTarget = makeTextButton("lm_clear_target", panel, 8, 0, half, 24, "Clear target", clearTarget),
    clearAll = makeTextButton("lm_clear_all", panel, 16 + half, 0, half, 24, "Clear all", function()
      clearAll()
      info("Cleared all marks.")
    end),
    higher = makeTextButton("lm_higher", panel, 8, 0, half, 24, "Higher", function() changeRise(RISE.STEP) end),
    lower = makeTextButton("lm_lower", panel, 16 + half, 0, half, 24, "Lower", function() changeRise(-RISE.STEP) end),
    share = makeTextButton("lm_share_btn", panel, 8, 0, half, 24, "Share...", function()
      ui.setShareOpen(not ui.shareOpen)
    end),
    draw = makeTextButton("lm_draw", panel, 16 + half, 0, half, 24, "Draw...", function()
      ui.setEditorOpen(not ui.editorOpen)
    end),
  }
  local function receiveLabel() return settings.accept and "Receive shared: ON" or "Receive shared: OFF" end
  local rb
  rb = makeTextButton("lm_receive", panel, 8, 0, W - 16, 24, receiveLabel(), function()
    settings.accept = not settings.accept
    saveSettings()
    buttonText(rb, receiveLabel())
    info(settings.accept and "Receiving shared marks and designs." or "Ignoring shared marks and designs.")
  end)
  ui.rows.receive = rb
  ui.hint = makeLabel("lm_hint", panel, 10, 0, W - 20, 11, "Target someone, click a mark.")

  -- Mark size bar: click a segment, drag across it, or scroll over it.
  ui.sizeLbl = makeLabel("lm_size_lbl", panel, 10, 0, W - 20, 12, "")
  ui.sizeSegs = {}
  for i = 1, (SCALE.MAX - SCALE.MIN) / SCALE.STEP + 1 do
    local v = SCALE.MIN + (i - 1) * SCALE.STEP
    local b = makeFlatButton("lm_size_" .. i, panel, 0, 0, 8, 12)
    local okf, fill = call(b, "CreateColorDrawable", 0.16, 0.18, 0.22, 1, "background")
    b:SetHandler("OnClick", function() ui.sizeDrag = false SCALE.set(v) end)
    b:SetHandler("OnEnter", function() if ui.sizeDrag then SCALE.set(v) end end)
    pcall(function() b:SetHandler("OnMouseDown", function() ui.sizeDrag = true SCALE.set(v) end) end)
    pcall(function() b:SetHandler("OnMouseUp", function() ui.sizeDrag = false end) end)
    pcall(function() b:SetHandler("OnWheelUp", function() SCALE.set(settings.scale + SCALE.STEP) end) end)
    pcall(function() b:SetHandler("OnWheelDown", function() SCALE.set(settings.scale - SCALE.STEP) end) end)
    ui.sizeSegs[i] = { btn = b, fill = okf and fill or nil, v = v }
  end
  layoutPanel()
  ui.refreshSize()
  panel:Show(false)
end

function onCustomsChanged()
  rebuildDefs()
  if ui.panel then layoutPanel() end
  if ed.window then layoutEditor() end
  if sh.window then layoutShare() end
  refreshInfo()
end

-- The Share and Draw windows sit in the same spot, so only one is open at a time.
function ui.setShareOpen(open)
  open = open and true or false
  if open and not ui.open then ui.setOpen(true) end
  if open and not ui.panel then return end
  if open and ui.editorOpen then ui.setEditorOpen(false) end
  if open and not sh.window then
    local ok, err = pcall(buildShare)
    if not ok then
      info("could not build the Share window: " .. tostring(err))
      return
    end
  end
  ui.shareOpen = open
  if sh.window then
    if open then
      positionSide(sh.window, sh.SH_W)
      refreshSelection()
    end
    sh.window:Show(open)
  end
end

function ui.setEditorOpen(open)
  open = open and true or false
  if open and not ui.open then ui.setOpen(true) end
  if open and ui.shareOpen then ui.setShareOpen(false) end
  if open and not ui.panel then return end
  if open and not ed.window then
    local ok, err = pcall(buildEditor)
    if not ok then
      info("could not build the Draw window: " .. tostring(err))
      return
    end
  end
  stopDrag()
  ui.editorOpen = open
  if ed.window then
    if open then positionEditor() end
    ed.window:Show(open)
  end
end

function ui.setOpen(open)
  open = open and true or false
  if open and not ui.panel then
    local ok, err = pcall(buildPanel)
    if not ok then
      info("could not build the panel: " .. tostring(err))
      return
    end
  end
  ui.open = open
  ui.sizeDrag = false
  if ui.panel then ui.panel:Show(open) end
  if not open and ui.editorOpen then ui.setEditorOpen(false) end
  if not open and ui.shareOpen then ui.setShareOpen(false) end
end

local function buildButton()
  local btn = api.Interface:CreateWidget("button", "lm_toggle_btn", "UIParent")
  skin(btn)
  buttonText(btn, "Marks", 13)
  btn:SetExtent(60, 28)
  btn:AddAnchor("TOPLEFT", "UIParent", "TOPLEFT", settings.btnPos[1], settings.btnPos[2])
  ui.button = btn

  local dragBlockUntil = 0
  btn:SetHandler("OnDragStart", function()
    btn:RemoveAllAnchors()
    btn:StartMoving()
    pcall(function()
      api.Cursor:ClearCursor()
      api.Cursor:SetCursorImage(CURSOR_PATH.MOVE, 0, 0)
    end)
  end)
  btn:SetHandler("OnDragStop", function()
    btn:StopMovingOrSizing()
    pcall(function() api.Cursor:ClearCursor() end)
    dragBlockUntil = (nowMs() or 0) + 250
    local ok, x, y = pcall(function() return btn:GetOffset() end)
    if ok and finite(x) and finite(y) then
      settings.btnPos = { x, y }
      saveSettings()
    end
    if ui.editorOpen then positionEditor() end
    if ui.shareOpen then positionSide(sh.window, sh.SH_W) end
  end)
  btn:SetHandler("OnClick", function()
    local t = nowMs()
    if t and t < dragBlockUntil then return end
    ui.setOpen(not ui.open)
  end)
  btn:EnableDrag(true)
  btn:Show(true)
end

-- ---------- test: marks native ----------
-- Puts the game's own overhead sign native.NATIVE_INDEX on your target with
-- SetOverHeadMarker("teamN", sign), the way Pickle Police Raid / TnT RaidTools do it.
-- The function is looked up on api.Unit, then the client global X2Unit. The target must be
-- in your raid and you must be raid leader. The server applies signs a moment later, so the
-- result is read back with GetOverHeadMarkerUnitId after a short wait. Setting a sign the unit
-- already carries removes it, so running it twice toggles the sign off.
local native = { clock = 0,
                 NATIVE_INDEX = 4,
                 NATIVE_CHECK_MS = { 500, 1500 } }   -- read the sign back at these times after the call

local function nativeId(v)                -- unit ids come back as numbers or strings; 0 / "" = nobody
  if type(v) == "number" and v > 0 then return tostring(v) end
  if type(v) == "string" and v ~= "" and v ~= "0" then return v end
end
local function nativeHolder()
  local ok, v = call(api.Unit, "GetOverHeadMarkerUnitId", native.NATIVE_INDEX)
  if not ok then return false end
  return true, nativeId(v)
end
local function nativeNow() return nowMs() or native.clock end

local function nativeDriver()
  if native.driver then return end
  local d = api.Interface:CreateEmptyWindow("lm_native_driver")
  d:SetExtent(1, 1)
  d:AddAnchor("TOPLEFT", "UIParent", 0, 0)
  pcall(function() d:Clickable(false) end)
  d:SetHandler("OnUpdate", function(_, dt)
    native.clock = native.clock + (finite(dt) and dt or 0)
    local c = native.pending
    if not c then return end
    local t = nativeNow() - c.start
    local due = native.NATIVE_CHECK_MS[c.step]
    if not due or t < due then return end
    c.step = c.step + 1
    local ok, holder = nativeHolder()
    local hit = ok and holder == c.id
    local last = c.step > #native.NATIVE_CHECK_MS
    if hit or last then
      native.pending = nil
      if not ok then
        info(string.format("native: +%dms couldn't read sign %d back.", math.floor(t), native.NATIVE_INDEX))
      elseif hit then
        info(string.format("native: +%dms it worked, sign %d is on %s.", math.floor(t), native.NATIVE_INDEX, c.name))
      else
        info(string.format("native: +%dms sign %d is on %s, not %s (was %s before the call).",
          math.floor(t), native.NATIVE_INDEX, tostring(holder or "nobody"), c.name, tostring(c.before or "nobody")))
      end
    end
  end)
  d:Show(true)
  native.driver = d
end

-- Raid slot (1..50) of the unit with this id, or nil.
local function nativeSlot(id, name)
  local ok, idx = call(api.Team, "GetMemberIndexByName", name)
  idx = ok and tonumber(idx)
  if idx and idx >= 1 and idx <= 50 and nativeId(unitId("team" .. idx)) == id then return idx end
  for i = 1, 50 do
    if nativeId(unitId("team" .. i)) == id then return i end
  end
end

local function nativeMarkerTest()
  if native.pending then info("native: still checking the last try, wait a moment.") return end
  local id = nativeId(unitId("target"))
  if not id then info("native: select a target first.") return end
  local name = unitName(unitId("target"))

  local setter, where
  local okf, fn = pcall(function() return api.Unit and api.Unit.SetOverHeadMarker end)
  if okf and type(fn) == "function" then
    setter, where = api.Unit, "api.Unit"
  else
    local okx, x2 = pcall(function() return X2Unit end)
    local okg, fx = pcall(function() return okx and x2 and x2.SetOverHeadMarker end)
    if okg and type(fx) == "function" then setter, where = x2, "X2Unit" end
  end
  if not setter then info("native: SetOverHeadMarker not found on api.Unit or X2Unit.") return end

  local slot = nativeSlot(id, name)
  if not slot then info("native: " .. name .. " isn't in your raid (needs a team slot).") return end
  local okd, derr = pcall(nativeDriver)
  if not okd then info("native: couldn't create the check window: " .. tostring(derr)) return end

  local _, before = nativeHolder()
  local unit = "team" .. slot
  local ok, res = pcall(setter.SetOverHeadMarker, setter, unit, native.NATIVE_INDEX)
  info(string.format("native: %s:SetOverHeadMarker(\"%s\", %d) for %s -> %s",
    where, unit, native.NATIVE_INDEX, name, ok and ("ok, returned " .. tostring(res)) or ("error: " .. tostring(res))))
  if not ok then return end
  native.pending = { id = id, name = name, before = before, start = nativeNow(), step = 1 }
end



-- ---------- chat: LM1; messages from anyone; commands  marks / marks draw / marks share / marks debug / marks native ----------
local debugChat = false
-- Chat comes through the ChatBus addon when it is installed, so other addons that read chat keep
-- working (the game keeps only one CHAT_MESSAGE callback for all addons). Without ChatBus we hook
-- CHAT_MESSAGE ourselves. chatBus.bus is the bus while we are registered with it, else nil.
local chatBus = { bus = nil }
local function onChat(channel, unit, isHostile, name, message)
  if type(message) ~= "string" then return end
  if debugChat then
    info("chat: channel=" .. tostring(channel) .. " name=" .. tostring(name) .. " text=" .. message:sub(1, 60))
  end
  if message:find("LM1;", 1, true) then
    if type(name) ~= "string" or name == "" then return end
    local ok, err = pcall(handleShared, name, message)
    if not ok then info("couldn't read a shared message: " .. tostring(err)) end
    return
  end
  if #message > 20 then return end
  local msg = trim(message:lower())
  if msg ~= "marks" and msg ~= "marks draw" and msg ~= "marks share" and msg ~= "marks debug"
    and msg ~= "marks native" then return end
  local pid = unitId("player")
  if pid and name ~= unitName(pid) then return end
  if msg == "marks native" then
    nativeMarkerTest()
  elseif msg == "marks draw" then
    ui.setEditorOpen(not ui.editorOpen)
  elseif msg == "marks share" then
    ui.setShareOpen(not ui.shareOpen)
  elseif msg == "marks debug" then
    debugChat = not debugChat
    info("chat debug " .. (debugChat and "ON" or "OFF") .. ", chat via "
      .. (chatBus.bus and "ChatBus" or "CHAT_MESSAGE"))
  else
    ui.setOpen(not ui.open)
  end
end

local function hookChat()
  chatBus.bus = nil
  local okReq, bus = pcall(require, "ChatBus/bus")
  if okReq and type(bus) == "table" and type(bus.Register) == "function" then
    local okReg, registered = pcall(bus.Register, ADDON_ID, onChat)
    if okReg and registered then
      chatBus.bus = bus
      return
    end
  end
  api.On("CHAT_MESSAGE", onChat)
end

local function unhookChat()
  local bus = chatBus.bus
  chatBus.bus = nil
  if bus then
    pcall(bus.Unregister, ADDON_ID)
  else
    api.On("CHAT_MESSAGE", function() end)
  end
end

-- ---------- lifecycle ----------
function addon.OnLoad()
  bindApi()
  loadSettings()
  local ok, err = pcall(buildButton)
  if not ok then info("could not build the Marks button: " .. tostring(err)) end
  loaded = true
  api.On("UPDATE", onUpdate)
  hookChat()
  api.On("TEAM_MEMBERS_CHANGED", function()
    rosterVersion = rosterVersion + 1
    rosterTimer = TUNE.ROSTER_MS
  end)
  info("loaded. Click the Marks button or type 'marks' in chat.")
end

function addon.OnSettingToggle()
  ui.setOpen(not ui.open)
end

function addon.OnUnload()
  loaded = false
  native.pending = nil
  pcall(function() if native.driver then native.driver:Show(false) end end)
  api.On("UPDATE", function() end)
  unhookChat()
  api.On("TEAM_MEMBERS_CHANGED", function() end)
  pcall(hideAllSurfaces)
  pcall(function()
    if ed.window then ed.window:Show(false) end
    if sh.window then sh.window:Show(false) end
    if pop.window then pop.window:Show(false) end
    if ui.panel then ui.panel:Show(false) end
    if ui.button then ui.button:Show(false) end
  end)
end

return addon
