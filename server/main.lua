local isSwitching = {}
local switchCooldowns = {}
local playerDutyState = {}

-- Auto Database Setup
MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `ak47_multijob` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `identifier` VARCHAR(64) NOT NULL,
            `job` VARCHAR(50) NOT NULL,
            `grade` INT NOT NULL DEFAULT 0,
            `is_active` TINYINT(1) NOT NULL DEFAULT 0,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            UNIQUE KEY `uk_player_job` (`identifier`, `job`),
            INDEX `idx_identifier` (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]])
end)

local function IsAdmin(source)
    local src = tonumber(source) or 0
    if src == 0 then return true end
    if Lib47 and Lib47.HasPermission and Lib47.HasPermission(src, Admin) then return true end
    return IsPlayerAceAllowed(src, 'command') or IsPlayerAceAllowed(src, 'admin')
end

local function EnrichJobData(rawJobs, frameworkJobs)
    frameworkJobs = frameworkJobs or Lib47.GetJobs() or {}
    local enriched = {}

    for _, j in ipairs(rawJobs) do
        local jobName = j.job
        local gradeLevel = tonumber(j.grade) or 0
        local fJob = frameworkJobs[jobName]

        local jobLabel = fJob and fJob.label or jobName
        local gradeLabel = tostring(gradeLevel)
        local salary = 0

        if fJob and fJob.grades and fJob.grades[tostring(gradeLevel)] then
            local gInfo = fJob.grades[tostring(gradeLevel)]
            gradeLabel = gInfo.name or gInfo.label or tostring(gradeLevel)
            salary = gInfo.payment or gInfo.salary or 0
        end

        table.insert(enriched, {
            id = j.id,
            name = jobName,
            label = jobLabel,
            grade = gradeLevel,
            gradeLabel = gradeLabel,
            salary = salary,
            isActive = (j.is_active == 1 or j.is_active == true),
            createdAt = j.created_at,
        })
    end

    return enriched
end

local function SyncJobToDatabase(source, jobName, gradeLevel)
    if not source or not jobName then return end
    if Config.IgnoreUnemployed and jobName == Config.UnemployedJobName then return end

    local identifier = Lib47.GetIdentifier(source)
    if not identifier then return end
    gradeLevel = tonumber(gradeLevel) or 0

    CreateThread(function()
        local existing = MySQL.query.await('SELECT id FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
        if existing and existing[1] then
            MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
            MySQL.update.await('UPDATE ak47_multijob SET grade = ?, is_active = 1 WHERE id = ?', { gradeLevel, existing[1].id })
        else
            local jobs = MySQL.query.await('SELECT id FROM ak47_multijob WHERE identifier = ? ORDER BY created_at ASC', { identifier }) or {}
            if #jobs >= Config.MaxJobs then
                MySQL.update.await('DELETE FROM ak47_multijob WHERE id = ?', { jobs[1].id })
            end
            MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
            MySQL.insert.await('INSERT INTO ak47_multijob (identifier, job, grade, is_active) VALUES (?, ?, ?, 1)', {
                identifier, jobName, gradeLevel
            })
        end
    end)
end

-- External framework event hooks
AddEventHandler('esx:setJob', function(source, job)
    if not source or isSwitching[source] then return end
    local jName = type(job) == 'table' and job.name or job
    local jGrade = type(job) == 'table' and (job.grade or (job.grade_level and job.grade_level) or 0) or 0
    SyncJobToDatabase(source, jName, jGrade)
end)

AddEventHandler('QBCore:Server:OnJobUpdate', function(source, job)
    if not source or isSwitching[source] then return end
    local jName = type(job) == 'table' and job.name or job
    local jGrade = type(job) == 'table' and (job.grade and job.grade.level or 0) or 0
    SyncJobToDatabase(source, jName, jGrade)
end)

RegisterNetEvent('ak47_multijob:server:playerLoaded', function()
    local src = source
    SetTimeout(1000, function()
        local currentJob = Lib47.GetJob(src)
        if currentJob and currentJob.name then
            local grade = currentJob.grade and currentJob.grade.level or 0
            SyncJobToDatabase(src, currentJob.name, grade)
        end
    end)
end)

-- ====================================================================
-- CALLBACKS
-- ====================================================================

Lib47.Callback.Register('ak47_multijob:getJobsData', function(source)
    local identifier = Lib47.GetIdentifier(source)
    if not identifier then return nil end

    local currentJob = Lib47.GetJob(source) or {}
    if playerDutyState[identifier] ~= nil then
        currentJob.onduty = playerDutyState[identifier]
        currentJob.onDuty = playerDutyState[identifier]
    end

    local frameworkJobs = Lib47.GetJobs() or {}
    local rawJobs = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}
    local admin = IsAdmin(source)

    return {
        activeJob = currentJob,
        savedJobs = EnrichJobData(rawJobs, frameworkJobs),
        maxJobs = Config.MaxJobs,
        allowLeave = Config.AllowLeaveJob,
        isAdmin = admin,
        allJobs = admin and frameworkJobs or nil,
        cooldown = Config.SwitchCooldown,
        playerName = Lib47.GetName and Lib47.GetName(source) or GetPlayerName(source),
        playerId = source,
    }
end)

