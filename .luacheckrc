std = "lua51"
max_line_length = 160
codes = true
exclude_files = { "_ref", "_research", "_report", "tools/spec_runner.lua" }

local client = {
  "CreateFrame", "UIParent", "issecretvalue", "InCombatLockdown", "C_AddOns", "C_Spell", "C_SpellBook",
  "IsPlayerSpell", "C_UnitAuras", "C_TooltipInfo", "C_Traits", "C_ClassTalents", "C_Item", "C_Container",
  "C_Timer", "UnitClass", "UnitName", "UnitExists", "UnitIsUnit", "UnitIsConnected", "UnitIsDeadOrGhost",
  "UnitCanAssist", "UnitIsVisible", "UnitCanAttack", "UnitGroupRolesAssigned", "GetPartyAssignment", "IsInRaid", "IsInGroup",
  "GetNumGroupMembers", "IsInInstance", "UnitPower", "UnitPowerMax", "UnitPowerPercent", "CurveConstants",
  "GetManaRegen", "GetSpellCritChance", "GetSpellBaseCooldown", "GetWeaponEnchantInfo", "GetTime",
  "GetBuildInfo", "NineSliceUtil", "IsSpellInRange", "C_Secrets", "ChatFontNormal", "UISpecialFrames", "PlaySound", "SOUNDKIT",
  "GameTooltip", "GetCameraZoom", "IsIndoors", "GetCVar", "C_NamePlate", "Enum",
  "PanelTemplates_TabResize", "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "MinimalSliderWithSteppersMixin",
}

local addon = { "LightwellDB", "LightwellHud", "LightwellReportWindow", "LightwellSettings", "LightwellHandle", "SLASH_LIGHTWELL1",
  "SLASH_LIGHTWELL2", "SlashCmdList" }

globals = {}
for _, name in ipairs(addon) do
  globals[#globals + 1] = name
end
read_globals = client

files["spec"] = { std = "+busted", globals = { "print", "_G" } }
for _, name in ipairs(client) do
  files["spec"].globals[#files["spec"].globals + 1] = name
end
for _, name in ipairs(addon) do
  files["spec"].globals[#files["spec"].globals + 1] = name
end
