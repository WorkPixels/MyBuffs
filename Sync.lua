local addonName, MB = ...

local Sync = {}
MB.Sync = Sync

local Compat = MB.Compat
local Values = MB.Values
local State = MB.State

local _G = _G
local pairs = pairs
local ipairs = ipairs
local tonumber = tonumber
local math_min = math.min
local string_format = string.format
local string_sub = string.sub
local string_gmatch = string.gmatch
local table_insert = table.insert
local table_concat = table.concat

Sync.lastSentMsg = ""
Sync.lastSentAt = 0

function Sync:Init()
    Compat.RegisterPrefix(Values.COMM_PREFIX)
end

function Sync:GetGroupChannel()
    if _G.GetNumGroupMembers and _G.GetNumGroupMembers() == 0 then
        return nil
    end
    if _G.IsInGroup and _G.LE_PARTY_CATEGORY_INSTANCE and _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) and _G.IsInInstance() then
        return "INSTANCE_CHAT"
    elseif _G.IsInRaid and _G.IsInRaid() then
        return "RAID"
    elseif _G.IsInGroup and _G.IsInGroup() then
        return "PARTY"
    end
    return nil
end

function Sync:SendMessage(msg, chatType, target)
    local channel = chatType or self:GetGroupChannel()
    if not channel then
        return
    end
    local now = _G.GetTime()
    if not target and msg == self.lastSentMsg and (now - self.lastSentAt) < 0.5 then
        return
    end
    self.lastSentMsg = msg
    self.lastSentAt = now

    if channel == "WHISPER" and target then
        local actualTarget = State.RawSenders[target] or target
        Compat.SendAddonMessage(Values.COMM_PREFIX, msg, "WHISPER", actualTarget)
    else
        Compat.SendAddonMessage(Values.COMM_PREFIX, msg, channel)
    end
end

function Sync:CanControl(targetPally)
    if targetPally == State.player then
        return true
    end
    local isInstanceGroup = _G.IsInGroup and _G.LE_PARTY_CATEGORY_INSTANCE and _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) and _G.IsInInstance()
    if not isInstanceGroup and (_G.UnitIsGroupLeader("player") or _G.UnitIsGroupAssistant("player")) then
        return true
    end
    local pInfo = State.AllPallys[targetPally]
    return pInfo and pInfo.freeassign == true or false
end

function Sync:SendSelf(whisperSender)
    if not self:GetGroupChannel() then
        return
    end
    if State.Leaders[State.player] then
        self:SendMessage("PPLEADER " .. State.player)
    end
    if not State.isPaladin then
        return
    end

    local isLeader = whisperSender and State.Leaders[whisperSender]
    local useWhisper = whisperSender and not isLeader
    local chatType = useWhisper and "WHISPER" or nil
    local target = useWhisper and whisperSender or nil

    local myInfo = State.AllPallys[State.player] or {}
    local rankStr = ""
    for i = 1, 6 do
        local b = myInfo[i]
        if not b then
            rankStr = rankStr .. "nn"
        else
            rankStr = rankStr .. string_format("%x%x", b.rank or 1, b.talent or 0)
        end
    end

    local byClass = State.Assignments[State.player] or {}
    local assignStr = ""
    for i = 1, Values.MAX_CLASSES do
        local v = byClass[i] or 0
        assignStr = assignStr .. (v == 0 and "n" or tostring(v))
    end
    self:SendMessage("SELF " .. rankStr .. "@" .. assignStr, chatType, target)

    -- Aura wire packet (7 slots matching PallyPower Classic/Forever)
    local auraInfo = myInfo.AuraInfo or {}
    local auraStr = ""
    for i = 1, Values.MAX_AURAS_WIRE do
        local a = auraInfo[i]
        if not a then
            auraStr = auraStr .. "nn"
        else
            auraStr = auraStr .. string_format("%x%x", a.rank or 1, a.talent or 0)
        end
    end
    local myAura = State.AuraAssignments[State.player] or 0
    self:SendMessage("ASELF " .. auraStr .. "@" .. myAura, chatType, target)

    -- Per-player NormalAssignments overrides (batched 5 per message, wired with _ for spaces)
    local normList = {}
    local myNorm = State.NormalAssignments[State.player]
    if myNorm then
        for classID, tnames in pairs(myNorm) do
            for tname, skill in pairs(tnames) do
                if skill and skill > 0 then
                    table_insert(normList, string_format("%s %d %s %d", Compat.WireName(State.player), classID, Compat.WireName(tname), skill))
                end
            end
        end
    end
    local count = #normList
    if count > 0 then
        local offset = 1
        while offset <= count do
            local batch = table_concat(normList, "@", offset, math_min(offset + 4, count))
            self:SendMessage("NASSIGN " .. batch, chatType, target)
            offset = offset + 5
        end
    end

    -- FreeAssign + Symbol of Kings + Cooldowns
    local cd = myInfo.CooldownInfo or {}
    local cdParts = ""
    for i = 1, 2 do
        if cd[i] then
            cdParts = cdParts .. ":" .. tostring(cd[i].duration or "n") .. ":" .. tostring(cd[i].remaining or "n")
        else
            cdParts = cdParts .. ":n:n"
        end
    end
    local freeFlag = MB.db.freeAssign and "YES" or "NO"
    self:SendMessage("FREEASSIGN " .. freeFlag .. " | SYMCOUNT " .. (State.symbols or 0) .. " | COOLDOWNS" .. cdParts, chatType, target)
