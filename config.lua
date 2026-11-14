Lib47 = exports['ak47_lib']:GetLibObject()

Config = {}
Config.Locale = 'en'

-- Maximum number of jobs a player can hold in their list
-- When this limit is reached and a new job is acquired, the oldest added job is automatically evicted (FIFO)
Config.MaxJobs = 4

-- Should the unemployed job be exempted from consuming one of the MaxJobs slots?
Config.IgnoreUnemployed = true
Config.UnemployedJobName = 'unemployed'

-- Default job and grade assigned if a player leaves their current active job
Config.DefaultJob = 'unemployed'
Config.DefaultGrade = 0

-- Cooldown in seconds between job switches (0 to disable)
Config.SwitchCooldown = 5

-- Allow players to quit/leave jobs themselves from the UI
Config.AllowLeaveJob = true

-- Keybind and Commands
Config.Command = 'jobs'
Config.Keybind = 'J' -- Set to false or nil if you do not want a default keybind
Config.AdminCommand = 'jobadmin'

-- Admin permissions setup (Evaluated by Lib47.HasPermission)
Admin = {}
Admin.WithAce = false
Admin.WithLicense = {
    ['license:xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'] = true,
}
Admin.WithIdentifier = {
    ['xxxxxxxx'] = true,
}
Admin.WithGroup = {
    ['superadmin'] = true,
    ['god'] = true,
    ['admin'] = true,
}