Lib47.Callback.Register('ak47_multijob:switchJob', function(source, targetJob, targetGrade)
    local src = source
    local identifier = Lib47.GetIdentifier(src)
    if not identifier then return { success = false, message = "Identifier missing" } end

    local now = os.time()
    if switchCooldowns[src] and (now - switchCooldowns[src]) < (Config.SwitchCooldown or 0) then
        local remaining = (Config.SwitchCooldown or 0) - (now - switchCooldowns[src])
        return { success = false, message = _U('notify_cooldown', remaining) }
    end

    local record = MySQL.query.await('SELECT id, grade FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, targetJob })
    if not record or #record == 0 then
        return { success = false, message = _U('notify_job_not_found') }
    end

    local actualGrade = tonumber(record[1].grade) or 0

    isSwitching[src] = true
    MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
    MySQL.update.await('UPDATE ak47_multijob SET is_active = 1 WHERE id = ?', { record[1].id })
    Lib47.SetJob(src, targetJob, actualGrade)
    isSwitching[src] = false

    -- Reset duty to true upon switching into a job
    playerDutyState[identifier] = true
    switchCooldowns[src] = now
    local updatedJob = Lib47.GetJob(src) or {}
    updatedJob.onduty = true
    updatedJob.onDuty = true

    local frameworkJobs = Lib47.GetJobs() or {}
    local rawJobs = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}

    return {
        success = true,
        activeJob = updatedJob,
        savedJobs = EnrichJobData(rawJobs, frameworkJobs),
        message = _U('notify_switched', updatedJob.label or targetJob, updatedJob.grade and updatedJob.grade.name or actualGrade)
    }
end)

Lib47.Callback.Register('ak47_multijob:leaveJob', function(source, targetJob)
    local src = source
    if not Config.AllowLeaveJob then return { success = false } end

    local identifier = Lib47.GetIdentifier(src)
    if not identifier then return { success = false } end

    local currentJob = Lib47.GetJob(src)
    local isActive = (currentJob and currentJob.name == targetJob)

    MySQL.update.await('DELETE FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, targetJob })

    if isActive then
        isSwitching[src] = true
        Lib47.SetJob(src, Config.DefaultJob, Config.DefaultGrade)
        isSwitching[src] = false
        playerDutyState[identifier] = false
    end

    local updatedJob = Lib47.GetJob(src) or {}
    local frameworkJobs = Lib47.GetJobs() or {}
    local rawJobs = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}

    return {
        success = true,
        activeJob = updatedJob,
        savedJobs = EnrichJobData(rawJobs, frameworkJobs),
        message = _U('notify_left_job', targetJob)
    }
end)

-- Duty Toggle Handler with full ESX, QBCore, and Qbox support
Lib47.Callback.Register('ak47_multijob:toggleDuty', function(source)
    local src = source
    local identifier = Lib47.GetIdentifier(src)
    local player = Lib47.GetPlayer(src)
    if not player or not identifier then return { success = false } end

    local currentJob = Lib47.GetJob(src) or {}
    if not currentJob.name or currentJob.name == Config.UnemployedJobName then
        return { success = false, message = _U('notify_cannot_toggle_unemployed') }
    end

    local currentDuty = playerDutyState[identifier]
    if currentDuty == nil then
        currentDuty = currentJob.onduty ~= false
    end
    local newDuty = not currentDuty
    playerDutyState[identifier] = newDuty

    if Lib47.Framework == 'qb' or Lib47.Framework == 'qbx' then
        if player.Functions and player.Functions.SetJobDuty then
            player.Functions.SetJobDuty(newDuty)
            TriggerClientEvent('QBCore:Client:SetDuty', src, newDuty)
        elseif exports['qbx_core'] and exports['qbx_core'].SetDuty then
            exports['qbx_core']:SetDuty(src, newDuty)
        end
    elseif Lib47.Framework == 'esx' then
        if player.setJobDuty then
            player.setJobDuty(newDuty)
        end
        if player.job then
            player.job.onduty = newDuty
            player.job.onDuty = newDuty
        end
        TriggerClientEvent('esx:setJob', src, player.job)
    end

    local updatedJob = Lib47.GetJob(src) or {}
    updatedJob.onduty = newDuty
    updatedJob.onDuty = newDuty

    return {
        success = true,
        activeJob = updatedJob,
        onDuty = newDuty,
        message = newDuty and _U('notify_duty_on') or _U('notify_duty_off')
    }
end)

