-- RaceMP Server Utilities

local M = {}

function M.prettyTime(seconds)
    local thousandths = seconds * 1000
    local mm = math.floor((thousandths / (60 * 1000))) % 60
    local ss = math.floor(thousandths / 1000) % 60
    local ms = math.floor(thousandths % 1000)
    return string.format("%02d:%02d.%d", mm, ss, ms)
end

function M.tableLength(t)
    local counter = 0
    for k,v in pairs(t) do
        counter = counter + 1
    end
    return counter
end

function M.dump(o)
    if type(o) == 'table' then
        local s = '{ '
        for k,v in pairs(o) do
            if type(k) ~= 'number' then k = '"'..k..'"' end
            s = s .. '['..k..'] = ' .. M.dump(v) .. ','
        end
        return s .. '} '
    else
        return tostring(o)
    end
end

function M.dumpPretty(o, ind)
    if type(o) == 'table' then
        local s = string.rep(" ", ind) .. '{ \n'
        for k,v in pairs(o) do
            if type(k) ~= 'number' then k = '"'..k..'"' end
            s = s .. string.rep(" ", ind) .. '['..k..'] = ' .. M.dumpPretty(v, ind + 1) .. ',\n'
        end
        return s .. string.rep(" ", ind) .. '} '
    else
        return tostring(o)
    end
end

return M
