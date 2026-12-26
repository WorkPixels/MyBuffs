local addonName, MB = ...

local Values = {}
MB.Values = Values

local _G = _G

-- Keybinding header and labels for Bindings.xml
_G.BINDING_HEADER_MYBUFFS = "MyBuffs"
_G["BINDING_NAME_CLICK MyBuffsAutoBtn:LeftButton"] = "Auto Buff (Greater / Group)"
_G["BINDING_NAME_CLICK MyBuffsAutoBtn:RightButton"] = "Auto Buff (Normal / Single)"

Values.COMM_PREFIX = "PLPWR"
Values.MAX_CLASSES = 9
Values.MAX_AURAS_WIRE = 7 -- PallyPower Forever Classic wire format uses 7 aura slots
Values.MAX_AURAS = 8      -- Devotion..Crusader
Values.BLESSING_DURATION = 3600 -- 60 minutes on WoW Forever
Values.REFRESH_THRESHOLD = 240  -- 4 minutes remaining

Values.SYMBOL_OF_KINGS_ID = 21177
Values.RF_SPELL_ID = 25780

-- Exact PallyPower Forever 9-class slot mapping (Shaman in slot 9, no pets)
Values.ClassID = {
    [1] = "WARRIOR",
    [2] = "ROGUE",
    [3] = "PRIEST",
    [4] = "DRUID",
    [5] = "PALADIN",
    [6] = "HUNTER",
    [7] = "MAGE",
    [8] = "WARLOCK",
    [9] = "SHAMAN",
}

Values.ClassToID = {
    ["WARRIOR"] = 1,
    ["ROGUE"]   = 2,
    ["PRIEST"]  = 3,
    ["DRUID"]   = 4,
    ["PALADIN"] = 5,
    ["HUNTER"]  = 6,
    ["MAGE"]    = 7,
    ["WARLOCK"] = 8,
    ["SHAMAN"]  = 9,
}

Values.ClassNames = {
    [1] = "Warrior",
    [2] = "Rogue",
    [3] = "Priest",
    [4] = "Druid",
    [5] = "Paladin",
    [6] = "Hunter",
    [7] = "Mage",
    [8] = "Warlock",
    [9] = "Shaman",
}

Values.ClassIcons = {
    [1] = "Interface\\Icons\\ClassIcon_Warrior",
    [2] = "Interface\\Icons\\ClassIcon_Rogue",
    [3] = "Interface\\Icons\\ClassIcon_Priest",
    [4] = "Interface\\Icons\\ClassIcon_Druid",
    [5] = "Interface\\Icons\\ClassIcon_Paladin",
    [6] = "Interface\\Icons\\ClassIcon_Hunter",
    [7] = "Interface\\Icons\\ClassIcon_Mage",
    [8] = "Interface\\Icons\\ClassIcon_Warlock",
    [9] = "Interface\\Icons\\ClassIcon_Shaman",
}

Values.ClassColors = {
    WARRIOR = { 0.78, 0.61, 0.43 },
    ROGUE   = { 1.00, 0.96, 0.41 },
    PRIEST  = { 0.95, 0.95, 0.95 },
    DRUID   = { 1.00, 0.49, 0.04 },
    PALADIN = { 0.96, 0.55, 0.73 },
    HUNTER  = { 0.67, 0.83, 0.45 },
    MAGE    = { 0.25, 0.78, 0.92 },
    WARLOCK = { 0.58, 0.51, 0.79 },
    SHAMAN  = { 0.00, 0.44, 0.87 },
}

-- Blessing indices match PallyPower 1..6 (and 7 = Sacrifice for reference)
Values.BlessingIDs = {
    [1] = 19742, -- Blessing of Wisdom
    [2] = 19740, -- Blessing of Might
    [3] = 20217, -- Blessing of Kings
    [4] = 1038,  -- Blessing of Salvation
    [5] = 19977, -- Blessing of Light
    [6] = 20911, -- Blessing of Sanctuary
}

Values.GreaterBlessingIDs = {
    [1] = 25894, -- Greater Blessing of Wisdom
    [2] = 25782, -- Greater Blessing of Might
    [3] = 25898, -- Greater Blessing of Kings
    [4] = 25895, -- Greater Blessing of Salvation
    [5] = 25890, -- Greater Blessing of Light
    [6] = 25899, -- Greater Blessing of Sanctuary
}

