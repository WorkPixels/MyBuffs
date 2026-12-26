local addonName, MB = ...

local AssignUI = {}
MB.AssignUI = AssignUI

local Compat = MB.Compat
local Values = MB.Values
local State = MB.State
local Sync = MB.Sync

local _G = _G
local pairs = pairs
local ipairs = ipairs
local math_max = math.max
local math_floor = math.floor
local string_format = string.format
local table_insert = table.insert

local FRAME_WIDTH = 1012
local LEFT_COL_WIDTH = 146
local COL_WIDTH = 86
local ROW_HEIGHT = 100
local PLAYER_ROW_H = 14
local MAX_CLASS_PLAYERS = 15
local TOP_PAD = 30
local BOTTOM_PAD = 34

local BACKDROP_MAIN = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 5, right = 5, top = 5, bottom = 5 },
}

AssignUI.frame = nil
AssignUI.colLines = {}
AssignUI.classHeaders = {}
AssignUI.pallyRows = {}
AssignUI.overrideMenu = nil
AssignUI.freeCheck = nil
AssignUI.emptyText = nil
AssignUI.elapsed = 0

local function createLine(parent, w, h)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetSize(w, h)
    tex:SetColorTexture(0.55, 0.55, 0.60, 0.75)
    return tex
end

local function formatCD(cdInfo)
    if not cdInfo or not cdInfo.duration or cdInfo.duration <= 0 or not cdInfo.start or cdInfo.start <= 0 then
        return "|cff00ff00Ready|r"
    end
    local rem = (cdInfo.start + cdInfo.duration) - _G.GetTime()
    if rem <= 1 then
        return "|cff00ff00Ready|r"
    end
    local m = math_floor(rem / 60)
    local s = math_floor(rem % 60)
    return string_format("%d:%02d", m, s)
end

function AssignUI:CloseOverrideMenu()
    if self.overrideMenu then
        self.overrideMenu:Hide()
    end
end

