local _, addon = ...
local Players, Watchlist, Stats = addon.Players, addon.Watchlist, addon.Stats
-- Main window: three tabs (watchlist, killers, deaths) with a statistics line on top.
-- Right-click a row for actions. Window.Rows is pure and tested; the rest builds frames.
local Window = {ROWS = 14, ROW_HEIGHT = 20, WIDTH = 520}
addon.Window = Window
Window.TABS = {"listed", "killers", "deaths"}

local CLASS_COLORS = {
    WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473", ROGUE = "fff569", PRIEST = "ffffff",
    SHAMAN = "0070de", MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a",
}

local function Colored(name, classFile)
    local color = classFile and CLASS_COLORS[classFile]
    return color and ("|cff" .. color .. name .. "|r") or name
end

local function Stamp(dateFn, time) return time and dateFn and dateFn("%d.%m.%y %H:%M", time) or "" end

-- Rows for a tab: {left, right, key, record, deathIndex, details = {lines}}.
function Window.Rows(kind, realmData, L, dateFn)
    local rows = {}
    if not realmData then return rows end
    if kind == "deaths" then
        for index = #realmData.deaths, 1, -1 do
            local death = realmData.deaths[index]
            local record = Players.Find(realmData.players, death.killer)
            local level = death.killerLevel and (death.killerLevel > 0 and tostring(death.killerLevel) or "??") or "?"
            local place = death.subZone and death.zone and death.subZone ~= death.zone and (death.zone .. " · " .. death.subZone)
                or death.zone or "?"
            local name = Colored(death.killer or "?", death.killerClass) .. (death.sure and "" or " (?)")
            local details = {(L.DeathWhen):format(Stamp(dateFn, death.time)), place}
            if death.x and death.y then details[#details + 1] = ("%.1f, %.1f"):format(death.x * 100, death.y * 100) end
            if record then details[#details + 1] = Players.Describe(record, L) end
            if death.myLevel then details[#details + 1] = (L.DeathLevels):format(level, death.myLevel) end
            if Stats.IsGank(death) then details[#details + 1] = L.Gank end
            if not death.sure then details[#details + 1] = L.DeathUnsure end
            if death.others then details[#details + 1] = (L.DeathOthers):format(table.concat(death.others, ", ")) end
            rows[#rows + 1] = {left = name .. "  |cff999999" .. place .. "|r", right = Stamp(dateFn, death.time),
                key = death.killer, record = record, deathIndex = index, details = details}
        end
        return rows
    end
    for _, entry in ipairs(Watchlist.Entries(realmData.players, kind)) do
        local record, key = entry.record, entry.key
        local describe = Players.Describe(record, L)
        local details = {}
        if describe ~= "" then details[#details + 1] = describe end
        if record.listed then
            local reason = L["Reason_" .. tostring(record.reason)] or L.Reason_other
            details[#details + 1] = (L.TooltipListed):format(reason)
            if record.note then details[#details + 1] = record.note end
        end
        if (record.kills or 0) > 0 then details[#details + 1] = (L.TooltipKills):format(record.kills) end
        if record.lastKill then details[#details + 1] = (L.TooltipLast):format(Stamp(dateFn, record.lastKill)) end
        if record.lastSeen then details[#details + 1] = (L.LastSeen):format(Stamp(dateFn, record.lastSeen), record.lastZone or "?") end
        local right
        if kind == "killers" then
            right = (L.KillsShort):format(record.kills)
        else
            right = L["Reason_" .. tostring(record.reason)] or L.Reason_other
        end
        local left = Colored(key, record.classFile)
        if describe ~= "" then left = left .. "  |cff999999" .. describe .. "|r" end
        if kind == "listed" and record.note then left = left .. "  |cffbbbbbb" .. record.note .. "|r" end
        rows[#rows + 1] = {left = left, right = right, key = key, record = record, details = details}
    end
    return rows
end

-- One statistics line for the header.
function Window.Header(realmData, L, now, dateFn)
    if not realmData then return "" end
    local s = Stats.Summary(realmData.deaths, now, dateFn)
    if s.total == 0 then return L.HeaderEmpty end
    local parts = {(L.HeaderDeaths):format(s.total, s.week)}
    if s.nemesis then parts[#parts + 1] = (L.HeaderNemesis):format(s.nemesis, s.nemesisKills) end
    if s.zone then parts[#parts + 1] = (L.HeaderZone):format(s.zone, s.zoneDeaths) end
    if s.hour then parts[#parts + 1] = (L.HeaderHour):format(s.hour, (s.hour + 1) % 24) end
    if s.ganks > 0 then parts[#parts + 1] = (L.HeaderGanks):format(s.ganks) end
    return table.concat(parts, " · ")
end

-- Frames ---------------------------------------------------------------------------

local frame

local function RowMenu(row)
    local data, L = row.data, addon.L
    if not (data and MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(row, function(_, root)
        root:CreateTitle(data.key or "?")
        if data.key then
            local reasons = root:CreateButton(data.record and data.record.listed and L.MenuChangeReason or L.MenuAddList)
            for _, reason in ipairs(Watchlist.REASONS) do
                reasons:CreateButton(L["Reason_" .. reason], function() addon.Actions.Add(data.key, reason) end)
            end
        end
        if data.record and data.record.listed then
            root:CreateButton(L.MenuNote, function() addon.Actions.PromptNote(data.key) end)
            root:CreateButton(L.MenuRemove, function() addon.Actions.Remove(data.key) end)
        end
        if data.deathIndex then
            root:CreateButton(L.MenuNotPvP, function() addon.Actions.RemoveDeath(data.deathIndex) end)
        elseif data.record and (data.record.kills or 0) > 0 then
            root:CreateButton(L.MenuForget, function() addon.Actions.Forget(data.key) end)
        end
    end)
end

local function CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(Window.ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 10, -64 - (index - 1) * Window.ROW_HEIGHT)
    row:SetPoint("RIGHT", -10, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.left:SetPoint("LEFT", 4, 0)
    row.left:SetPoint("RIGHT", -120, 0)
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth(112)
    row.right:SetJustifyH("RIGHT")
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    row:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" then RowMenu(self) end end)
    row:SetScript("OnEnter", function(self)
        if not (self.data and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.data.key or "?")
        for _, line in ipairs(self.data.details or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
        GameTooltip:AddLine(addon.L.RowHint, 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    return row
end

local function Create()
    local L = addon.L
    frame = CreateFrame("Frame", "ForeverGrudgeWindow", UIParent, "BackdropTemplate")
    frame:SetSize(Window.WIDTH, 84 + Window.ROWS * Window.ROW_HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
        frame:SetBackdropColor(0.06, 0.05, 0.05, 0.95)
        frame:SetBackdropBorderColor(0.45, 0.1, 0.08, 1)
    end
    if UISpecialFrames then table.insert(UISpecialFrames, "ForeverGrudgeWindow") end
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", 12, -10)
    frame.title:SetText("Forever Grudge")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    frame.tabs = {}
    for index, kind in ipairs(Window.TABS) do
        local tab = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        tab:SetSize(120, 20)
        tab:SetPoint("TOPLEFT", 12 + (index - 1) * 124, -30)
        tab:SetText(L["Tab_" .. kind])
        tab:SetScript("OnClick", function() Window.kind, Window.offset = kind, 0 Window.Refresh() end)
        frame.tabs[kind] = tab
    end
    frame.header = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.header:SetPoint("TOPLEFT", 12, -54)
    frame.header:SetPoint("RIGHT", -12, 0)
    frame.header:SetJustifyH("LEFT")
    frame.header:SetWordWrap(false)
    frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.empty:SetPoint("TOPLEFT", 16, -90)
    frame.empty:SetPoint("RIGHT", -16, 0)
    frame.empty:SetJustifyH("LEFT")
    frame.footer = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.footer:SetPoint("BOTTOMLEFT", 12, 8)
    frame.footer:SetPoint("RIGHT", -12, 0)
    frame.footer:SetJustifyH("LEFT")
    frame.rows = {}
    for index = 1, Window.ROWS do frame.rows[index] = CreateRow(frame, index) end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        Window.offset = math.max(0, (Window.offset or 0) - delta * 3)
        Window.Refresh()
    end)
    frame:Hide()
end

function Window.Refresh()
    if not (frame and frame:IsShown()) then return end
    local runtime, L = addon.runtime, addon.L
    local kind = Window.kind or "listed"
    local rows = Window.Rows(kind, runtime and runtime.realmData, L, date)
    local maxOffset = math.max(0, #rows - Window.ROWS)
    Window.offset = math.min(Window.offset or 0, maxOffset)
    for tabKind, tab in pairs(frame.tabs) do
        if tabKind == kind then tab:LockHighlight() else tab:UnlockHighlight() end
    end
    frame.header:SetText(Window.Header(runtime and runtime.realmData, L, GetServerTime(), date))
    frame.empty:SetText(#rows == 0 and L["Empty_" .. kind] or "")
    frame.footer:SetText(#rows > Window.ROWS and (L.Footer):format(Window.offset + 1,
        math.min(#rows, Window.offset + Window.ROWS), #rows) or L.FooterHint)
    for index, row in ipairs(frame.rows) do
        local data = rows[index + Window.offset]
        row.data = data
        if data then
            row.left:SetText(data.left)
            row.right:SetText(data.right or "")
            row:Show()
        else
            row:Hide()
        end
    end
end

function Window.Toggle(show)
    if not frame then Create() end
    if show == nil then show = not frame:IsShown() end
    frame:SetShown(show)
    if show then Window.Refresh() end
end
