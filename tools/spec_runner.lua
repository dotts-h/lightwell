-- A minimal busted-compatible runner for machines where busted's C dependencies cannot build.
-- CI runs the real busted; this runs the same spec files with luassert's assert, spy and stub.
-- Usage: luajit tools/spec_runner.lua [filter]   (runs spec/*_spec.lua; exits 1 on any failure)

local assert = require("luassert")
local spy = require("luassert.spy")
local stub = require("luassert.stub")
local mock = require("luassert.mock")

local filter = arg[1]

local function list()
  local windows = package.config:sub(1, 1) == "\\"
  local handle = assert(io.popen(windows and "dir /b spec\\*_spec.lua" or "ls spec/*_spec.lua"))
  local files = {}
  for name in handle:lines() do
    name = name:gsub("\r$", ""):gsub("^spec/", "")
    files[#files + 1] = "spec/" .. name
  end
  handle:close()
  table.sort(files)
  return files
end

local passed, failed, pendingCount = 0, 0, 0
local failures = {}

local function newBlock(name, parent)
  return { name = name, parent = parent, before = {}, after = {}, children = {} }
end

local function fullName(block, leaf)
  local parts = { leaf }
  while block ~= nil and block.name ~= nil do
    table.insert(parts, 1, block.name)
    block = block.parent
  end
  return table.concat(parts, " ")
end

local function runHooks(block, key)
  local chain = {}
  local node = block
  while node ~= nil do
    table.insert(chain, 1, node)
    node = node.parent
  end
  if key == "after" then
    local reversed = {}
    for index = #chain, 1, -1 do
      reversed[#reversed + 1] = chain[index]
    end
    chain = reversed
  end
  for _, node2 in ipairs(chain) do
    for _, hook in ipairs(node2[key]) do
      hook()
    end
  end
end

local function runBlock(block)
  for _, child in ipairs(block.children) do
    if child.kind == "describe" then
      runBlock(child.block)
    elseif child.kind == "pending" then
      pendingCount = pendingCount + 1
    else
      local name = fullName(block, child.name)
      if filter == nil or name:find(filter, 1, true) then
        local ok, err = xpcall(function()
          runHooks(block, "before")
          child.fn()
        end, debug.traceback)
        local okAfter, errAfter = xpcall(function()
          runHooks(block, "after")
        end, debug.traceback)
        if ok and okAfter then
          passed = passed + 1
        else
          failed = failed + 1
          failures[#failures + 1] = name .. "\n" .. tostring(ok and errAfter or err)
        end
      end
    end
  end
end

local function loadSpec(file)
  local root = newBlock(nil, nil)
  local current = root
  local env = setmetatable({}, { __index = _G })
  env.assert, env.spy, env.stub, env.mock = assert, spy, stub, mock
  function env.describe(name, fn)
    local block = newBlock(name, current)
    current.children[#current.children + 1] = { kind = "describe", block = block }
    local saved = current
    current = block
    fn()
    current = saved
  end
  env.context = env.describe
  function env.it(name, fn)
    current.children[#current.children + 1] = { kind = "it", name = name, fn = fn }
  end
  function env.pending(name)
    current.children[#current.children + 1] = { kind = "pending", name = name }
  end
  function env.before_each(fn)
    current.before[#current.before + 1] = fn
  end
  function env.after_each(fn)
    current.after[#current.after + 1] = fn
  end
  local chunk = assert(loadfile(file))
  setfenv(chunk, env)
  for _, key in ipairs({ "describe", "context", "it", "pending", "before_each", "after_each" }) do
    rawset(_G, key, env[key])
  end
  rawset(_G, "spy", spy)
  rawset(_G, "stub", stub)
  chunk()
  return root
end

for _, file in ipairs(list()) do
  local ok, root = xpcall(function()
    return loadSpec(file)
  end, debug.traceback)
  if not ok then
    failed = failed + 1
    failures[#failures + 1] = file .. " failed to load\n" .. tostring(root)
  else
    runBlock(root)
  end
end

for _, failure in ipairs(failures) do
  io.write("FAIL ", failure, "\n\n")
end
io.write(string.format("%d successes / %d failures / %d pending\n", passed, failed, pendingCount))
os.exit(failed == 0 and 0 or 1)
