-- Forbidden-API, chat and secrets-into-SavedVariables lint for the Lightwell folder, ported from Moonwell.
-- Usage: luajit tools/api_lint.lua <addon dir>   (exits 1 and prints file:line on a finding)
--
-- Each line is read without its comment; string literals stay in, so a name spelled for a
-- _G lookup is still caught. A line with a long bracket ([[ or [=[, a --[[ block comment
-- included) is read whole, comment and all, so code after one is never skipped.
-- Not caught: names built at run time ("Cast" .. "SpellByName"), loadstring, getfenv.

local Mouse = require("tools.mouse_lint")

local Api = {}

-- Classic calls Forever replaced: a method or C_ field of the same name is fine.
local CLASSIC = { "GetSpellInfo", "UnitAura", "UnitBuff", "UnitDebuff", "GetFrameStrata" }

-- Protected or automating actions: Lightwell casts, targets and moves nothing.
local ACTIONS = {
  "CastSpellByName", "CastSpellByID", "CastSpell", "CastShapeshiftForm", "SpellTargetUnit", "TargetUnit",
  "TargetNearestEnemy", "TargetNearestFriend", "TargetLastTarget", "AssistUnit", "FocusUnit", "ClearTarget",
  "RunMacro", "RunMacroText", "UseAction", "UseItemByName", "UseInventoryItem", "UseContainerItem",
  "MoveForwardStart", "MoveBackwardStart", "StrafeLeftStart", "StrafeRightStart", "JumpOrAscendStart",
  "ToggleAutoRun", "InteractUnit", "SecureActionButtonTemplate", "SecureUnitButtonTemplate",
  "SendChatMessage", "DEFAULT_CHAT_FRAME", "AddMessage",
}

-- Forever refuses the combat log: these may not appear at all.
local ANYWHERE = { "COMBAT_LOG_EVENT_UNFILTERED", "CombatLogGetCurrentEventInfo" }

-- The one chat line Lightwell may print: the load line, from this file, this exact line, once.
Api.CHAT_SITE = { file = "Core.lua", text = "print(string.format(Text.LOADED, shown, Text.SPEC_NAMES[spec.name]))" }

-- Round 3: the one secure icon button, created by this exact line inside the factory function the mouse lint
-- names (Lint.SECURE_FACTORY), once. The button only carries attributes; Blizzard's template casts on the
-- player's own click. Any other use of a secure template is still a finding.
Api.SECURE_SITE = { text = 'local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")', fn = "newButton" }
-- The one line that writes a button's attributes (from Icons.Attributes: type spell, a spell name, a unit), and
-- no macro or macrotext attribute anywhere (Fable R3 M2 W5).
Api.ATTRIBUTE_SITE = { text = "holder:SetAttribute(pair[1], pair[2])", fn = "apply" }

-- "x and false or y" and "x and nil or y" always yield y: Lua's and/or is not a ternary for a falsy middle.
local FALSY_TERNARY = { "and%s+false%s+or", "and%s+nil%s+or" }

-- Tables the client saves, by the names Lightwell gives them.
local SAVED = { "LightwellDB", "db", "saved", "settings" }

-- Documented secret sources and pass-throughs: never the right side of a saved write.
-- A line scan: it misses a value carried through a local, an aliased sub-table, a multi-line
-- table constructor, table.insert or rawset. The saved-table spec covers the runtime side.
local SECRET_SOURCES = {
  "UnitHealth", "UnitPower", "UnitGetTotalAbsorbs", "UnitGetIncomingHeals", "GetAuraDuration",
  "GetSpellCooldownDuration", "GetSpellCooldown", "GetAuraDataBy", "GetPlayerAuraBySpellID", ".expirationTime",
  ".duration", ".applications", "UnitThreatSituation", "UnitDetailedThreatSituation", "IsSpellInRange",
  "UnitInRange", "issecretvalue", "Read.",
}

local function escape(text)
  return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- name as a whole identifier; with methods allowed, not right after "." or ":".
local function word(text, name, methodsAllowed)
  local padded = " " .. text .. " "
  local before = methodsAllowed and "[^%w_.:]" or "[^%w_]"
  return padded:find(before .. escape(name) .. "[^%w_]") ~= nil
end

local function forbidden(text)
  for _, name in ipairs(ANYWHERE) do
    if text:find(name, 1, true) then
      return name
    end
  end
  for _, name in ipairs(CLASSIC) do
    if word(text, name, true) then
      return name
    end
  end
  for _, name in ipairs(ACTIONS) do
    if word(text, name, false) then
      return name
    end
  end
  return nil
end

local function secretIn(value)
  for _, source in ipairs(SECRET_SOURCES) do
    if value:find(source, 1, true) then
      return source
    end
  end
  return nil
end

-- The secret source fed into a saved table anywhere on the line, or nil.
local function savedSecret(text)
  for _, name in ipairs(SAVED) do
    local start = 1
    while true do
      local first, last, value = text:find("%f[%w_]" .. name .. "%f[^%w_][^=~<>]*=([^=].*)", start)
      if first == nil then
        break
      end
      local source = secretIn(value)
      if source ~= nil then
        return source
      end
      start = last + 1
    end
  end
  return nil
end

-- Findings for one file's text: { file, line, rule, name, text }.
function Api.Scan(file, source)
  local findings = {}
  local number = 0
  local chatUsed = false
  local secureUsed = false
  local inside
  for line in (source .. "\n"):gmatch("([^\n]*)\n") do
    number = number + 1
    local raw = line:gsub("\r$", "")
    inside = Mouse.Opens(raw) or inside
    local text = (raw:find("[[", 1, true) or raw:find("%[=+%[")) and raw or Mouse.Code(raw)
    local name = forbidden(text)
    local rule = "forbidden"
    if name == "SecureActionButtonTemplate" and not secureUsed and file == Mouse.SECURE_FACTORY.file
      and inside == Api.SECURE_SITE.fn and text == Api.SECURE_SITE.text then
      name, secureUsed = nil, true
    end
    if name == nil and text:find("SetAttribute", 1, true) and not (file == Mouse.SECURE_FACTORY.file
      and inside == Api.ATTRIBUTE_SITE.fn and text == Api.ATTRIBUTE_SITE.text) then
      name = "SetAttribute"
    end
    if name == nil and (text:find('"macro', 1, true) or text:find("'macro", 1, true)) then
      name = "macro attribute"
    end
    if Mouse.Closes(raw) then
      inside = nil
    end
    if name == nil and word(text, "print", true) then
      local site = not chatUsed and file == Api.CHAT_SITE.file and text == Api.CHAT_SITE.text
      chatUsed = chatUsed or site
      if not site then
        name, rule = "print", "chat"
      end
    end
    if name == nil then
      for _, pattern in ipairs(FALSY_TERNARY) do
        if text:find(pattern) then
          name, rule = "and-false-or", "logic"
        end
      end
    end
    if name == nil then
      name = savedSecret(text)
      rule = "saved-secret"
    end
    if name ~= nil then
      findings[#findings + 1] = { file = file, line = number, rule = rule, name = name, text = text }
    end
  end
  return findings
end

-- The TOC's files, then every other .lua file in the folder, since the zip ships them all.
function Api.Files(addonDir)
  local toc = Mouse.Read(addonDir .. "/" .. Mouse.TOC)
  if toc == nil then
    error("no " .. Mouse.TOC .. " in " .. addonDir)
  end
  local files, seen = {}, {}
  for _, name in ipairs(Mouse.TocFiles(toc)) do
    files[#files + 1] = name
    seen[name] = true
  end
  local windows = package.config:sub(1, 1) == "\\"
  local command = windows and ('dir /b "' .. addonDir:gsub("/", "\\") .. '\\*.lua"') or ("ls '" .. addonDir .. "'")
  local handle = assert(io.popen(command))
  local others = {}
  for name in handle:lines() do
    name = name:gsub("\r$", "")
    if name:match("%.lua$") and not seen[name] then
      others[#others + 1] = name
    end
  end
  handle:close()
  table.sort(others)
  for _, name in ipairs(others) do
    files[#files + 1] = name
  end
  return files
end

function Api.Dir(addonDir)
  local findings = {}
  for _, file in ipairs(Api.Files(addonDir)) do
    local source = Mouse.Read(addonDir .. "/" .. file)
    if source == nil then
      error("missing file: " .. file)
    end
    for _, finding in ipairs(Api.Scan(file, source)) do
      findings[#findings + 1] = finding
    end
  end
  return findings
end

function Api.Format(finding)
  return string.format("%s:%d: %s %s: %s", finding.file, finding.line, finding.rule, finding.name, finding.text)
end

if arg ~= nil and type(arg[0]) == "string" and arg[0]:match("api_lint%.lua$") then
  local addonDir = arg[1] or "Lightwell"
  local findings = Api.Dir(addonDir)
  for _, finding in ipairs(findings) do
    print(Api.Format(finding))
  end
  if #findings > 0 then
    print(string.format("api lint: %d finding(s) in %s", #findings, addonDir))
    os.exit(1)
  end
  print(string.format("api lint: clean, %d files in %s", #Api.Files(addonDir), addonDir))
end

return Api