Values.NormalBuffRanks = {
    [1] = { {7, 27142}, {6, 25290}, {5, 19854}, {4, 19853}, {3, 19852}, {2, 19850}, {1, 19742} },
    [2] = { {8, 27140}, {7, 25291}, {6, 19838}, {5, 19837}, {4, 19836}, {3, 19835}, {2, 19834}, {1, 19740} },
    [3] = { {1, 20217} },
    [4] = { {1, 1038} },
    [5] = { {4, 27144}, {3, 19979}, {2, 19978}, {1, 19977} },
    [6] = { {5, 27168}, {4, 20914}, {3, 20913}, {2, 20912}, {1, 20911} },
}

Values.GreaterBuffRanks = {
    [1] = { 27143, 25918, 25894 },
    [2] = { 27141, 25916, 25782 },
    [3] = { 25898 },
    [4] = { 25895 },
    [5] = { 27145, 25890 },
    [6] = { 27169, 25899 },
}

Values.BlessingGridIcons = {
    [1] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofWisdom",
    [2] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings",
    [3] = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings",
    [4] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSalvation",
    [5] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofLight",
    [6] = "Interface\\Icons\\Spell_Holy_GreaterBlessingofSanctuary",
}

Values.NormalBlessingIcons = {
    [1] = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
    [2] = "Interface\\Icons\\Spell_Holy_FistOfJustice",
    [3] = "Interface\\Icons\\Spell_Magic_MageArmor",
    [4] = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
    [5] = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02",
    [6] = "Interface\\Icons\\Spell_Nature_LightningShield",
}

Values.BlessingShortNames = {
    [0] = "None",
    [1] = "Wisdom",
    [2] = "Might",
    [3] = "Kings",
    [4] = "Salvation",
    [5] = "Light",
    [6] = "Sanctuary",
}

Values.AuraIDs = {
    [1] = 465,   -- Devotion Aura
    [2] = 7294,  -- Retribution Aura
    [3] = 19746, -- Concentration Aura
    [4] = 19876, -- Shadow Resistance Aura
    [5] = 19888, -- Frost Resistance Aura
    [6] = 19891, -- Fire Resistance Aura
    [7] = 20218, -- Sanctity Aura
    [8] = 32223, -- Crusader Aura
}

Values.AuraRanks = {
    [1] = { {8, 27149}, {7, 10293}, {6, 10292}, {5, 1032}, {4, 10291}, {3, 643}, {2, 10290}, {1, 465} },
    [2] = { {6, 27150}, {5, 10301}, {4, 10300}, {3, 10299}, {2, 10298}, {1, 7294} },
    [3] = { {1, 19746} },
    [4] = { {4, 27151}, {3, 19896}, {2, 19895}, {1, 19876} },
    [5] = { {4, 27152}, {3, 19898}, {2, 19897}, {1, 19888} },
    [6] = { {4, 27153}, {3, 19900}, {2, 19899}, {1, 19891} },
    [7] = { {1, 20218} },
    [8] = { {1, 32223} },
}

Values.AuraGridIcons = {
    [1] = "Interface\\Icons\\Spell_Holy_DevotionAura",
    [2] = "Interface\\Icons\\Spell_Holy_AuraOfLight",
    [3] = "Interface\\Icons\\Spell_Holy_MindSooth",
    [4] = "Interface\\Icons\\Spell_Shadow_SealOfKings",
    [5] = "Interface\\Icons\\Spell_Frost_WizardMark",
    [6] = "Interface\\Icons\\Spell_Fire_SealOfFire",
    [7] = "Interface\\Icons\\Spell_Holy_MindVision",
    [8] = "Interface\\Icons\\Spell_Holy_CrusaderAura",
}

Values.AURA_HEADER_ICON = "Interface\\Icons\\Spell_Holy_AuraMastery"

Values.CooldownIcons = {
    [1] = "Interface\\Icons\\Spell_Holy_LayOnHands",
    [2] = "Interface\\Icons\\Spell_Nature_TimeStop",
}

Values.AutoAssignPriorities = {
    [1] = { 3, 2, 6, 5 },    -- Warrior
    [2] = { 3, 2, 6, 5 },    -- Rogue
    [3] = { 3, 1, 6, 5 },    -- Priest
    [4] = { 3, 2, 1, 6, 5 }, -- Druid
    [5] = { 3, 2, 1, 6, 5 }, -- Paladin
    [6] = { 3, 2, 1, 6, 5 }, -- Hunter
    [7] = { 3, 1, 6, 5 },    -- Mage
    [8] = { 3, 1, 6, 5 },    -- Warlock
    [9] = { 3, 2, 1, 6, 5 }, -- Shaman
}

