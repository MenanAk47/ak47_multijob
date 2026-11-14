local isUIOpen = false

local function OpenUI(startInAdmin)
    if isUIOpen then return end

    local data = Lib47.Callback.Await('ak47_multijob:getJobsData', false)
    if not data then return end

    data.startTab = startInAdmin and 'admin' or 'myjobs'
    data.locales = Locales[Config.Locale] or Locales['en'] or {}

    isUIOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openUI',
        data = data
    })
end

local function CloseUI()
    if not isUIOpen then return end
    isUIOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'closeUI' })
end

RegisterCommand(Config.Command, function()
    OpenUI(false)
end, false)

exports('OpenUI', function(startInAdmin)
    OpenUI(startInAdmin)
end)

exports('CloseUI', function()
    CloseUI()
end)

exports('ToggleUI', function()
    if isUIOpen then
        CloseUI()
    else
        OpenUI(false)
    end
end)

exports('IsOpen', function()
    return isUIOpen
end)

if Config.Keybind then
    RegisterKeyMapping(Config.Command, _U('keymap_open_desc'), 'keyboard', Config.Keybind)
end

CreateThread(function()
    TriggerEvent('chat:addSuggestion', '/' .. Config.Command, _U('cmd_jobs_desc'))
    TriggerEvent('chat:addSuggestion', '/' .. (Config.AdminCommand or 'jobadmin'), _U('cmd_jobadmin_desc'))
end)

RegisterNetEvent('ak47_multijob:client:openAdminUI', function()
    OpenUI(true)
end)

RegisterNetEvent('ak47_lib:OnPlayerLoaded', function()
    TriggerServerEvent('ak47_multijob:server:playerLoaded')
end)

CreateThread(function()
    Wait(1000)
    if Lib47 and Lib47.PlayerLoaded then
        TriggerServerEvent('ak47_multijob:server:playerLoaded')
    end
end)

RegisterNetEvent('ak47_lib:OnJobUpdate', function()
    if isUIOpen then
        local data = Lib47.Callback.Await('ak47_multijob:getJobsData', false)
        if data then
            SendNUIMessage({ action = 'updateState', data = data })
        end
    end
end)

-- ====================================================================
-- NUI CALLBACKS (Lib47.Callback.Await client signature: name, false, ...)
-- ====================================================================

RegisterNUICallback('close', function(_, cb)
    isUIOpen = false
    SetNuiFocus(false, false)
    cb({ success = true })
end)

RegisterNUICallback('switchJob', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:switchJob', false, data.job, data.grade)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('leaveJob', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:leaveJob', false, data.job)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('toggleDuty', function(_, cb)
    local result = Lib47.Callback.Await('ak47_multijob:toggleDuty', false)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('setUnemployed', function(_, cb)
    local result = Lib47.Callback.Await('ak47_multijob:setUnemployed', false)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('adminGetPlayers', function(_, cb)
    cb(Lib47.Callback.Await('ak47_multijob:admin:getOnlinePlayers', false) or {})
end)

RegisterNUICallback('adminGetPlayerJobs', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:admin:getPlayerJobs', false, data.targetId)
    cb(result or { savedJobs = {} })
end)

RegisterNUICallback('adminAssignJob', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:admin:assignJob', false, data)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('adminRemoveJob', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:admin:removeJob', false, data)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)

RegisterNUICallback('adminSetActiveJob', function(data, cb)
    local result = Lib47.Callback.Await('ak47_multijob:admin:setActiveJob', false, data)
    if result and result.message then
        Lib47.Notify(result.message, result.success and 'success' or 'error')
    end
    cb(result or { success = false })
end)
