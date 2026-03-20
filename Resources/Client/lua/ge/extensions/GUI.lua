-- Raceboard (Client)

local M = {}

local raceName = "Raceboard"
local logTag   = "Raceboard"

M.dependencies = {"ui_imgui"}
local gui_module = require("ge/extensions/editor/api/gui")
local gui = {setupEditorGuiTheme = nop}
local im = ui_imgui
local windowOpen = im.BoolPtr(true)
local ffi = require('ffi')

local statistics = {} -- name(str) : {name=str, position=number, number=lap (time and splits)}
local raceConfigured = false
local hasTrack    = false
local hasRaceName = false

local function fixDecodedKeys(input)
    for k,p in pairs(input) do
        for k1,v1 in pairs(p) do
            if tonumber(k1) then
                input[k][tonumber(k1)] = v1
                input[k][k1] = nil
            end
        end
    end
    return input
end

local function onConfigRace(data)
    log('D', logTag, data)
    if data == "null" then
        return
    end

    data = jsonDecode(data)
    raceName = data['raceName'] or raceName
    if data['track']    then hasTrack    = true end
    if data['raceName'] then hasRaceName = true end
    raceConfigured = hasTrack and hasRaceName
end

--[[
statistics = { -- For test data
    [2]={
        ['name'] = "Funky",
        ['position'] = 2,
        [1] = {["lapTime"] = 77.81306498835,
              {['lapSplit'] = 15.250627835563},
              {['lapSplit'] = 43.966324183482},
              {['lapSplit'] = 67.592286749622},
              ['penalty'] = nil},
    },
    [1]={
        ['name'] = "Sarah",
        ['position'] = 1,
        [1] = {["lapTime"] = 66, ["splits"] = nil, ['penalty'] = nil},
        [2] = {["lapTime"] = 86.005629550636, ["splits"] = {
            {['lapSplit'] = 23.996093830061},
            {['lapSplit'] = 52.719295139417},
            {['lapSplit'] = 76.401690133774},
        }, ['penalty'] = 2},
    }
}
]]

local function onReceiveRaceboardData(data)
    if data == "null" then
        return
    end
    data = jsonDecode(data)
    data = fixDecodedKeys(data)

    for id,player in pairs(data) do
        if not player['position'] then
            data[id] = nil -- ignore anyone without a position
        end
    end

    if #data > 1 then
        local function sortPlayers(k1,k2)
            if k1 and k2 then
                return k1['position'] > k2['position']
            elseif k2 then
                return false
            else
                return true
            end
        end
        table.sort(data, sortPlayers)
    end

    for _,player in pairs(data) do
        --[[
        local lastLap   = #player
        if lastLap == 0 or not player[lastLap] then
            goto continue
        end
        if next(player[lastLap]) == nil then
            lastLap = lastLap - 1 -- accounting for initialized laps
        end

        local lastSplit = utils.tableLength(player[lastLap])
        if player[lastLap]['lapTime'] then
            player['lastTime'] = utils.prettyTime(player[lastLap]['lapTime'])
        else
            player['lastTime'] = utils.prettyTime(player[lastLap][lastSplit]['lapSplit'])
        end
        ]]
        local position = tonumber(player['position'])
        statistics[position] = player
    end
    for k,p in pairs(statistics) do
        log('D', logTag, k .. " : " .. jsonEncode(p))
    end
end

local function drawRaceboard()
    gui.setupWindow(raceName)
    im.Begin(raceName)
    for _,player in pairs(statistics) do
        if player['position'] then
            --im.Text(player['position'] .. ": " .. player['name'] .. ": " .. player['lastTime'])
            im.Text(player['position'] .. ": " .. player['name'])
            im.Separator()
        end
    end
end

local function onUpdate(dt)
    if worldReadyState == 2 then
        if windowOpen[0] == true and raceConfigured then
            drawRaceboard()
        end
    end
end

local function onWorldReadyState()
    local data = jsonEncode( {} )
    TriggerServerEvent("clientRaceboardReady", data)
end

local function onExtensionLoaded()
    gui_module.initialize(gui)
    gui.registerWindow(raceName, im.ImVec2(512, 256))
    gui.showWindow(raceName)
    log('I', logTag, "Raceboard Loaded")
end

local function onExtensionUnloaded()
    log('I', logTag, "Raceboard Unloaded")
end

AddEventHandler("clientRaceboardData", onReceiveRaceboardData)
AddEventHandler("ConfigRace",          onConfigRace)

M.onUpdate            = onUpdate
M.onWorldReadyState   = onWorldReadyState
M.onExtensionLoaded   = onExtensionLoaded
M.onExtensionUnloaded = onExtensionUnloaded

return M
