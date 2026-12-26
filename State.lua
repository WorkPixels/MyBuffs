local addonName, MB = ...

local State = {}
MB.State = State

local Compat = MB.Compat
local Values = MB.Values

local _G = _G
local pairs = pairs
local ipairs = ipairs
local type = type
local tonumber = tonumber
local select = select
local math_max = math.max
local table_insert = table.insert
local table_sort = table.sort

State.player = nil
State.playerClass = nil
State.isPaladin = false

-- Resolved localized spell names & icons
State.Spells = {}
State.SpellIcons = {}
State.GSpells = {}
State.GSpellIcons = {}
State.Auras = {}
State.AuraIcons = {}
State.Seals = {}
State.SealIcons = {}
State.RFName = nil
State.RFIcon = nil

State.KnownSeals = {}
State.KnownAuras = {}
State.AltPartyBuffs = {}
State.AltSelfBuffs = {}

-- PallyPower-compatible state tables
State.AllPallys = {}
State.Assignments = {}
State.NormalAssignments = {}
State.AuraAssignments = {}
State.Leaders = {}
State.RawSenders = {}

-- Roster & per-class lists
State.roster = {}
State.classes = {}
for i = 1, Values.MAX_CLASSES do
    State.classes[i] = {}
end

-- Secret-aura combat memory: auraMemory[unitName][spellName] = { expire, duration, permanent }
State.auraMemory = {}
State.pendingCast = nil
State.lastBuffedStamp = {}
State.symbols = 0

function State:Init()
    self.player = Compat.GetUnitFullName("player") or _G.UnitName("player") or "Player"
    self.playerClass = select(2, _G.UnitClass("player"))
    self.isPaladin = (self.playerClass == "PALADIN")

    local charDB = MB.charDB
    if self.isPaladin then
        self.Assignments[self.player] = charDB.assignments
        for i = 1, Values.MAX_CLASSES do
            if self.Assignments[self.player][i] == nil then
                self.Assignments[self.player][i] = 0
            end
        end
        self.NormalAssignments[self.player] = charDB.normalAssignments
        self.AuraAssignments[self.player] = charDB.aura or 1
    end

    self:ResolveSpells()
    self:ScanSpells()
    self:UpdateRoster()
end

function State:RefreshPlayerName()
    local newName = Compat.GetUnitFullName("player")
    if newName and newName ~= "" and newName ~= self.player then
        local oldName = self.player
        self.player = newName
        if oldName then
            self.AllPallys[oldName] = nil
            if self.isPaladin then
                self.Assignments[newName] = self.Assignments[oldName] or MB.charDB.assignments
                self.NormalAssignments[newName] = self.NormalAssignments[oldName] or MB.charDB.normalAssignments
                self.AuraAssignments[newName] = self.AuraAssignments[oldName] or MB.charDB.aura or 1
                self.Assignments[oldName] = nil
                self.NormalAssignments[oldName] = nil
                self.AuraAssignments[oldName] = nil
            end
        end
    end
end

function State:ResolveSpells()
    for i = 1, 6 do
        local n, ic = Compat.GetSpellInfo(Values.BlessingIDs[i])
        self.Spells[i] = n
        self.SpellIcons[i] = ic
        local gn, gic = Compat.GetSpellInfo(Values.GreaterBlessingIDs[i])
        self.GSpells[i] = gn
        self.GSpellIcons[i] = gic
    end
    for i = 1, Values.MAX_AURAS do
        local n, ic = Compat.GetSpellInfo(Values.AuraIDs[i])
        self.Auras[i] = n
        self.AuraIcons[i] = ic
    end
    for i = 1, #Values.SealIDs do
        local n, ic = Compat.GetSpellInfo(Values.SealIDs[i])
        self.Seals[i] = n
        self.SealIcons[i] = ic
    end
    self.RFName, self.RFIcon = Compat.GetSpellInfo(Values.RF_SPELL_ID)
end

local function highestKnownRank(rankPairs, book, spellName)
    if not rankPairs then
        return false, 0, nil
    end
    for _, entry in ipairs(rankPairs) do
        local rankNum, id = entry[1], entry[2]
        if Compat.IsSpellKnown(id) then
            local sub = Compat.GetSpellSubtext(id)
            local subRank = sub and tonumber(sub:match("(%d+)"))
            return true, (subRank and subRank > rankNum) and subRank or rankNum, id
        end
    end
    if book and spellName and book[spellName] then
        return true, book[spellName].maxRank or 1, book[spellName].spellID
    end
    return false, 0, nil
