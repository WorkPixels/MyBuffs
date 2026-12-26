local addonName, MB = ...

local Compat = {}
MB.Compat = Compat

local _G = _G
local type = type
local pcall = pcall
local pairs = pairs
local ipairs = ipairs
local tonumber = tonumber
local math_floor = math.floor
local string_format = string.format
local string_gsub = string.gsub
local strsplit = _G.strsplit

--- Returns nil if a value is marked secret by the WoW Forever (16001) client.
function Compat.SafeValue(val)
    if _G.issecretvalue and _G.issecretvalue(val) then
        return nil
    end
    return val
end

--- Validates a spell identifier before passing it to C_Spell (empty string or 0 errors on 16001).
function Compat.ValidSpell(s)
    local t = type(s)
    if t == "number" then
        return s > 0
    elseif t == "string" then
        return s ~= ""
    end
    return false
end

--- Wrapper around C_Spell.GetSpellInfo / legacy GetSpellInfo.
-- @return name, iconID, spellID
function Compat.GetSpellInfo(spell)
    if not Compat.ValidSpell(spell) then
        return nil
    end
    if _G.C_Spell and _G.C_Spell.GetSpellInfo then
        local ok, info = pcall(_G.C_Spell.GetSpellInfo, spell)
        if ok and type(info) == "table" then
            return Compat.SafeValue(info.name), Compat.SafeValue(info.iconID), Compat.SafeValue(info.spellID)
        end
    end
    if _G.GetSpellInfo then
        local ok, name, _, icon, _, _, _, spellID = pcall(_G.GetSpellInfo, spell)
        if ok then
            return Compat.SafeValue(name), Compat.SafeValue(icon), Compat.SafeValue(spellID)
        end
    end
    return nil
end

--- Wrapper around C_Spell.GetSpellSubtext / legacy GetSpellSubtext.
function Compat.GetSpellSubtext(spell)
    if not Compat.ValidSpell(spell) then
        return nil
    end
    if _G.C_Spell and _G.C_Spell.GetSpellSubtext then
        local ok, text = pcall(_G.C_Spell.GetSpellSubtext, spell)
        if ok then
            return Compat.SafeValue(text)
        end
    end
    if _G.GetSpellSubtext then
        local ok, text = pcall(_G.GetSpellSubtext, spell)
        if ok then
            return Compat.SafeValue(text)
        end
    end
    return nil
end

--- Wrapper around C_Spell.GetSpellCooldown / legacy GetSpellCooldown.
-- @return startTime, duration
function Compat.GetSpellCooldown(spell)
    if not Compat.ValidSpell(spell) then
        return 0, 0
    end
    if _G.C_Spell and _G.C_Spell.GetSpellCooldown then
        local ok, info = pcall(_G.C_Spell.GetSpellCooldown, spell)
        if ok and type(info) == "table" then
            return Compat.SafeValue(info.startTime) or 0, Compat.SafeValue(info.duration) or 0
        end
    end
    if _G.GetSpellCooldown then
        local ok, startTime, duration = pcall(_G.GetSpellCooldown, spell)
        if ok then
            return Compat.SafeValue(startTime) or 0, Compat.SafeValue(duration) or 0
        end
    end
    return 0, 0
end

--- Wrapper around C_SpellBook.IsSpellKnown / legacy IsSpellKnown.
function Compat.IsSpellKnown(spellID)
    if type(spellID) ~= "number" or spellID <= 0 then
        return false
    end
    if _G.C_SpellBook and _G.C_SpellBook.IsSpellKnown then
        local ok, known = pcall(_G.C_SpellBook.IsSpellKnown, spellID)
        return ok and Compat.SafeValue(known) == true
    end
    if _G.IsSpellKnown then
        local ok, known = pcall(_G.IsSpellKnown, spellID)
        return ok and Compat.SafeValue(known) == true
    end
    return false
end

