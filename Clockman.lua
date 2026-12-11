--[[

   ___|  |       _ \    ___|  |  /   \  |     \      \  | 
  |      |      |   |  |      ' /   |\/ |    _ \      \ | 
  |      |      |   |  |      . \   |   |   ___ \   |\  | 
 \____| _____| \___/  \____| _|\_\ _|  _| _/    _\ _| \_| 
                                                          
::::::::::::::::::::::::..      .   .-::       ......................
:::::::::::::::::::::::              ::   : --.   ...................
:::::::::::::::::::::             -: ..        .=    .:..............
::::::::::::::::::::         ...::-=++*+*=-:::.  .:. ::..............
:::::::::::::::::::        --==***##%%@@@@@@@@@%: :..:::::::.........
:::::::::::::::::::       ..--=+####%%@@@@@@@@@%%=: .::::::..........
::::::::::::::-----:        .--=*###%%@@@@@@@@@%%*  ::::::::::.......
::::::::::---------:       ....:::::..=#@@@@%####= ::::::::::::......
::::::-------------  :     .  :-...==-:.+%%+--=+*=:::::::::::::::....
:::::--------------:::    ..:+*##++**#*==%%%##*+-*:::::::::::::::::..
:-------------------.: :    :+*#%@@@@#+-=#%%@@@@%*:::::::::::::::::..
:-:------------------:=-     .-*%%@%#.:..*%%%@@@@*:::::::::::::::::..
:-----------------------    .-:+**===-:.:-+=*####-:::::::::::::::::::
------------------------.    -:.##*-.:-==++==**%-::::::::::::::::::::
-------------------------     -:.***++**++##%#+--::--::::::::::::::::
------------------------:         -=***%%%##+.----::--:::::::::::::::
----------------------. .       .    :-+=+=::------:--:::::::::::::::
--------------------:  .-=*=::.      .-=+*#+-----------::::::::::::::
------------------      +*#%%%%*+=-=+=+##%%%-----------::::::::::::::
-------------:.          =%%@@@@@@@%#%%%%@@@  .::------::::::::::::::
--------:                  @@@@@@@@@@@@#*@@@*       .::::::::::::::::
--:.                        *@@@@@@* ...  =@@@+           .:::::::::.
                             :@@@@%.    .+%*@@@.               :::::.
                               %@@@@@=   -@@@#@@                .::..
                                *@@@@=   .=@@@@@*                :...
                                 *@@@    . .@@@@@-               :...
                                  =@@.   .. +@@@@@-              ....
                                   :@-.. ...:@@@@@+              ....
                                    .+.......%@@@@#              ....
                                       ......-@@@@%-              ...
                                       .......@@@@%-              ...
                                        ......@@@@*               ...
                                         .....*@@%-                ..
                                          ....:@@*                 ..
                                           .. .@#.                  .
                                           .. .@=                   .
                                            .  #                    .
                                            
]]--

---@diagnostic disable: lowercase-global, undefined-global
---@class Clockman
---@field queue table
---@field pingMax number
---@field tollMax number
---@field resetTime number
local clockman = {queue = {}, queueSize = 0, ping = 0, toll = 0}

clockman.pingMax = 32       -- Maximum pings per second
clockman.tollMax = 1024     -- Maximum bytes per second
clockman.resetTime = 1.2    -- Interval between ping waves


if not host:isHost() then return end

---@source penguinencounter's ping size calculator https://discord.com/channels/1129805506354085959/1256369759134552064/1256369759134552064
local function estimateSize(variable)
    if not variable then return 1 end
    local default = function() return 1 end

    local switch
    switch = {
        number = function(value)
                if value % 1 == 0 then
                    if value >= -0x80 and value <= 0x7f then return 2 end
                    if value >= -0x8000 and value <= 0x7fff then return 3 end
                    if value >= -0x800000 and value <= 0x7fffff then return 4 end
                    if value >= -0x80000000 and value <= 0x7fffffff then return 5 end
                end

                return 9
            end,
        string = function(value) return #value + 3 end,
        table = function(value)
                local icount, counter = 0, 0
                for k, v in pairs(value) do
                    local tA, tB = type(k), type(v)
                    counter = counter + (switch[tA] or default)(k) +
                        (switch[tB] or default)(v)
                    icount = icount + 1
                end
                return counter + switch.number(icount) + 1
            end,
        Vector2 = function(data) return 17 end,     -- 8 + 8 + 1
        Vector3 = function(data) return 25 end,     -- 8 + 8 + 8 + 1
        Vector4 = function(data) return 33 end,     -- 8 + 8 + 8 + 8 + 1
        Matrix2 = function(data) return 33 end,     -- 8 * 2 * 2 + 1
        Matrix3 = function(data) return 73 end,     -- 8 * 3 * 3 + 1
        Matrix4 = function(data) return 129 end     -- 8 * 4 * 4 + 1
    }

    return (switch[type(variable)] or default)(variable) or 1
end


local originalPingIndex = figuraMetatables.PingAPI.__index

function figuraMetatables.PingAPI.__index(self, key)
    local func = originalPingIndex(self, key)

    return function(...)
        local args, properties = table.pack(...), select(1, ...)

        -- Get the arguments without {clockman = true}
        if type(properties) == "table" and properties.clockman then
            for i = 1, args.n - 1 do args[i] = args[i + 1] end

            args[args.n], args.n = nil, args.n - 1
        end

        local size = 0
        for i = 1, args.n do size = size + estimateSize(args[i]) end

        -- Don't queue, early exit
        if not (type(properties) == "table" and properties.clockman) or args.n == 0 then
            clockman.toll, clockman.ping = clockman.toll - size, clockman.ping - 1

            for k, v in pairs(clockman.queue) do
                if v.func == func then
                    table.remove(clockman.queue, k)
                end
            end
        return func(...) end

        table.insert(clockman.queue, {overwritable = properties.overwritable == nil or properties.overwritable, func = func, args = args, size = size, name = key})

        local seenValues = {}

        -- Clear duplicate/outdated pings
        for k, v in ipairs(clockman.queue) do
            if v.overwritable then
                if seenValues[v.func] then
                    table.remove(clockman.queue, k)
                else
                    seenValues[v.func] = true
                end
            end
        end
    end
end

---@return number size
local function pop()
    local scheduledPing = table.remove(clockman.queue, 1)

    if not scheduledPing then return 0 end

    if scheduledPing.args then
        scheduledPing.func(table.unpack(scheduledPing.args, 1, scheduledPing.args.n))
    else
        scheduledPing.func()
    end

    return scheduledPing.size
end

local currentTime = 0

function events.tick()
    if client.getSystemTime() >= currentTime + clockman.resetTime * 1000 then
        currentTime = client.getSystemTime()

        clockman.toll, clockman.ping = clockman.tollMax, clockman.pingMax

        for _ in ipairs(clockman.queue) do
            local next = clockman.queue[1]
            if not next then break end

            if not (clockman.toll - next.size <= 0 or next.size >= clockman.toll) then
                clockman.toll, clockman.ping = clockman.toll - pop(), clockman.ping - 1
            end
        end
    end
end

return clockman
