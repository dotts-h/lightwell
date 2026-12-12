-- Mouse and frame lint, ported from Moonwell. Outside the report and options windows and the secure icon
-- button factory, no frame may take the mouse or the keyboard, and nothing anywhere may touch the camera,
-- mouselook, the cursor, bindings, CVars or WorldFrame, or hook another frame's scripts. The one camera read
-- is the zoom poll's exact lines.
-- Usage: luajit tools/mouse_lint.lua <addon dir>   (exits 1 and prints file:line on a finding)

local Lint = {}

Lint.TOC = "Lightwell.toc"

-- Calls that make a frame catch clicks, drags, hover, the wheel or keys. Allowed only in INTERACTIVE.
local INPUT = {
  "EnableMouse", "SetMouseClickEnabled", "SetMouseMotionEnabled", "EnableKeyboard", "SetPropagateKeyboardInput",
  "RegisterForDrag", "RegisterForClicks", "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnMouseWheel",
  "OnClick", "OnDoubleClick", "OnDragStart", "OnDragStop", "OnReceiveDrag", "OnKeyDown", "OnKeyUp", "EnableGamePad",
  "EnableMouseWheel", "SetHyperlinksEnabled",
}

-- Frame types that take no input on their own. Any other type, or any template, can.
local PLAIN_FRAMES = { Frame = true, StatusBar = true, Cooldown = true }

-- Never allowed anywhere, the two windows included.
local WORLD = {
  "WorldFrame", "Mouselook", "Camera", "TurnOrAction", "MoveView", "SetCursor", "ResetCursor",
  "GetCursorPosition", "hooksecurefunc", "HookScript", "SetOverrideBinding", "SetBinding", "SetCVar",
}

-- The windows that take the mouse while open: the /lw report and the settings window, whose every input-taking
-- control Window.lua makes (round 4), so Panel.lua is linted like any HUD file. A table instead of true
-- allows exactly those lines in that file, as Moonwell's lint does: the icon HUD's native cooldown and
-- spell-alert templates (neither takes input) and the line that turns the mouse off on each frame.
Lint.INTERACTIVE = {
  ["Window.lua"] = true,
  -- Round 4: the unlocked HUD's drag handle, the one new frame that takes the mouse, only while unlocked. Exact
  -- lines; the same lines in another file are still findings.
  ["Unlock.lua"] = {
    ["handle:EnableMouse(true)"] = true,
    ['handle:RegisterForDrag("LeftButton")'] = true,
    ['handle:SetScript("OnDragStart", startDrag)'] = true,
    ['handle:SetScript("OnDragStop", stopDrag)'] = true,
    ['handle:SetScript("OnMouseUp", function(_, button)'] = true,
  },
  ["Hud.lua"] = {
    ['return CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")'] = true,
  },
  ["Icons.lua"] = {
    ['return CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")'] = true,
    ['return CreateFrame("Frame", nil, parent, "ActionButtonSpellAlertTemplate")'] = true,
    ["if not pcall(node.EnableMouse, node, false) then"] = true,
    -- Round 3: a secure attribute that makes a click fire on mouse up, not a key handler (Moonwell Buffs.lua).
    ['{ "useOnKeyDown", false },'] = true,
  },
}

-- Round 3 (Horia, 12 Dec 2026: click-to-cast icons): input is allowed inside these named functions of this one
-- file and nowhere else. The same line in another function, or in another file, is still a finding.
-- Exact lines, inside the first definition of the named function only (Fable R3 M2 W4).
Lint.SECURE_FACTORY = {
  file = "Icons.lua",
  functions = {
    newButton = {
      ['local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")'] = true,
      ['button:RegisterForClicks("AnyUp", "AnyDown")'] = true,
      ['button:SetScript("OnEnter", showTip)'] = true,
      ['button:SetScript("OnLeave", hideTip)'] = true,
    },
    buttonMouse = {
      ["button:EnableMouse(on)"] = true,
    },
  },
}

-- The name of the local function a line opens, and whether a line closes one (a column-0 end).
function Lint.Opens(raw)
  return raw:match("^local function ([%w_]+)%(")
end

function Lint.Closes(raw)
  return raw:match("^end%s*$") ~= nil or raw:match("^end%s*%-%-") ~= nil
end

-- Round 4: the settings controls Window.lua makes take the mouse, so only the windows may call them (Fable R4B M3
-- W9): a HUD file that calls one is a finding.
Lint.CONTROLS = { "Window.Button(", "Window.Check(", "Window.Slider(", "Window.Tab(", "Window.Scroll(", "Window.Tip(",
  "Window.Settings(", "Window.Shell(" }
Lint.CONTROL_FILES = { ["Window.lua"] = true, ["Panel.lua"] = true }