--- Checks if a spell is in range of unit, falling back to UnitInRange/UnitIsVisible when nil.
function Compat.IsSpellInRange(spell, unit)
    if not unit or not _G.UnitExists(unit) then
        return false
    end
    if _G.UnitIsUnit and _G.UnitIsUnit(unit, "player") then
        return true
    end
    if Compat.ValidSpell(spell) then
        if _G.C_Spell and _G.C_Spell.IsSpellInRange then
            local ok, inRange = pcall(_G.C_Spell.IsSpellInRange, spell, unit)
            if ok then
                inRange = Compat.SafeValue(inRange)
                if inRange ~= nil then
                    return inRange == true
                end
            end
        end
        if _G.IsSpellInRange then
            local ok, inRange = pcall(_G.IsSpellInRange, spell, unit)
            if ok then
                inRange = Compat.SafeValue(inRange)
                if inRange == 1 or inRange == true then
                    return true
                elseif inRange == 0 or inRange == false then
                    return false
                end
            end
        end
    end
    if _G.UnitInRange then
        local ok, inRange, checked = pcall(_G.UnitInRange, unit)
        if ok then
            inRange = Compat.SafeValue(inRange)
            checked = Compat.SafeValue(checked)
            if checked == nil or checked == true then
                return inRange == true
            end
        end
    end
    if _G.CheckInteractDistance then
        local ok, near = pcall(_G.CheckInteractDistance, unit, 4)
        if ok and Compat.SafeValue(near) then
            return true
        end
    end
    return _G.UnitIsVisible(unit) == true
end

--- Wrapper around C_Item.GetItemCount / legacy GetItemCount.
function Compat.GetItemCount(itemID)
    if not itemID then
        return 0
    end
    if _G.C_Item and _G.C_Item.GetItemCount then
        local ok, count = pcall(_G.C_Item.GetItemCount, itemID)
        if ok then
            return Compat.SafeValue(count) or 0
        end
    end
    if _G.GetItemCount then
        local ok, count = pcall(_G.GetItemCount, itemID)
        if ok then
            return Compat.SafeValue(count) or 0
        end
    end
    return 0
end

--- Checks whether unit auras are currently marked secret by C_Secrets.
function Compat.AreUnitAurasSecret(unit)
    local C_Secrets = _G.C_Secrets
    if not C_Secrets or not C_Secrets.ShouldUnitAurasBeSecret then
        return false
    end
    local ok, secret = pcall(C_Secrets.ShouldUnitAurasBeSecret, unit)
    return ok and secret == true
end

--- Scans HELPFUL auras on unit safely.
-- @return aurasByName, isCompleteReadable
function Compat.ScanUnitHelpfulAuras(unit)
    local aurasByName = {}
    if not unit or not _G.UnitExists(unit) then
        return aurasByName, true
    end
    if Compat.AreUnitAurasSecret(unit) then
        return aurasByName, false
    end

    local hadSecret = false
    local C_UnitAuras = _G.C_UnitAuras
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
            if not ok then
                hadSecret = true
            elseif not aura then
                break
            else
                local name = Compat.SafeValue(aura.name)
                if not name then
                    hadSecret = true
                else
                    aurasByName[name] = {
                        name = name,
                        icon = Compat.SafeValue(aura.icon),
                        duration = Compat.SafeValue(aura.duration) or 0,
                        expirationTime = Compat.SafeValue(aura.expirationTime) or 0,
                        spellId = Compat.SafeValue(aura.spellId),
                        sourceUnit = Compat.SafeValue(aura.sourceUnit),
                    }
                end
            end
        end
        return aurasByName, not hadSecret
    end

    if _G.UnitAura then
        for i = 1, 40 do
            local ok, name, icon, _, _, duration, expirationTime, source, _, _, spellId = pcall(_G.UnitAura, unit, i, "HELPFUL")
            if not ok then
                hadSecret = true
                break
            end
            name = Compat.SafeValue(name)
            if not name then
                break
            end
            aurasByName[name] = {
                name = name,
                icon = Compat.SafeValue(icon),
                duration = Compat.SafeValue(duration) or 0,
                expirationTime = Compat.SafeValue(expirationTime) or 0,
                spellId = Compat.SafeValue(spellId),
                sourceUnit = Compat.SafeValue(source),
            }
        end
        return aurasByName, not hadSecret
    end

    return aurasByName, true
end

--- Returns canonical full character name (e.g. "First Last" on Forever).
function Compat.GetUnitFullName(unit)
    if not unit then
        return nil
    end
    local raw = (_G.GetUnitName and _G.GetUnitName(unit, true)) or _G.UnitName(unit)
    return Compat.SafeValue(raw)