function AssignUI:OpenOverrideMenu(anchorBtn, classID, unitName)
    if _G.InCombatLockdown() then
        return
    end
    if not self.overrideMenu then
        local m = Compat.CreateBackdropFrame("Frame", "MyBuffsOverrideMenu", self.frame)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetBackdrop(BACKDROP_MAIN)
        m:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
        m:SetBackdropBorderColor(0.85, 0.75, 0.35, 1)
        m:EnableMouse(true)
        m.buttons = {}
        self.overrideMenu = m
    end

    local menu = self.overrideMenu
    for _, b in ipairs(menu.buttons) do
        b:Hide()
    end

    local items = {}
    table_insert(items, {
        text = "|cffffd100" .. Compat.ShortDisplayName(unitName) .. "|r Normal Override",
        isTitle = true,
    })

    local hasControllable = false
    for _, pname in ipairs(State:GetSortedPaladins()) do
        if Sync:CanControl(pname) then
            hasControllable = true
            local pInfo = State.AllPallys[pname]
            local norm = State.NormalAssignments[pname]
            local cur = norm and norm[classID] and norm[classID][unitName] or 0

            table_insert(items, {
                text = (cur == 0 and "|cff00ff00* |r" or "   ") .. Compat.ShortDisplayName(pname) .. ": (None)",
                pally = pname,
                skill = 0,
            })
            for bID = 1, 6 do
                if bID ~= 4 and pInfo and pInfo[bID] then
                    local mark = (cur == bID) and "|cff00ff00* |r" or "   "
                    table_insert(items, {
                        text = mark .. Compat.ShortDisplayName(pname) .. ": " .. Values.BlessingShortNames[bID],
                        pally = pname,
                        skill = bID,
                    })
                end
            end
        end
    end

    if not hasControllable then
        table_insert(items, { text = "|cff999999No controllable Paladins|r", isTitle = true })
    end

    table_insert(items, { text = "|cffff6666Close|r", isClose = true })

    local rowH = 18
    local width = 185
    for idx, item in ipairs(items) do
        local btn = menu.buttons[idx]
        if not btn then
            btn = _G.CreateFrame("Button", nil, menu)
            btn:SetSize(width - 12, rowH)
            local hl = btn:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.14)
            btn.fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.fs:SetAllPoints()
            btn.fs:SetJustifyH("LEFT")
            menu.buttons[idx] = btn
        end
        btn:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -6 - (idx - 1) * rowH)
        btn.fs:SetText(item.text)
        btn:SetScript("OnClick", function()
            if item.isTitle then
                return
            elseif item.isClose then
                menu:Hide()
                return
            end
            State.NormalAssignments[item.pally] = State.NormalAssignments[item.pally] or {}
            State.NormalAssignments[item.pally][classID] = State.NormalAssignments[item.pally][classID] or {}
            State.NormalAssignments[item.pally][classID][unitName] = (item.skill == 0) and nil or item.skill
            Sync:BroadcastNormalAssign(item.pally, classID, unitName, item.skill)
            menu:Hide()
            self:Refresh()
            if MB.HUD then
                MB.HUD:RequestUpdate()
            end
        end)
        btn:Show()
    end

    menu:SetSize(width, 12 + #items * rowH)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

function AssignUI:CreatePaladinRow(index)
    local row = _G.CreateFrame("Frame", nil, self.frame)
    row:SetSize(FRAME_WIDTH - 16, ROW_HEIGHT)

    row.topLine = createLine(row, FRAME_WIDTH - 16, 2)
    row.topLine:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 1)

    -- Left summary card
    row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -4)
    row.nameText:SetWidth(106)
    row.nameText:SetJustifyH("LEFT")

    row.symText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.symText:SetPoint("TOPRIGHT", row, "TOPLEFT", LEFT_COL_WIDTH - 8, -4)
    row.symText:SetJustifyH("RIGHT")
    row.symText:SetTextColor(1, 1, 0.5)

    -- Blessing ranks (1..3 top row, 4..6 second row)
    row.bIcons = {}
    row.bRanks = {}
    for b = 1, 6 do
        local col = (b - 1) % 3
        local r = (b <= 3) and 0 or 1
        local ic = row:CreateTexture(nil, "ARTWORK")
        ic:SetSize(15, 15)
        ic:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + col * 46, -18 - r * 18)
        ic:SetTexture(Values.NormalBlessingIcons[b])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.bIcons[b] = ic

        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", ic, "RIGHT", 3, 0)
        row.bRanks[b] = fs
    end

    -- Top 3 Aura ranks
    row.aIcons = {}
    row.aRanks = {}
    for a = 1, 3 do
        local ic = row:CreateTexture(nil, "ARTWORK")
        ic:SetSize(15, 15)
        ic:SetPoint("TOPLEFT", row, "TOPLEFT", 2 + (a - 1) * 46, -54)
        ic:SetTexture(Values.AuraGridIcons[a])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.aIcons[a] = ic

        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", ic, "RIGHT", 3, 0)
        row.aRanks[a] = fs
    end

    -- Cooldowns (LoH & DI)
    row.cdIcons = {}
    row.cdTexts = {}
    for cd = 1, 2 do
        local ic = row:CreateTexture(nil, "ARTWORK")
        ic:SetSize(15, 15)
        ic:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 2 + (cd - 1) * 70, 6)
        ic:SetTexture(Values.CooldownIcons[cd])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.cdIcons[cd] = ic

        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", ic, "RIGHT", 3, 0)
        row.cdTexts[cd] = fs
    end

    -- Aura assignment cell
    local auraCell = _G.CreateFrame("Button", nil, row)
    auraCell:SetSize(COL_WIDTH - 2, ROW_HEIGHT - 4)
    auraCell:SetPoint("TOPLEFT", row, "TOPLEFT", LEFT_COL_WIDTH + 2, -2)
    auraCell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    auraCell:EnableMouseWheel(true)
    auraCell.icon = auraCell:CreateTexture(nil, "ARTWORK")
    auraCell.icon:SetSize(32, 32)
    auraCell.icon:SetPoint("CENTER")
    local ahl = auraCell:CreateTexture(nil, "HIGHLIGHT")
    ahl:SetSize(38, 38)
    ahl:SetPoint("CENTER")
    ahl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    ahl:SetBlendMode("ADD")

    auraCell:SetScript("OnClick", function(_, mouseBtn)
        if _G.InCombatLockdown() or not row.pallyName or not Sync:CanControl(row.pallyName) then
            return
        end
        local newAura
        if mouseBtn == "RightButton" then
            newAura = 0
            State.AuraAssignments[row.pallyName] = 0
            if row.pallyName == State.player then
                MB.charDB.aura = 0
            end
        else
            newAura = State:CyclePaladinAura(row.pallyName, 1)
        end
        Sync:BroadcastAura(row.pallyName, newAura)
        self:Refresh()
        if MB.HUD then MB.HUD:RequestUpdate() end
    end)
    auraCell:SetScript("OnMouseWheel", function(_, delta)
        if _G.InCombatLockdown() or not row.pallyName or not Sync:CanControl(row.pallyName) then
            return
        end
        local step = (delta > 0) and -1 or 1
        local newAura = State:CyclePaladinAura(row.pallyName, step)
        Sync:BroadcastAura(row.pallyName, newAura)
        self:Refresh()
        if MB.HUD then MB.HUD:RequestUpdate() end
    end)
    row.auraCell = auraCell

    -- 9 Class cells
    row.classCells = {}
    for c = 1, Values.MAX_CLASSES do
        local cell = _G.CreateFrame("Button", nil, row)
        cell:SetSize(COL_WIDTH - 2, ROW_HEIGHT - 4)
        cell:SetPoint("TOPLEFT", row, "TOPLEFT", LEFT_COL_WIDTH + c * COL_WIDTH + 2, -2)
        cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        cell:EnableMouseWheel(true)

        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetSize(32, 32)
        cell.icon:SetPoint("CENTER")

        cell.dot = cell:CreateTexture(nil, "OVERLAY")
        cell.dot:SetSize(7, 7)
        cell.dot:SetPoint("TOPRIGHT", cell.icon, "TOPRIGHT", 3, 3)
        cell.dot:SetColorTexture(0.25, 0.65, 1.0, 1.0)
        cell.dot:Hide()

        local chl = cell:CreateTexture(nil, "HIGHLIGHT")
        chl:SetSize(38, 38)
        chl:SetPoint("CENTER")
        chl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        chl:SetBlendMode("ADD")

        local function applyCellChange(delta, clearOnly)
            if _G.InCombatLockdown() or not row.pallyName or not Sync:CanControl(row.pallyName) then
                return
            end
            local shift = _G.IsShiftKeyDown()
            local ctrl = _G.IsControlKeyDown()
            local newVal
            if clearOnly then
                newVal = 0
                if shift then
                    State:SetPaladinMultiBlessing(row.pallyName, 0)
                else
                    State.Assignments[row.pallyName] = State.Assignments[row.pallyName] or {}
                    State.Assignments[row.pallyName][c] = 0
                    if row.pallyName == State.player then
                        MB.charDB.assignments[c] = 0
                    end
                end
            else
                newVal = State:CyclePaladinBlessing(row.pallyName, c, delta, ctrl)
                if shift then
                    State:SetPaladinMultiBlessing(row.pallyName, newVal)
                end
            end
            if shift then
                Sync:BroadcastMultiAssign(row.pallyName, newVal)
            else
                Sync:BroadcastAssign(row.pallyName, c, newVal)
            end
            self:Refresh()
            if MB.HUD then MB.HUD:RequestUpdate() end
        end

        cell:SetScript("OnClick", function(_, mouseBtn)
            applyCellChange(1, mouseBtn == "RightButton")
        end)
        cell:SetScript("OnMouseWheel", function(_, delta)
            applyCellChange((delta > 0) and -1 or 1, false)
        end)
        cell:SetScript("OnEnter", function(btn)
            if not row.pallyName then return end
            _G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
            _G.GameTooltip:AddLine(Compat.ShortDisplayName(row.pallyName) .. " — " .. Values.ClassNames[c], 1, 0.82, 0)
            local bID = State.Assignments[row.pallyName] and State.Assignments[row.pallyName][c] or 0
            _G.GameTooltip:AddLine("Class Buff: " .. (Values.BlessingShortNames[bID] or "None"), 1, 1, 1)
            local norm = State.NormalAssignments[row.pallyName] and State.NormalAssignments[row.pallyName][c]
            if norm then
                for tname, skill in pairs(norm) do
                    if skill and skill > 0 then
                        _G.GameTooltip:AddLine("Override: " .. Compat.ShortDisplayName(tname) .. " -> " .. (Values.BlessingShortNames[skill] or skill), 0.4, 0.8, 1)
                    end
                end
            end
            if Sync:CanControl(row.pallyName) then
                _G.GameTooltip:AddLine("Click/Wheel: Cycle | Right-Click: Clear | Shift: All Classes", 0.7, 0.7, 0.7)
            else
                _G.GameTooltip:AddLine("Locked (Free Assignment off & not Leader)", 1, 0.4, 0.4)
            end
            _G.GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)

        row.classCells[c] = cell
    end

    self.pallyRows[index] = row
    return row