-- Round 3: the zoom poll's read-only camera lines, exact, in one file. No camera call is made or hooked.
Lint.ZOOM_SITE = {
  file = "Zoom.lua",
  lines = {
    ["local readZoom = GetCameraZoom"] = true,
    ['return zoom, "GetCameraZoom", zoom'] = true,
    ['add("GetCameraZoom()", sample(readZoom))'] = true,
  },
}

-- The line without its comment; a "--" inside a string literal is code, not a comment.
local function code(line)
  local quote
  local index = 1
  while index <= #line do
    local char = line:sub(index, index)
    if quote ~= nil then
      if char == "\\" then
        index = index + 1
      elseif char == quote then
        quote = nil
      end
    elseif char == '"' or char == "'" then
      quote = char
    elseif line:sub(index, index + 1) == "--" then
      line = line:sub(1, index - 1)
      break
    end
    index = index + 1
  end
  return (line:gsub("^%s+", ""):gsub("%s+$", ""))
end
Lint.Code = code

local function hit(text, names)
  for _, name in ipairs(names) do
    if text:find(name, 1, true) then
      return name
    end
  end
  return nil
end

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A CreateFrame whose type may take input, or that passes a template; nil when plain.
local function frameKind(text)
  for args in text:gmatch("CreateFrame%s*%(([^)]*)%)") do
    local parts = {}
    for part in (args .. ","):gmatch("([^,]*),") do
      parts[#parts + 1] = trim(part)
    end
    local kind = (parts[1] or ""):match('^"(%w+)"$')
    if kind == nil or not PLAIN_FRAMES[kind] then
      return "CreateFrame type"
    end
    if parts[4] ~= nil and parts[4] ~= "nil" then
      return "CreateFrame template"
    end
  end
  return nil
end

-- Findings for one file's text: { file, line, name, text }.
function Lint.Scan(file, source)
  local findings = {}
  local number = 0
  local factory = Lint.SECURE_FACTORY.file == file and Lint.SECURE_FACTORY.functions or {}
  local zoomLines = Lint.ZOOM_SITE.file == file and Lint.ZOOM_SITE.lines or {}
  local inside, opened = nil, {}
  for line in (source .. "\n"):gmatch("([^\n]*)\n") do
    number = number + 1
    local raw = line:gsub("\r$", "")
    local opens = Lint.Opens(raw)
    if opens ~= nil then
      inside = not opened[opens] and factory[opens] or nil
      opened[opens] = true
    end
    local text = code(raw)
    local name = not zoomLines[text] and hit(text, WORLD) or nil
    local allowed = Lint.INTERACTIVE[file]
    if name == nil and allowed ~= true and not (type(allowed) == "table" and allowed[text])
      and not (inside ~= nil and inside[text]) then
      name = hit(text, INPUT) or frameKind(text)
    end
    if name == nil and not Lint.CONTROL_FILES[file] then
      name = hit(text, Lint.CONTROLS)
    end
    if Lint.Closes(raw) then
      inside = nil
    end
    if name ~= nil then
      findings[#findings + 1] = { file = file, line = number, name = name, text = text }
    end
  end
  return findings
end

local function read(path)
  local handle = io.open(path, "rb")
  if handle == nil then
    return nil
  end
  local text = handle:read("*a")
  handle:close()
  return text
end
Lint.Read = read

-- The files a TOC loads. Errors on anything but Lua, since the lints read only Lua.
function Lint.TocFiles(toc)
  local files = {}
  for line in toc:gmatch("[^\r\n]+") do
    local name = trim(line)
    if name ~= "" and not name:match("^#") then
      if not name:match("%.lua$") then
        error("TOC loads a file the lints cannot read: " .. name)
      end
      files[#files + 1] = name
    end
  end
  return files
end

-- Every Lua file the addon's TOC loads, scanned; errors if the TOC is missing.
function Lint.Dir(dir)
  local toc = read(dir .. "/" .. Lint.TOC)
  if toc == nil then
    error("no " .. Lint.TOC .. " in " .. dir)
  end
  local findings = {}
  for _, file in ipairs(Lint.TocFiles(toc)) do
    local source = read(dir .. "/" .. file)
    if source == nil then
      error("TOC lists a missing file: " .. file)
    end
    for _, finding in ipairs(Lint.Scan(file, source)) do
      findings[#findings + 1] = finding
    end
  end
  return findings
end

function Lint.Format(finding)
  return string.format("%s:%d: %s on a display-only frame: %s", finding.file, finding.line, finding.name, finding.text)
end

if arg ~= nil and type(arg[0]) == "string" and arg[0]:match("mouse_lint%.lua$") then
  local dir = arg[1] or "Lightwell"
  local findings = Lint.Dir(dir)
  for _, finding in ipairs(findings) do
    print(Lint.Format(finding))
  end
  if #findings > 0 then
    print(string.format("mouse lint: %d finding(s) in %s", #findings, dir))
    os.exit(1)
  end
  print("mouse lint: clean, " .. dir)
end

return Lint
