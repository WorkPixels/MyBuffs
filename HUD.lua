local addonName, MB = ...

local HUD = {}
MB.HUD = HUD

local Compat = MB.Compat
local Values = MB.Values
local State = MB.State

local _G = _G
local pairs = pairs
local ipairs = ipairs
local math_max = math.max
local string_format = string.format

local BACKDROP_INFO = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local BTN_WIDTH = 116
local BTN_HEIGHT = 32
local PLAYER_WIDTH = 110
local PLAYER_HEIGHT = 26
local MAX_POPOUT_PLAYERS = 10
local ROW_GAP = 2

HUD.header = nil
HUD.auraBtn = nil
HUD.rfBtn = nil
HUD.autoBtn = nil
HUD.classBtns = {}
HUD.playerBtns = {}
HUD.needsSecureLayout = false
HUD.needsVisualUpdate = true
HUD.hoveredClassID = nil
HUD.hideTimer = nil
HUD.elapsed = 0

local function applyBackdropColor(btn, colorKey)
    local c = (MB.db and MB.db.colors and MB.db.colors[colorKey]) or Values.Defaults.profile.colors.none
    btn:SetBackdropColor(c[1], c[2], c[3], c[4])
    btn:SetBackdropBorderColor(0.35, 0.35, 0.40, 0.9)
end

local function createSecureButton(name, parent, width, height)
    local btn = Compat.CreateBackdropFrame("Button", name, parent, "SecureActionButtonTemplate")
    btn:SetSize(width, height)
    btn:SetBackdrop(BACKDROP_INFO)
    btn:RegisterForClicks("AnyUp")
    btn:SetAttribute("useOnKeyDown", false)
    btn:EnableMouseWheel(true)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)

    btn.iconLeft = btn:CreateTexture(nil, "ARTWORK")
    btn.iconLeft:SetSize(height - 8, height - 8)
    btn.iconLeft:SetPoint("LEFT", btn, "LEFT", 5, 0)
    btn.iconLeft:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    btn.iconRight = btn:CreateTexture(nil, "ARTWORK")
    btn.iconRight:SetSize(height - 8, height - 8)
    btn.iconRight:SetPoint("RIGHT", btn, "RIGHT", -5, 0)
    btn.iconRight:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    btn.textTop = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.textTop:SetPoint("TOP", btn, "TOP", 0, -4)
    btn.textTop:SetWidth(width - 54)
    btn.textTop:SetWordWrap(false)
    btn.textTop:SetJustifyH("CENTER")

    btn.textBottom = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.textBottom:SetPoint("BOTTOM", btn, "BOTTOM", 0, 4)
    btn.textBottom:SetWidth(width - 54)
    btn.textBottom:SetWordWrap(false)
    btn.textBottom:SetJustifyH("CENTER")

    btn.overrideDot = btn:CreateTexture(nil, "OVERLAY")
    btn.overrideDot:SetSize(7, 7)
    btn.overrideDot:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -3, -3)
    btn.overrideDot:SetColorTexture(0.25, 0.65, 1.0, 1.0)
    btn.overrideDot:Hide()

    applyBackdropColor(btn, "none")
    return btn
end

function HUD:HidePopouts()
    self.hoveredClassID = nil
    if _G.InCombatLockdown() then
        self.needsSecureLayout = true
        return
    end
    for c = 1, Values.MAX_CLASSES do
        local list = self.playerBtns[c]
        if list then
            for j = 1, MAX_POPOUT_PLAYERS do
                list[j]:Hide()
            end
        end
    end
end

function HUD:ScheduleHidePopouts()
    if self.hideTimer then
        self.hideTimer:Cancel()
    end
    self.hideTimer = _G.C_Timer.NewTimer(0.18, function()
        self.hideTimer = nil
        if _G.InCombatLockdown() then
            return
        end
        local c = self.hoveredClassID
        if c and self.classBtns[c] and self.classBtns[c]:IsMouseOver() then
            return
        end
        if c and self.playerBtns[c] then
            for j = 1, MAX_POPOUT_PLAYERS do
                if self.playerBtns[c][j]:IsShown() and self.playerBtns[c][j]:IsMouseOver() then
                    return
                end
            end
        end
        self:HidePopouts()
    end)
end

