local _, addon = ...
local Marks = addon.Marks
-- On-screen warning plus the secure "Target & mark" button.
-- The warning text is an ordinary frame. The button is a separate secure frame that is
-- never anchored to the warning: secure attributes, Show and Hide may only change outside
-- combat. In combat the button keeps the last player it was set to, and changes wait
-- for PLAYER_REGEN_ENABLED. The key binding clicks the same button, even while hidden.
local AlertFrame = {SHOW_SECONDS = 10, BUTTON_NAME = "ForeverGrudgeTargetButton"}
addon.AlertFrame = AlertFrame

local frame, button, pending

local function L() return addon.L end

local function Backdrop(target)
    if not target.SetBackdrop then return end
    target:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
    target:SetBackdropColor(0.08, 0.02, 0.02, 0.9)
    target:SetBackdropBorderColor(0.75, 0.12, 0.08, 1)
end

local function CreateText()
    frame = CreateFrame("Frame", "ForeverGrudgeAlert", UIParent, "BackdropTemplate")
    frame:SetSize(460, 46)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -150)
    frame:SetFrameStrata("HIGH")
    Backdrop(frame)
    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(28, 28)
    frame.icon:SetPoint("LEFT", 9, 0)
    frame.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.text:SetPoint("LEFT", frame.icon, "RIGHT", 8, 0)
    frame.text:SetPoint("RIGHT", -10, 0)
    frame.text:SetJustifyH("LEFT")
    frame.text:SetWordWrap(true)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseUp", function(_, mouse)
        frame:Hide()
        if mouse == "RightButton" and addon.Window then addon.Window.Toggle(true) end
    end)
    frame:Hide()
end

local function CreateButton()
    button = CreateFrame("Button", AlertFrame.BUTTON_NAME, UIParent, "SecureActionButtonTemplate,BackdropTemplate")
    button:SetSize(170, 24)
    button:SetPoint("TOP", UIParent, "TOP", 0, -200)
    button:SetFrameStrata("HIGH")
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", "")
    Backdrop(button)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.label:SetPoint("CENTER")
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.12)
    button:Hide()
end

function AlertFrame.Create()
    if frame then return end
    CreateText()
    CreateButton()
end

-- Out of combat only. name: exact player name; enemy: mark with a skull, else only target.
local function ApplyTarget(name, enemy)
    button:SetAttribute("macrotext", Marks.Macro(name, enemy and Marks.SKULL or nil))
    button.label:SetText(enemy and L().ButtonTargetMark or L().ButtonTarget)
    button:Show()
    button.shownAt = GetTime()
end

local function HideButtonLater()
    local shownAt = button.shownAt
    C_Timer.After(AlertFrame.SHOW_SECONDS + 5, function()
        if button.shownAt ~= shownAt then return end
        if InCombatLockdown() then pending = pending or {hide = true} return end
        button:Hide()
    end)
end

-- text: warning line; name/enemy: who the button should target (nil: text only).
function AlertFrame.Show(text, name, enemy, sound)
    AlertFrame.Create()
    frame.text:SetText(text)
    frame.icon:SetShown(enemy and true or false)
    frame:SetHeight(math.max(46, (frame.text:GetStringHeight() or 14) + 20))
    frame:Show()
    local shownAt = GetTime()
    frame.shownAt = shownAt
    C_Timer.After(AlertFrame.SHOW_SECONDS, function() if frame.shownAt == shownAt then frame:Hide() end end)
    if sound and PlaySound and SOUNDKIT then
        pcall(PlaySound, enemy and SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK, "Master")
    end
    if not (name and Marks.SafeName(name)) then return end
    if InCombatLockdown() then
        pending = {name = name, enemy = enemy}
        return
    end
    ApplyTarget(name, enemy)
    HideButtonLater()
end

-- PLAYER_REGEN_ENABLED: apply what had to wait for the end of combat.
function AlertFrame.LeaveCombat()
    if not (button and pending) then return end
    local waiting = pending
    pending = nil
    if waiting.name then
        ApplyTarget(waiting.name, waiting.enemy)
        HideButtonLater()
    elseif waiting.hide then
        button:Hide()
    end
end

function AlertFrame.Hide()
    if frame then frame:Hide() end
end
