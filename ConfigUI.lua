local addonName, MB = ...

local ConfigUI = {}
MB.ConfigUI = ConfigUI

local Compat = MB.Compat
local Values = MB.Values
local State = MB.State
local Sync = MB.Sync

local _G = _G
local ipairs = ipairs
local math_max = math.max
local math_min = math.min
local string_format = string.format
local table_insert = table.insert

local BACKDROP_MAIN = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 5, right = 5, top = 5, bottom = 5 },
}

ConfigUI.frame = nil
ConfigUI.refreshers = {}

function ConfigUI:Init()
    local f = Compat.CreateBackdropFrame("Frame", "MyBuffsConfigFrame", _G.UIParent)
    f:SetSize(380, 440)
    f:SetPoint("CENTER")
    f:SetBackdrop(BACKDROP_MAIN)
    f:SetBackdropColor(0.06, 0.06, 0.08, 0.95)
    f:SetBackdropBorderColor(0.85, 0.85, 0.85, 1)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:Hide()

    table_insert(_G.UISpecialFrames, "MyBuffsConfigFrame")

    f:SetScript("OnDragStart", function(w) w:StartMoving() end)
    f:SetScript("OnDragStop", function(w) w:StopMovingOrSizing() end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", f, "TOP", 0, -12)
    title:SetText("MyBuffs Options")

    local closeBtn = _G.CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

    local y = -42
    local function addCheckbox(label, getter, setter)
        local cb = _G.CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", f, "TOPLEFT", 16, y)
        local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        fs:SetText(label)

        cb:SetScript("OnClick", function(w)
            setter(w:GetChecked() == true)
        end)
        table_insert(self.refreshers, function()
            cb:SetChecked(getter() == true)
        end)
        y = y - 28
    end

    addCheckbox("Lock HUD Position",
        function() return MB.db.locked end,
        function(v) MB.db.locked = v end)

    addCheckbox("Show HUD When Solo",
        function() return MB.db.showSolo end,
        function(v) MB.db.showSolo = v; if MB.HUD then MB.HUD:RequestUpdate() end end)

    addCheckbox("Show HUD In Party",
        function() return MB.db.showParty end,
        function(v) MB.db.showParty = v; if MB.HUD then MB.HUD:RequestUpdate() end end)

    addCheckbox("Show HUD In Raid",
        function() return MB.db.showRaid end,
        function(v) MB.db.showRaid = v; if MB.HUD then MB.HUD:RequestUpdate() end end)

    addCheckbox("Show Per-Player Hover Popouts on HUD",
        function() return MB.db.showPlayerPopouts end,
        function(v) MB.db.showPlayerPopouts = v; if MB.HUD then MB.HUD:HidePopouts() end end)

    addCheckbox("Show All 9 Class Rows on HUD (Even Empty)",
        function() return MB.db.showAllClasses end,
        function(v) MB.db.showAllClasses = v; if MB.HUD then MB.HUD:RequestUpdate() end end)

    addCheckbox("Smart Buff Filtering (Skip Wisdom/Might Mismatches)",
        function() return MB.db.smartBuffs end,
        function(v) MB.db.smartBuffs = v end)

    addCheckbox("Free Assignment (Let others edit my blessings)",
        function() return MB.db.freeAssign end,
        function(v)
            MB.db.freeAssign = v
            if State.AllPallys[State.player] then
                State.AllPallys[State.player].freeassign = v
            end
            Sync:BroadcastFreeAssign()
            if MB.AssignUI then MB.AssignUI:Refresh() end
        end)

    addCheckbox("Allow Salvation on Tanks in Raid",
        function() return MB.db.salvInCombat end,
        function(v) MB.db.salvInCombat = v end)

    y = y - 8
    local function addStepper(label, minVal, maxVal, step, getter, setter)
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y - 4)
        lbl:SetText(label)

        local minus = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        minus:SetSize(24, 20)
        minus:SetPoint("TOPRIGHT", f, "TOPRIGHT", -96, y)
        minus:SetText("-")

        local valText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valText:SetPoint("LEFT", minus, "RIGHT", 6, 0)
        valText:SetWidth(38)
        valText:SetJustifyH("CENTER")

        local plus = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        plus:SetSize(24, 20)
        plus:SetPoint("LEFT", valText, "RIGHT", 6, 0)
        plus:SetText("+")

        local function updateText()
            valText:SetText(string_format("%.2f", getter()))
        end
        minus:SetScript("OnClick", function()
            local nextV = math_max(minVal, getter() - step)
            setter(nextV)
            updateText()
        end)
        plus:SetScript("OnClick", function()
            local nextV = math_min(maxVal, getter() + step)
            setter(nextV)
            updateText()
        end)
        table_insert(self.refreshers, updateText)
        y = y - 28
    end

    addStepper("HUD Scale", 0.50, 1.80, 0.05,
        function() return MB.db.scale or 1.0 end,
        function(v) MB.db.scale = v; if MB.HUD then MB.HUD:ApplyPositionAndScale() end end)

    addStepper("Assignment Matrix Scale", 0.60, 1.40, 0.05,
        function() return MB.db.configScale or 0.90 end,
        function(v) MB.db.configScale = v; if MB.AssignUI then MB.AssignUI:ApplyScale() end end)

    local btnMatrix = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnMatrix:SetSize(150, 24)
    btnMatrix:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 14)
    btnMatrix:SetText("Assignment Matrix")
    btnMatrix:SetScript("OnClick", function()
        if MB.AssignUI then MB.AssignUI:Toggle() end
    end)

    local btnReset = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnReset:SetSize(150, 24)
    btnReset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 14)
    btnReset:SetText("Reset Positions")
    btnReset:SetScript("OnClick", function()
        if _G.InCombatLockdown() then return end
        MB.db.anchor = { point = "CENTER", relativePoint = "CENTER", x = -260, y = 80 }
        MB.db.matrixAnchor = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
        MB.db.scale = 1.0
        MB.db.configScale = 0.90
        if MB.HUD then MB.HUD:ApplyPositionAndScale() end
        if MB.AssignUI then MB.AssignUI:ApplyPositionAndScale() end
        self:Refresh()
        MB:Print("HUD and Assignment Matrix positions reset.")
    end)

    self.frame = f
    self:RegisterBlizzardPanel()
