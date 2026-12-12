-- A stub WoW Forever client for Lightwell's specs: a world model the spec edits (class, spells, auras,
-- group, cooldowns, mana, items, talents), the API surface Lightwell calls, widgets that record what
-- was drawn and whether they take the mouse, events, timers and a clock. Secret values behave like the
-- client's: issecretvalue is true and arithmetic, ordering, concatenation and indexing raise errors.
-- A widget method the harness does not know raises too, so a call the client lacks fails the spec.

local Harness = {}

local ADDON = "Lightwell"

-- Spells by ID, as the client names them (independent of the addon's own table).
Harness.CATALOG = {
  [635] = "Holy Light", [10329] = "Holy Light", [19750] = "Flash of Light", [19943] = "Flash of Light",
  [20473] = "Holy Shock", [20930] = "Holy Shock", [1311606] = "Holy Shock",
  [1310911] = "Light's Vigil", [1311595] = "Light's Vigil", [1328548] = "Oath of Light",
  [20216] = "Divine Favor", [633] = "Lay on Hands", [10310] = "Lay on Hands", [642] = "Divine Shield",
  [1020] = "Divine Shield", [498] = "Divine Protection", [5573] = "Divine Protection",
  [1022] = "Blessing of Protection", [5599] = "Blessing of Protection", [10278] = "Blessing of Protection",
  [1152] = "Purify", [4987] = "Cleanse", [20271] = "Judgement",
  [20293] = "Seal of Righteousness", [21084] = "Seal of Righteousness", [20308] = "Seal of the Crusader",
  [21082] = "Seal of the Crusader", [20349] = "Seal of Light", [20165] = "Seal of Light",
  [20357] = "Seal of Wisdom", [20166] = "Seal of Wisdom", [20423] = "Seal of Fury", [20164] = "Seal of Justice",
  [20375] = "Seal of Command",
  [19740] = "Blessing of Might", [25291] = "Blessing of Might", [19742] = "Blessing of Wisdom",
  [25290] = "Blessing of Wisdom", [20217] = "Blessing of Kings", [20911] = "Blessing of Sanctuary",
  [25916] = "Greater Blessing of Might", [25782] = "Greater Blessing of Might", [25918] = "Greater Blessing of Wisdom",
  [25894] = "Greater Blessing of Wisdom", [25898] = "Greater Blessing of Kings", [25899] = "Greater Blessing of Sanctuary",
  [465] = "Devotion Aura", [10293] = "Devotion Aura", [7294] = "Retribution Aura", [10301] = "Retribution Aura",
  [19746] = "Concentration Aura", [19896] = "Shadow Resistance Aura", [19898] = "Frost Resistance Aura",
  [19900] = "Fire Resistance Aura", [20218] = "Sanctity Aura",
  [426065] = "Infusion of Light", [437063] = "Infusion of Light", [20210] = "Illumination",
  [1311074] = "Sanctified Judgement", [1310899] = "Reverence",
  [25771] = "Forbearance", [20186] = "Judgement of Wisdom", [20185] = "Judgement of Light",
  [21183] = "Judgement of the Crusader", [20184] = "Judgement of Justice",
  [17627] = "Distilled Wisdom", [24363] = "Mana Regeneration",
  [20154] = "Seal of Righteousness", [20162] = "Seal of the Crusader", [1310994] = "Swift Judgement",
  [678] = "Holy Strike", [679] = "Holy Strike", [10333] = "Holy Strike", [853] = "Hammer of Justice",
  [10308] = "Hammer of Justice", [26573] = "Consecration", [20924] = "Consecration", [20925] = "Holy Shield",
  [1239570] = "Holy Shield", [25780] = "Righteous Fury", [407627] = "Righteous Fury",
  [10290] = "Devotion Aura", [19834] = "Blessing of Might", [20287] = "Seal of Righteousness",
}

-- Every rank of every Paladin spell the Wowhead Forever pages list (tools/ranks.txt, the generator's output), and
-- each ID's rank number in its list.
Harness.RANK = {}
for line in io.lines("tools/ranks.txt") do
  local name, ids = line:gsub("\r$", ""):match("^([^|#]+)[^|]*|(.*)$")
  local position = 0
  for id in ids:gmatch("%d+") do
    position = position + 1
    Harness.CATALOG[tonumber(id)] = Harness.CATALOG[tonumber(id)] or name
    Harness.RANK[tonumber(id)] = Harness.RANK[tonumber(id)] or position
  end
end

-- A spellbook the way C_SpellBook shows it (Moonwell spec/harness.lua:2728-2775, with flyouts): a General line,
-- then a class line holding one Spell item per ID, named as the client names it, with its "Rank n".
function Harness.BookOf(ids, extra)
  local items = {}
  for _, id in ipairs(ids) do
    local rank = Harness.RANK[id]
    items[#items + 1] = { name = Harness.CATALOG[id], spellID = id, subName = rank and ("Rank " .. rank) or "" }
  end
  for _, item in ipairs(extra or {}) do
    items[#items + 1] = item
  end
  return { { name = "General", items = { { name = "Attack", spellID = 6603 } } }, { name = "Holy", items = items } }
end

-- What Forever does to addon aura reads in a fight (AKForeverCombatTimers Buffs.lua:3-7, cited in Huntledge
-- docs/design/h2s-style.md:149): a lookup by name answers nil and an indexed or instance read raises.
Harness.HIDDEN_AURA_ERROR = "GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by 'Lightwell'"

-- Spells a level-13 Protection Paladin knows (rank IDs as Classic trains them).
Harness.LEVEL_13 = { 635, 20154, 21082, 20271, 465, 19740, 1152, 633, 498, 1022, 678, 853, 25780 }

-- A level-60 Holy Paladin's kit.
Harness.HOLY_60 = { 10329, 19943, 1311606, 1311595, 1328548, 20216, 10310, 1020, 5573, 10278, 4987, 20271, 20357,
  20349, 20293, 20308, 25290, 25291, 20217, 25918, 25916, 25898, 10293, 19746, 437063, 20210, 1311074 }

-- Logs in a level-60 Holy Paladin; setup(world) runs after the kit is in place.
function Harness.Holy(setup, text)
  Harness.Login(function(world)
    for _, id in ipairs(Harness.HOLY_60) do
      world.known[id] = true
    end
    if setup ~= nil then
      setup(world)
    end
  end, text)
end

-- Events the stub client accepts; LEARNED_SPELL_IN_TAB is gone on the modern client.
Harness.EVENTS = {}
for _, event in ipairs({
  "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_TALENT_UPDATE",
  "TRAIT_CONFIG_UPDATED", "PLAYER_LEVEL_UP", "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_FOCUS_CHANGED",
  "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "SPELL_UPDATE_COOLDOWN", "UNIT_SPELLCAST_SENT",
  "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA",
  "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED", "SPELL_UPDATE_USABLE", "UNIT_POWER_FREQUENT",
}) do
  Harness.EVENTS[event] = true
end

-- Secret values ---------------------------------------------------------------------------------

local SecretMeta = {}
local function refuse()
  error("attempt to use a secret value", 2)
end
for _, key in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__concat", "__lt", "__le",
  "__index", "__newindex", "__call", "__len" }) do
  SecretMeta[key] = refuse
end
SecretMeta.__tostring = function()
  return "<secret>"
end

function Harness.Secret(value)
  return setmetatable({ value = value }, SecretMeta)
end

local function isSecret(value)
  return type(value) == "table" and getmetatable(value) == SecretMeta
end
Harness.IsSecret = isSecret

-- World -----------------------------------------------------------------------------------------

local W

local function unit(name, extra)
  local record = { name = name, exists = true, connected = true, dead = false, visible = true, role = "NONE", mt = false, friendly = true }
  for key, value in pairs(extra or {}) do
    record[key] = value
  end
  return record
end
Harness.Unit = unit

function Harness.World()
  return W
end

local function freshWorld()
  return {
    class = "PALADIN",
    time = 1000,
    known = {},
    auras = {},
    units = { player = unit("Wystan") },
    raid = false,
    group = false,
    cooldowns = {},
    range = {},
    usable = {},
    baseCooldowns = {},
    costs = {},
    power = 3000,
    maxPower = 4000,
    regen = { 2, 0.6 },
    crit = 10,
    combat = false,
    instance = nil,
    items = {},
    mainHandEnchant = false,
    talents = nil,
    tooltips = {},
    addons = {},
    healKitDB = nil,
    printed = {},
    sounds = {},
    timers = {},
    frames = {},
    nextAura = 1,
    updaters = {},
    blocked = {},
    zoom = 15,
    indoors = false,
    cvars = { cameraDistanceMaxZoomFactor = "1.9" },
  }
end

-- Widgets ---------------------------------------------------------------------------------------

local Methods = {}

local function new(kind, name, parent, template)
  local widget = {
    kind = kind,
    name = name,
    parent = parent,
    template = template,
    shown = true,
    scripts = {},
    events = {},
    unitEvents = {},
    points = {},
    children = {},
    width = 0,
    height = 0,
    mouse = kind == "Button" or kind == "CheckButton" or kind == "EditBox",
    index = #W.frames + 1,
    protected = template == "SecureActionButtonTemplate",
    attributes = {},
  }
  setmetatable(widget, {
    __index = function(_, key)
      local method = Methods[kind] and Methods[kind][key] or Methods.Region[key]
      if method == nil and type(key) == "string" and key:match("^%u") then
        error(string.format("harness: %s has no method %s", kind, tostring(key)), 2)
      end
      return method
    end,
  })
  if parent ~= nil and type(parent) == "table" and parent.children ~= nil then
    parent.children[#parent.children + 1] = widget
  end
  if kind ~= "Texture" and kind ~= "FontString" then
    W.frames[#W.frames + 1] = widget
  end
  if name ~= nil then
    rawset(_G, name, widget)
  end
  return widget
end

Methods.Region = {
  SetSize = function(self, w, h)
    self.width, self.height = w, h
  end,
  SetWidth = function(self, w)
    self.width = w
  end,
  SetHeight = function(self, h)
    self.height = h
  end,
  GetWidth = function(self)
    return self.width
  end,
  GetHeight = function(self)
    return self.height
  end,
  SetPoint = function(self, ...)
    self.points[#self.points + 1] = { ... }
  end,
  ClearAllPoints = function(self)
    self.points = {}
  end,
  GetPoint = function(self, index)
    local point = self.points[index or 1]
    if point == nil then
      return nil
    end
    return point[1], point[2], point[3], point[4], point[5]
  end,
  SetAllPoints = function(self, target)
    self.points = { { "ALL", target } }
  end,
  Show = function(self)
    self.shown = true
  end,
  Hide = function(self)
    self.shown = false
  end,
  IsShown = function(self)
    return self.shown
  end,
  IsVisible = function(self)
    local node = self
    while node ~= nil and node ~= UIParent do
      if not node.shown then
        return false
      end
      node = node.parent
    end
    return true
  end,
  GetCenter = function(self)
    if self.center == nil then
      return nil
    end
    return self.center[1], self.center[2]
  end,
  SetAlpha = function(self, alpha)
    if self.protected or self.name == "LightwellIcons" then
      error("harness: the fade touched a button or the root", 2)
    end
    self.alpha = alpha
  end,
  GetParent = function(self)
    return self.parent
  end,
  SetParent = function(self, parent)
    for index, child in ipairs(self.parent and self.parent.children or {}) do
      if child == self then
        table.remove(self.parent.children, index)
        break
      end
    end
    self.parent = parent
    parent.children[#parent.children + 1] = self
  end,
}

local function frameMethods(extra)
  local methods = {
    SetScript = function(self, script, handler)
      self.scripts[script] = handler
      if script == "OnUpdate" then
        W.updaters[self] = handler
      end
    end,
    GetScript = function(self, script)
      return self.scripts[script]
    end,
    RegisterEvent = function(self, event)
      if not Harness.EVENTS[event] then
        error("Attempt to register unknown event \"" .. event .. "\"", 2)
      end
      self.events[event] = true
    end,
    RegisterUnitEvent = function(self, event, ...)
      if not Harness.EVENTS[event] then
        error("Attempt to register unknown event \"" .. event .. "\"", 2)
      end
      self.events[event] = true
      self.unitEvents[event] = { ... }
    end,
    UnregisterEvent = function(self, event)
      self.events[event] = nil
    end,
    UnregisterAllEvents = function(self)
      self.events = {}
    end,
    IsEventRegistered = function(self, event)
      return self.events[event] == true
    end,
    SetFrameStrata = function(self, strata)
      self.strata = strata
    end,
    SetClampedToScreen = function(self, on)
      self.clamped = on
    end,
    SetMovable = function(self, on)
      self.movable = on
    end,
    EnableMouse = function(self, on)
      self.mouse = on == true
    end,
    IsMouseEnabled = function(self)
      return self.mouse
    end,
    EnableMouseWheel = function(self, on)
      self.wheel = on == true
    end,
    RegisterForDrag = function(self, ...)
      self.drag = { ... }
    end,
    StartMoving = function(self)
      self.moving = true
    end,
    StopMovingOrSizing = function(self)
      self.moving = false
    end,
    SetScale = function(self, scale)
      self.scale = scale
    end,
    CreateTexture = function(self)
      return new("Texture", nil, self)
    end,
    CreateFontString = function(self, _, _, font)
      local text = new("FontString", nil, self)
      text.font = font
      return text
    end,
    CreateMaskTexture = function(self)
      if W.failMask then
        error("harness: CreateMaskTexture refused", 2)
      end
      return new("Texture", nil, self)
    end,
    SetFrameLevel = function(self, level)
      self.level = level
    end,
    GetFrameLevel = function(self)
      return self.level or 1
    end,
    GetChildren = function(self)
      local frames = {}
      for _, child in ipairs(self.children) do
        if child.kind ~= "Texture" and child.kind ~= "FontString" then
          frames[#frames + 1] = child
        end
      end
      return unpack(frames)
    end,
  }
  for key, value in pairs(extra or {}) do
    methods[key] = value
  end
  return methods
end

Methods.Frame = frameMethods()
Methods.Button = frameMethods({
  SetAttribute = function(self, name, value)
    self.attributes[name] = value
  end,
  GetAttribute = function(self, name)
    return self.attributes[name]
  end,
  RegisterForClicks = function(self, ...)
    self.clicks = { ... }
  end,
  SetPassThroughButtons = function(self, ...)
    if W.noPassThrough then
      error("harness: SetPassThroughButtons refused", 2)
    end
    self.passThrough = { ... }
  end,
  SetHitRectInsets = function(self, ...)
    self.hitInsets = { ... }
  end,
})
Methods.Cooldown = frameMethods({
  SetCooldownFromDurationObject = function(self, duration)
    if type(duration) ~= "table" then
      error("SetCooldownFromDurationObject needs a duration object", 2)
    end
    self.duration = duration
  end,
  SetCooldown = function(self, start, length)
    if isSecret(start) or isSecret(length) then
      error("harness: SetCooldown got a secret", 2)
    end
    self.duration = { start = start, length = length }
  end,
  Clear = function(self)
    self.duration = nil
  end,
  SetDrawEdge = function(self, on)
    self.edge = on
  end,
  SetHideCountdownNumbers = function(self, hide)
    self.hideNumbers = hide
  end,
  GetCountdownFontString = function(self)
    self.digits = self.digits or new("FontString", nil, self)
    return self.digits
  end,
})
Methods.ScrollFrame = frameMethods({
  SetScrollChild = function(self, child)
    self.child = child
  end,
  GetVerticalScrollRange = function()
    return 0
  end,
  GetVerticalScroll = function()
    return 0
  end,
  SetVerticalScroll = function(self, offset)
    self.offset = offset
  end,
})
Methods.EditBox = frameMethods({
  SetMultiLine = function(self, on)
    self.multiLine = on
  end,
  SetAutoFocus = function(self, on)
    self.autoFocus = on
  end,
  SetMaxLetters = function(self, count)
    self.maxLetters = count
  end,
  SetFontObject = function(self, font)
    self.fontObject = font
  end,
  SetText = function(self, text)
    self.text = text
  end,
  GetText = function(self)
    return self.text
  end,
  HighlightText = function(self)
    self.highlighted = true
  end,
  SetFocus = function(self)
    self.focus = true
  end,
  ClearFocus = function(self)
    self.focus = false
  end,
})
Methods.CheckButton = frameMethods({
  SetChecked = function(self, on)
    self.checked = on == true
  end,
  GetChecked = function(self)
    return self.checked == true
  end,
})
-- Combat lockdown, as the client enforces it (wiki API_InCombatLockdown): on a protected frame, or a frame that
-- holds one, these raise ADDON_ACTION_BLOCKED in combat. W.blocked lists every attempt.
Harness.RESTRICTED = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetScale", "SetSize", "SetWidth", "SetHeight",
  "Show", "Hide", "SetAttribute", "EnableMouse", "RegisterForClicks", "SetPassThroughButtons", "SetFrameStrata",
  "SetFrameLevel", "SetParent", "SetHitRectInsets" }

local function holdsProtected(widget)
  if widget.protected then
    return true
  end
  for _, child in ipairs(widget.children or {}) do
    if child.protected then
      return true
    end
  end
  return false
end

for _, kind in ipairs({ "Region", "Frame", "Button" }) do
  for _, name in ipairs(Harness.RESTRICTED) do
    local plain = Methods[kind][name]
    if plain ~= nil then
      Methods[kind][name] = function(self, ...)
        if W.combat and holdsProtected(self) then
          W.blocked[#W.blocked + 1] = name
          error("ADDON_ACTION_BLOCKED: Lightwell tried " .. name .. " on a protected frame in combat", 2)
        end
        return plain(self, ...)
      end
    end
  end
end

Methods.Texture = {
  SetTexture = function(self, texture)
    self.texture = texture
  end,
  SetAtlas = function(self, name)
    self.atlas = name
  end,
  SetVertexColor = function(self, r, g, b)
    self.vertex = { r, g, b }
  end,
  SetDesaturated = function(self, on)
    self.desaturated = on == true
  end,
  AddMaskTexture = function(self, mask)
    self.mask = mask
  end,
  SetAlphaFromBoolean = function(self, value)
    if not isSecret(value) and type(value) ~= "boolean" then
      error("harness: SetAlphaFromBoolean needs a boolean", 2)
    end
    self.alphaFromBoolean = value
  end,
  SetTexCoord = function(self, ...)
    self.texCoord = { ... }
  end,
  SetColorTexture = function(self, ...)
    self.color = { ... }
  end,
}
Methods.FontString = {
  SetFontObject = function(self, font)
    self.fontObject = font
  end,
  SetText = function(self, text)
    if isSecret(text) then
      error("harness: SetText got a secret", 2)
    end
    self.text = text
  end,
  GetText = function(self)
    return self.text
  end,
  SetTextColor = function(self, r, g, b)
    self.color = { r, g, b }
  end,
  SetJustifyH = function(self, justify)
    self.justify = justify
  end,
  GetStringWidth = function(self)
    return #(self.text or "") * 6
  end,
}

-- Client API ------------------------------------------------------------------------------------

local function auraCopy(aura, unitToken)
  if aura.secret then
    return Harness.Secret(aura)
  end
  local copy = {
    name = aura.name,
    spellId = aura.spellId,
    expirationTime = aura.expirationTime,
    duration = aura.duration,
    auraInstanceID = aura.id,
    icon = aura.spellId,
    dispelName = aura.dispelName,
    sourceUnit = aura.fromPlayer and "player" or nil,
  }
  if aura.secretTime then
    copy.expirationTime = Harness.Secret(aura.expirationTime)
  end
  if aura.secretFields then
    copy.spellId, copy.name, copy.icon = Harness.Secret(aura.spellId), Harness.Secret(aura.name), Harness.Secret(aura.icon)
    copy.expirationTime, copy.duration = Harness.Secret(aura.expirationTime), Harness.Secret(aura.duration)
  end
  copy.unit = unitToken
  return copy
end

local function matches(aura, filter)
  local harmful = filter:find("HARMFUL", 1, true) ~= nil
  if (aura.harmful == true) ~= harmful then
    return false
  end
  if filter:find("PLAYER", 1, true) and not aura.fromPlayer then
    return false
  end
  if filter:find("RAID", 1, true) and not aura.dispellable then
    return false
  end
  return true
end

local function knownByName(name)
  local best
  for id, on in pairs(W.known) do
    if on and Harness.CATALOG[id] == name and (best == nil or id > best) then
      best = id
    end
  end
  return best
end

local function install()
  local G = _G
  G.UIParent = nil
  G.UIParent = new("Frame", "UIParent", nil)
  G.UIParent.width, G.UIParent.height = 1365, 768
  G.CreateFrame = function(kind, name, parent, template)
    if not Methods[kind] or kind == "Region" or kind == "Texture" or kind == "FontString" then
      error("harness: CreateFrame cannot make " .. tostring(kind), 2)
    end
    if template == "SecureActionButtonTemplate" and W.combat then
      W.blocked[#W.blocked + 1] = "CreateFrame"
      error("ADDON_ACTION_BLOCKED: Lightwell tried to create a secure button in combat", 2)
    end
    if template == "ActionButtonSpellAlertTemplate" and W.alertTemplate == false then
      error("harness: unknown template " .. template, 2)
    end
    local widget = new(kind, name, parent, template)
    if W.nativeTemplates then
      Harness.Native(widget, template)
    end
    if template == "UICheckButtonTemplate" then
      widget.mouse = true
    end
    if template == "ActionButtonSpellAlertTemplate" then
      local loop = { playing = false }
      function loop.Play()
        loop.playing = true
      end
      function loop.Stop()
        loop.playing = false
      end
      function loop.IsPlaying()
        return loop.playing
      end
      widget.ProcLoop = loop
    end
    return widget
  end
  G.issecretvalue = isSecret
  G.GetCameraZoom = W.zoom ~= "missing" and function()
    return W.zoom
  end or nil
  G.IsIndoors = function()
    return W.indoors
  end
  G.GetCVar = function(name)
    return W.cvars[name]
  end
  G.C_NamePlate = nil
  G.GameTooltip = {
    SetOwner = function(self, owner)
      self.owner = owner
    end,
    SetSpellByID = function(self, id)
      self.spell = id
    end,
    Show = function(self)
      self.shown = true
    end,
    Hide = function(self)
      self.shown = false
    end,
  }
  G.print = function(...)
    local parts = {}
    for index = 1, select("#", ...) do
      parts[#parts + 1] = tostring((select(index, ...)))
    end
    W.printed[#W.printed + 1] = table.concat(parts, " ")
  end
  G.GetTime = function()
    return W.time
  end
  G.GetBuildInfo = function()
    return "1.60.1", "71139", "Dec 2026", 16001
  end
  G.InCombatLockdown = function()
    return W.combat
  end
  G.UnitClass = function(token)
    if token ~= "player" then
      return nil
    end
    if isSecret(W.class) then
      return W.class, W.class, 2
    end
    return W.class:sub(1, 1) .. W.class:sub(2):lower(), W.class, 2
  end
  local function record(token)
    if W.units[token] ~= nil then
      return W.units[token]
    end
    return nil
  end
  G.UnitName = function(token)
    local u = record(token)
    return u and u.name or nil
  end
  G.UnitExists = function(token)
    local u = record(token)
    return u ~= nil and u.exists
  end
  G.UnitIsUnit = function(a, b)
    local ua, ub = record(a), record(b)
    return ua ~= nil and ub ~= nil and ua.name == ub.name
  end
  G.UnitIsConnected = function(token)
    local u = record(token)
    return u ~= nil and u.connected
  end
  G.UnitIsVisible = function(token)
    local u = record(token)
    return u ~= nil and u.visible
  end
  G.UnitIsDeadOrGhost = function(token)
    local u = record(token)
    return u ~= nil and u.dead
  end
  G.UnitCanAssist = function(_, token)
    local u = record(token)
    return u ~= nil and u.friendly
  end
  G.UnitCanAttack = function(_, token)
    local u = record(token)
    return u ~= nil and not u.friendly
  end
  G.UnitGroupRolesAssigned = function(token)
    local u = record(token)
    return u and u.role or "NONE"
  end
  G.GetPartyAssignment = function(kind, token)
    local u = record(token)
    return kind == "MAINTANK" and u ~= nil and u.mt == true
  end
  G.IsInRaid = function()
    return W.raid
  end
  G.IsInGroup = function()
    return W.group or W.raid
  end
  G.GetNumGroupMembers = function()
    local count = 0
    for token in pairs(W.units) do
      if token:match("^raid%d+$") then
        count = count + 1
      end
    end
    return count
  end
  G.IsInInstance = function()
    return W.instance ~= nil, W.instance or "none"
  end
  G.C_AddOns = {
    IsAddOnLoaded = function(name)
      return W.addons[name] == true
    end,
  }
  G.C_Spell = {
    GetSpellInfo = function(spell)
      if type(spell) == "number" then
        local name = Harness.CATALOG[spell]
        return name and { name = name, spellID = spell, iconID = spell } or nil
      end
      local id = knownByName(spell)
      return id and { name = spell, spellID = id, iconID = id } or nil
    end,
    GetSpellTexture = function(id)
      return id
    end,
    GetSpellCooldown = function(id)
      local cd = W.cooldowns[id]
      if cd == "secret" then
        return Harness.Secret({})
      end
      return cd or { startTime = 0, duration = 0, isOnGCD = false }
    end,
    GetSpellCooldownDuration = function(id)
      return { spell = id }
    end,
    GetSpellPowerCost = function(id)
      return { { type = 0, cost = W.costs[id] or 0 } }
    end,
    IsSpellInRange = function(id, token)
      local answer = W.range[id]
      if answer == "secret" then
        return Harness.Secret(false)
      end
      if answer == nil or record(token) == nil then
        return nil
      end
      return answer
    end,
    IsSpellUsable = function(id)
      local answer = W.usable[id]
      if answer == "secret" then
        return Harness.Secret(true), Harness.Secret(false)
      end
      if answer == "noMana" then
        return false, true
      end
      return answer ~= "no", false
    end,
  }
  G.C_SpellBook = {
    IsSpellKnown = function(id)
      if W.knownSecret then
        return Harness.Secret(W.known[id] == true)
      end
      return W.known[id] == true
    end,
  }
  G.IsPlayerSpell = G.C_SpellBook.IsSpellKnown
  -- The skill-line walk, read live from W.book so a spec can teach a spell mid-run. W.book.fail = "missing" removes
  -- the calls, "error" makes GetSpellBookItemInfo throw. An item may be a Harness.Secret. lowRank and the flyout's
  -- own spells are plain item fields.
  G.Enum = nil
  if W.book ~= nil then
    G.Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 },
      SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 } }
    local function offsetOf(index)
      local offset = 0
      for before = 1, index - 1 do
        offset = offset + #W.book[before].items
      end
      return offset
    end
    local function item(slot)
      for index, line in ipairs(W.book) do
        local offset = offsetOf(index)
        if slot > offset and line.items[slot - offset] ~= nil then
          return line.items[slot - offset]
        end
      end
      return nil
    end
    if W.book.fail ~= "missing" then
      G.C_SpellBook.GetNumSpellBookSkillLines = function()
        return #W.book
      end
      G.C_SpellBook.GetSpellBookSkillLineInfo = function(index)
        local line = W.book[index]
        return line and { name = line.name, itemIndexOffset = offsetOf(index), numSpellBookItems = #line.items,
          shouldHide = line.shouldHide or false } or nil
      end
      G.C_SpellBook.GetSpellBookItemInfo = function(slot, bank)
        if bank ~= 0 then
          error("GetSpellBookItemInfo: bank " .. tostring(bank))
        end
        if W.book.fail == "error" then
          error("harness: GetSpellBookItemInfo exploded")
        end
        local found = item(slot)
        if found == nil or isSecret(found) then
          return found
        end
        local copy = { itemType = 1, isPassive = false, isOffSpec = false }
        for key, value in pairs(found) do
          copy[key] = value
        end
        return copy
      end
    end
    if not W.book.noLowRank then
      G.C_SpellBook.IsSpellBookItemLowRank = function(slot)
        local found = item(slot)
        return type(found) == "table" and not isSecret(found) and found.lowRank == true
      end
    end
  end
  G.C_SpellBook.FindSpellBookSlotForSpell = function(id, _, _, includeFlyouts)
    if includeFlyouts ~= false then
      error("harness: Lightwell must keep flyouts out of FindSpellBookSlotForSpell")
    end
    return W.bookSlots and W.bookSlots[id] or nil
  end
  G.C_Spell.GetSpellName = function(id)
    return Harness.CATALOG[id]
  end
  G.C_Spell.IsSpellHelpful = function(id)
    return W.helpful ~= nil and W.helpful[id] == true
  end
  G.C_Spell.IsSpellHarmful = function(id)
    return W.harmful ~= nil and W.harmful[id] == true
  end
  G.GetSpellBaseCooldown = function(id)
    return W.baseCooldowns[id] or 0, 0
  end
  local function hidden()
    return W.foreverCombat and W.combat
  end
  G.C_UnitAuras = {
    GetAuraDataBySpellName = function(token, name, filter)
      if W.byNameBlind or hidden() then
        return nil
      end
      local list = W.auras[token]
      if list == "secret" then
        return Harness.Secret({})
      end
      for _, aura in ipairs(list or {}) do
        if aura.name == name and matches(aura, filter or "HELPFUL") then
          return auraCopy(aura, token)
        end
      end
      return nil
    end,
    GetAuraDataByIndex = function(token, index, filter)
      W.indexReads = (W.indexReads or 0) + 1
      if hidden() then
        error(Harness.HIDDEN_AURA_ERROR)
      end
      local list = W.auras[token]
      if list == "secret" then
        return Harness.Secret({})
      end
      local found = 0
      for _, aura in ipairs(list or {}) do
        if matches(aura, filter) then
          found = found + 1
          if found == index then
            return auraCopy(aura, token)
          end
        end
      end
      return nil
    end,
    GetAuraDataByAuraInstanceID = function(token, id)
      if hidden() then
        error(Harness.HIDDEN_AURA_ERROR)
      end
      local list = W.auras[token]
      if list == "secret" then
        return Harness.Secret({})
      end
      for _, aura in ipairs(list or {}) do
        if aura.id == id then
          return auraCopy(aura, token)
        end
      end
      return nil
    end,
    GetAuraDuration = function(_, id)
      return { aura = id }
    end,
  }
  if W.aurasSecret ~= nil then
    G.C_Secrets = {
      ShouldAurasBeSecret = function()
        return W.aurasSecret
      end,
    }
  else
    G.C_Secrets = nil
  end
  G.UnitPower = function()
    return W.power
  end
  G.UnitPowerMax = function()
    return W.maxPower
  end
  G.UnitPowerPercent = function()
    if W.percent ~= nil then
      return W.percent
    end
    return Harness.Secret(0)
  end
  G.CurveConstants = { ScaleTo100 = 1 }
  G.GetManaRegen = function()
    return W.regen[1], W.regen[2]
  end
  G.GetSpellCritChance = function()
    return W.crit
  end
  G.C_Item = {
    GetItemCount = function(id)
      local item = W.items[id]
      return item and item.count or 0
    end,
    GetItemSpell = function(id)
      local item = W.items[id]
      return item and item.spell or nil
    end,
    GetItemIconByID = function(id)
      return 900000 + id
    end,
  }
  G.C_Container = {
    GetItemCooldown = function(id)
      local item = W.items[id]
      if item == nil or item.cooldown == nil then
        return 0, 0, 1
      end
      return item.cooldown[1], item.cooldown[2], 1
    end,
  }
  G.GetWeaponEnchantInfo = function()
    return W.mainHandEnchant
  end
  G.C_TooltipInfo = {
    GetSpellByID = function(id)
      local lines = W.tooltips[id]
      if lines == nil then
        return nil
      end
      local tip = { lines = {} }
      for _, text in ipairs(lines) do
        tip.lines[#tip.lines + 1] = { leftText = text }
      end
      return tip
    end,
  }
  if W.talents ~= nil or W.trees ~= nil then
    local nodes = {}
    for _, talent in ipairs(W.talents or {}) do
      nodes[#nodes + 1] = talent
    end
    G.C_ClassTalents = {
      GetActiveConfigID = function()
        return 1
      end,
    }
    G.C_Traits = {
      GetConfigInfo = function()
        return { treeIDs = { 1 } }
      end,
      GetTreeNodes = function()
        local ids = {}
        for index in ipairs(nodes) do
          ids[index] = index
        end
        return ids
      end,
      GetNodeInfo = function(_, node)
        return { currentRank = nodes[node].rank, maxRanks = nodes[node].max, activeEntry = { entryID = node } }
      end,
      GetEntryInfo = function(_, entry)
        return { definitionID = entry }
      end,
      GetDefinitionInfo = function(definition)
        return { spellID = nodes[definition].spellID }
      end,
      GetGroupDisplayInfoByTreeID = function()
        if W.trees == nil then
          return nil
        end
        return { { groupID = 11 }, { groupID = 12 }, { groupID = 13 } }
      end,
      GetGroupCurrencyInfo = function(_, groupIDs)
        if W.trees == "secret" then
          return Harness.Secret({})
        end
        local list = {}
        for index, groupID in ipairs(groupIDs) do
          list[index] = { traitNodeGroupID = groupID, currencyInfos = { { spent = W.trees[index] } } }
        end
        return list
      end,
    }
  else
    G.C_ClassTalents, G.C_Traits = nil, nil
  end
  G.C_Timer = {
    After = function(seconds, fn)
      W.timers[#W.timers + 1] = { at = W.time + seconds, fn = fn }
    end,
    NewTicker = function(seconds, fn)
      local ticker = { at = W.time + seconds, fn = fn, every = seconds }
      function ticker.Cancel()
        ticker.cancelled = true
      end
      W.timers[#W.timers + 1] = ticker
      return ticker
    end,
  }
  G.NineSliceUtil = {
    ApplyLayoutByName = function(frame, layout)
      frame.layout = layout
    end,
  }
  -- The game's Settings calls (Moonwell, Huntledge, Shapeledge call them on this client), only when a spec asks.
  if W.settingsApi then
    G.Settings = {
      RegisterCanvasLayoutCategory = function(canvas, name)
        W.category = { canvas = canvas, name = name }
        return W.category
      end,
      RegisterAddOnCategory = function(category)
        if W.settingsApi == "refuse" then
          error("harness: category refused")
        end
        W.registered = category
      end,
    }
  else
    G.Settings = nil
  end
  if W.nativeTemplates then
    G.MinimalSliderWithSteppersMixin = { Event = { OnValueChanged = "OnValueChanged" }, Label = { Right = "Right" } }
    G.PanelTemplates_TabResize = function(tab, padding)
      tab.resized = padding
    end
    G.PanelTemplates_SelectTab = function(tab)
      tab.selected = true
    end
    G.PanelTemplates_DeselectTab = function(tab)
      tab.selected = false
    end
  else
    G.MinimalSliderWithSteppersMixin, G.PanelTemplates_TabResize = nil, nil
    G.PanelTemplates_SelectTab, G.PanelTemplates_DeselectTab = nil, nil
  end
  G.PlaySound = function(id)
    W.sounds[#W.sounds + 1] = id
  end
  G.SOUNDKIT = { RAID_WARNING = 8959 }
  G.ChatFontNormal = {}
  G.UISpecialFrames = {}
  G.SlashCmdList = {}
  G.HealKitCharDB = W.healKitDB
  for _, name in ipairs({ "LightwellDB", "LightwellHud", "LightwellReportWindow", "LightwellOptions", "LightwellIcons", "LightwellSettings",
    "SLASH_LIGHTWELL1", "SLASH_LIGHTWELL2" }) do
    G[name] = nil
  end
end

-- The client's own templates, as HealKit and Huntledge use them on Forever, with only the parts Lightwell calls.
-- A spec sets world.nativeTemplates to take these paths instead of Lightwell's fallbacks.
function Harness.Native(widget, template)
  local function method(name, fn)
    rawset(widget, name, fn)
  end
  if template == "ButtonFrameTemplate" then
    method("SetTitle", function(self, text)
      self.title = text
    end)
    method("SetToplevel", function(self, on)
      self.toplevel = on
    end)
    method("Raise", function(self)
      self.raised = (self.raised or 0) + 1
    end)
  elseif template == "MinimalSliderWithSteppersTemplate" then
    method("Init", function(self, value, min, max, steps)
      self.value, self.min, self.max, self.steps = value, min, max, steps
    end)
    method("RegisterCallback", function(self, event, fn)
      self.callback = { event = event, fn = fn }
    end)
    method("SetValue", function(self, value)
      self.value = value
    end)
  elseif template == "PanelTopTabButtonTemplate" then
    method("SetText", function(self, text)
      self.text = text
    end)
  end
end

-- Driving the client ----------------------------------------------------------------------------

-- A fresh world and client. setup(world) edits the world before the client is installed. text: start with
-- the optional text panel on, as the v1 specs that read its rows need.
function Harness.Reset(setup, text)
  W = freshWorld()
  for _, id in ipairs(Harness.LEVEL_13) do
    W.known[id] = true
  end
  if setup ~= nil then
    setup(W)
  end
  install()
  if text then
    rawset(_G, "LightwellDB", { text = true })
  end
  return W
end

-- Loads every file the TOC lists, as the client would, with the addon's name and a shared table.
function Harness.Load()
  local toc = assert(io.open(ADDON .. "/" .. ADDON .. ".toc", "rb")):read("*a")
  local ns = {}
  for line in toc:gmatch("[^\r\n]+") do
    if not line:match("^#") and line:match("%.lua$") then
      local chunk = assert(loadfile(ADDON .. "/" .. line))
      chunk(ADDON, ns)
    end
  end
  Harness.ns = ns
  return ns
end

-- Fires an event at every frame registered for it (a unit event only for its units).
function Harness.Fire(event, ...)
  local first = ...
  for _, frame in ipairs(W.frames) do
    if frame.events[event] and frame.scripts.OnEvent ~= nil then
      local units = frame.unitEvents[event]
      local wanted = units == nil
      for _, u in ipairs(units or {}) do
        wanted = wanted or u == first
      end
      if wanted then
        frame.scripts.OnEvent(frame, event, ...)
      end
    end
  end
end

-- Runs every OnUpdate script once with the time since the last frame.
local function frames(elapsed)
  local list = {}
  for frame, handler in pairs(W.updaters) do
    list[#list + 1] = { frame, handler }
  end
  for _, pair in ipairs(list) do
    if W.updaters[pair[1]] == pair[2] then
      pair[2](pair[1], elapsed)
    end
  end
end

-- Moves the clock and runs every timer that falls due, in order, with an OnUpdate frame every 0.05 s while any
-- OnUpdate script is set.
function Harness.Advance(seconds)
  local target = W.time + seconds
  while W.time < target do
    if next(W.updaters) ~= nil then
      local from = W.time
      Harness.RunTimers(math.min(from + Harness.FRAME, target))
      frames(W.time - from)
    else
      local nextAt = target
      for _, timer in ipairs(W.timers) do
        if not timer.cancelled and timer.at < nextAt then
          nextAt = math.max(timer.at, W.time)
        end
      end
      Harness.RunTimers(nextAt)
    end
  end
end

Harness.FRAME = 0.05

function Harness.RunTimers(target)
  while true do
    local due, dueIndex
    for index, timer in ipairs(W.timers) do
      if not timer.cancelled and timer.at <= target and (due == nil or timer.at < due.at) then
        due, dueIndex = timer, index
      end
    end
    if due == nil then
      break
    end
    W.time = math.max(W.time, due.at)
    if due.every ~= nil then
      due.at = due.at + due.every
    else
      table.remove(W.timers, dueIndex)
    end
    due.fn(due)
  end
  W.time = target
end

-- Runs the coalesced redraw.
function Harness.Flush()
  Harness.Advance(0.11)
end

-- Loads the addon and logs in.
function Harness.Login(setup, text)
  Harness.Reset(setup, text)
  Harness.Load()
  Harness.Fire("PLAYER_LOGIN")
  Harness.Fire("PLAYER_ENTERING_WORLD", true, false)
  Harness.Flush()
end

function Harness.Printed()
  return W.printed
end

function Harness.Sounds()
  return W.sounds
end

-- Adds an aura to a unit and returns it. fields: name, harmful, fromPlayer, left (seconds), dispellable...
function Harness.Aura(token, fields)
  W.auras[token] = W.auras[token] or {}
  local aura = { id = W.nextAura, expirationTime = 0 }
  W.nextAura = W.nextAura + 1
  for key, value in pairs(fields) do
    aura[key] = value
  end
  if fields.left ~= nil then
    aura.expirationTime = W.time + fields.left
    aura.duration = fields.duration or fields.left
  end
  table.insert(W.auras[token], aura)
  return aura
end

function Harness.ClearAuras(token)
  W.auras[token] = nil
end

-- A party of the player and members: each { token, name, extra }.
function Harness.Party(members)
  W.group = true
  for _, member in ipairs(members) do
    W.units[member[1]] = unit(member[2], member[3])
  end
end

-- The text of each visible HUD row, top to bottom.
function Harness.HudLines()
  local hud = rawget(_G, "LightwellHud")
  local lines = {}
  if hud == nil or not hud:IsVisible() then
    return lines
  end
  for _, child in ipairs(hud.children) do
    if child.kind == "Frame" and child:IsShown() then
      for _, region in ipairs(child.children) do
        if region.kind == "FontString" then
          lines[#lines + 1] = region.text
        end
      end
    end
  end
  return lines
end

-- The visible HUD row whose text contains needle, or nil.
function Harness.HudRow(needle)
  local hud = rawget(_G, "LightwellHud")
  for _, child in ipairs(hud and hud.children or {}) do
    if child.kind == "Frame" and child:IsShown() and child.text and child.text.text
      and child.text.text:find(needle, 1, true) then
      return child
    end
  end
  return nil
end

function Harness.Frames()
  return W.frames
end

-- Runs a chat line through the slash command it names.
function Harness.Slash(line)
  local command, rest = line:match("^(/%S+)%s*(.*)$")
  for key, handler in pairs(SlashCmdList) do
    local index = 1
    while rawget(_G, "SLASH_" .. key .. index) ~= nil do
      if rawget(_G, "SLASH_" .. key .. index) == command then
        return handler(rest)
      end
      index = index + 1
    end
  end
  error("no slash command " .. tostring(command))
end

-- The harness with the text panel on at every login: for the v1 specs that read the panel's rows.
function Harness.WithText()
  local proxy = setmetatable({}, { __index = Harness })
  function proxy.Reset(setup)
    return Harness.Reset(setup, true)
  end
  function proxy.Login(setup)
    return Harness.Login(setup, true)
  end
  function proxy.Holy(setup)
    return Harness.Holy(setup, true)
  end
  return proxy
end

return Harness
