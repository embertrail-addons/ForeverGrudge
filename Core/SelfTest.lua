local _, addon = ...
-- /fgrudge selftest: checks in the real client that every game interface the addon
-- uses exists, so a missing API shows up as a clear line instead of a silent gap.
local SelfTest = {}
addon.SelfTest = SelfTest

local function Path(env, path)
    local value = env
    for part in path:gmatch("[^%.]+") do
        if type(value) ~= "table" then return nil end
        value = value[part]
    end
    return value
end

-- {label, path, required}
SelfTest.interfaces = {
    {"Unit name", "UnitName", true}, {"Unit is player", "UnitIsPlayer", true}, {"Unit class", "UnitClass", true},
    {"Unit race", "UnitRace", true}, {"Unit level", "UnitLevel", true}, {"Can attack", "UnitCanAttack", true},
    {"Unit is unit", "UnitIsUnit", true}, {"Unit health", "UnitHealth", true}, {"Server time", "GetServerTime", true},
    {"Nameplates", "C_NamePlate.GetNamePlates", false}, {"Nameplate unit", "C_NamePlate.GetNamePlateForUnit", false},
    {"Guild of unit", "GetGuildInfo", false}, {"Faction", "UnitFactionGroup", false},
    {"Zone", "GetRealZoneText", false}, {"Subzone", "GetSubZoneText", false},
    {"Map of player", "C_Map.GetBestMapForUnit", false}, {"Player position", "C_Map.GetPlayerMapPosition", false},
    {"Group size", "GetNumGroupMembers", false}, {"In raid", "IsInRaid", false}, {"In instance", "IsInInstance", false},
    {"Unit menus", "Menu.ModifyMenu", false}, {"Context menus", "MenuUtil.CreateContextMenu", false},
    {"Tooltip data", "TooltipDataProcessor.AddTooltipPostCall", false},
    {"Chat filters", "ChatFrame_AddMessageEventFilter", false}, {"Sounds", "PlaySound", false},
    {"Secret values", "issecretvalue", false}, {"Timers", "C_Timer.NewTicker", true},
}

function SelfTest.Run(env, L)
    local lines, failures, warnings = {}, 0, 0
    for _, entry in ipairs(SelfTest.interfaces) do
        local label, path, required = entry[1], entry[2], entry[3]
        local ok = Path(env, path) ~= nil
        if not ok then if required then failures = failures + 1 else warnings = warnings + 1 end end
        lines[#lines + 1] = ("%s · %s (%s)"):format(ok and "OK" or (required and "MISSING" or "missing (optional)"), label, path)
    end
    table.insert(lines, 1, (L.SelfTestSummary):format(failures, warnings))
    return lines, failures, warnings
end
