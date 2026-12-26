local addonName, MB = ...

local Compat = MB.Compat
local Values = MB.Values
local State = MB.State
local Sync = MB.Sync
local HUD = MB.HUD

local _G = _G
local pairs = pairs
local ipairs = ipairs
local type = type
local tonumber = tonumber
local string_lower = string.lower
local string_format = string.format

local function copyTable(src)
    if type(src) ~= "table" then
        return src
    end
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = copyTable(v)
    end
    return dst
end

local function mergeDefaults(dst, defaults)
    if type(dst) ~= "table" then
        dst = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            dst[k] = mergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function MB:Print(msg)
    if _G.DEFAULT_CHAT_FRAME then
        _G.DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[MyBuffs]|r " .. tostring(msg))
    end
end

local function printStatus()
    MB:Print("Player: " .. tostring(State.player) .. " (" .. tostring(State.playerClass) .. ")")
    if State.isPaladin then
        local parts = {}
        local byClass = State.Assignments[State.player] or {}
        for i = 1, Values.MAX_CLASSES do
            local b = byClass[i] or 0
            if b > 0 then
                parts[#parts + 1] = Values.ClassNames[i] .. "=" .. (Values.BlessingShortNames[b] or b)
            end
        end
        MB:Print("Assignments: " .. (#parts > 0 and table.concat(parts, ", ") or "none"))
        MB:Print("Aura=" .. tostring(State.AuraAssignments[State.player] or 0) .. " | Seal=" .. tostring(MB.charDB.seal or 0) .. " | RF=" .. tostring(MB.charDB.rfEnabled) .. " | Symbols=" .. tostring(State.symbols or 0))
    end
    local synced = {}
    for pname, info in pairs(State.AllPallys) do
        synced[#synced + 1] = string_format("%s (Sym:%s, Free:%s)", pname, tostring(info.symbols or 0), info.freeassign and "Y" or "N")
    end
    MB:Print("Synced Paladins (" .. #synced .. "): " .. (#synced > 0 and table.concat(synced, ", ") or "none"))
end

local function registerSlashCommands()
    _G.SLASH_MYBUFFS1 = "/mb"
    _G.SLASH_MYBUFFS2 = "/mybuffs"
    _G.SlashCmdList["MYBUFFS"] = function(msg)
        local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
        cmd = string_lower(cmd or "")

        if cmd == "" or cmd == "grid" or cmd == "assign" then
            if MB.AssignUI then
                MB.AssignUI:Toggle()
            end
        elseif cmd == "options" or cmd == "config" then
            if MB.ConfigUI then
                MB.ConfigUI:Toggle()
            end
        elseif cmd == "report" then
            Sync:SendReport()
        elseif cmd == "status" then
            printStatus()
        elseif cmd == "sync" then
            Sync:RequestSync()
            MB:Print("Sent PLPWR sync & REQ to group.")
        elseif cmd == "allclasses" then
            MB.db.showAllClasses = not MB.db.showAllClasses
            HUD:RequestUpdate()
            MB:Print("Show all 9 classes: " .. (MB.db.showAllClasses and "ON" or "OFF"))
        elseif cmd == "lock" then
            MB.db.locked = true
            MB:Print("HUD locked.")
        elseif cmd == "unlock" then
            MB.db.locked = false
            MB:Print("HUD unlocked. Drag the title bar to move.")
        elseif cmd == "scale" then
            local num = tonumber(arg)
            if num and num >= 0.5 and num <= 2.0 then
                MB.db.scale = num
                HUD:ApplyPositionAndScale()
                MB:Print("HUD scale set to " .. num)
            else
                MB:Print("Usage: /mb scale <0.5 - 2.0>")
            end
        elseif cmd == "freeassign" then
            MB.db.freeAssign = not MB.db.freeAssign
            if State.AllPallys[State.player] then
                State.AllPallys[State.player].freeassign = MB.db.freeAssign
            end
            Sync:BroadcastFreeAssign()
            MB:Print("Free Assignment: " .. (MB.db.freeAssign and "YES" or "NO"))
        elseif cmd == "clear" then
            Sync:ClearAssignments(State.player, false)
            MB.charDB.assignments = State.Assignments[State.player] or {}
            MB.charDB.aura = State.AuraAssignments[State.player] or 0
            Sync:BroadcastClear()
            HUD:RequestUpdate()
            MB:Print("Cleared assignments.")
        elseif cmd == "reset" then
            MB.db.anchor = copyTable(Values.Defaults.profile.anchor)
            MB.db.matrixAnchor = copyTable(Values.Defaults.profile.matrixAnchor)
            MB.db.scale = 1.0
            MB.db.configScale = 0.90
            HUD:ApplyPositionAndScale()
            if MB.AssignUI then MB.AssignUI:ApplyPositionAndScale() end
            MB:Print("HUD & Matrix positions and scales reset.")
        else
            MB:Print("Commands: /mb (matrix) | /mb options | /mb report | /mb status | /mb sync | /mb allclasses | /mb lock | /mb unlock | /mb scale <n> | /mb freeassign | /mb clear | /mb reset")
        end
    end
end

local eventFrame = _G.CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("GROUP_JOINED")
eventFrame:RegisterEvent("GROUP_LEFT")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
    if event == "ADDON_LOADED" and arg1 == addonName then
        _G.MyBuffsDB = mergeDefaults(_G.MyBuffsDB, Values.Defaults.profile)
        _G.MyBuffsCharDB = mergeDefaults(_G.MyBuffsCharDB, Values.Defaults.char)
        MB.db = _G.MyBuffsDB
        MB.charDB = _G.MyBuffsCharDB
    elseif event == "PLAYER_LOGIN" then
        State:Init()
        Sync:Init()
        HUD:Init()
        if MB.AssignUI then MB.AssignUI:Init() end
        if MB.ConfigUI then MB.ConfigUI:Init() end
        registerSlashCommands()
        MB:Print("Loaded! PallyPower (PLPWR) sync active. Type /mb for Assignment Matrix.")
    elseif event == "PLAYER_ENTERING_WORLD" then
        State:RefreshPlayerName()
        State:ScanSpells()
        State:UpdateRoster()
        HUD:RequestUpdate()
        if MB.AssignUI then MB.AssignUI:Refresh() end
    elseif event == "GROUP_JOINED" then
        State:ScanSpells()
        State:UpdateRoster()
        HUD:RequestUpdate()
        if MB.AssignUI then MB.AssignUI:Refresh() end
        _G.C_Timer.After(1.5, function()
            Sync:RequestSync()
            HUD:RequestUpdate()
            if MB.AssignUI then MB.AssignUI:Refresh() end
        end)
    elseif event == "GROUP_LEFT" then
        for pname in pairs(State.AllPallys) do
            if pname ~= State.player then
                State.AllPallys[pname] = nil
                State.Assignments[pname] = nil
                State.NormalAssignments[pname] = nil
                State.AuraAssignments[pname] = nil
            end
        end
        State:UpdateRoster()
        HUD:RequestUpdate()
        if MB.AssignUI then MB.AssignUI:Refresh() end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
        State:UpdateRoster()
        HUD:RequestUpdate()
        if MB.AssignUI then MB.AssignUI:Refresh() end
    elseif event == "SPELLS_CHANGED" or event == "BAG_UPDATE_DELAYED" then
        State:ScanSpells()
        HUD:RequestUpdate()
        if MB.AssignUI then MB.AssignUI:Refresh() end
    elseif event == "UNIT_AURA" then
        HUD:UpdateVisuals()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and arg1 == "player" then
        local spellID = Compat.SafeValue(arg3)
        if spellID then
            State:NotePlayerSpellcast(spellID)
            HUD:UpdateVisuals()
        end
    elseif event == "CHAT_MSG_ADDON" and arg1 == Values.COMM_PREFIX then
        Sync:ParseMessage(arg4, arg2)
    elseif event == "PLAYER_REGEN_DISABLED" then
        HUD:HidePopouts()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if HUD.needsSecureLayout then
            HUD:UpdateSecureLayout()
        end
        HUD:UpdateVisuals()
    end
end)
