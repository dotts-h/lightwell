local _, ns = ...
local Text = ns.Text

-- LightwellDB, schema 3 (docs/DESIGN-R4.md, Data): per character, one shared profile, and a full profile per
-- spec when "a separate profile for each spec" is on. One profile is in use, never a mix. Every read gets a
-- plain value in range: a missing key or a wrong type takes its default, a number out of range is clamped,
-- and a false is a value like any other. Window spots, the spec pin and the tank stay outside the profiles.
local Profile = {}
ns.Profile = Profile

Profile.SCHEMA = 3
Profile.SPECS = { "prot", "holy" }
Profile.GROUPS = { "auras", "buffs", "heals", "strike", "guard" }
Profile.SIDES = { left = true, right = true, under = true }
Profile.PLACE = { auras = "left", buffs = "left", heals = "right", strike = "under", guard = "right" }

-- Numbers with their range and step: the panel's sliders, /lw set and the clamp all read this one table.
Profile.NUMBERS = {
  { key = "fade", default = 0.4, min = 0.3, max = 1, step = 0.05 },
  { key = "scale", default = 1, min = 0.7, max = 1.4, step = 0.05, layout = true },
  { key = "gap", default = 20, min = 8, max = 48, step = 4, layout = true },
  { key = "zone", default = 1, min = 0.8, max = 1.3, step = 0.05, layout = true },
  { key = "oathWarnMinutes", default = 5, min = 1, max = 30, step = 1, label = Text.OPT_OATH_WARN },
  { key = "fightMinutes", default = 8, min = 1, max = 30, step = 1, label = Text.OPT_FIGHT },
  { key = "illuminationRefundPct", default = 50, min = 0, max = 100, step = 5, label = Text.OPT_ILLUMINATION },
  { key = "sanctifiedMaxPct", default = 60, min = 0, max = 100, step = 5, label = Text.OPT_SANCTIFIED },
  { key = "warnShort", default = 10, min = 0, max = 60, step = 1, label = Text.OPT_WARN_SHORT },
  { key = "warnLong", default = 60, min = 0, max = 600, step = 10, label = Text.OPT_WARN_LONG },
}
Profile.FLAGS = { labels = true, zoom = true, click = true, text = false, sound = false }
Profile.ICONS = { x = { min = -600, max = 600, default = 0 }, y = { min = -380, max = 380, default = -100 } }
-- The keys the Layout page owns: Reset layout puts these back, and only these.
Profile.LAYOUT_KEYS = { "place", "gap", "zone", "icons" }

local numberOf = {}
for _, number in ipairs(Profile.NUMBERS) do
  numberOf[number.key] = number
end
Profile.Number = function(key)
  return numberOf[key]
end

-- Round 3 keys that move into shared on migration.
local OLD_PROFILE_KEYS = { "fade", "scale", "zoom", "click", "icons", "features", "text", "sound", "oathWarnMinutes",
  "fightMinutes", "illuminationRefundPct", "sanctifiedMaxPct", "warnShort", "warnLong" }

local function copy(value)
  if type(value) ~= "table" then
    return value
  end
  local out = {}
  for key, inner in pairs(value) do
    out[key] = copy(inner)
  end
  return out
end
Profile.Copy = copy

local function clamp(number, value)
  if type(value) ~= "number" or value ~= value then
    return number.default
  end
  -- Rounded, so a slider's repeated steps never leave float noise in a saved value.
  return math.floor(math.max(number.min, math.min(number.max, value)) * 1e6 + 0.5) / 1e6
end

-- A fresh profile with every default.
function Profile.Defaults()
  local profile = { hidden = {}, features = {}, place = copy(Profile.PLACE),
    icons = { x = Profile.ICONS.x.default, y = Profile.ICONS.y.default } }
  for _, number in ipairs(Profile.NUMBERS) do
    profile[number.key] = number.default
  end
  for key, default in pairs(Profile.FLAGS) do
    profile[key] = default
  end
  return profile
end