end

local function isAnyRankKnown(rankList, book, spellName)
    if not rankList then
        return false, nil
    end
    for _, id in ipairs(rankList) do
        if Compat.IsSpellKnown(id) then
            return true, id
        end
    end
    if book and spellName and book[spellName] then
        return true, book[spellName].spellID
    end
    return false, nil
end

local function resolveKnownCandidate(idOrList, book)
    if not idOrList then
        return false, nil, nil
    end
    local ids = (type(idOrList) == "table") and idOrList or { idOrList }
    for _, id in ipairs(ids) do
        local name, icon = Compat.GetSpellInfo(id)
        if name and name ~= "" then
            if Compat.IsSpellKnown(id) or (book and book[name] ~= nil) then
                return true, name, (book and book[name] and book[name].icon) or icon
            end
        end
    end
    return false, nil, nil
end

function State:ScanSpells()
    self:ResolveSpells()
    local book = Compat.ScanPlayerSpellBook()

    if self.isPaladin then
        local info = self.AllPallys[self.player] or {}
        info.AuraInfo = {}
        info.CooldownInfo = {}

        for i = 1, 6 do
            -- Salvation is not a class blessing on Forever (stacks separately)
            if i ~= 4 then
                local known, rank = highestKnownRank(Values.NormalBuffRanks[i], book, self.Spells[i])
                local gKnown = isAnyRankKnown(Values.GreaterBuffRanks[i], book, self.GSpells[i])
                if known and self.Spells[i] then
                    info[i] = {
                        rank = rank,
                        talent = 0, -- Forever has no improved blessing talents
                        hasGreater = gKnown,
                    }
                else
                    info[i] = nil
                end
            else
                info[i] = nil
            end
        end

        -- Sanitize any legacy Salvation (4) assignment on Forever
        if self.Assignments[self.player] then
            for c = 1, Values.MAX_CLASSES do
                if self.Assignments[self.player][c] == 4 then
                    self.Assignments[self.player][c] = 0
                    MB.charDB.assignments[c] = 0
                end
            end
        end

        self.KnownAuras = {}
        for i = 1, Values.MAX_AURAS do
            local known, auraRank = highestKnownRank(Values.AuraRanks[i], book, self.Auras[i])
            if known and self.Auras[i] then
                info.AuraInfo[i] = { rank = auraRank, talent = 0 }
                self.KnownAuras[i] = true
            else
                info.AuraInfo[i] = nil
            end
        end

        -- Ensure assigned aura is valid or fallback to first known
        local curAura = self.AuraAssignments[self.player] or 0
        if curAura > 0 and not self.KnownAuras[curAura] then
            curAura = 0
            for i = 1, Values.MAX_AURAS do
                if self.KnownAuras[i] then
                    curAura = i
                    break
                end
            end
            self.AuraAssignments[self.player] = curAura
            MB.charDB.aura = curAura
        end

        self.KnownSeals = {}
        for i = 1, #Values.SealIDs do
            local sName = self.Seals[i]
            if sName and (Compat.IsSpellKnown(Values.SealIDs[i]) or book[sName] ~= nil) then
                self.KnownSeals[i] = true
            end
        end
        local curSeal = MB.charDB.seal or 11
        if not self.KnownSeals[curSeal] then
            if self.KnownSeals[11] then
                curSeal = 11
            else
                curSeal = 0
                for i = 1, #Values.SealIDs do
                    if self.KnownSeals[i] then
                        curSeal = i
                        break
                    end
                end
            end
            MB.charDB.seal = curSeal
        end

        for idx = 1, 2 do
            local ids = Values.CooldownSpellIDs[idx]
            local cdKnown, cdID = isAnyRankKnown(ids)
            if cdKnown and cdID then
                local start, dur = Compat.GetSpellCooldown(cdID)
                if start and start > 0 and dur and dur > 1.5 then
                    local rem = math_max(0, (start + dur) - _G.GetTime())
                    info.CooldownInfo[idx] = { start = start, duration = dur, remaining = rem }
                else
                    info.CooldownInfo[idx] = { start = 0, duration = 0, remaining = 0 }
                end
            end
        end

        self.symbols = Compat.GetItemCount(Values.SYMBOL_OF_KINGS_ID)
        info.symbols = self.symbols
        info.freeassign = MB.db.freeAssign == true
        self.AllPallys[self.player] = info
    else
        -- Non-Paladin alt buff resolution (all ranks via active spellbook + IsSpellKnown)
        self.AltPartyBuffs = {}
        self.AltSelfBuffs = {}
        local preset = Values.AltBuffs[self.playerClass]
        if preset then
            for _, entry in ipairs(preset.party or {}) do
                local knownSingle, sName, sIcon = resolveKnownCandidate(entry.single, book)
                local knownGroup, gName, gIcon = resolveKnownCandidate(entry.group, book)
                if knownSingle or knownGroup then
                    table_insert(self.AltPartyBuffs, {
                        label = entry.label,
                        single = sName or gName,
                        singleIcon = sIcon or gIcon,
                        group = knownGroup and gName or nil,
                        groupIcon = knownGroup and gIcon or nil,
                        dur = entry.dur or 1800,
                        manaOnly = entry.manaOnly == true,
                        autoDefault = entry.autoDefault == true,
                    })
                end
            end
            for _, sid in ipairs(preset.self or {}) do
                local knownSelf, n, ic = resolveKnownCandidate(sid, book)
                if knownSelf and n then
                    table_insert(self.AltSelfBuffs, { id = sid, name = n, icon = ic })
                end
            end
        end

        if #self.AltSelfBuffs > 0 and (not MB.charDB.altSelf or MB.charDB.altSelf > #self.AltSelfBuffs) then
            MB.charDB.altSelf = 1
        end

        -- Auto-assign primary party buff (MotW, Fortitude, Intellect) on first login
        if not MB.charDB.altDefaultsApplied and #self.AltPartyBuffs > 0 then
            local defIdx = nil
            for idx, pb in ipairs(self.AltPartyBuffs) do
                if pb.autoDefault then
                    defIdx = idx
                    break
                end
            end
            if defIdx then
                local isMana = self.AltPartyBuffs[defIdx].manaOnly
                for c = 1, Values.MAX_CLASSES do
                    if isMana and MB.db.smartBuffs and (c == 1 or c == 2) then
                        MB.charDB.altAssignments[c] = 0
                    else
                        MB.charDB.altAssignments[c] = defIdx
                    end
                end
            end
            MB.charDB.altDefaultsApplied = true
        end
    end
