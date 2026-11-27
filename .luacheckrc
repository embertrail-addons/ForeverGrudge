-- luacheck configuration: only global-variable checks (typos in WoW API names,
-- accidental globals). Run: luacheck Core UI
-- scripts/check_globals.lua checks the same lists without luacheck (lua5.1 only).
std = "lua51"
only = {"011", "1"}
max_line_length = false

-- Globals the addon defines or extends.
globals = {
    "ForeverGrudgeDB",
    "ForeverGrudge_HandleBinding",
    "SLASH_FOREVERGRUDGE1",
    "SLASH_FOREVERGRUDGE2",
    "SlashCmdList",
    "BINDING_HEADER_FOREVERGRUDGE",
    "BINDING_NAME_FOREVERGRUDGE_TOGGLE",
    "BINDING_NAME_FOREVERGRUDGE_ADD",
    "StaticPopupDialogs",
    "UISpecialFrames",
}

-- WoW API and frames the addon reads.
read_globals = {
    "ACCEPT",
    "CANCEL",
    "C_AddOns",
    "C_Map",
    "C_Timer",
    "ChatFrameUtil",
    "ChatFrame_AddMessageEventFilter",
    "CreateFrame",
    "DEFAULT_CHAT_FRAME",
    "Enum",
    "GameTooltip",
    "GetBuildInfo",
    "GetLocale",
    "GetNormalizedRealmName",
    "GetRealZoneText",
    "GetRealmName",
    "GetServerTime",
    "GetSubZoneText",
    "GetTime",
    "InCombatLockdown",
    "IsInInstance",
    "Menu",
    "MenuUtil",
    "PlaySound",
    "SOUNDKIT",
    "StaticPopup_Show",
    "TooltipDataProcessor",
    "UIParent",
    "UnitExists",
    "UnitHealth",
    "UnitIsPlayer",
    "UnitIsUnit",
    "UnitLevel",
    "UnitName",
    "date",
    "debugstack",
    "geterrorhandler",
    "issecretvalue",
}