function HUD:ShowPopoutsForClass(classID)
    if _G.InCombatLockdown() or not MB.db.showPlayerPopouts then
        return
    end
    if self.hideTimer then
        self.hideTimer:Cancel()
        self.hideTimer = nil
    end
    if self.hoveredClassID and self.hoveredClassID ~= classID then
        self:HidePopouts()
    end
    self.hoveredClassID = classID

    local cBtn = self.classBtns[classID]
    local units = State.classes[classID] or {}
    local pBtns = self.playerBtns[classID]
    if not cBtn or not pBtns then
        return
    end

    for j = 1, MAX_POPOUT_PLAYERS do
        local pBtn = pBtns[j]
        local u = units[j]
        if u then
            pBtn.unitObj = u
            pBtn:ClearAllPoints()
            if j == 1 then
                pBtn:SetPoint("TOPLEFT", cBtn, "TOPRIGHT", 3, 0)
            else
                pBtn:SetPoint("TOPLEFT", pBtns[j - 1], "BOTTOMLEFT", 0, -ROW_GAP)
            end
            local gSpell = State:GetCastSpellForUnit(classID, u, true)
            local nSpell = State:GetCastSpellForUnit(classID, u, false)
            pBtn:SetAttribute("type1", gSpell and "spell" or nil)
            pBtn:SetAttribute("unit1", u.unitid)
            pBtn:SetAttribute("spell1", gSpell)
            pBtn:SetAttribute("type2", nSpell and "spell" or nil)
            pBtn:SetAttribute("unit2", u.unitid)
            pBtn:SetAttribute("spell2", nSpell)
            pBtn:Show()
        else
            pBtn.unitObj = nil
            pBtn:Hide()
        end
    end
    self:UpdatePlayerPopoutVisuals(classID)
end