end

function AssignUI:Init()
    local f = Compat.CreateBackdropFrame("Frame", "MyBuffsAssignFrame", _G.UIParent)
    f:SetSize(FRAME_WIDTH, 260)
    f:SetBackdrop(BACKDROP_MAIN)
    f:SetBackdropColor(0.05, 0.05, 0.06, 0.94)
    f:SetBackdropBorderColor(0.85, 0.85, 0.85, 1)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:Hide()

    table_insert(_G.UISpecialFrames, "MyBuffsAssignFrame")

    f:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relPoint, x, y = selfFrame:GetPoint()
        MB.db.matrixAnchor = { point = point, relativePoint = relPoint, x = x, y = y }
    end)
    f:SetScript("OnHide", function()
        self:CloseOverrideMenu()
    end)
    f:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed >= 1.0 then
            self.elapsed = 0
            self:RefreshCooldownsOnly()
        end
    end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", f, "TOP", 0, -10)
    title:SetText("MyBuffs Forever — Blessing Assignments (PLPWR Sync)")

    local closeBtn = _G.CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

    -- Vertical divider lines (left of Aura col, then after Aura + each Class col)
    for idx = 0, Values.MAX_CLASSES do
        local line = createLine(f, 2, 160)
        line:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + LEFT_COL_WIDTH + idx * COL_WIDTH, -TOP_PAD)
        self.colLines[idx] = line
    end

    -- Aura column header
    local auraHdr = _G.CreateFrame("Frame", nil, f)
    auraHdr:SetSize(COL_WIDTH, 50)
    auraHdr:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + LEFT_COL_WIDTH + 2, -TOP_PAD)
    local aIcon = auraHdr:CreateTexture(nil, "ARTWORK")
    aIcon:SetSize(32, 32)
    aIcon:SetPoint("TOP", auraHdr, "TOP", 0, -8)
    aIcon:SetTexture(Values.AURA_HEADER_ICON)
    aIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    auraHdr:SetScript("OnEnter", function(w)
        _G.GameTooltip:SetOwner(w, "ANCHOR_TOP")
        _G.GameTooltip:AddLine("Paladin Auras", 1, 0.82, 0)
        _G.GameTooltip:Show()
    end)
    auraHdr:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)

    -- 9 Class column headers + player name slots
    for c = 1, Values.MAX_CLASSES do
        local ch = _G.CreateFrame("Frame", nil, f)
        ch:SetSize(COL_WIDTH, 50)
        ch:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + LEFT_COL_WIDTH + c * COL_WIDTH + 2, -TOP_PAD)

        local cIcon = ch:CreateTexture(nil, "ARTWORK")
        cIcon:SetSize(32, 32)
        cIcon:SetPoint("TOP", ch, "TOP", 0, -8)
        cIcon:SetTexture(Values.ClassIcons[c])
        ch:EnableMouse(true)
        ch:SetScript("OnEnter", function(w)
            _G.GameTooltip:SetOwner(w, "ANCHOR_TOP")
            _G.GameTooltip:AddLine(Values.ClassNames[c], 1, 0.82, 0)
            _G.GameTooltip:AddLine("Click a player name below to set a Normal Blessing override.", 0.8, 0.9, 1)
            _G.GameTooltip:Show()
        end)
        ch:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)

        ch.players = {}
        for j = 1, MAX_CLASS_PLAYERS do
            local pb = _G.CreateFrame("Button", nil, f)
            pb:SetSize(COL_WIDTH - 8, PLAYER_ROW_H)
            pb:SetPoint("TOPLEFT", ch, "TOPLEFT", 4, -46 - (j - 1) * PLAYER_ROW_H)
            pb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            pb:EnableMouseWheel(true)

            local hl = pb:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.14)

            pb.text = pb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            pb.text:SetPoint("LEFT", pb, "LEFT", 0, 0)
            pb.text:SetSize(COL_WIDTH - 22, PLAYER_ROW_H)
            pb.text:SetJustifyH("LEFT")

            pb.icon = pb:CreateTexture(nil, "OVERLAY")
            pb.icon:SetSize(12, 12)
            pb.icon:SetPoint("RIGHT", pb, "RIGHT", 0, 0)

            pb:SetScript("OnClick", function(btn, mouseBtn)
                if _G.InCombatLockdown() or not btn.unitName then
                    return
                end
                if mouseBtn == "RightButton" then
                    if State.isPaladin and State.NormalAssignments[State.player] and State.NormalAssignments[State.player][c] then
                        State.NormalAssignments[State.player][c][btn.unitName] = nil
                        Sync:BroadcastNormalAssign(State.player, c, btn.unitName, 0)
                        self:Refresh()
                        if MB.HUD then MB.HUD:RequestUpdate() end
                    end
                else
                    self:OpenOverrideMenu(btn, c, btn.unitName)
                end
            end)
            pb:SetScript("OnMouseWheel", function(btn, delta)
                if _G.InCombatLockdown() or not State.isPaladin or not btn.unitName then
                    return
                end
                local step = (delta > 0) and -1 or 1
                local newVal = State:CyclePlayerOverride(c, btn.unitName, step)
                Sync:BroadcastNormalAssign(State.player, c, btn.unitName, newVal)
                self:Refresh()
                if MB.HUD then MB.HUD:RequestUpdate() end
            end)

            pb:Hide()
            ch.players[j] = pb
        end
        self.classHeaders[c] = ch
    end

    self.emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.emptyText:SetText("No synced Paladins yet. Join a group with Paladins and click Refresh.")
    self.emptyText:SetTextColor(0.75, 0.75, 0.75)

    -- Bottom Bar: Free Assignment checkbox + Action Buttons
    local freeCheck = _G.CreateFrame("CheckButton", "MyBuffsFreeAssignCheck", f, "UICheckButtonTemplate")
    freeCheck:SetSize(24, 24)
    freeCheck:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 6)
    freeCheck:SetScript("OnClick", function(cb)
        MB.db.freeAssign = cb:GetChecked() == true
        if State.AllPallys[State.player] then
            State.AllPallys[State.player].freeassign = MB.db.freeAssign
        end
        Sync:BroadcastFreeAssign()
        self:Refresh()
    end)
    local freeLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    freeLabel:SetPoint("LEFT", freeCheck, "RIGHT", 4, 0)
    freeLabel:SetText("Free Assignment")
    self.freeCheck = freeCheck

    local function makeBottomBtn(text, anchorTo, xOff, onClick)
        local b = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(96, 22)
        b:SetText(text)
        if anchorTo then
            b:SetPoint("BOTTOMRIGHT", anchorTo, "BOTTOMLEFT", xOff, 0)
        else
            b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8)
        end
        b:SetScript("OnClick", onClick)
        return b
    end

    local btnRefresh = makeBottomBtn("Refresh", nil, 0, function()
        State:ScanSpells()
        State:UpdateRoster()
        Sync:RequestSync()
        self:Refresh()
        if MB.HUD then MB.HUD:RequestUpdate() end
    end)
    local btnClear = makeBottomBtn("Clear", btnRefresh, -6, function()
        if _G.InCombatLockdown() then return end
        Sync:ClearAssignments(State.player, false)
        if State.isPaladin then
            MB.charDB.assignments = State.Assignments[State.player] or {}
            MB.charDB.aura = State.AuraAssignments[State.player] or 0
        end
        Sync:BroadcastClear()
        self:Refresh()
        if MB.HUD then MB.HUD:RequestUpdate() end
    end)
    local btnAuto = makeBottomBtn("Auto-Assign", btnClear, -6, function()
        if _G.InCombatLockdown() then return end
        if State:AutoAssignAll() then
            Sync:BroadcastAutoAssign()
            self:Refresh()
            if MB.HUD then MB.HUD:RequestUpdate() end
        end
    end)
    local btnReport = makeBottomBtn("Report", btnAuto, -6, function()
        Sync:SendReport()
    end)
    makeBottomBtn("Options", btnReport, -6, function()
        if MB.ConfigUI then
            MB.ConfigUI:Toggle()
        end
    end)

    self.frame = f
    self:ApplyPositionAndScale()