Lib47.Callback.Register('ak47_multijob:setUnemployed', function(source)
    local src = source
    local identifier = Lib47.GetIdentifier(src)
    if not identifier then return { success = false } end

    local currentJob = Lib47.GetJob(src)
    if currentJob and currentJob.name == Config.UnemployedJobName then
        return { success = false, message = _U('notify_already_unemployed') }
    end

    isSwitching[src] = true
    MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
    Lib47.SetJob(src, Config.DefaultJob or Config.UnemployedJobName, Config.DefaultGrade or 0)
    isSwitching[src] = false

    playerDutyState[identifier] = false
    local updatedJob = Lib47.GetJob(src) or {}
    updatedJob.onduty = false
    updatedJob.onDuty = false

    local frameworkJobs = Lib47.GetJobs() or {}
    local rawJobs = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}

    return {
        success = true,
        activeJob = updatedJob,
        savedJobs = EnrichJobData(rawJobs, frameworkJobs),
        message = _U('notify_set_unemployed')
    }
end)

-- Admin Callbacks
Lib47.Callback.Register('ak47_multijob:admin:getOnlinePlayers', function(source)
    if not IsAdmin(source) then return {} end
    local list = {}
    for _, pid in ipairs(GetPlayers()) do
        local id = tonumber(pid)
        if id then
            local currentJob = Lib47.GetJob(id) or {}
            table.insert(list, {
                id = id,
                name = Lib47.GetCharacterName and Lib47.GetCharacterName(id) or GetPlayerName(id),
                steamName = GetPlayerName(id),
                activeJob = currentJob.label or currentJob.name or 'Unemployed',
                activeGrade = currentJob.grade and currentJob.grade.name or '',
            })
        end
    end
    return list
end)

Lib47.Callback.Register('ak47_multijob:admin:getPlayerJobs', function(source, targetId)
    if not IsAdmin(source) then return nil end
    local targetSrc = tonumber(targetId)
    if not targetSrc then return nil end

    local identifier = Lib47.GetIdentifier(targetSrc)
    if not identifier then return nil end

    local rawJobs = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}
    return {
        targetId = targetSrc,
        targetName = Lib47.GetCharacterName and Lib47.GetCharacterName(targetSrc) or GetPlayerName(targetSrc),
        activeJob = Lib47.GetJob(targetSrc) or {},
        savedJobs = EnrichJobData(rawJobs, Lib47.GetJobs() or {}),
    }
end)