function HUD:Init()
    local header = Compat.CreateBackdropFrame("Frame", "MyBuffsHeader", _G.UIParent)
    header:SetSize(BTN_WIDTH, 20)
    header:SetBackdrop(BACKDROP_INFO)
    header:SetBackdropColor(0.08, 0.08, 0.12, 0.90)
    header:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.95)
    header:SetMovable(true)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetClampedToScreen(true)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", header, "LEFT", 6, 0)
    title:SetText("MyBuffs")
    header.title = title

    local syncText = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    syncText:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    syncText:SetText("")
    header.syncText = syncText

    header:SetScript("OnDragStart", function(f)
        if not MB.db.locked then
            f.wasDragged = true
            f:StartMoving()
        end
    end)
    header:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        MB.db.anchor = { point = point, relativePoint = relPoint, x = x, y = y }
    end)
    header:SetScript("OnMouseUp", function(f, mouseBtn)
        if f.wasDragged then
            f.wasDragged = false
            return
        end
        if mouseBtn == "LeftButton" then
            if MB.AssignUI then
                MB.AssignUI:Toggle()
            end
        elseif mouseBtn == "RightButton" then
            if _G.IsShiftKeyDown() then
                MB.db.locked = not MB.db.locked
                MB:Print("HUD " .. (MB.db.locked and "locked." or "unlocked (drag title bar to move)."))
            elseif MB.ConfigUI then
                MB.ConfigUI:Toggle()
            end
        end
    end)
    header:SetScript("OnEnter", function(f)
        _G.GameTooltip:SetOwner(f, "ANCHOR_TOP")
        _G.GameTooltip:AddLine("MyBuffs (PallyPower Sync)", 1, 0.82, 0)
        _G.GameTooltip:AddLine("Left-Click header: Assignment Matrix", 1, 1, 1)
        _G.GameTooltip:AddLine("Right-Click header: Options | Shift+Right: Lock/Unlock", 1, 1, 1)
        _G.GameTooltip:AddLine("Left/Right-Click rows: Cast Group / Single", 0.8, 0.9, 1)
        _G.GameTooltip:AddLine("Mousewheel: Cycle Blessing / Aura / Seal", 0.8, 0.9, 1)
        _G.GameTooltip:Show()
    end)
    header:SetScript("OnLeave", function()
        _G.GameTooltip:Hide()
    end)

    self.header = header

    -- Aura / Alt-Self button
    local auraBtn = createSecureButton("MyBuffsAuraBtn", header, BTN_WIDTH, BTN_HEIGHT)
    auraBtn:SetScript("PreClick", function(btn, mouseBtn)
        if _G.InCombatLockdown() then
            return
        end
        if not State.isPaladin then
            return
        end
        if mouseBtn == "RightButton" then
            State.AuraAssignments[State.player] = 0
            MB.charDB.aura = 0
            MB.Sync:BroadcastAura(State.player, 0)
            self:RequestUpdate()
        end
    end)
    auraBtn:SetScript("OnMouseWheel", function(_, delta)
        if _G.InCombatLockdown() then
            return
        end
        if State.isPaladin then
            local cur = State.AuraAssignments[State.player] or 0
            local nextAura = cur
            local stepDir = (delta > 0) and -1 or 1
            for step = 1, Values.MAX_AURAS + 1 do
                local cand = (cur + step * stepDir) % (Values.MAX_AURAS + 1)
                if cand == 0 or State.KnownAuras[cand] then
                    nextAura = cand
                    break
                end
            end
            State.AuraAssignments[State.player] = nextAura
            MB.charDB.aura = nextAura
            MB.Sync:BroadcastAura(State.player, nextAura)
        elseif #State.AltSelfBuffs > 0 then
            local cur = MB.charDB.altSelf or 1
            local stepDir = (delta > 0) and -1 or 1
            MB.charDB.altSelf = ((cur - 1 + stepDir) % #State.AltSelfBuffs) + 1
        end
        self:UpdateSecureLayout()
        self:UpdateVisuals()
    end)
    self.auraBtn = auraBtn

    -- RF & Seal button (Paladin only)
    local rfBtn = createSecureButton("MyBuffsRFBtn", header, BTN_WIDTH, BTN_HEIGHT)
    rfBtn:SetScript("OnMouseWheel", function(_, delta)
        if _G.InCombatLockdown() or not State.isPaladin then
            return
        end
        if _G.IsShiftKeyDown() then
            MB.charDB.rfEnabled = not MB.charDB.rfEnabled
        else
            local maxSeals = #Values.SealIDs
            local cur = MB.charDB.seal or 0
            local stepDir = (delta > 0) and -1 or 1
            for step = 1, maxSeals + 1 do
                local cand = (cur + step * stepDir) % (maxSeals + 1)
                if cand == 0 or State.KnownSeals[cand] then
                    MB.charDB.seal = cand
                    break
                end
            end
        end
        self:UpdateSecureLayout()
        self:UpdateVisuals()
    end)
    rfBtn:SetScript("OnEnter", function(btn)
        _G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        _G.GameTooltip:AddLine("Righteous Fury & Seal", 1, 0.82, 0)
        _G.GameTooltip:AddLine("Left-Click: Cast Righteous Fury", 1, 1, 1)
        _G.GameTooltip:AddLine("Right-Click: Cast Selected Seal", 1, 1, 1)
        _G.GameTooltip:AddLine("Mousewheel: Cycle Seal | Shift+Wheel: Toggle RF", 0.8, 0.9, 1)
        _G.GameTooltip:Show()
    end)
    rfBtn:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
    self.rfBtn = rfBtn

    -- Auto-Buff button (global name matches Bindings.xml)
    local autoBtn = createSecureButton("MyBuffsAutoBtn", header, BTN_WIDTH, BTN_HEIGHT)
    autoBtn:SetScript("PreClick", function(btn, mouseBtn)
        if _G.InCombatLockdown() then
            return
        end
        local wantGreater = (mouseBtn ~= "RightButton")
        local u, spell, classID = State:PickAutoBuffTarget(wantGreater)
        local attrUnit = (mouseBtn == "RightButton") and "unit2" or "unit1"
        local attrSpell = (mouseBtn == "RightButton") and "spell2" or "spell1"
        local attrType = (mouseBtn == "RightButton") and "type2" or "type1"
        if u and spell then
            btn:SetAttribute(attrType, "spell")
            btn:SetAttribute(attrUnit, u.unitid)
            btn:SetAttribute(attrSpell, spell)
            State:SetPendingCast(u.unitid, classID, spell, nil)
        else
            btn:SetAttribute(attrType, nil)
            btn:SetAttribute(attrSpell, nil)
        end
    end)
    autoBtn:SetScript("OnEnter", function(btn)
        _G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        _G.GameTooltip:AddLine("Auto Buff", 1, 0.82, 0)
        _G.GameTooltip:AddLine("Left-Click: Buff next missing (Group/Greater)", 1, 1, 1)
        _G.GameTooltip:AddLine("Right-Click: Buff next missing (Single/Normal)", 1, 1, 1)
        _G.GameTooltip:AddLine("Bindable in Keybindings -> MyBuffs", 0.8, 0.9, 1)
        _G.GameTooltip:Show()
    end)
    autoBtn:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
    self.autoBtn = autoBtn

    -- 9 Class buttons + popout player buttons
    for classID = 1, Values.MAX_CLASSES do
        local cBtn = createSecureButton("MyBuffsClass" .. classID, header, BTN_WIDTH, BTN_HEIGHT)
        cBtn.classID = classID
        cBtn.iconLeft:SetTexture(Values.ClassIcons[classID])

        cBtn:SetScript("PreClick", function(btn, mouseBtn)
            if _G.InCombatLockdown() then
                return
            end
            local wantGreater = (mouseBtn ~= "RightButton")
            local u, spell = State:PickTargetForClass(classID, wantGreater)
            local attrType = (mouseBtn == "RightButton") and "type2" or "type1"
            local attrUnit = (mouseBtn == "RightButton") and "unit2" or "unit1"
            local attrSpell = (mouseBtn == "RightButton") and "spell2" or "spell1"
            if u and spell then
                btn:SetAttribute(attrType, "spell")
                btn:SetAttribute(attrUnit, u.unitid)
                btn:SetAttribute(attrSpell, spell)
                State:SetPendingCast(u.unitid, classID, spell, nil)
            else
                btn:SetAttribute(attrType, nil)
                btn:SetAttribute(attrSpell, nil)
            end
        end)

        cBtn:SetScript("OnMouseWheel", function(_, delta)
            if _G.InCombatLockdown() then
                return
            end
            local stepDir = (delta > 0) and -1 or 1
            local newVal = State:CycleClassAssignment(classID, stepDir)
            if State.isPaladin then
                if _G.IsShiftKeyDown() then
                    for c = 1, Values.MAX_CLASSES do
                        State.Assignments[State.player][c] = newVal
                        MB.charDB.assignments[c] = newVal
                    end
                    MB.Sync:BroadcastMultiAssign(State.player, newVal)
                else
                    MB.Sync:BroadcastAssign(State.player, classID, newVal)
                end
            elseif _G.IsShiftKeyDown() then
                for c = 1, Values.MAX_CLASSES do
                    if newVal == 0 or State:AltFilterAllows(c, newVal) then
                        MB.charDB.altAssignments[c] = newVal
                    end
                end
            end
            self:UpdateSecureLayout()
            self:UpdateVisuals()
        end)

        cBtn:SetScript("OnEnter", function(btn)
            self:ShowPopoutsForClass(classID)
            _G.GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
            _G.GameTooltip:AddLine(Values.ClassNames[classID], 1, 0.82, 0)
            local bID = State:GetAssignedBlessing(classID, nil)
            if State.isPaladin then
                _G.GameTooltip:AddLine("Assigned: " .. (Values.BlessingShortNames[bID] or "None"), 1, 1, 1)
            else
                local pb = State.AltPartyBuffs[bID]
                _G.GameTooltip:AddLine("Assigned: " .. (pb and pb.label or "None"), 1, 1, 1)
            end
            _G.GameTooltip:AddLine("Left-Click: Group/Greater | Right-Click: Single", 0.8, 0.9, 1)
            _G.GameTooltip:AddLine("Wheel: Cycle | Shift+Wheel: Assign All", 0.8, 0.9, 1)
            _G.GameTooltip:Show()
        end)
        cBtn:SetScript("OnLeave", function()
            _G.GameTooltip:Hide()
            self:ScheduleHidePopouts()
        end)

        self.classBtns[classID] = cBtn

        -- Per-player popout buttons
        self.playerBtns[classID] = {}
        for j = 1, MAX_POPOUT_PLAYERS do
            local pBtn = createSecureButton("MyBuffsClass" .. classID .. "Player" .. j, header, PLAYER_WIDTH, PLAYER_HEIGHT)
            pBtn:SetFrameStrata("DIALOG")
            pBtn.iconLeft:Hide()
            pBtn.textTop:ClearAllPoints()
            pBtn.textTop:SetPoint("LEFT", pBtn, "LEFT", 6, 5)
            pBtn.textTop:SetJustifyH("LEFT")
            pBtn.textBottom:ClearAllPoints()
            pBtn.textBottom:SetPoint("LEFT", pBtn, "LEFT", 6, -6)
            pBtn.textBottom:SetJustifyH("LEFT")

            pBtn:SetScript("PreClick", function(btn, mouseBtn)
                if _G.InCombatLockdown() or not btn.unitObj then
                    return
                end
                if mouseBtn == "RightButton" and _G.IsControlKeyDown() then
                    if State.isPaladin then
                        local norm = State.NormalAssignments[State.player]
                        if norm and norm[classID] then
                            norm[classID][btn.unitObj.name] = nil
                        end
                        MB.Sync:BroadcastNormalAssign(State.player, classID, btn.unitObj.name, 0)
                    elseif MB.charDB.altNormalAssignments and MB.charDB.altNormalAssignments[classID] then
                        MB.charDB.altNormalAssignments[classID][btn.unitObj.name] = nil
                    end
                    btn:SetAttribute("type2", nil)
                    btn:SetAttribute("spell2", nil)
                    self:RequestUpdate()
                    return
                end
                local wantGreater = (mouseBtn ~= "RightButton")
                local spell = State:GetCastSpellForUnit(classID, btn.unitObj, wantGreater)
                local attrType = (mouseBtn == "RightButton") and "type2" or "type1"
                local attrUnit = (mouseBtn == "RightButton") and "unit2" or "unit1"
                local attrSpell = (mouseBtn == "RightButton") and "spell2" or "spell1"
                if spell then
                    btn:SetAttribute(attrType, "spell")
                    btn:SetAttribute(attrUnit, btn.unitObj.unitid)
                    btn:SetAttribute(attrSpell, spell)
                    State:SetPendingCast(btn.unitObj.unitid, classID, spell, nil)
                else
                    btn:SetAttribute(attrType, nil)
                    btn:SetAttribute(attrSpell, nil)
                end
            end)

            pBtn:SetScript("OnMouseWheel", function(btn, delta)
                if _G.InCombatLockdown() or not btn.unitObj then
                    return
                end
                local stepDir = (delta > 0) and -1 or 1
                local newVal = State:CyclePlayerOverride(classID, btn.unitObj.name, stepDir)
                if State.isPaladin then
                    MB.Sync:BroadcastNormalAssign(State.player, classID, btn.unitObj.name, newVal)
                end
                self:ShowPopoutsForClass(classID)
                self:UpdateVisuals()
            end)

            pBtn:SetScript("OnEnter", function(btn)
                if self.hideTimer then
                    self.hideTimer:Cancel()
                    self.hideTimer = nil
                end
                if btn.unitObj then
                    _G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                    _G.GameTooltip:AddLine(btn.unitObj.name, 1, 0.82, 0)
                    _G.GameTooltip:AddLine("Left-Click: Greater | Right-Click: Normal", 1, 1, 1)
                    if State.isPaladin then
                        _G.GameTooltip:AddLine("Wheel: Set per-player override | Ctrl+Right: Clear", 0.8, 0.9, 1)
                    end
                    _G.GameTooltip:Show()
                end
            end)
            pBtn:SetScript("OnLeave", function()
                _G.GameTooltip:Hide()
                self:ScheduleHidePopouts()
            end)

            pBtn:Hide()
            self.playerBtns[classID][j] = pBtn
        end
    end

    header:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed >= 0.5 then
            self.elapsed = 0
            self:UpdateVisuals()
        end
    end)

    self:ApplyPositionAndScale()
    self:UpdateSecureLayout()
    self:UpdateVisuals()