end

local function isUnitTank(unitid, raidIndex)
    if raidIndex and _G.GetRaidRosterInfo then
        local _, _, _, _, _, _, _, _, _, role = _G.GetRaidRosterInfo(raidIndex)
        if role == "MAINTANK" then
            return true
        end
    end
    if _G.UnitGroupRolesAssigned then
        local ok, r = pcall(_G.UnitGroupRolesAssigned, unitid)
        if ok and Compat.SafeValue(r) == "TANK" then
            return true
        end
    end
    return false
end

function State:UpdateRoster()
    self.roster = {}
    for i = 1, Values.MAX_CLASSES do
        self.classes[i] = {}
    end
    self.Leaders = {}

    local function addUnit(unitid, raidIndex)
        if not _G.UnitExists(unitid) then
            return
        end
        local name = Compat.GetUnitFullName(unitid)
        local _, classToken = _G.UnitClass(unitid)
        local classID = classToken and Values.ClassToID[classToken]
        if not name or not classID then
            return
        end

        local subgroup = 1
        local isLeader = false
        if raidIndex and _G.GetRaidRosterInfo then
            local _, rank, sg = _G.GetRaidRosterInfo(raidIndex)
            subgroup = sg or 1
            isLeader = (rank and rank >= 1) or false
        else
            isLeader = _G.UnitIsGroupLeader(unitid) == true
        end
        if isLeader then
            self.Leaders[name] = true
        end

        local unitObj = {
            unitid = unitid,
            name = name,
            shortName = Compat.ShortDisplayName(name),
            class = classToken,
            classID = classID,
            subgroup = subgroup,
            tank = isUnitTank(unitid, raidIndex),
            online = _G.UnitIsConnected(unitid) ~= false,
            dead = _G.UnitIsDeadOrGhost(unitid) == true,
        }
        table_insert(self.roster, unitObj)
        table_insert(self.classes[classID], unitObj)

        if classToken == "PALADIN" and self.AllPallys[name] then
            self.AllPallys[name].subgroup = subgroup
        end
    end

    if _G.IsInRaid() then
        for i = 1, 40 do
            addUnit("raid" .. i, i)
        end
    elseif _G.IsInGroup() then
        addUnit("player", nil)
        for i = 1, 4 do
            addUnit("party" .. i, nil)
        end
    else
        addUnit("player", nil)
    end

    for i = 1, Values.MAX_CLASSES do
        table_sort(self.classes[i], function(a, b)
            return a.name < b.name
        end)
    end
