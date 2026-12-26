# MyBuffs

**MyBuffs** is a lightweight, zero-dependency World of Warcraft party & raid buff assistant built for **WoW Forever (`Interface: 16001`)** with full two-way **`PLPWR`** protocol synchronization compatible with **PallyPower Forever**.

---

## Features

- **Two-Way PallyPower Sync (`PLPWR`)**:
  - Seamlessly syncs class blessing assignments, per-player Normal Blessing overrides (`NASSIGN`), Aura assignments (`ASELF`/`AASSIGN`), Symbol of Kings counts (`SYMCOUNT`), Lay on Hands / Divine Intervention cooldowns (`COOLDOWNS`), and `FREEASSIGN` permissions with other Paladins running PallyPower.
  - Supports WoW Forever `"First Last"` character surnames, 9-class layout (Shaman in slot 9), 60-minute blessing durations, and Seal of Fury (`1311656`).
- **Secure Click-to-Cast Buff HUD**:
  - Movable, scalable HUD with **Aura/Self-Buff**, **Righteous Fury & Seal**, **Auto-Buff** (bindable in Keybindings -> MyBuffs), and **9 Class** rows.
  - **Left-Click** casts Greater Blessing (automatically falling back to Normal Blessing if Greater isn't learned yet); **Right-Click** casts Normal single-target Blessing on the member needing it most.
  - **Per-Player Hover Popouts** to buff or override individual raid/party members.
- **Combat Secret-Aura Timer Memory**:
  - Caches last-readable aura expirations and tracks your own `UNIT_SPELLCAST_SUCCEEDED` casts so buff bars stay green and timers keep counting down even when Forever hides aura names in combat or dungeons.
- **Multi-Paladin Assignment Matrix (`/mb`)**:
  - Full raid/party assignment grid showing all synced Paladins, their Blessing & Aura ranks, Symbol of Kings counts, and live LoH/DI cooldowns.
  - Includes **Auto-Assign**, **Clear**, **Refresh**, **Report** to party/raid chat, **Free Assignment** toggle, and click-a-player Normal Blessing override menu.
- **Non-Paladin Alt Support**:
  - Automatically switches to a personal + party buff HUD for Priest, Mage, Druid, Warlock, Warrior, and Shaman characters.
- **Standalone Options Window (`/mb options`)**:
  - Configure HUD/Matrix scale, lock state, solo/party/raid visibility, hover popouts, smart buff filtering, and Free Assignment.

---

## Controls & Slash Commands

### HUD Controls
- **Left-Click Header**: Open/close the Assignment Matrix (`/mb`)
- **Right-Click Header**: Open Options (`/mb options`) | **Shift+Right-Click**: Lock/Unlock HUD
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

## Installation

1. Extract the `MyBuffs` folder into `World of Warcraft\_forever_\Interface\AddOns\MyBuffs`.
2. Restart World of Warcraft or `/reload`.
3. Type `/mb` to open the Assignment Matrix or `/mb options` to configure.

---

## License

MIT