Lib47.Callback.Register('ak47_multijob:admin:assignJob', function(source, data)
    if not IsAdmin(source) then return { success = false, message = _U('notify_no_permission') } end

    local targetSrc = tonumber(data.targetId)
    local jobName = tostring(data.job)
    local gradeLevel = tonumber(data.grade) or 0
    local setActive = data.setActive == true

    local identifier = Lib47.GetIdentifier(targetSrc)
    if not identifier then return { success = false, message = "Target offline" } end

    CreateThread(function()
        local existing = MySQL.query.await('SELECT id FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
        if existing and existing[1] then
            MySQL.update.await('UPDATE ak47_multijob SET grade = ? WHERE id = ?', { gradeLevel, existing[1].id })
        else
            MySQL.insert.await('INSERT INTO ak47_multijob (identifier, job, grade, is_active) VALUES (?, ?, ?, 0)', {
                identifier, jobName, gradeLevel
            })
        end

        if setActive then
            isSwitching[targetSrc] = true
            MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
            MySQL.update.await('UPDATE ak47_multijob SET is_active = 1 WHERE identifier = ? AND job = ?', { identifier, jobName })
            Lib47.SetJob(targetSrc, jobName, gradeLevel)
            isSwitching[targetSrc] = false
            playerDutyState[identifier] = true
        end
    end)

    return { success = true, message = _U('notify_admin_assigned', jobName, targetSrc) }
end)

Lib47.Callback.Register('ak47_multijob:admin:removeJob', function(source, data)
    if not IsAdmin(source) then return { success = false, message = _U('notify_no_permission') } end

    local targetSrc = tonumber(data.targetId)
    local jobName = tostring(data.job)
    local identifier = Lib47.GetIdentifier(targetSrc)
    if not identifier then return { success = false, message = "Target offline" } end

    local currentJob = Lib47.GetJob(targetSrc)
    local wasActive = (currentJob and currentJob.name == jobName)

    MySQL.update.await('DELETE FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })

    if wasActive then
        isSwitching[targetSrc] = true
        Lib47.SetJob(targetSrc, Config.DefaultJob, Config.DefaultGrade)
        isSwitching[targetSrc] = false
        playerDutyState[identifier] = false
    end

    return { success = true, message = _U('notify_admin_removed', jobName, targetSrc) }
end)

Lib47.Callback.Register('ak47_multijob:admin:setActiveJob', function(source, data)
    if not IsAdmin(source) then return { success = false, message = _U('notify_no_permission') } end

    local targetSrc = tonumber(data.targetId)
    local jobName = tostring(data.job)
    local gradeLevel = tonumber(data.grade) or 0
    local identifier = Lib47.GetIdentifier(targetSrc)
    if not identifier then return { success = false, message = "Target offline" } end

    isSwitching[targetSrc] = true
    MySQL.update.await('UPDATE ak47_multijob SET is_active = 0 WHERE identifier = ?', { identifier })
    MySQL.update.await('UPDATE ak47_multijob SET is_active = 1 WHERE identifier = ? AND job = ?', { identifier, jobName })
    Lib47.SetJob(targetSrc, jobName, gradeLevel)
    isSwitching[targetSrc] = false
    playerDutyState[identifier] = true

    return { success = true, message = _U('notify_admin_set_active', jobName, targetSrc) }
end)

if Config.AdminCommand then
    RegisterCommand(Config.AdminCommand, function(source)
        if IsAdmin(source) then
            TriggerClientEvent('ak47_multijob:client:openAdminUI', source)
        else
            Lib47.Notify(source, _U('notify_no_permission'), 'error')
        end
    end, false)
end

-- ====================================================================
-- SERVER EXPORTS
-- ====================================================================

exports('GetPlayerJobs', function(source)
    local identifier = Lib47.GetIdentifier(source)
    if not identifier then return {} end
    local raw = MySQL.query.await('SELECT * FROM ak47_multijob WHERE identifier = ? ORDER BY created_at DESC', { identifier }) or {}
    return EnrichJobData(raw, Lib47.GetJobs() or {})
end)

exports('HasJob', function(source, jobName)
    local identifier = Lib47.GetIdentifier(source)
    if not identifier or not jobName then return false end
    local res = MySQL.query.await('SELECT id FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
    return res and #res > 0
end)

exports('GetJobCount', function(source)
    local identifier = Lib47.GetIdentifier(source)
    if not identifier then return 0 end
    local res = MySQL.query.await('SELECT COUNT(*) as cnt FROM ak47_multijob WHERE identifier = ?', { identifier })
    return res and res[1] and tonumber(res[1].cnt) or 0
end)

exports('AddJob', function(source, jobName, gradeLevel)
    SyncJobToDatabase(source, jobName, gradeLevel or 0)
end)

exports('RemoveJob', function(source, jobName)
    local identifier = Lib47.GetIdentifier(source)
    if not identifier or not jobName then return false end
    local currentJob = Lib47.GetJob(source)
    local wasActive = (currentJob and currentJob.name == jobName)
    MySQL.update.await('DELETE FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
    if wasActive then
        Lib47.SetJob(source, Config.DefaultJob, Config.DefaultGrade)
    end
    return true
end)

exports('RemoveJobOffline', function(identifier, jobName)
    if not identifier or not jobName then return false end
    local onlineSrc = Lib47.GetSourceFromIdentifier and Lib47.GetSourceFromIdentifier(identifier)
    if onlineSrc and onlineSrc > 0 then
        local currentJob = Lib47.GetJob(onlineSrc)
        local wasActive = (currentJob and currentJob.name == jobName)
        MySQL.update.await('DELETE FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
        if wasActive then
            Lib47.SetJob(onlineSrc, Config.DefaultJob, Config.DefaultGrade)
        end
        return true
    end
    MySQL.update.await('DELETE FROM ak47_multijob WHERE identifier = ? AND job = ?', { identifier, jobName })
    return true
end)