end

function AssignUI:ApplyPositionAndScale()
    if not self.frame then
        return
    end
    local a = MB.db.matrixAnchor or Values.Defaults.profile.matrixAnchor
    self.frame:ClearAllPoints()
    self.frame:SetPoint(a.point or "CENTER", _G.UIParent, a.relativePoint or "CENTER", a.x or 0, a.y or 0)
    self.frame:SetScale(MB.db.configScale or 0.90)
end

function AssignUI:ApplyScale()
    if self.frame then
        self.frame:SetScale(MB.db.configScale or 0.90)
    end
end

function AssignUI:Toggle()
    if not self.frame then
        return
    end
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        State:ScanSpells()
        State:UpdateRoster()
        if Sync:GetGroupChannel() then
            Sync:RequestSync()
        end
        self:Refresh()
        self.frame:Show()
    end
end

function AssignUI:RefreshCooldownsOnly()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    for _, row in ipairs(self.pallyRows) do
        if row:IsShown() and row.pallyName then
            local info = State.AllPallys[row.pallyName]
            local cds = info and info.CooldownInfo or {}
            for cd = 1, 2 do
                if cds[cd] then
                    row.cdIcons[cd]:Show()
                    row.cdTexts[cd]:Show()
                    row.cdTexts[cd]:SetText(formatCD(cds[cd]))
                else
                    row.cdIcons[cd]:Hide()
                    row.cdTexts[cd]:Hide()
                end
            end
        end
    end
