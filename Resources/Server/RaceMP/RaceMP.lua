-- RaceMP (Server)

local function prettyTime(seconds)
    local thousandths = seconds * 1000
    local mm = math.floor((thousandths / (60 * 1000))) % 60
    local ss = math.floor(thousandths / 1000) % 60
    local ms = math.floor(thousandths % 1000)
    return string.format("%02d:%02d.%d", mm, ss, ms)
end

local function tableLength(t)
    local counter = 0
    for _,_ in pairs(t) do counter = counter + 1 end
    return counter
end

local settings = { ["allowReset"] = true }
--[[
    settings["lapCount"]
    settings["track"]
    settings["raceName"]
    settings["allowReset"]
]]

local players = {}

local function calculateSplitPosition(player, pTable, lap)
    player = tonumber(player)
    local lastLap   = #pTable[player]
    local lastSplit = #pTable[player][lastLap]
    local position  = 1

    if lap then
        for p, _ in pairs(pTable) do
            if players[p][lastLap] then
                position = position + 1
            end
            pTable[player][lastLap]['position'] = position
        end
    else
        for p, _ in pairs(pTable) do
            if pTable[p][lastLap] then if pTable[p][lastLap][lastSplit] then
                position = position + 1
            end end
            pTable[player][lastLap][lastSplit]['position'] = position
        end
    end
    return pTable
end

local function updatePlayerPositions(pTable)
    local location = {} -- 'total' 'player'
    for id,player in pairs(pTable) do
        local total   = player['splits']
        local lastLap = #player
        local dec     = 0

        -- accounting for initialized laps
        if not player[lastLap] then goto continue end
        if next(player[lastLap]) == nil then lastLap = lastLap - 1 end

        -- Don't update position for players that haven't gone through a checkpoint
        if lastLap < 1 then goto continue end

        local lastSplit = tableLength(player[lastLap])

        if player[lastLap]['position'] then
            total = total - 1
            dec = player[lastLap]['position'] / 100
        else
            if not player[lastLap][lastSplit] then goto continue end
            dec = player[lastLap][lastSplit]['position'] / 100
        end

        total = total - dec
        table.insert(location, {['total'] = total, ['player'] = id})
        ::continue::
    end

    if #location > 1 then
        local function sortTotal(k1,k2)
            if k1.total and k2.total then
                return k1.total > k2.total
            elseif k2.total then
                return false
            else
                return true
            end
        end
        table.sort(location, sortTotal)
    end

    for position, t in pairs(location) do
        pTable[t['player']]['position'] = position
    end

    return pTable
end

local function notifyPlayerFinished(player, position)
    print(MP.GetPlayerName(player) .. " finished")
    MP.SendChatMessage(-1, MP.GetPlayerName(player) .. " finished")
    local send = {
        ['trigger'] = 'ChangeState',
        ['state'] = 'scenario-start',
        ['title'] = "Race Finished",
        ['buttonText'] = "Okay",
        ['description'] = string.format([[
            Congratulations
            You finished in position %s
        ]],tostring(position))
    }
    send = Util.JsonEncode(send)
    MP.TriggerClientEvent(player, "RaceMPMessage", send)
end

function onLapStop(player, data)
    player = tonumber(player)
    data = Util.JsonDecode(data)
    players[player][#players[player]]['lapTime'] = data['lapTime']
    players[player][#players[player]]['penalty'] = data['penalty']
    players[player][#players[player]]['position'] = data['position']
    local time = prettyTime(data["lapTime"])

    players[player]['splits'] = players[player]['splits'] + 1

    local penalty = ""
    if ( data["penalty"] > 0 ) then penalty = " Penalty" end

    players = calculateSplitPosition(player, players, true)
    players = updatePlayerPositions(players)

    MP.SendChatMessage(-1, MP.GetPlayerName(player) .. ": " .. time .. penalty)
    if settings["lapCount"] then
        print(MP.GetPlayerName(player) .. ": " .. #players[player] .. "/" .. settings["lapCount"] .. " laps")
        if #players[player] == settings["lapCount"] then
            notifyPlayerFinished(player, players[player]['position'])
        end
    end
    local send = Util.JsonEncode(players)
    MP.TriggerClientEvent(-1, "clientRaceboardData", send)
end

function onChatMessage(senderID, _, message)
    if message == "/start" then
        MP.SendChatMessage(-1, "Race is about to start!")
        MP.TriggerGlobalEvent("onCountdown")
        return 1
    elseif message == "/list" then
        MP.TriggerClientEvent(senderID, "ListRaces", "")
        return 1
    elseif string.find(message, "/set") then
        local args = {}
        for k, v in string.gmatch(message, "(%w+)=([%w_]+)") do
            args[k] = v
        end
        settings["lapCount"] = tonumber(args["laps"])
        settings["track"]    = args["track"]
        settings["raceName"] = args["raceName"]

        local send = Util.JsonEncode(settings)
        MP.TriggerClientEvent(-1, "ConfigRace", send)
        return 1
    elseif string.find(message, "/allowReset") then
        local value = string.match(message, "/allowReset=(%w+)")
        if value == "true" then
            settings["allowReset"] = true
        elseif value == "false" then
            settings["allowReset"] = false
        end
        local send = Util.JsonEncode(settings)
        MP.TriggerClientEvent(-1, "ConfigRace", send)
        MP.SendChatMessage(-1, "Reset forfeit: " .. tostring(not settings["allowReset"]))
        return 1
    end
end

local function resetLaps()
    for player, _ in pairs(players) do
        players[player] = {['name'] = MP.GetPlayerName(player), ['splits'] = 0}
    end
end

function onLapStart(player, _)
    player = tonumber(player)
    players[player][#players[player]+1] = {}
end

function onCountdown()
    resetLaps()
    local length = 5
    for i = 0,length do
        if i < length then MP.SendChatMessage(-1, "Race Starts in "..length-i) end
        if i == length then MP.SendChatMessage(-1, "Go!") end
        MP.Sleep(1000)
    end
end

function onLapSplit(player, data)
    player = tonumber(player)
    data = Util.JsonDecode(data)
    local lastLap   = #players[player]
    local lastSplit = #players[player][lastLap] + 1
    players[player]['splits'] = players[player]['splits'] + 1

    players[player][lastLap][lastSplit] = data

    players = calculateSplitPosition(player, players, false)
    players = updatePlayerPositions(players)
    local send = Util.JsonEncode(players)
    MP.TriggerClientEvent(-1, "clientRaceboardData", send)
end

function onPlayerJoin(player)
    print(MP.GetPlayerName(player) .. ": RaceMP loaded")
    player = tonumber(player)
    local send = Util.JsonEncode(settings)
    MP.TriggerClientEvent(player, "ConfigRace", send)
    players[player] = {['name'] = MP.GetPlayerName(player), ['splits'] = 0}
end

print("RaceMP loaded")

MP.RegisterEvent("onLapStart",    "onLapStart")
MP.RegisterEvent("onLapStop",     "onLapStop")
MP.RegisterEvent("onChatMessage", "onChatMessage")
MP.RegisterEvent("onCountdown",   "onCountdown")
MP.RegisterEvent("onPlayerJoin",  "onPlayerJoin")
MP.RegisterEvent("onLapSplit",    "onLapSplit")
