# AK47 MultiJob

[![Discord](https://img.shields.io/badge/Discord-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/menanak47)
[![Support](https://img.shields.io/badge/Support-Community-blue?style=flat-square)](https://discord.gg/menanak47)

High-performance, modern MultiJob Career & Employment Management system for FiveM. Features seamless cross-framework support for **ESX**, **QBCore**, and **Qbox**, automated FIFO job slot preservation and eviction, framework-integrated on-duty toggles, civilian reset mode, an in-UI administrative player inspection suite, procedural Web Audio effects, and an acrylic glassmorphic bottom-docked NUI drawer.

---

<p align="center">
  <img width="320" alt="multijob 1" src="https://github.com/user-attachments/assets/4e87cb16-e19d-449f-81b9-59de62d80c2a" />
  <img width="320" alt="multijob 2" src="https://github.com/user-attachments/assets/14efa08c-2131-4b27-98db-f69433a1e129" />
  <img width="320" alt="multijob 3" src="https://github.com/user-attachments/assets/95ae6e3e-3ad5-49ca-813b-1d3a9fe52308" />
</p>
<img width="1920" height="1080" alt="multijob 4" src="https://github.com/user-attachments/assets/a5f45ba6-65f3-4f3f-8693-fead0bb70243" />


## ⚡ Features

- **Cross-Framework Unified Engine:** Native support for **ESX**, **QBCore**, and **Qbox** powered by `ak47_lib` with zero framework-specific rewriting required.
- **Modern Bottom-Docked NUI Drawer:** Clean, dark acrylic glassmorphic interface styled after `ak47_timesync`. Features smooth vertical slide animations from the bottom boundary and zero outer window overflow.
- **Procedural Web Audio API Soundscape:** Ultra-lightweight synthesized click, tab switch, and action sounds generated via the Web Audio API without bulky `.mp3` or `.ogg` audio files.
- **FIFO Auto-Save & Slot Eviction:**
  - Seamlessly captures external framework `SetJob` events (e.g. boss menus, society management, civilian job centers, admin commands).
  - Automatically preserves newly acquired jobs and updates rank changes.
  - Automatically evicts the oldest saved employment (FIFO) when `Config.MaxJobs` is reached.
- **Framework Duty Toggle:** Direct client and server integration with framework duty systems (`esx:setJob`, `QBCore:Client:SetDuty`, `qbx_core:SetDuty`) with live on-screen status pills and notifications.
- **Civilian / Go Unemployed Mode:** Allows players to reset their active role to civilian/unemployed without losing their saved careers. The civilian role is exempted from consuming maximum job slots (`Config.IgnoreUnemployed`).
- **Single-Source Job Display:** Intelligently separates active careers from inactive employments, eliminating redundant "Switch Job" cards and ensuring 100% accurate slot usage metrics (`X / Max`).
- **In-UI Administrative Suite:**
  - Fast, searchable online player selector with windowed rendering slices (optimized for 200+ OneSync servers).
  - Inspect target players' active roles and saved careers with live salary and rank readouts.
  - Dynamically assign any framework job and grade fetched live via `Lib47.GetJobs()`.
  - Delete or revoke jobs with single-click confirmation.
- **Native Lua Locale System:** Uses the shared Lua table translation architecture (`Locales['en'] = { ... }` and `_U(...)`) matching `ak47_timesync`, with live parameter interpolation (`%s`, `%d`) across server, client, and React NUI.
- **Automated Database Setup:** Built-in `MySQL.ready` listener provisions the `ak47_multijob` schema on startup without requiring manual SQL file imports.
- **Ultra Low Resmon:** `0.00ms` idle client execution.

---

## 📦 Dependencies & Installation

1. Ensure **`ak47_lib`** and **`oxmysql`** are installed and started before this resource.
2. Place `ak47_multijob` into your server's `resources` directory.
3. Add to your `server.cfg`:
```cfg
ensure oxmysql
ensure ak47_lib
ensure ak47_multijob
```
*<img width="397" height="675" alt="multijob 3" src="https://github.com/user-attachments/assets/a1f223c3-863b-48c3-a9be-a24d45f3d99b" />
Note: Database tables are automatically provisioned on startup.*

---

## 🔑 Permissions Setup

Configure admin access in `config.lua`:

```lua
Admin = {}
Admin.WithAce = false                   -- Use FiveM Ace permissions
Admin.WithLicense = {
    ['license:xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'] = true,
}
Admin.WithIdentifier = {
    ['fivem:xxxxxxxx'] = true,
}
Admin.WithGroup = {
    ['superadmin'] = true,
    ['god'] = true,
    ['admin'] = true,
}
```

---

## 🎮 Chat Commands & Keybinds

| Command | Keybind | Arguments | Description |
| :--- | :--- | :--- | :--- |
| `/jobs` | `J` (Configurable) | None | Open the MultiJob Career Management drawer |
| `/jobadmin` | None | None | Open directly to the Administrative Management view (Admins only) |

---

## ⚙️ Configuration Reference

Key options available in `config.lua`:

```lua
Config = {}
Config.Locale = 'en'              -- Active locale file (locales/en.lua)

-- Maximum number of jobs a player can hold simultaneously
-- Evicts the oldest job (FIFO) if a new job is added beyond this limit
Config.MaxJobs = 4

-- Should unemployed status be exempted from consuming a slot?
Config.IgnoreUnemployed = true
Config.UnemployedJobName = 'unemployed'

-- Default job and grade assigned if a player quits their only active job
Config.DefaultJob = 'unemployed'
Config.DefaultGrade = 0

-- Cooldown in seconds between job switches (0 to disable)
Config.SwitchCooldown = 5

-- Allow players to quit/leave jobs themselves from the UI
Config.AllowLeaveJob = true

-- Keybind and Commands
Config.Command = 'jobs'
Config.Keybind = 'J'             -- Set to false or nil to disable default keymapping
Config.AdminCommand = 'jobadmin'
```

---

## 🛠️ API & Exports Reference

### Server-Side Exports

```lua
-- Get all saved jobs for a player (returns enriched table of jobs with grades and salaries)
local jobs = exports['ak47_multijob']:GetPlayerJobs(source)

-- Check if a player holds a specific job in their saved slots
local hasMechanic = exports['ak47_multijob']:HasJob(source, 'mechanic')

-- Get total number of saved jobs held by a player
local count = exports['ak47_multijob']:GetJobCount(source)

-- Save a job to a player's multijob profile
exports['ak47_multijob']:AddJob(source, 'mechanic', 2)

-- Remove a specific job from a player's profile
exports['ak47_multijob']:RemoveJob(source, 'mechanic')
```

### Client-Side Exports

```lua
-- Open the MultiJob drawer (optional boolean: startInAdmin)
exports['ak47_multijob']:OpenUI(false)

-- Close the MultiJob drawer
exports['ak47_multijob']:CloseUI()

-- Toggle drawer visibility
exports['ak47_multijob']:ToggleUI()

-- Check if UI is currently open
local isOpen = exports['ak47_multijob']:IsOpen()
```

---

## 📄 License & Credits

- Developed by **MenanAk47**
- **Support & Discord:** [discord.gg/menanak47](https://discord.gg/menanak47)