Values.SealIDs = {
    [1]  = 20164,   -- Seal of Justice
    [2]  = 20165,   -- Seal of Light
    [3]  = 20166,   -- Seal of Wisdom
    [4]  = 21084,   -- Seal of Righteousness
    [5]  = 21082,   -- Seal of the Crusader
    [6]  = 20375,   -- Seal of Command
    [7]  = 31801,   -- Seal of Vengeance
    [8]  = 31892,   -- Seal of Blood
    [9]  = 348700,  -- Seal of the Martyr
    [10] = 348704,  -- Seal of Corruption
    [11] = 1311656, -- Seal of Fury (Forever)
}

Values.CooldownSpellIDs = {
    [1] = { 48788, 27154, 10310, 2800, 633 }, -- Lay on Hands
    [2] = { 19752 },                          -- Divine Intervention
}

-- Non-Paladin alt buff support (personal + party buffs)
Values.AltBuffs = {
    DRUID = {
        party = {
            { single = 1126, group = 21849, label = "MotW",   dur = 1800, autoDefault = true },
            { single = 467,  group = nil,   label = "Thorns", dur = 600 },
        },
        self = { 16864 }, -- Omen of Clarity
    },
    PRIEST = {
        party = {
            { single = 1243,  group = 21562, label = "Fortitude",   dur = 1800, autoDefault = true },
            { single = 14752, group = 27681, label = "Spirit",      dur = 1800, manaOnly = true },
            { single = 976,   group = 27683, label = "Shadow Prot", dur = 600 },
        },
        self = { 588, 15473, 15286 }, -- Inner Fire, Shadowform, Vampiric Embrace
    },
    MAGE = {
        party = {
            { single = 1459, group = 23028, label = "Intellect", dur = 1800, autoDefault = true, manaOnly = true },
            { single = 604,  group = nil,   label = "Dampen",    dur = 600 },
            { single = 1008, group = nil,   label = "Amplify",   dur = 600 },
        },
        self = { 7302, 6117, 30482, 168 }, -- Ice Armor, Mage Armor, Molten Armor, Frost Armor
    },
    WARLOCK = {
        party = {
            { single = 5697,                  group = nil, label = "Breath", dur = 600 },
            { single = { 11743, 2970, 132 },  group = nil, label = "Invis",  dur = 600 },
        },
        self = { 28176, 706, 687 }, -- Fel Armor, Demon Armor, Demon Skin
    },
    WARRIOR = {
        party = {},
        self = { 6673, 469 }, -- Battle Shout, Commanding Shout
    },
    SHAMAN = {
        party = {
            { single = 974, group = nil, label = "Earth Shield", dur = 600 },
        },
        self = { { 24398, 33736, 52127 }, 324 }, -- Water Shield, Lightning Shield
    },
    HUNTER = {
        party = {},
        self = { 19506, 13165, 13159, 5118, 20043, 34074, 13163 }, -- Trueshot Aura, Hawk, Pack, Cheetah, Wild, Viper, Monkey
    },
}

Values.Defaults = {
    profile = {
        locked = false,
        scale = 1.0,
        configScale = 0.90,
        showSolo = true,
        showParty = true,
        showRaid = true,
        showPlayerPopouts = true,
        showAllClasses = false,
        smartBuffs = true,
        freeAssign = true,
        salvInCombat = false,
        anchor = { point = "CENTER", relativePoint = "CENTER", x = -260, y = 80 },
        matrixAnchor = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
        colors = {
            good     = { 0.05, 0.55, 0.12, 0.78 },
            partial  = { 0.75, 0.60, 0.05, 0.80 },
            missing  = { 0.72, 0.10, 0.10, 0.80 },
            none     = { 0.10, 0.10, 0.12, 0.75 },
            override = { 0.15, 0.45, 0.85, 0.85 },
        },
    },
    char = {
        rfEnabled = true,
        seal = 11,
        aura = 1,
        altSelf = 1,
        altDefaultsApplied = false,
        altAssignments = {},
        altNormalAssignments = {},
        assignments = {},
        normalAssignments = {},
    },
}