end

--- Strips same-realm suffix and canonicalizes bare player name to full name.
function Compat.CleanRealm(name, ownPlayerFullName)
    if not name or name == "" then
        return nil
    end
    local shortPlayer = Compat.SafeValue(_G.UnitName("player"))
    if ownPlayerFullName and shortPlayer and name == shortPlayer then
        return ownPlayerFullName
    end
    if not strsplit then
        return name
    end
    local base, realm = strsplit("-", name, 2)
    if not realm or realm == "" then
        return base
    end
    local myRealm = _G.GetNormalizedRealmName and _G.GetNormalizedRealmName() or _G.GetRealmName()
    if myRealm and (realm == myRealm or realm == string_gsub(myRealm, "%s+", "")) then
        return base
    end
    return name
end

--- Compact display name for small buttons ("First" for "First Last").
function Compat.ShortDisplayName(fullName)
    if not fullName then
        return ""
    end
    local noRealm = fullName:match("^([^%-]+)") or fullName
    local first = noRealm:match("^(%S+)")
    return first or noRealm
end

--- Scans the player's active spellbook across all tabs/skill lines.
-- @return table keyed by localized spell name: { spellID, icon, maxRank }
function Compat.ScanPlayerSpellBook()
    local known = {}
    local PLAYER_BOOK = (_G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player)
        or _G.BOOKTYPE_SPELL
        or "spell"
    local CSB = _G.C_SpellBook
    local tabs = {}

    if CSB and CSB.GetNumSpellBookSkillLines and CSB.GetSpellBookSkillLineInfo then
        local ok, numLines = pcall(CSB.GetNumSpellBookSkillLines)
        if ok and numLines and numLines > 0 then
            for lineID = 1, numLines do
                local okInfo, info = pcall(CSB.GetSpellBookSkillLineInfo, lineID)
                if okInfo and info and info.numSpellBookItems and info.numSpellBookItems > 0 then
                    tabs[#tabs + 1] = {
                        offset = info.itemIndexOffset or info.itemOffset or 0,
                        numSpells = info.numSpellBookItems,
                    }
                end
            end
        end
    end

    if #tabs == 0 and CSB and CSB.GetSpellBookSkillLines then
        local ok, lines = pcall(CSB.GetSpellBookSkillLines)
        if ok and type(lines) == "table" then
            for _, lineID in ipairs(lines) do
                local okInfo, info = pcall(CSB.GetSpellBookSkillLineInfo, lineID)
                if okInfo and info and info.numSpellBookItems and info.numSpellBookItems > 0 then
                    tabs[#tabs + 1] = {
                        offset = info.itemIndexOffset or info.itemOffset or 0,
                        numSpells = info.numSpellBookItems,
                    }
                end
            end
        end
    end

    if #tabs == 0 and _G.GetNumSpellTabs and _G.GetSpellTabInfo then
        local okNum, numTabs = pcall(_G.GetNumSpellTabs)
        if okNum and numTabs and numTabs > 0 then
            for tab = 1, numTabs do
                local okTab, _, _, offset, numSpells = pcall(_G.GetSpellTabInfo, tab)
                if okTab and numSpells and numSpells > 0 then
                    tabs[#tabs + 1] = { offset = offset or 0, numSpells = numSpells }
                end
            end
        end
    end

    local futureEnum = _G.Enum and _G.Enum.SpellBookItemType and _G.Enum.SpellBookItemType.FutureSpell
    local flyoutEnum = _G.Enum and _G.Enum.SpellBookItemType and _G.Enum.SpellBookItemType.Flyout

    for _, tab in ipairs(tabs) do
        for slot = tab.offset + 1, tab.offset + tab.numSpells do
            local itemType, spellID, isPassive, isOffSpec, name, subtext, icon
            if CSB and CSB.GetSpellBookItemInfo then
                local okItem, info = pcall(CSB.GetSpellBookItemInfo, slot, PLAYER_BOOK)
                if okItem and type(info) == "table" then
                    itemType = Compat.SafeValue(info.itemType)
                    spellID = Compat.SafeValue(info.spellID or info.actionID)
                    isPassive = Compat.SafeValue(info.isPassive) == true
                    isOffSpec = Compat.SafeValue(info.isOffSpec) == true
                    name = Compat.SafeValue(info.name)
                    subtext = Compat.SafeValue(info.subName)
                    icon = Compat.SafeValue(info.iconID)
                end
            elseif _G.GetSpellBookItemInfo then
                local okItem, iType, id = pcall(_G.GetSpellBookItemInfo, slot, PLAYER_BOOK)
                if okItem and iType then
                    itemType = Compat.SafeValue(iType)
                    spellID = Compat.SafeValue(id)
                    isPassive = _G.IsPassiveSpell and (pcall(_G.IsPassiveSpell, slot, PLAYER_BOOK) and _G.IsPassiveSpell(slot, PLAYER_BOOK)) or false
                    if _G.GetSpellBookItemName then
                        local okN, n, s = pcall(_G.GetSpellBookItemName, slot, PLAYER_BOOK)
                        if okN then
                            name = Compat.SafeValue(n)
                            subtext = Compat.SafeValue(s)
                        end
                    end
                end
            end

            local skipType = (itemType == "FUTURESPELL") or (itemType == "FLYOUT")
                or (futureEnum and itemType == futureEnum)
                or (flyoutEnum and itemType == flyoutEnum)

            if name and name ~= "" and not skipType and not isPassive and not isOffSpec then
                if not subtext and spellID then
                    subtext = Compat.GetSpellSubtext(spellID)
                end
                local rank = (type(subtext) == "string" and tonumber(subtext:match("(%d+)"))) or 1
                if not icon and spellID then
                    local _, ic = Compat.GetSpellInfo(spellID)
                    icon = ic
                end
                local prev = known[name]
                if not prev or rank >= prev.maxRank then
                    known[name] = {
                        spellID = spellID,
                        icon = icon,
                        maxRank = rank,
                    }
                end
            end
        end
    end

    return known
end

--- Encodes/decodes Forever spaces in character names for NASSIGN wire protocol.
function Compat.WireName(name)
    if not name then
        return ""
    end
    return (string_gsub(name, " ", "_"))
end

function Compat.UnwireName(name)
    if not name then
        return ""
    end
    return (string_gsub(name, "_", " "))
end

--- Registers an addon message prefix via C_ChatInfo or legacy RegisterAddonMessagePrefix.
function Compat.RegisterPrefix(prefix)
    if _G.C_ChatInfo and _G.C_ChatInfo.RegisterAddonMessagePrefix then
        return pcall(_G.C_ChatInfo.RegisterAddonMessagePrefix, prefix)
    elseif _G.RegisterAddonMessagePrefix then
        return pcall(_G.RegisterAddonMessagePrefix, prefix)
    end
    return false
end

--- Sends an addon message via C_ChatInfo.SendAddonMessage or legacy SendAddonMessage.
function Compat.SendAddonMessage(prefix, msg, chatType, target)
    if _G.C_ChatInfo and _G.C_ChatInfo.SendAddonMessage then
        return pcall(_G.C_ChatInfo.SendAddonMessage, prefix, msg, chatType, target)
    elseif _G.SendAddonMessage then
        return pcall(_G.SendAddonMessage, prefix, msg, chatType, target)
    end
    return false
end

--- Creates a Frame with BackdropTemplate plus any extra templates.
function Compat.CreateBackdropFrame(frameType, name, parent, extraTemplates)
    local templates = {}
    if extraTemplates and extraTemplates ~= "" then
        templates[#templates + 1] = extraTemplates
    end
    if _G.BackdropTemplateMixin then
        templates[#templates + 1] = "BackdropTemplate"
    end
    local tpl = #templates > 0 and table.concat(templates, ",") or nil
    return _G.CreateFrame(frameType or "Frame", name, parent, tpl)
end

--- Formats remaining seconds cleanly for buff buttons.
function Compat.FormatTime(seconds)
    if not seconds or seconds <= 0 then
        return ""
    end
    if seconds >= 3600 then
        return string_format("%dh", math_floor(seconds / 3600 + 0.5))
    elseif seconds >= 60 then
        local m = math_floor(seconds / 60)
        local s = math_floor(seconds % 60)
        if m >= 10 then
            return string_format("%dm", m)
        end
        return string_format("%d:%02d", m, s)
    else
        return string_format("%ds", math_floor(seconds + 0.5))
    end
end
