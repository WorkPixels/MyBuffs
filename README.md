# 🛡️ MyBuffs — Smart Party & Raid Buffs + Two-Way PallyPower Sync

**MyBuffs** transforms World of Warcraft party and raid buffing (**WoW Forever `Interface: 16001`**, **Classic Era**, and modern clients) from tedious frame-hunting into a fast, color-coded **1-click HUD** paired with a **live-synced Multi-Paladin Assignment Matrix**—with full two-way **`PLPWR`** protocol compatibility with **PallyPower Forever**!

---

## 🤔 Why MyBuffs? (How It Changes the Base Game)

In the default World of Warcraft UI, keeping 60-minute Blessings, 30-second Seals, Paladin Auras, and class buffs active across a 5-man dungeon or 40-man raid means:
- 🔍 Hunting through party/raid frames to spot who is missing a buff or who just got resurrected.
- 💬 Whispering other Paladins before every pull so you don't overwrite each other's Blessings.
- ❓ Guessing remaining timers in combat when WoW Forever restricts ("secrets") unit auras.

**MyBuffs solves all of it** with a clean, movable HUD and a full raid-wide coordination matrix that works seamlessly alongside teammates using PallyPower.

---

## ✨ What You Experience In-Game

- **🏰 Raid Coordination in Seconds**: Step into a 20- or 40-player raid with multiple Paladins—even if the others are using **PallyPower Forever**! Type `/mb` (or click the HUD header), hit **Auto-Assign**, and watch Kings, Might, Wisdom, and subgroup Auras automatically distribute across all 9 classes and sync live to everyone's screen. Need your Warrior Main Tank to get a special single-target blessing? Click their name under the Warrior column to set a personal override in two clicks!
- **⚡ Effortless 1-Click & Keybound Buffing**: Glance at your HUD before a pull—rows glow **🟢 Green** when everyone is buffed, **🟡 Yellow** when someone is missing a buff or under 4 minutes, and **🔴 Red** when unbuffed. **Left-Click** a class row (or press your **Auto-Buff** hotkey) to cast Group/Greater buffs, or **Right-Click** to single-buff a teammate.
- **🛡️ Timers That Never Break in Combat**: On WoW Forever (`1.60+`), unit auras become restricted during combat and dungeon encounters. **MyBuffs** caches your last readable aura timers and tracks your own spellcasts so countdowns keep ticking smoothly through every boss fight.
- **🧙 Works on Your Alts Too**: Hop onto your **Druid, Priest, Mage, Warlock, Warrior, Shaman, or Hunter** and the HUD automatically scans all spellbook ranks to adapt to your class's buffs (*Mark/Gift of the Wild & Thorns*, *Fortitude/Spirit/Shadow Protection & Inner Fire*, *Arcane Intellect/Brilliance, Dampen/Amplify & Armors*, *Unending Breath, Detect Invisibility & Demon Armors*, *Shouts*, *Earth/Water/Lightning Shields*, and *Trueshot Aura & Aspects*)—while `/mb` still lets you inspect or Raid-Lead Paladin assignments!

---

## 🌟 Key Features

- 🤝 **Full Two-Way PallyPower (`PLPWR`) Sync**: Syncs class blessings (`ASSIGN`/`PASSIGN`/`MASSIGN`), per-player overrides (`NASSIGN` with `"First Last"` Forever surname support), Paladin Auras (`ASELF`/`AASSIGN`), Symbol of Kings counts (`SYMCOUNT`), live Lay on Hands & Divine Intervention cooldowns (`COOLDOWNS`), and `FREEASSIGN` permissions.
- 🎯 **Secure Click-to-Cast HUD & Hover Popouts**: Dedicated buttons for Paladin Aura, Righteous Fury + Seals (including Forever's **Seal of Fury**), Auto-Buff, and 9 Class rows with per-player hover flyouts. Automatically falls back to Normal Blessings when Greater Blessings aren't learned yet.
- 📊 **Multi-Paladin Assignment Matrix (`/mb`)**: Crisp grid showing every synced Paladin's spellbook ranks, Symbol of Kings counts, and live cooldown timers, with **Auto-Assign**, **Clear**, **Refresh**, **Report** (posts to Party/Raid chat), and **Free Assignment** controls.
- 🎛️ **Zero-Dependency Options Panel (`/mb options`)**: Customize HUD scale, Matrix scale, lock state, Solo/Party/Raid visibility, hover popouts, and Smart Buff filtering (automatically skips Wisdom on Warriors/Rogues and Might on pure casters).

---

## 🖱️ Quick Controls & ⌨️ Slash Commands

### HUD & Matrix Controls
- **Left-Click HUD Header**: Toggle Assignment Matrix (`/mb`)
- **Right-Click HUD Header**: Open Options (`/mb options`) | **Shift+Right-Click**: Lock/Unlock HUD
- **Left-Click Class Row**: Cast Group / Greater Blessing
- **Right-Click Class Row**: Cast Single / Normal Blessing
- **Mousewheel on Row / Aura / Seal**: Cycle assigned buff (`Shift+Wheel` on a class row assigns all 9 classes)
- **Mousewheel on Hover Player**: Set per-player Normal Blessing override (`Ctrl+Right-Click` clears)

### Slash Commands
| Command | Description |
| :--- | :--- |
| `/mb` or `/mb grid` | Toggle the Multi-Paladin Assignment Matrix |
| `/mb options` | Open the MyBuffs Options window |
| `/mb sync` | Broadcast `SELF` and request `REQ` sync from group |
| `/mb report` | Post current Paladin assignments to Party/Raid chat |
| `/mb allclasses` | Toggle showing all 9 class rows while solo |
| `/mb freeassign` | Toggle Free Assignment permission |
| `/mb lock` / `/mb unlock` | Lock or unlock the HUD position |
| `/mb scale <0.5-2.0>` | Set HUD scale |
| `/mb status` | Print your assignments and synced Paladins |
| `/mb clear` | Clear assignments |
| `/mb reset` | Reset HUD and Matrix positions & scales |

---

## 📦 Installation

1. Extract the `MyBuffs` folder into `World of Warcraft\_forever_\Interface\AddOns\MyBuffs`.
2. Restart World of Warcraft or `/reload`.
3. Type `/mb` to open the Assignment Matrix or `/mb options` to configure.

---

## 📄 License

MIT
