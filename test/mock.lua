-- mock.lua - minimal Roblox executor mock for zon_kaitun.lua under the Luau CLI.
-- Only the surface the hub touches is modelled: game identity, HttpGet,
-- StarterGui notifications, task.wait, getgenv, loadstring.

local MOCK = {
    http = {},          -- url -> body (string) or function(url) -> body
    fetched = {},       -- urls fetched via HttpGet, in order
    compiled = {},      -- { { src = ..., name = ... }, ... }
    executed = 0,       -- fake chunks from loadstring that were called
    notifications = {}, -- { { Title = ..., Text = ... }, ... }
    env = {},           -- what getgenv() returns
    failFetch = nil,    -- function(url) -> true to make HttpGet throw
    compileError = nil, -- if set, loadstring returns nil, this message
    gameLoaded = true,  -- game:IsLoaded() result
}

MOCK.realLoadstring = loadstring

-- ---------------------------------------------------------------- scheduler

local sched = {}

local function spawnTask(fn, ...)
    local args = table.pack(...)
    local co = coroutine.create(function()
        fn(table.unpack(args, 1, args.n))
    end)
    sched[#sched + 1] = co
    return co
end

task = {
    spawn = spawnTask,
    wait = function(_)
        coroutine.yield()
    end,
    delay = function(_, fn, ...)
        return spawnTask(fn, ...)
    end,
    defer = function(fn, ...)
        return spawnTask(fn, ...)
    end,
}

function MOCK.step(n)
    for _ = 1, (n or 1) do
        local snapshot = {}
        for _, c in ipairs(sched) do
            snapshot[#snapshot + 1] = c
        end
        for _, c in ipairs(snapshot) do
            if coroutine.status(c) == "suspended" then
                local ok, err = coroutine.resume(c)
                if not ok then
                    print("[mock] coroutine error: " .. tostring(err))
                end
            end
        end
        local alive = {}
        for _, c in ipairs(sched) do
            if coroutine.status(c) ~= "dead" then
                alive[#alive + 1] = c
            end
        end
        sched = alive
    end
end

function MOCK.pending()
    return #sched
end

MOCK.spawn = spawnTask

-- ---------------------------------------------------------------- services / game

local services = {}

local function newService(name)
    local s = { Name = name }
    if name == "StarterGui" then
        rawset(s, "SetCore", function(self, core, payload)
            if core == "SendNotification" and type(payload) == "table" then
                MOCK.notifications[#MOCK.notifications + 1] = {
                    Title = tostring(payload.Title or ""),
                    Text = tostring(payload.Text or ""),
                }
            end
            return true
        end)
    end
    return s
end

local gameObj = {}
rawset(gameObj, "PlaceId", 0)
rawset(gameObj, "CreatorId", 0)

rawset(gameObj, "GetService", function(self, name)
    if not services[name] then
        services[name] = newService(name)
    end
    return services[name]
end)

rawset(gameObj, "IsLoaded", function(self)
    return MOCK.gameLoaded ~= false
end)

local function doFetch(url)
    MOCK.fetched[#MOCK.fetched + 1] = url
    if MOCK.failFetch and MOCK.failFetch(url) then
        error("mock HttpGet failure: " .. tostring(url))
    end
    local entry = MOCK.http[url]
    if entry == nil then
        local base = string.match(url, "^[^?]+")
        entry = base and MOCK.http[base] or nil
    end
    if entry == nil then
        error("mock HttpGet 404: " .. tostring(url))
    end
    if type(entry) == "function" then
        return entry(url)
    end
    return entry
end

rawset(gameObj, "HttpGet", function(self, url)
    return doFetch(url)
end)

rawset(gameObj, "HttpGetAsync", function(self, url)
    return doFetch(url)
end)

game = gameObj
MOCK.game = gameObj

-- ---------------------------------------------------------------- executor globals

function getgenv()
    return MOCK.env
end

-- The hub calls loadstring(src, name); capture the call and hand back a stub
-- chunk that only records that it was executed.
loadstring = function(src, name)
    MOCK.compiled[#MOCK.compiled + 1] = {
        src = tostring(src),
        name = name ~= nil and tostring(name) or nil,
    }
    if MOCK.compileError then
        return nil, MOCK.compileError
    end
    return function(...)
        MOCK.executed = MOCK.executed + 1
        MOCK.lastArgs = table.pack(...)
    end
end

function warn(...)
    print("[warn]", ...)
end