-- Puts every key of a profile in range, in place, and returns it.
function Profile.Sanitize(profile)
  for _, number in ipairs(Profile.NUMBERS) do
    profile[number.key] = clamp(number, profile[number.key])
  end
  for key, default in pairs(Profile.FLAGS) do
    if type(profile[key]) ~= "boolean" then
      profile[key] = default
    end
  end
  for _, key in ipairs({ "hidden", "features", "place", "icons" }) do
    if type(profile[key]) ~= "table" then
      profile[key] = {}
    end
  end
  for id, on in pairs(profile.hidden) do
    if on ~= true or type(id) ~= "string" then
      profile.hidden[id] = nil
    end
  end
  for _, group in ipairs(Profile.GROUPS) do
    if not Profile.SIDES[profile.place[group]] then
      profile.place[group] = Profile.PLACE[group]
    end
  end
  for axis, range in pairs(Profile.ICONS) do
    profile.icons[axis] = clamp(range, profile.icons[axis])
  end
  return profile
end

local db

-- Runs once at load when shared is missing (schema missing, 1 or 2); running it again changes nothing.
local function migrate(saved)
  local shared = {}
  for _, key in ipairs(OLD_PROFILE_KEYS) do
    if saved[key] ~= nil then
      shared[key] = saved[key]
      saved[key] = nil
    end
  end
  saved.shared = shared
  saved.pin = (saved.layout == "prot" or saved.layout == "holy") and saved.layout or "auto"
  saved.layout = nil
  saved.textPanel, saved.hud = saved.hud, nil
  saved.reportWindow, saved.report = saved.report, nil
  saved.options = nil
end

local function spot(value, default)
  if type(value) ~= "table" or type(value.x) ~= "number" or type(value.y) ~= "number" then
    return copy(default)
  end
  return value
end

-- Loads LightwellDB (migrating and repairing it) and returns it.
function Profile.Load()
  if type(LightwellDB) ~= "table" then
    LightwellDB = {}
  end
  db = LightwellDB
  if db.shared == nil then
    migrate(db)
  end
  db.schema = Profile.SCHEMA
  if type(db.shared) ~= "table" then
    db.shared = {}
  end
  Profile.Sanitize(db.shared)
  if type(db.specs) ~= "table" then
    db.specs = {}
  end
  for key, profile in pairs(db.specs) do
    if type(profile) ~= "table" or (key ~= "prot" and key ~= "holy") then
      db.specs[key] = nil
    else
      Profile.Sanitize(profile)
    end
  end
  db.perSpec = db.perSpec == true
  if db.pin ~= "prot" and db.pin ~= "holy" then
    db.pin = "auto"
  end
  if db.tankName ~= nil and type(db.tankName) ~= "string" then
    db.tankName = nil
  end
  db.textPanel = spot(db.textPanel, { x = 0, y = -160 })
  db.reportWindow = spot(db.reportWindow, { x = 0, y = 40 })
  db.settingsWindow = spot(db.settingsWindow, { point = "TOPLEFT", relative = "TOPLEFT", x = 10, y = -164 })
  return db
end

function Profile.Db()
  return db
end

-- The name of the profile a spec uses: the spec while perSpec is on, else "shared".
function Profile.NameFor(spec)
  if db.perSpec and (spec == "prot" or spec == "holy") then
    return spec
  end
  return "shared"
end

-- A profile by name, made from shared when a spec has none yet.
function Profile.Get(name)
  if name == "shared" or name == nil then
    return db.shared
  end
  if db.specs[name] == nil then
    db.specs[name] = Profile.Sanitize(copy(db.shared))
  end
  return db.specs[name]
end

-- Writes one value into a profile, clamped, and returns the value kept.
function Profile.Set(name, key, value)
  local profile = Profile.Get(name)
  profile[key] = value
  Profile.Sanitize(profile)
  return profile[key]
end

-- Turning perSpec on copies shared into each spec without a profile; turning it off keeps them for later.
function Profile.SetPerSpec(on)
  db.perSpec = on == true
  if db.perSpec then
    for _, spec in ipairs(Profile.SPECS) do
      Profile.Get(spec)
    end
  end
end

function Profile.Reset(name)
  local fresh = Profile.Defaults()
  local profile = Profile.Get(name)
  for key in pairs(profile) do
    profile[key] = nil
  end
  for key, value in pairs(fresh) do
    profile[key] = value
  end
end

function Profile.ResetLayout(name)
  local fresh = Profile.Defaults()
  local profile = Profile.Get(name)
  for _, key in ipairs(Profile.LAYOUT_KEYS) do
    profile[key] = fresh[key]
  end
end

function Profile.CopyShared(spec)
  db.specs[spec] = Profile.Sanitize(copy(db.shared))
end