end

function State:ScanUnitBuffs(unitObj)
    if not unitObj or not unitObj.unitid or not unitObj.name then
        return {}, false
    end
    local aurasByName, isComplete = Compat.ScanUnitHelpfulAuras(unitObj.unitid)
    local mem = self.auraMemory[unitObj.name]
    if not mem then
        mem = {}
        self.auraMemory[unitObj.name] = mem
    end

    local now = _G.GetTime()
    for spellName, data in pairs(aurasByName) do
        mem[spellName] = {
            expire = data.expirationTime or 0,
            duration = data.duration or 0,
            permanent = (data.duration == 0 and data.expirationTime == 0),
        }
    end

    if isComplete then
        for cachedName in pairs(mem) do
            if not aurasByName[cachedName] then
                mem[cachedName] = nil
            end
        end
    else
        for cachedName, cached in pairs(mem) do
            if not cached.permanent and cached.expire > 0 and cached.expire <= now then
                mem[cachedName] = nil
            end
        end
    end

    return mem, isComplete
end

function State:GetAuraRemaining(unitObj, spellName)
    if not unitObj or not spellName or spellName == "" then
        return nil, false
    end
    local mem = self.auraMemory[unitObj.name]
    if not mem then
        return nil, false
    end
    local entry = mem[spellName]
    if not entry then
        return nil, false
    end
    if entry.permanent then
        return 9999, true
    end
    if entry.expire and entry.expire > 0 then
        local rem = entry.expire - _G.GetTime()
        if rem > 0 then
            return rem, false
        end
        return nil, false
    end
    return nil, false
end

function State:SetPendingCast(unitid, classID, spell1, spell2)
    local names = {}
    if spell1 and spell1 ~= "" then names[spell1] = true end
    if spell2 and spell2 ~= "" then names[spell2] = true end
    self.pendingCast = {
        at = _G.GetTime(),
        unitid = unitid,
        classID = classID,
        names = names,
    }
end

function State:NotePlayerSpellcast(spellID)
    if not spellID then
        return
    end
    local castName = Compat.GetSpellInfo(spellID)
    if not castName then
        return
    end

    local now = _G.GetTime()
    local playerMem = self.auraMemory[self.player]
    if not playerMem then
        playerMem = {}
        self.auraMemory[self.player] = playerMem
    end

    if self.isPaladin then
        -- Paladin Aura
        for i = 1, Values.MAX_AURAS do
            if self.Auras[i] == castName then
                for j = 1, Values.MAX_AURAS do
                    if self.Auras[j] then
                        playerMem[self.Auras[j]] = nil
                    end
                end
                playerMem[castName] = { expire = 0, duration = 0, permanent = true }
                return
            end
        end

        -- Righteous Fury
        if self.RFName and castName == self.RFName then
            playerMem[castName] = { expire = 0, duration = 0, permanent = true }
            return
        end

        -- Paladin Seal
        for i = 1, #Values.SealIDs do
            if self.Seals[i] == castName then
                for j = 1, #Values.SealIDs do
                    if self.Seals[j] then
                        playerMem[self.Seals[j]] = nil
                    end
                end
                playerMem[castName] = { expire = now + 30, duration = 30, permanent = false }
                return
            end
        end

        -- Blessings (Normal or Greater)
        local isNormal, isGreater = false, false
        for i = 1, 6 do
            if self.Spells[i] == castName then isNormal = true end
            if self.GSpells[i] == castName then isGreater = true end
        end
        if isNormal or isGreater then
            local pending = self.pendingCast
            if not pending or (now - pending.at) > 6 then
                return
            end
            self.pendingCast = nil
            local targets = {}
            if isGreater and pending.classID and self.classes[pending.classID] then
                targets = self.classes[pending.classID]
            elseif pending.unitid then
                local uName = Compat.GetUnitFullName(pending.unitid)
                if uName then
                    targets = { { name = uName } }
                end
            end
            for _, u in ipairs(targets) do
                local umem = self.auraMemory[u.name]
                if not umem then
                    umem = {}
                    self.auraMemory[u.name] = umem
                end
                for i = 1, 6 do
                    if self.Spells[i] then umem[self.Spells[i]] = nil end
                    if self.GSpells[i] then umem[self.GSpells[i]] = nil end
                end
                umem[castName] = {
                    expire = now + Values.BLESSING_DURATION,
                    duration = Values.BLESSING_DURATION,
                    permanent = false,
                }
                self.lastBuffedStamp[u.name] = now
            end
            return
        end
    else
        -- Non-Paladin alt buff cast memory
        for _, sb in ipairs(self.AltSelfBuffs) do
            if sb.name == castName then
                playerMem[castName] = { expire = now + 1800, duration = 1800, permanent = false }
                return
            end
        end
        for _, pb in ipairs(self.AltPartyBuffs) do
            if pb.single == castName or pb.group == castName then
                local pending = self.pendingCast
                if pending and (now - pending.at) <= 6 and pending.unitid then
                    local targets = (pb.group == castName) and self.roster or { { name = Compat.GetUnitFullName(pending.unitid) } }
                    for _, u in ipairs(targets) do
                        if u.name then
                            local umem = self.auraMemory[u.name] or {}
                            self.auraMemory[u.name] = umem
                            umem[castName] = { expire = now + pb.dur, duration = pb.dur, permanent = false }
                            self.lastBuffedStamp[u.name] = now
                        end
                    end
                end
                self.pendingCast = nil
                return
            end
        end
    end