end

function HUD:ApplyPositionAndScale()
    if _G.InCombatLockdown() or not self.header then
        self.needsSecureLayout = true
        return
    end
    local a = MB.db.anchor or Values.Defaults.profile.anchor
    self.header:ClearAllPoints()
    self.header:SetPoint(a.point or "CENTER", _G.UIParent, a.relativePoint or "CENTER", a.x or -260, a.y or 80)
    self.header:SetScale(MB.db.scale or 1.0)
end

function HUD:ShouldShowHUD()
    if _G.IsInRaid() then
        return MB.db.showRaid == true
    elseif _G.IsInGroup() then
        return MB.db.showParty == true
    else
        return MB.db.showSolo == true
    end
end

function HUD:RequestUpdate()
    self.needsVisualUpdate = true
    if not _G.InCombatLockdown() then
        self:UpdateSecureLayout()
    else
        self.needsSecureLayout = true
    end
    self:UpdateVisuals()
end

function HUD:UpdateSecureLayout()
    if not self.header then
        return
    end
    if _G.InCombatLockdown() then
        self.needsSecureLayout = true
        return
    end
    self.needsSecureLayout = false

    if not self:ShouldShowHUD() then
        self.header:Hide()
        return
    end
    self.header:Show()

    local prev = self.header

    -- Aura / Alt-Self button
    local showAura = false
    if State.isPaladin then
        showAura = true
        local auraID = State.AuraAssignments[State.player] or 0
        local auraSpell = (auraID > 0) and State.Auras[auraID] or nil
        self.auraBtn:SetAttribute("type1", auraSpell and "spell" or nil)
        self.auraBtn:SetAttribute("unit1", "player")
        self.auraBtn:SetAttribute("spell1", auraSpell)
    elseif #State.AltSelfBuffs > 0 then
        showAura = true
        local idx = MB.charDB.altSelf or 1
        local sb = State.AltSelfBuffs[idx] or State.AltSelfBuffs[1]
        self.auraBtn:SetAttribute("type1", sb and "spell" or nil)
        self.auraBtn:SetAttribute("unit1", "player")
        self.auraBtn:SetAttribute("spell1", sb and sb.name or nil)
    end

    if showAura then
        self.auraBtn:ClearAllPoints()
        self.auraBtn:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -ROW_GAP)
        self.auraBtn:Show()
        prev = self.auraBtn
    else
        self.auraBtn:Hide()
    end

    -- RF + Seal button (Paladin)
    if State.isPaladin then
        local sealID = MB.charDB.seal or 0
        local sealSpell = (sealID > 0) and State.Seals[sealID] or nil
        self.rfBtn:SetAttribute("type1", (MB.charDB.rfEnabled and State.RFName) and "spell" or nil)
        self.rfBtn:SetAttribute("unit1", "player")
        self.rfBtn:SetAttribute("spell1", State.RFName)
        self.rfBtn:SetAttribute("type2", sealSpell and "spell" or nil)
        self.rfBtn:SetAttribute("unit2", "player")
        self.rfBtn:SetAttribute("spell2", sealSpell)
        self.rfBtn:ClearAllPoints()
        self.rfBtn:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -ROW_GAP)
        self.rfBtn:Show()
        prev = self.rfBtn
    else
        self.rfBtn:Hide()
    end

    -- Auto-Buff button (only shown if Paladin or alt has party buffs)
    if State.isPaladin or #State.AltPartyBuffs > 0 then
        local u, spell = State:PickAutoBuffTarget(true)
        self.autoBtn:SetAttribute("type1", (u and spell) and "spell" or nil)
        self.autoBtn:SetAttribute("unit1", u and u.unitid or nil)
        self.autoBtn:SetAttribute("spell1", spell)
        self.autoBtn:ClearAllPoints()
        self.autoBtn:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -ROW_GAP)
        self.autoBtn:Show()
        prev = self.autoBtn
    else
        self.autoBtn:Hide()
    end

    -- Class rows
    for classID = 1, Values.MAX_CLASSES do
        local cBtn = self.classBtns[classID]
        local hasMembers = #(State.classes[classID] or {}) > 0
        local canShow = (State.isPaladin or #State.AltPartyBuffs > 0) and (hasMembers or MB.db.showAllClasses)
        if canShow then
            local u, spell = State:PickTargetForClass(classID, true)
            cBtn:SetAttribute("type1", (u and spell) and "spell" or nil)
            cBtn:SetAttribute("unit1", u and u.unitid or nil)
            cBtn:SetAttribute("spell1", spell)
            local u2, spell2 = State:PickTargetForClass(classID, false)
            cBtn:SetAttribute("type2", (u2 and spell2) and "spell" or nil)
            cBtn:SetAttribute("unit2", u2 and u2.unitid or nil)
            cBtn:SetAttribute("spell2", spell2)
            cBtn:ClearAllPoints()
            cBtn:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -ROW_GAP)
            cBtn:Show()
            prev = cBtn
        else
            cBtn:Hide()
        end
    end
