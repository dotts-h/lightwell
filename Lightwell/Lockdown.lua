local _, ns = ...
local Read = ns.Read

-- The combat queue for everything secure (Moonwell's ns.Secure, Frames.lua:61-120): one job per name, the last
-- write wins, run in ORDER when combat ends. Out of combat a job runs at once. Each job runs in its own pcall,
-- and its error goes to the report. The gate is InCombatLockdown() at call time; a secret, an error or no plain
-- answer counts as combat.
local Lockdown = {}
ns.Lockdown = Lockdown

Lockdown.ORDER = { "build", "place", "layout" }
local isJob = {}
for _, name in ipairs(Lockdown.ORDER) do
  isJob[name] = true
end
local jobs = {}
Lockdown.errors = {}
Lockdown.ran = {}

function Lockdown.InCombat()
  if type(InCombatLockdown) ~= "function" then
    return false
  end
  local ok, value = pcall(InCombatLockdown)
  return not ok or Read.IsSecret(value) or value ~= false
end

local function run(name, fn)
  local ok, err = pcall(fn)
  Lockdown.ran[name] = (Lockdown.ran[name] or 0) + 1
  if not ok then
    Lockdown.errors[name] = tostring(err)
  end
end

-- Runs fn now out of combat and returns true; in combat keeps it for PLAYER_REGEN_ENABLED and returns false.
function Lockdown.Run(name, fn)
  assert(isJob[name], "Lightwell has no secure job " .. tostring(name))
  if Lockdown.InCombat() then
    jobs[name] = fn
    return false
  end
  jobs[name] = nil
  run(name, fn)
  return true
end

-- PLAYER_REGEN_ENABLED: every queued job, in order, once.
function Lockdown.Flush()
  if Lockdown.InCombat() then
    return
  end
  for _, name in ipairs(Lockdown.ORDER) do
    local fn = jobs[name]
    if fn ~= nil then
      jobs[name] = nil
      run(name, fn)
    end
  end
end

function Lockdown.Pending()
  local list = {}
  for _, name in ipairs(Lockdown.ORDER) do
    if jobs[name] ~= nil then
      list[#list + 1] = name
    end
  end
  return list
end