end

function State:SmartFilterAllows(classID, blessingID)
    if blessingID == 0 or not MB.db.smartBuffs then
        return true
    end
    -- Skip Wisdom for Warrior (1) & Rogue (2)
    if (classID == 1 or classID == 2) and blessingID == 1 then
        return false
    end
    -- Skip Might for Priest (3), Mage (7), Warlock (8)
    if (classID == 3 or classID == 7 or classID == 8) and blessingID == 2 then
        return false
    end
    return true
end

function State:AltFilterAllows(classID, altBuffIdx)
    if altBuffIdx == 0 or not MB.db.smartBuffs then
        return true
    end
    local pb = self.AltPartyBuffs[altBuffIdx]
    if pb and pb.manaOnly and (classID == 1 or classID == 2) then
        return false
    end
    return true
end

function State:GetAssignedBlessing(classID, targetName)
    if self.isPaladin then
        local norm = self.NormalAssignments[self.player]
        if targetName and norm and norm[classID] and norm[classID][targetName] then
            return norm[classID][targetName], true
        end
        local byClass = self.Assignments[self.player]
        return (byClass and byClass[classID]) or 0, false
    else
        local altNorm = MB.charDB.altNormalAssignments
        if targetName and altNorm and altNorm[classID] and altNorm[classID][targetName] then
            local ov = altNorm[classID][targetName]
            if ov <= #self.AltPartyBuffs then
                return ov, true
            end
        end
        local idx = MB.charDB.altAssignments[classID] or 0
        if idx > #self.AltPartyBuffs then
            idx = 0
        end
        return idx, false
    end
end

function State:GetCastSpellForUnit(classID, unitObj, wantGreater)
    local bID = self:GetAssignedBlessing(classID, unitObj and unitObj.name)
    if bID == 0 then
        return nil, nil
    end

    if self.isPaladin then
        local myInfo = self.AllPallys[self.player]
        local bInfo = myInfo and myInfo[bID]
        if not bInfo then
            return nil, nil
        end
        if _G.IsInRaid() and not MB.db.salvInCombat and unitObj and unitObj.tank and bID == 4 then
            return nil, nil
        end
        local normalName = self.Spells[bID]
        local greaterName = bInfo.hasGreater and self.GSpells[bID] or nil
        if wantGreater and greaterName then
            return greaterName, bID
        end
        return normalName, bID
    else
        local pb = self.AltPartyBuffs[bID]
        if not pb then
            return nil, nil
        end
        if wantGreater and pb.group then
            return pb.group, bID
        end
        return pb.single, bID
    end
end