end

function HUD:UpdatePlayerPopoutVisuals(classID)
    local pBtns = self.playerBtns[classID]
    if not pBtns then
        return
    end
    for j = 1, MAX_POPOUT_PLAYERS do
        local pBtn = pBtns[j]
        local u = pBtn.unitObj
        if pBtn:IsShown() and u then
            State:ScanUnitBuffs(u)
            local bID, isOverride = State:GetAssignedBlessing(classID, u.name)
            local rem, isPerm = State:GetUnitBuffRemaining(u, classID)
            local cc = Values.ClassColors[u.class] or { 1, 1, 1 }

            if not u.online or u.dead then
                pBtn.textTop:SetTextColor(0.5, 0.5, 0.5)
            else
                pBtn.textTop:SetTextColor(cc[1], cc[2], cc[3])
            end
            pBtn.textTop:SetText(u.shortName)

            if State.isPaladin then
                pBtn.iconRight:SetTexture(bID > 0 and (Values.BlessingGridIcons[bID] or State.GSpellIcons[bID] or State.SpellIcons[bID]) or nil)
            else
                local pb = State.AltPartyBuffs[bID]
                pBtn.iconRight:SetTexture(pb and (pb.groupIcon or pb.singleIcon) or nil)
            end

            if isOverride then
                pBtn.overrideDot:Show()
            else
                pBtn.overrideDot:Hide()
            end

            if not u.online then
                pBtn.textBottom:SetText("Offline")
                applyBackdropColor(pBtn, "none")
            elseif u.dead then
                pBtn.textBottom:SetText("Dead")
                applyBackdropColor(pBtn, "none")
            elseif bID == 0 then
                pBtn.textBottom:SetText("-")
                applyBackdropColor(pBtn, "none")
            elseif rem then
                pBtn.textBottom:SetText(isPerm and "Active" or Compat.FormatTime(rem))
                applyBackdropColor(pBtn, rem < Values.REFRESH_THRESHOLD and "partial" or "good")
            else
                pBtn.textBottom:SetText("Missing")
                applyBackdropColor(pBtn, "missing")
            end
        end
    end
