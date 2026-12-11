-- Native-art lint, ported from Moonwell: Lightwell draws with Blizzard's own font objects, atlases and
-- nine-slice layouts, so code may not name a font file, paint a flat colour or load a texture by path.
-- The report window keeps Moonwell's flat dark panel, so flat art is allowed there only.
-- Usage: luajit tools/kit_lint.lua <addon dir>   (exits 1 and prints file:line on a finding)
--
-- Lines are matched lowercased. Each is read without its comment, except a line with a long
-- bracket, which is read whole, as in the API lint.

local Mouse = require("tools.mouse_lint")
local Api = require("tools.api_lint")

local Lint = {}

Lint.RULES = {
  { name = "font path", patterns = { "frizqt", "arialn", "%.ttf", "[^%w_]setfont%s*%(" }, legacy = {} },
  { name = "flat art", patterns = { "white8x8", "setcolortexture" }, legacy = { ["Window.lua"] = true } },
  { name = "texture path", patterns = { "interface[\\/]" }, legacy = {} },
}

local function readable(raw)
  if raw:find("[[", 1, true) or raw:find("%[=+%[") then
    return raw
  end
  return Mouse.Code(raw)
end

local function broken(file, text)
  local lower = " " .. text:lower()
  for _, rule in ipairs(Lint.RULES) do
    if not rule.legacy[file] then
      for _, pattern in ipairs(rule.patterns) do
        if lower:find(pattern) then
          return rule.name
        end
      end
    end
  end
  return nil
end

-- Findings for one file's text: { file, line, rule, text }.
function Lint.Scan(file, source)
  local findings = {}
  local number = 0
  for line in (source .. "\n"):gmatch("([^\n]*)\n") do
    number = number + 1
    local text = readable(line:gsub("\r$", ""))
    local rule = broken(file, text)
    if rule ~= nil then
      findings[#findings + 1] = { file = file, line = number, rule = rule, text = text }
    end
  end
  return findings
end

function Lint.Dir(addonDir)
  local findings = {}
  for _, file in ipairs(Api.Files(addonDir)) do
    local source = Mouse.Read(addonDir .. "/" .. file)
    if source == nil then
      error("missing file: " .. file)
    end
    for _, finding in ipairs(Lint.Scan(file, source)) do
      findings[#findings + 1] = finding
    end
  end
  return findings
end

function Lint.Format(finding)
  return string.format("%s:%d: %s: %s", finding.file, finding.line, finding.rule, finding.text)
end

if arg ~= nil and type(arg[0]) == "string" and arg[0]:match("kit_lint%.lua$") then
  local addonDir = arg[1] or "Lightwell"
  local findings = Lint.Dir(addonDir)
  for _, finding in ipairs(findings) do
    print(Lint.Format(finding))
  end
  if #findings > 0 then
    print(string.format("kit lint: %d finding(s) in %s", #findings, addonDir))
    os.exit(1)
  end
  print(string.format("kit lint: clean, %d files in %s", #Api.Files(addonDir), addonDir))
end

return Lint
