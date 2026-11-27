local _, addon = ...
local Players, Watchlist, Safe = addon.Players, addon.Watchlist, addon.Safe
-- "Forever Grudge" entry in the right-click menu of players (unit frames, chat names,
-- group and raid members): put on the list with a reason, edit the note, remove.
local UnitMenu = {}
addon.UnitMenu = UnitMenu

UnitMenu.TAGS = {"MENU_UNIT_PLAYER", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_FRIEND", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_GUILD", "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS"}

local function KeyFrom(contextData)
    local runtime = addon.runtime
    if not (contextData and runtime) then return nil end
    local name, realm = Safe.String(contextData.name), Safe.String(contextData.server)
    if not name and contextData.unit then name, realm = Safe.Call(UnitName, contextData.unit) end
    return Players.Key(name, realm, runtime.realm)
end

local function Build(_, root, contextData)
    local runtime, L = addon.runtime, addon.L
    if not (runtime and root and root.CreateButton) then return end
    local key = KeyFrom(contextData)
    if not key or Players.Fold(key) == Players.Fold(runtime.player or "") then return end
    local record = Players.Find(runtime.realmData.players, key)
    if root.CreateDivider then root:CreateDivider() end
    local sub = root:CreateButton(record and record.listed and L.MenuTitleListed or "Forever Grudge")
    for _, reason in ipairs(Watchlist.REASONS) do
        local text = L["Reason_" .. reason]
        if record and record.listed and record.reason == reason then text = "|cffffd100" .. text .. "|r" end
        sub:CreateButton(text, function() addon.Actions.Add(key, reason, nil, contextData.unit) end)
    end
    if record and record.listed then
        if sub.CreateDivider then sub:CreateDivider() end
        sub:CreateButton(L.MenuNote, function() addon.Actions.PromptNote(key) end)
        sub:CreateButton(L.MenuRemove, function() addon.Actions.Remove(key) end)
    end
end

function UnitMenu.Install()
    if UnitMenu.installed or not (Menu and Menu.ModifyMenu) then return end
    UnitMenu.installed = true
    for _, tag in ipairs(UnitMenu.TAGS) do pcall(Menu.ModifyMenu, tag, Build) end
end

-- Note dialog (StaticPopup with an edit box).
function UnitMenu.PromptNote(key, current, onAccept)
    if not (StaticPopupDialogs and StaticPopup_Show) then return false end
    local function Box(popup) return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox()) end
    StaticPopupDialogs.FOREVERGRUDGE_NOTE = StaticPopupDialogs.FOREVERGRUDGE_NOTE or {
        text = "%s", button1 = ACCEPT or "OK", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 200,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnShow = function(popup, data) local box = Box(popup) if box then box:SetText(data.current or "") box:HighlightText() end end,
        OnAccept = function(popup, data) local box = Box(popup) if box then data.accept(box:GetText()) end end,
        EditBoxOnEnterPressed = function(box, data)
            local popup = box:GetParent()
            if data then data.accept(box:GetText()) end
            popup:Hide()
        end,
        EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
    }
    StaticPopup_Show("FOREVERGRUDGE_NOTE", (addon.L.NotePrompt):format(key), nil, {current = current, accept = onAccept})
    return true
end