end

function ConfigUI:RegisterBlizzardPanel()
    local panel = _G.CreateFrame("Frame")
    panel.name = "MyBuffs"

    local heading = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText("MyBuffs — PallyPower Forever Sync")

    local sub = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
    sub:SetText("Use /mb for the Assignment Matrix, /mb options for Options, or click the buttons below.")

    local openMatrix = _G.CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openMatrix:SetSize(170, 24)
    openMatrix:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)
    openMatrix:SetText("Open Assignment Matrix")
    openMatrix:SetScript("OnClick", function()
        if MB.AssignUI then MB.AssignUI:Toggle() end
    end)

    local openOpt = _G.CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openOpt:SetSize(170, 24)
    openOpt:SetPoint("LEFT", openMatrix, "RIGHT", 12, 0)
    openOpt:SetText("Open MyBuffs Options")
    openOpt:SetScript("OnClick", function()
        self:Toggle()
    end)

    if _G.Settings and _G.Settings.RegisterCanvasLayoutCategory and _G.Settings.RegisterAddOnCategory then
        local ok, cat = pcall(_G.Settings.RegisterCanvasLayoutCategory, panel, "MyBuffs")
        if ok and cat then
            pcall(_G.Settings.RegisterAddOnCategory, cat)
        end
    elseif _G.InterfaceOptions_AddCategory then
        pcall(_G.InterfaceOptions_AddCategory, panel)
    end
end

function ConfigUI:Refresh()
    for _, fn in ipairs(self.refreshers) do
        fn()
    end
end

function ConfigUI:Toggle()
    if not self.frame then
        return
    end
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Refresh()
        self.frame:Show()
    end
end
