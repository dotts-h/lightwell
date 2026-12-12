local _, ns = ...
local Read = ns.Read

-- The combat queue for everything secure (Moonwell's ns.Secure, Frames.lua:61-120): one job per name, the last
-- write wins, run in ORDER when combat ends. Out of combat a job runs at once. Each job runs in its own pcall,
-- and its error goes to the report. The gate is InCombatLockdown() at call time; a secret or an error counts
-- as combat, a client without the function as no combat.
local Lockdown = {}
ns.Lockdown = Lockdown

Lockdown.ORDER = { "place", "layout" }
-- How often a flush that still finds lockdown at PLAYER_REGEN_ENABLED tries again, half a second apart.
Lockdown.RETRIES = 6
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
  Lockdown.errors[name] = not ok and tostring(err) or nil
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

local beforeJobs = {}

-- Queues fn for the next Flush unless a job of that name is queued already (the last write still wins in Run).
function Lockdown.Queue(name, fn)
  assert(isJob[name], "Lightwell has no secure job " .. tostring(name))
  jobs[name] = jobs[name] or fn
end

-- fn runs inside every Flush that finds lockdown off, just before the queued jobs: the freeze is dropped there,
-- never on the event itself, because a Flush that still finds lockdown retries 0.5 s later (Fable R4 B2).
function Lockdown.OnFlush(fn)
  beforeJobs[#beforeJobs + 1] = fn
end

local afterJobs = {}

-- fn runs after the queued jobs of every Flush that finds lockdown off (the settings window comes back there).
function Lockdown.AfterFlush(fn)
  afterJobs[#afterJobs + 1] = fn
end

-- PLAYER_REGEN_ENABLED: every queued job, in order, once.
function Lockdown.Flush(tries)
  if Lockdown.InCombat() then
    tries = (tries or 0) + 1
    if tries <= Lockdown.RETRIES then
      C_Timer.After(0.5, function()
        Lockdown.Flush(tries)
      end)
    end
    return
  end
  for _, fn in ipairs(beforeJobs) do
    pcall(fn)
  end
  for _, name in ipairs(Lockdown.ORDER) do
    local fn = jobs[name]
    if fn ~= nil then
      jobs[name] = nil
      run(name, fn)
    end
  end
  for _, fn in ipairs(afterJobs) do
    pcall(fn)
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