end

function HUD:UpdateVisuals()
    if not self.header or not self.header:IsShown() then
        return
    end

    -- Sync count on header
    local pallyCount = 0
    for _ in pairs(State.AllPallys) do
        pallyCount = pallyCount + 1
    end
    self.header.syncText:SetText(pallyCount > 1 and ("P:" .. pallyCount) or "")

    local playerUnit = { unitid = "player", name = State.player }
    State:ScanUnitBuffs(playerUnit)

    -- Aura / Self button visuals
    if self.auraBtn:IsShown() then
        if State.isPaladin then
            local auraID = State.AuraAssignments[State.player] or 0
            local auraSpell = (auraID > 0) and State.Auras[auraID] or nil
            self.auraBtn.iconLeft:SetTexture("Interface\\Icons\\Spell_Holy_DevotionAura")
            self.auraBtn.iconRight:SetTexture(auraID > 0 and State.AuraIcons[auraID] or nil)
            if auraSpell then
                local rem = State:GetAuraRemaining(playerUnit, auraSpell)
                self.auraBtn.textTop:SetText("Aura")
                self.auraBtn.textBottom:SetText(rem and "Active" or "Missing")
                applyBackdropColor(self.auraBtn, rem and "good" or "missing")
            else
                self.auraBtn.textTop:SetText("Aura")
                self.auraBtn.textBottom:SetText("None")
                applyBackdropColor(self.auraBtn, "none")
            end
        else
            local idx = MB.charDB.altSelf or 1
            local sb = State.AltSelfBuffs[idx] or State.AltSelfBuffs[1]
            self.auraBtn.iconLeft:SetTexture(sb and sb.icon or nil)
            self.auraBtn.iconRight:SetTexture(nil)
            self.auraBtn.textTop:SetText(sb and sb.name or "Self")
            local rem, isPerm = sb and State:GetAuraRemaining(playerUnit, sb.name) or nil, false
            self.auraBtn.textBottom:SetText(rem and (isPerm and "Active" or Compat.FormatTime(rem)) or "Missing")
            applyBackdropColor(self.auraBtn, rem and "good" or "missing")
        end
    end

    -- RF & Seal button visuals
    if self.rfBtn:IsShown() then
        local sealID = MB.charDB.seal or 0
        local sealSpell = (sealID > 0) and State.Seals[sealID] or nil
        self.rfBtn.iconLeft:SetTexture(MB.charDB.rfEnabled and State.RFIcon or nil)
        self.rfBtn.iconRight:SetTexture(sealID > 0 and State.SealIcons[sealID] or nil)

        local rfRem = (MB.charDB.rfEnabled and State.RFName) and State:GetAuraRemaining(playerUnit, State.RFName) or nil
        local sealRem = sealSpell and State:GetAuraRemaining(playerUnit, sealSpell) or nil

        self.rfBtn.textTop:SetText((MB.charDB.rfEnabled and (rfRem and "RF:OK" or "RF:NO")) or "RF:Off")
        if sealSpell then
            self.rfBtn.textBottom:SetText(sealRem and Compat.FormatTime(sealRem) or "No Seal")
        else
            self.rfBtn.textBottom:SetText("No Seal")
        end

        local needRF = MB.charDB.rfEnabled and not rfRem
        local needSeal = sealSpell and not sealRem
        if not needRF and not needSeal then
            applyBackdropColor(self.rfBtn, "good")
        elseif needRF and needSeal then
            applyBackdropColor(self.rfBtn, "missing")
        else
            applyBackdropColor(self.rfBtn, "partial")
        end
    end

    -- Class rows & Auto-Buff totals
    local totalEligible, totalBuffed, minAllRem = 0, 0, nil
    for classID = 1, Values.MAX_CLASSES do
        local cBtn = self.classBtns[classID]
        local buffed, total, minRem, hasOverride, colorKey = State:GetClassStatus(classID)
        totalEligible = totalEligible + total
        totalBuffed = totalBuffed + buffed
        if minRem and (not minAllRem or minRem < minAllRem) then
            minAllRem = minRem
        end

        if cBtn:IsShown() then
            local bID = State:GetAssignedBlessing(classID, nil)
            if State.isPaladin then
                cBtn.iconRight:SetTexture(bID > 0 and (Values.BlessingGridIcons[bID] or State.GSpellIcons[bID] or State.SpellIcons[bID]) or nil)
            else
                local pb = State.AltPartyBuffs[bID]
                cBtn.iconRight:SetTexture(pb and (pb.groupIcon or pb.singleIcon) or nil)
            end
            cBtn.textTop:SetText(string_format("%d/%d", buffed, total))
            cBtn.textBottom:SetText(minRem and Compat.FormatTime(minRem) or (total > 0 and bID > 0 and "Missing" or "-"))
            if hasOverride then
                cBtn.overrideDot:Show()
            else
                cBtn.overrideDot:Hide()
            end
            applyBackdropColor(cBtn, colorKey)
        end
    end

    -- Auto-Buff button visuals
    if self.autoBtn:IsShown() then
        local autoIcon = State.isPaladin and "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings"
            or (State.AltPartyBuffs[1] and (State.AltPartyBuffs[1].groupIcon or State.AltPartyBuffs[1].singleIcon))
            or "Interface\\Icons\\Spell_Nature_Regeneration"
        self.autoBtn.iconLeft:SetTexture(autoIcon)
        self.autoBtn.iconRight:SetTexture(State.isPaladin and State.symbols and State.symbols > 0 and "Interface\\Icons\\INV_Misc_SymbolofKings_01" or nil)
        self.autoBtn.textTop:SetText(string_format("Auto %d/%d", totalBuffed, totalEligible))
        self.autoBtn.textBottom:SetText(minAllRem and Compat.FormatTime(minAllRem) or (totalEligible > 0 and totalBuffed < totalEligible and "Buff!" or "Ready"))
        if totalEligible == 0 then
            applyBackdropColor(self.autoBtn, "none")
        elseif totalBuffed == 0 then
            applyBackdropColor(self.autoBtn, "missing")
        elseif totalBuffed < totalEligible or (minAllRem and minAllRem < Values.REFRESH_THRESHOLD) then
            applyBackdropColor(self.autoBtn, "partial")
        else
            applyBackdropColor(self.autoBtn, "good")
        end
    end

    if self.hoveredClassID then
        self:UpdatePlayerPopoutVisuals(self.hoveredClassID)
    end
end