function State:GetUnitBuffRemaining(unitObj, classID)
    local bID, isOverride = self:GetAssignedBlessing(classID, unitObj.name)
    if bID == 0 then
        return nil, false, false, isOverride
    end

    if self.isPaladin then
        local nName = self.Spells[bID]
        local gName = self.GSpells[bID]
        local rem1, perm1 = self:GetAuraRemaining(unitObj, gName)
        local rem2, perm2 = self:GetAuraRemaining(unitObj, nName)
        if rem1 and (not rem2 or rem1 >= rem2) then
            return rem1, perm1, true, isOverride
        elseif rem2 then
            return rem2, perm2, true, isOverride
        end
        return nil, false, false, isOverride
    else
        local pb = self.AltPartyBuffs[bID]
        if not pb then
            return nil, false, false, false
        end
        local rem1, perm1 = pb.group and self:GetAuraRemaining(unitObj, pb.group) or nil, false
        local rem2, perm2 = self:GetAuraRemaining(unitObj, pb.single)
        if rem1 and (not rem2 or rem1 >= rem2) then
            return rem1, perm1, true, false
        elseif rem2 then
            return rem2, perm2, true, false
        end
        return nil, false, false, false
    end
end

function State:GetClassStatus(classID)
    local list = self.classes[classID] or {}
    local assigned = self:GetAssignedBlessing(classID, nil)
    local hasOverride = false
    if self.isPaladin then
        local norm = self.NormalAssignments[self.player]
        if norm and norm[classID] then
            for _ in pairs(norm[classID]) do
                hasOverride = true
                break
            end
        end
    else
        local altNorm = MB.charDB.altNormalAssignments
        if altNorm and altNorm[classID] then
            for _ in pairs(altNorm[classID]) do
                hasOverride = true
                break
            end
        end
    end

    local total, buffed = 0, 0
    local minRem = nil
    for _, u in ipairs(list) do
        self:ScanUnitBuffs(u)
        local uBuffID = self:GetAssignedBlessing(classID, u.name)
        if uBuffID > 0 and u.online and not u.dead then
            total = total + 1
            local rem = self:GetUnitBuffRemaining(u, classID)
            if rem then
                buffed = buffed + 1
                if not minRem or rem < minRem then
                    minRem = rem
                end
            end
        end
    end

    if assigned == 0 and not hasOverride then
        return 0, #list, nil, false, "none"
    elseif total == 0 then
        return 0, #list, nil, hasOverride, "none"
    elseif buffed == 0 then
        return buffed, total, nil, hasOverride, "missing"
    elseif buffed < total or (minRem and minRem < Values.REFRESH_THRESHOLD) then
        return buffed, total, minRem, hasOverride, "partial"
    else
        return buffed, total, minRem, hasOverride, "good"
    end
end

function State:PickTargetForClass(classID, wantGreater)
    local list = self.classes[classID] or {}
    local bestUnit, bestSpell, bestScore = nil, nil, 999999
    for _, u in ipairs(list) do
        if u.online and not u.dead then
            local spell = self:GetCastSpellForUnit(classID, u, wantGreater)
            if spell and Compat.IsSpellInRange(spell, u.unitid) then
                local rem = self:GetUnitBuffRemaining(u, classID)
                local score
                if not rem then
                    score = -100000 + (self.lastBuffedStamp[u.name] or 0) * 0.001
                elseif rem < Values.REFRESH_THRESHOLD then
                    score = rem
                else
                    -- Everyone buffed: prefer whoever was buffed longest ago for manual refresh
                    score = 50000 + (self.lastBuffedStamp[u.name] or rem)
                end
                if score < bestScore then
                    bestScore = score
                    bestUnit = u
                    bestSpell = spell
                end
            end
        end
    end
    return bestUnit, bestSpell
end

function State:PickAutoBuffTarget(wantGreater)
    local bestUnit, bestSpell, bestClass, bestScore = nil, nil, nil, 999999
    for classID = 1, Values.MAX_CLASSES do
        for _, u in ipairs(self.classes[classID]) do
            if u.online and not u.dead then
                local spell = self:GetCastSpellForUnit(classID, u, wantGreater)
                if spell and Compat.IsSpellInRange(spell, u.unitid) then
                    local rem = self:GetUnitBuffRemaining(u, classID)
                    if not rem or rem < Values.REFRESH_THRESHOLD then
                        local score = rem or -1
                        if score < bestScore then
                            bestScore = score
                            bestUnit = u
                            bestSpell = spell
                            bestClass = classID
                        end
                    end
                end
            end
        end
    end
    return bestUnit, bestSpell, bestClass