end

function AssignUI:Refresh()
    if not self.frame then
        return
    end

    -- Class member lists
    local maxPlayers = 0
    for c = 1, Values.MAX_CLASSES do
        local units = State.classes[c] or {}
        local ch = self.classHeaders[c]
        if #units > maxPlayers then
            maxPlayers = #units
        end
        for j = 1, MAX_CLASS_PLAYERS do
            local pb = ch.players[j]
            local u = units[j]
            if u then
                pb.unitName = u.name
                pb.text:SetText(u.shortName)
                local ovID = nil
                for _, normByClass in pairs(State.NormalAssignments) do
                    if normByClass[c] and normByClass[c][u.name] and normByClass[c][u.name] > 0 then
                        ovID = normByClass[c][u.name]
                        break
                    end
                end
                if ovID then
                    pb.icon:SetTexture(Values.NormalBlessingIcons[ovID])
                    pb.icon:Show()
                else
                    pb.icon:SetTexture(nil)
                    pb.icon:Hide()
                end
                pb:Show()
            else
                pb.unitName = nil
                pb:Hide()
            end
        end
    end

    local headerHeight = 52 + maxPlayers * PLAYER_ROW_H
    local pallys = State:GetSortedPaladins()
    local numPallys = #pallys

    local bodyHeight = (numPallys > 0) and (numPallys * ROW_HEIGHT) or 60
    local totalHeight = TOP_PAD + headerHeight + bodyHeight + BOTTOM_PAD
    self.frame:SetHeight(totalHeight)

    local lineHeight = headerHeight + bodyHeight
    for idx = 0, Values.MAX_CLASSES do
        self.colLines[idx]:SetHeight(lineHeight)
    end

    if numPallys == 0 then
        self.emptyText:ClearAllPoints()
        self.emptyText:SetPoint("TOP", self.frame, "TOP", 0, -(TOP_PAD + headerHeight + 20))
        self.emptyText:Show()
    else
        self.emptyText:Hide()
    end

    for i = 1, math_max(numPallys, #self.pallyRows) do
        local row = self.pallyRows[i] or (i <= numPallys and self:CreatePaladinRow(i) or nil)
        if row then
            local pname = pallys[i]
            if pname then
                row.pallyName = pname
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 8, -(TOP_PAD + headerHeight + (i - 1) * ROW_HEIGHT))

                local info = State.AllPallys[pname] or {}
                local byClass = State.Assignments[pname] or {}
                local normByClass = State.NormalAssignments[pname] or {}

                row.nameText:SetText(pname)
                if Sync:CanControl(pname) then
                    row.nameText:SetTextColor(1, 1, 1)
                elseif State.Leaders[pname] then
                    row.nameText:SetTextColor(0.2, 1, 0.2)
                else
                    row.nameText:SetTextColor(1, 0.25, 0.25)
                end

                row.symText:SetText(tostring(info.symbols or 0))

                for b = 1, 6 do
                    if info[b] then
                        row.bIcons[b]:Show()
                        row.bRanks[b]:Show()
                        row.bRanks[b]:SetText(tostring(info[b].rank or 1))
                    else
                        row.bIcons[b]:Hide()
                        row.bRanks[b]:Hide()
                    end
                end

                local aInfo = info.AuraInfo or {}
                for a = 1, 3 do
                    if aInfo[a] then
                        row.aIcons[a]:Show()
                        row.aRanks[a]:Show()
                        row.aRanks[a]:SetText(tostring(aInfo[a].rank or 1))
                    else
                        row.aIcons[a]:Hide()
                        row.aRanks[a]:Hide()
                    end
                end

                local cds = info.CooldownInfo or {}
                for cd = 1, 2 do
                    if cds[cd] then
                        row.cdIcons[cd]:Show()
                        row.cdTexts[cd]:Show()
                        row.cdTexts[cd]:SetText(formatCD(cds[cd]))
                    else
                        row.cdIcons[cd]:Hide()
                        row.cdTexts[cd]:Hide()
                    end
                end

                local auraID = State.AuraAssignments[pname] or 0
                row.auraCell.icon:SetTexture(auraID > 0 and Values.AuraGridIcons[auraID] or nil)

                for c = 1, Values.MAX_CLASSES do
                    local cell = row.classCells[c]
                    local bID = byClass[c] or 0
                    cell.icon:SetTexture(bID > 0 and Values.BlessingGridIcons[bID] or nil)
                    local hasOv = false
                    if normByClass[c] then
                        for _, sk in pairs(normByClass[c]) do
                            if sk and sk > 0 then
                                hasOv = true
                                break
                            end
                        end
                    end
                    if hasOv then
                        cell.dot:Show()
                    else
                        cell.dot:Hide()
                    end
                end

                row:Show()
            else
                row.pallyName = nil
                row:Hide()
            end
        end
    end

    if self.freeCheck then
        self.freeCheck:SetChecked(MB.db.freeAssign == true)
    end
end