end

function Sync:RequestSync()
    if not self:GetGroupChannel() then
        return
    end
    self:SendSelf()
    self:SendMessage("REQ")
end

function Sync:BroadcastAssign(pally, classID, skill)
    self:SendMessage(string_format("ASSIGN %s %d %d", pally, classID, skill or 0))
end

function Sync:BroadcastMultiAssign(pally, skill)
    self:SendMessage(string_format("MASSIGN %s %d", pally, skill or 0))
end

function Sync:BroadcastNormalAssign(pally, classID, tname, skill)
    self:SendMessage(string_format("NASSIGN %s %d %s %d", Compat.WireName(pally), classID, Compat.WireName(tname), skill or 0))
end

function Sync:BroadcastAura(pally, auraID)
    self:SendMessage(string_format("AASSIGN %s %d", pally, auraID or 0))
end

function Sync:BroadcastClear()
    self:SendMessage("CLEAR")
end

function Sync:BroadcastPassign(pally)
    local byClass = State.Assignments[pally] or {}
    local s = ""
    for i = 1, Values.MAX_CLASSES do
        local v = byClass[i] or 0
        s = s .. (v == 0 and "n" or tostring(v))
    end
    self:SendMessage("PASSIGN " .. pally .. "@" .. s)
end

function Sync:BroadcastAutoAssign()
    if not self:GetGroupChannel() then
        return
    end
    if State.Leaders[State.player] then
        self:SendMessage("CLEAR")
    end
    for _, pname in ipairs(State:GetSortedPaladins()) do
        if self:CanControl(pname) then
            self:BroadcastPassign(pname)
            self:BroadcastAura(pname, State.AuraAssignments[pname] or 0)
        end
    end
end