end

function State:CycleClassAssignment(classID, delta)
    if self.isPaladin then
        local myInfo = self.AllPallys[self.player]
        local cur = self.Assignments[self.player][classID] or 0
        local nextVal = cur
        for step = 1, 7 do
            local candidate = (cur + step * delta) % 7
            if candidate == 0 then
                nextVal = 0
                break
            elseif myInfo and myInfo[candidate] and self:SmartFilterAllows(classID, candidate) then
                nextVal = candidate
                break
            end
        end
        self.Assignments[self.player][classID] = nextVal
        MB.charDB.assignments[classID] = nextVal
        return nextVal
    else
        local maxIdx = #self.AltPartyBuffs
        if maxIdx == 0 then
            return 0
        end
        local cur = MB.charDB.altAssignments[classID] or 0
        local nextVal = 0
        for step = 1, maxIdx + 1 do
            local candidate = (cur + step * delta) % (maxIdx + 1)
            if candidate == 0 then
                nextVal = 0
                break
            elseif self:AltFilterAllows(classID, candidate) then
                nextVal = candidate
                break
            end
        end
        MB.charDB.altAssignments[classID] = nextVal
        return nextVal
    end
end

function State:CyclePlayerOverride(classID, targetName, delta)
    if not targetName then
        return 0
    end
    if self.isPaladin then
        local myInfo = self.AllPallys[self.player]
        local norm = self.NormalAssignments[self.player]
        norm[classID] = norm[classID] or {}
        local cur = norm[classID][targetName] or 0
        local nextVal = 0
        for step = 1, 7 do
            local candidate = (cur + step * delta) % 7
            if candidate == 0 then
                nextVal = 0
                break
            elseif myInfo and myInfo[candidate] then
                nextVal = candidate
                break
            end
        end
        if nextVal == 0 then
            norm[classID][targetName] = nil
        else
            norm[classID][targetName] = nextVal
        end
        return nextVal
    else
        local maxIdx = #self.AltPartyBuffs
        if maxIdx == 0 then
            return 0
        end
        MB.charDB.altNormalAssignments = MB.charDB.altNormalAssignments or {}
        MB.charDB.altNormalAssignments[classID] = MB.charDB.altNormalAssignments[classID] or {}
        local cur = MB.charDB.altNormalAssignments[classID][targetName] or 0
        local nextVal = (cur + delta) % (maxIdx + 1)
        if nextVal == 0 then
            MB.charDB.altNormalAssignments[classID][targetName] = nil
        else
            MB.charDB.altNormalAssignments[classID][targetName] = nextVal
        end
        return nextVal
    end
end

function State:GetSortedPaladins()
    local list = {}
    for pname in pairs(self.AllPallys) do
        table_insert(list, pname)
    end
    table_sort(list, function(a, b)
        return a < b
    end)
    return list
end

function State:IsBlessingTakenOnClass(classID, blessingID, ignorePally)
    if not blessingID or blessingID == 0 then
        return false
    end
    for pname, byClass in pairs(self.Assignments) do
        if pname ~= ignorePally and self.AllPallys[pname] and byClass[classID] == blessingID then
            return true
        end
    end
    return false
end

function State:CyclePaladinBlessing(pallyName, classID, delta, ignoreDuplicates)
    local pInfo = self.AllPallys[pallyName]
    if not pInfo then
        return 0
    end
    self.Assignments[pallyName] = self.Assignments[pallyName] or {}
    local cur = self.Assignments[pallyName][classID] or 0
    local nextVal = 0
    for step = 1, 7 do
        local cand = (cur + step * delta) % 7
        if cand == 0 then
            nextVal = 0
            break
        elseif pInfo[cand] and self:SmartFilterAllows(classID, cand) then
            if ignoreDuplicates or not self:IsBlessingTakenOnClass(classID, cand, pallyName) then
                nextVal = cand
                break
            end
        end
    end
    self.Assignments[pallyName][classID] = nextVal
    if pallyName == self.player then
        MB.charDB.assignments[classID] = nextVal
    end
    return nextVal
end

function State:SetPaladinMultiBlessing(pallyName, blessingID)
    self.Assignments[pallyName] = self.Assignments[pallyName] or {}
    for c = 1, Values.MAX_CLASSES do
        self.Assignments[pallyName][c] = blessingID
        if pallyName == self.player then
            MB.charDB.assignments[c] = blessingID
        end
    end
end

function State:CyclePaladinAura(pallyName, delta)
    local pInfo = self.AllPallys[pallyName]
    if not pInfo or not pInfo.AuraInfo then
        return 0
    end
    local cur = self.AuraAssignments[pallyName] or 0
    local nextAura = 0
    for step = 1, Values.MAX_AURAS + 1 do
        local cand = (cur + step * delta) % (Values.MAX_AURAS + 1)
        if cand == 0 then
            nextAura = 0
            break
        elseif pInfo.AuraInfo[cand] then
            nextAura = cand
            break
        end
    end
    self.AuraAssignments[pallyName] = nextAura
    if pallyName == self.player then
        MB.charDB.aura = nextAura
    end
    return nextAura
end

function State:AutoAssignAll()
    local controllable = {}
    for _, pname in ipairs(self:GetSortedPaladins()) do
        if MB.Sync:CanControl(pname) then
            table_insert(controllable, pname)
        end
    end
    if #controllable == 0 then
        return false
    end

    for _, pname in ipairs(controllable) do
        self.Assignments[pname] = {}
        for c = 1, Values.MAX_CLASSES do
            self.Assignments[pname][c] = 0
        end
        self.NormalAssignments[pname] = {}
        self.AuraAssignments[pname] = 0
    end

    local assignCount = {}
    local buffOwner = {}
    for _, pname in ipairs(controllable) do
        assignCount[pname] = 0
    end

    for classID = 1, Values.MAX_CLASSES do
        local usedOnClass = {}
        local prios = Values.AutoAssignPriorities[classID] or { 3, 2, 1, 6, 5 }
        for _, buffID in ipairs(prios) do
            if self:SmartFilterAllows(classID, buffID) then
                local chosen = nil
                local sticky = buffOwner[buffID]
                if sticky and not usedOnClass[sticky] and self.AllPallys[sticky] and self.AllPallys[sticky][buffID] then
                    chosen = sticky
                else
                    local bestRank = -1
                    local bestLoad = 999
                    for _, pname in ipairs(controllable) do
                        local bInfo = self.AllPallys[pname] and self.AllPallys[pname][buffID]
                        if bInfo and not usedOnClass[pname] then
                            local r = bInfo.rank or 1
                            local load = assignCount[pname] or 0
                            if r > bestRank or (r == bestRank and load < bestLoad) then
                                bestRank = r
                                bestLoad = load
                                chosen = pname
                            end
                        end
                    end
                end
                if chosen then
                    self.Assignments[chosen][classID] = buffID
                    usedOnClass[chosen] = true
                    assignCount[chosen] = (assignCount[chosen] or 0) + 1
                    if not buffOwner[buffID] then
                        buffOwner[buffID] = chosen
                    end
                end
            end
        end
    end

    -- Auto-assign Auras per subgroup
    local precedence = _G.IsInRaid() and { 1, 2, 3, 6, 4, 5, 7, 8 } or { 1, 3, 2, 4, 5, 6, 7, 8 }
    local subgroups = {}
    for _, pname in ipairs(controllable) do
        local sg = (self.AllPallys[pname] and self.AllPallys[pname].subgroup) or 1
        subgroups[sg] = subgroups[sg] or {}
        table_insert(subgroups[sg], pname)
    end
    for _, sgPallys in pairs(subgroups) do
        local usedPallys = {}
        for _, auraID in ipairs(precedence) do
            local bestPally, bestRank = nil, 0
            for _, pname in ipairs(sgPallys) do
                local aInfo = self.AllPallys[pname] and self.AllPallys[pname].AuraInfo and self.AllPallys[pname].AuraInfo[auraID]
                if not usedPallys[pname] and aInfo and (aInfo.rank or 0) > bestRank then
                    bestRank = aInfo.rank or 0
                    bestPally = pname
                end
            end
            if bestPally then
                self.AuraAssignments[bestPally] = auraID
                usedPallys[bestPally] = true
            end
        end
    end

    if self.isPaladin and self.Assignments[self.player] then
        for c = 1, Values.MAX_CLASSES do
            MB.charDB.assignments[c] = self.Assignments[self.player][c] or 0
        end
        MB.charDB.aura = self.AuraAssignments[self.player] or 0
    end
    return true
end