function Sync:SendReport()
    local channel = self:GetGroupChannel()
    local lines = {}
    for _, pname in ipairs(State:GetSortedPaladins()) do
        local parts = {}
        local byClass = State.Assignments[pname] or {}
        for c = 1, Values.MAX_CLASSES do
            local bID = byClass[c] or 0
            if bID > 0 then
                parts[#parts + 1] = Values.ClassNames[c] .. ":" .. (Values.BlessingShortNames[bID] or bID)
            end
        end
        local auraID = State.AuraAssignments[pname] or 0
        local auraName = (auraID > 0 and State.Auras[auraID]) or nil
        local summary = #parts > 0 and table_concat(parts, ", ") or "None"
        if auraName then
            summary = summary .. " | Aura: " .. auraName
        end
        lines[#lines + 1] = Compat.ShortDisplayName(pname) .. " -> " .. summary
    end
    if #lines == 0 then
        MB:Print("No Paladins to report.")
        return
    end
    if channel and _G.SendChatMessage then
        _G.SendChatMessage("--- MyBuffs Assignments ---", channel)
        for _, line in ipairs(lines) do
            _G.SendChatMessage(line, channel)
        end
    else
        MB:Print("--- MyBuffs Assignments ---")
        for _, line in ipairs(lines) do
            MB:Print(line)
        end
    end
end

function Sync:BroadcastFreeAssign()
    local flag = MB.db.freeAssign and "YES" or "NO"
    self:SendMessage("FREEASSIGN " .. flag .. " | SYMCOUNT " .. (State.symbols or 0))
end

function Sync:ClearAssignments(sender, skipAuras)
    local isLeader = State.Leaders[sender] == true
    for name, byClass in pairs(State.Assignments) do
        if isLeader or name == State.player then
            for i = 1, Values.MAX_CLASSES do
                byClass[i] = 0
            end
        end
    end
    for pname, byClass in pairs(State.NormalAssignments) do
        if isLeader or pname == State.player then
            for _, tnames in pairs(byClass) do
                for tname in pairs(tnames) do
                    tnames[tname] = nil
                end
            end
        end
    end
    if not skipAuras then
        for name in pairs(State.AuraAssignments) do
            if isLeader or name == State.player then
                State.AuraAssignments[name] = 0
            end
        end
    end
end

function Sync:ParseMessage(rawSender, msg)
    if not rawSender or not msg then
        return
    end
    local sender = Compat.CleanRealm(rawSender, State.player)
    if not sender then
        return
    end
    State.RawSenders[sender] = rawSender

    if msg:find("^PPLEADER ") then
        local name = Compat.CleanRealm(msg:match("^PPLEADER (.+)"), State.player)
        if name then
            State.Leaders[name] = true
        end
    end

    if sender == State.player then
        return
    end

    local senderIsLeader = State.Leaders[sender] == true

    if msg == "REQ" then
        if _G.IsInRaid() and _G.IsInGroup(_G.LE_PARTY_CATEGORY_INSTANCE) and _G.IsInInstance() then
            self:SendSelf()
        else
            self:SendSelf(sender)
        end
        return
    end

    if msg:find("^SELF ") then
        State.Assignments[sender] = {}
        State.AllPallys[sender] = State.AllPallys[sender] or {}
        State.NormalAssignments[sender] = State.NormalAssignments[sender] or {}

        local numbers, assign = msg:match("^SELF ([0-9a-fn]*)@([0-9n]*)")
        if numbers then
            for i = 1, 6 do
                local r = string_sub(numbers, (i - 1) * 2 + 1, (i - 1) * 2 + 1)
                local t = string_sub(numbers, (i - 1) * 2 + 2, (i - 1) * 2 + 2)
                if r ~= "" and r ~= "n" then
                    State.AllPallys[sender][i] = {
                        rank = tonumber(r, 16) or 1,
                        talent = tonumber(t) or 0,
                    }
                else
                    State.AllPallys[sender][i] = nil
                end
            end
        end
        if assign then
            for i = 1, Values.MAX_CLASSES do
                local c = string_sub(assign, i, i)
                State.Assignments[sender][i] = (c == "" or c == "n") and 0 or (tonumber(c) or 0)
            end
        end
    elseif msg:find("^ASSIGN ") then
        local name, classStr, skillStr = msg:match("^ASSIGN (.+) (%d+) (%d+)")
        name = Compat.CleanRealm(name, State.player)
        if name and (name == sender or senderIsLeader or MB.db.freeAssign) then
            local classID = tonumber(classStr)
            local skill = tonumber(skillStr) or 0
            if classID and classID >= 1 and classID <= Values.MAX_CLASSES then
                State.Assignments[name] = State.Assignments[name] or {}
                State.Assignments[name][classID] = skill
                if name == State.player then
                    MB.charDB.assignments[classID] = skill
                end
            end
        end
    elseif msg:find("^PASSIGN ") then
        local name, assign = msg:match("^PASSIGN (.+)@([0-9n]*)")
        name = Compat.CleanRealm(name, State.player)
        if name and assign and (name == sender or senderIsLeader or MB.db.freeAssign) then
            State.Assignments[name] = State.Assignments[name] or {}
            for i = 1, Values.MAX_CLASSES do
                local c = string_sub(assign, i, i)
                local skill = (c == "" or c == "n") and 0 or (tonumber(c) or 0)
                State.Assignments[name][i] = skill
                if name == State.player then
                    MB.charDB.assignments[i] = skill
                end
            end
        end
    elseif msg:find("^MASSIGN ") then
        local name, skillStr = msg:match("^MASSIGN (.+) (%d+)")
        name = Compat.CleanRealm(name, State.player)
        if name and (name == sender or senderIsLeader or MB.db.freeAssign) then
            local skill = tonumber(skillStr) or 0
            State.Assignments[name] = State.Assignments[name] or {}
            for i = 1, Values.MAX_CLASSES do
                State.Assignments[name][i] = skill
                if name == State.player then
                    MB.charDB.assignments[i] = skill
                end
            end
        end
    elseif msg:find("^NASSIGN ") then
        for pname, classStr, tname, skillStr in string_gmatch(string_sub(msg, 9), "([^@ ]+) ([^@ ]+) ([^@ ]+) ([^@ ]+)") do
            pname = Compat.CleanRealm(Compat.UnwireName(pname), State.player)
            tname = Compat.UnwireName(tname)
            local classID = tonumber(classStr)
            local skill = tonumber(skillStr) or 0
            if pname and classID and (pname == sender or senderIsLeader or MB.db.freeAssign) then
                State.NormalAssignments[pname] = State.NormalAssignments[pname] or {}
                State.NormalAssignments[pname][classID] = State.NormalAssignments[pname][classID] or {}
                State.NormalAssignments[pname][classID][tname] = (skill == 0) and nil or skill
            end
        end
    elseif msg:find("^ASELF ") then
        State.AuraAssignments[sender] = 0
        if State.AllPallys[sender] then
            State.AllPallys[sender].AuraInfo = State.AllPallys[sender].AuraInfo or {}
            local numbers, assign = msg:match("^ASELF ([0-9a-fn]*)@([0-9n]*)")
            if numbers then
                local maxSlots = math_min(Values.MAX_AURAS, #numbers / 2)
                for i = 1, maxSlots do
                    local r = string_sub(numbers, (i - 1) * 2 + 1, (i - 1) * 2 + 1)
                    local t = string_sub(numbers, (i - 1) * 2 + 2, (i - 1) * 2 + 2)
                    if r ~= "" and r ~= "n" then
                        State.AllPallys[sender].AuraInfo[i] = {
                            rank = tonumber(r, 16) or 1,
                            talent = tonumber(t) or 0,
                        }
                    else
                        State.AllPallys[sender].AuraInfo[i] = nil
                    end
                end
            end
            if assign and assign ~= "" and assign ~= "n" then
                State.AuraAssignments[sender] = tonumber(assign) or 0
            end
        end
    elseif msg:find("^AASSIGN ") then
        local name, auraStr = msg:match("^AASSIGN (.+) (%d+)")
        name = Compat.CleanRealm(name, State.player)
        if name and (name == sender or senderIsLeader or MB.db.freeAssign) then
            local auraID = tonumber(auraStr) or 0
            State.AuraAssignments[name] = auraID
            if name == State.player then
                MB.charDB.aura = auraID
            end
        end
    elseif msg:find("^CLEAR") then
        if senderIsLeader or MB.db.freeAssign then
            self:ClearAssignments(sender, msg:find("SKIP", 1, true) ~= nil)
            MB.charDB.assignments = State.Assignments[State.player] or {}
            if not msg:find("SKIP", 1, true) then
                MB.charDB.aura = State.AuraAssignments[State.player] or 0
            end
        end
    end

    if msg:find("SYMCOUNT", 1, true) and State.AllPallys[sender] then
        local sym = msg:match("SYMCOUNT (%d+)")
        State.AllPallys[sender].symbols = tonumber(sym) or 0
    end
    if msg:find("COOLDOWNS", 1, true) and State.AllPallys[sender] then
        local cdPart = msg:match("COOLDOWNS(:.*)")
        if cdPart then
            local _, d1, r1, d2, r2 = _G.strsplit(":", cdPart)
            State.AllPallys[sender].CooldownInfo = State.AllPallys[sender].CooldownInfo or {}
            local now = _G.GetTime()
            local pairsCD = { { d1, r1 }, { d2, r2 } }
            for idx = 1, 2 do
                local dur = tonumber(pairsCD[idx][1])
                local rem = tonumber(pairsCD[idx][2])
                if dur and rem and rem > 0 then
                    State.AllPallys[sender].CooldownInfo[idx] = {
                        start = now - (dur - rem),
                        duration = dur,
                    }
                elseif pairsCD[idx][1] ~= "n" or pairsCD[idx][2] ~= "n" then
                    State.AllPallys[sender].CooldownInfo[idx] = { start = 0, duration = 0 }
                end
            end
        end
    end
    if msg:find("FREEASSIGN YES", 1, true) and State.AllPallys[sender] then
        State.AllPallys[sender].freeassign = true
    elseif msg:find("FREEASSIGN NO", 1, true) and State.AllPallys[sender] then
        State.AllPallys[sender].freeassign = false
    end

    if MB.HUD then
        MB.HUD:RequestUpdate()
    end
    if MB.AssignUI then
        MB.AssignUI:Refresh()
    end
end
