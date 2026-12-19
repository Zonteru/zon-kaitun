-- drive.lua - asserts zon_kaitun.lua behaviour against the mock executor.
-- ZON_SRC (the hub source) is embedded by run.ps1 before this file.

local BASE = "https://raw.githubusercontent.com/Zonteru/zon-kaitun/main/"
local pass, fail = 0, 0

local function check(cond, label, detail)
    if cond then
        pass = pass + 1
        print(string.format("  ok   %s", label))
    else
        fail = fail + 1
        print(string.format("  FAIL %s   %s", label, tostring(detail or "")))
    end
end

local function body(tag)
    return "-- mock game script: " .. tag .. "\n" .. string.rep("-- padding line\n", 30)
end

local function reset(placeId, creatorId)
    MOCK.http = {}
    MOCK.fetched = {}
    MOCK.compiled = {}
    MOCK.executed = 0
    MOCK.notifications = {}
    MOCK.env = {}
    MOCK.failFetch = nil
    MOCK.compileError = nil
    MOCK.gameLoaded = true
    MOCK.game.PlaceId = placeId or 0
    MOCK.game.CreatorId = creatorId or 0
end

local function stdHttp()
    MOCK.http[BASE .. "scripts/memesea.lua"] = body("memesea")
    MOCK.http[BASE .. "scripts/aa.lua"] = body("aa")
    MOCK.http[BASE .. "scripts/hecker.lua"] = body("hecker")
    MOCK.http[BASE .. "scripts/apl.lua"] = body("apl")
end

local function runHub()
    local chunk, cerr = MOCK.realLoadstring(ZON_SRC, "=zon_kaitun")
    if not chunk then
        return false, cerr
    end
    local finished = false
    local runErr
    MOCK.spawn(function()
        local ok, err = pcall(chunk)
        if not ok then
            runErr = err
        end
        finished = true
    end)
    MOCK.step(120)
    if runErr then
        return false, runErr
    end
    return finished
end

local function lastNotification()
    local n = MOCK.notifications[#MOCK.notifications]
    return n and n.Text or ""
end

local function pathOf(url)
    return tostring(url or ""):match("^([^?]+)") or ""
end

local function hasBust(url)
    return tostring(url or ""):find("[?&]v=", 1) ~= nil
end

local function anyNotification(fragment)
    fragment = fragment:lower()
    for _, n in ipairs(MOCK.notifications) do
        if n.Text:lower():find(fragment, 1, true) then
            return true
        end
    end
    return false
end

print("\n== Meme Sea by PlaceId ==")
reset(10260193230, 0)
stdHttp()
check(runHub(), "hub run completes")
check(#MOCK.fetched == 1 and pathOf(MOCK.fetched[1]) == BASE .. "scripts/memesea.lua", "fetches scripts/memesea.lua", MOCK.fetched[1])
check(hasBust(MOCK.fetched[1]), "fetch url carries a cache-buster", MOCK.fetched[1])
check(#MOCK.compiled == 1 and MOCK.compiled[1].src == MOCK.http[BASE .. "scripts/memesea.lua"], "downloaded source goes to loadstring", #MOCK.compiled)
check(MOCK.executed == 1, "game script executed once", MOCK.executed)
check(MOCK.env.ZonKaitunRunning == true, "running flag set")
check(MOCK.env.ZonKaitunVersion == "v1", "version recorded", MOCK.env.ZonKaitunVersion)
check(anyNotification("Memuat Meme Sea"), "loading notification shown", lastNotification())
check(anyNotification("Meme Sea aktif"), "loaded notification shown", lastNotification())

print("\n== Anime Adventures by CreatorId ==")
reset(0, 10611639)
stdHttp()
check(runHub(), "hub run completes")
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/aa.lua", "fetches scripts/aa.lua", MOCK.fetched[1])
check(MOCK.executed == 1, "game script executed", MOCK.executed)

print("\n== Anime Adventures by root PlaceId ==")
reset(8304191830, 0)
stdHttp()
runHub()
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/aa.lua", "root place maps to scripts/aa.lua", MOCK.fetched[1])

print("\n== Anime Last Stand by CreatorId ==")
reset(0, 12229756)
stdHttp()
runHub()
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/hecker.lua", "fetches scripts/hecker.lua", MOCK.fetched[1])
check(MOCK.executed == 1, "game script executed", MOCK.executed)

print("\n== Anime Eternal by CreatorId ==")
reset(0, 34873522)
stdHttp()
runHub()
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/hecker.lua", "fetches scripts/hecker.lua", MOCK.fetched[1])
check(MOCK.executed == 1, "game script executed", MOCK.executed)

print("\n== Anime Pixel Legends by PlaceId ==")
reset(127888232241302, 0)
stdHttp()
check(runHub(), "hub run completes")
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/apl.lua", "fetches scripts/apl.lua", MOCK.fetched[1])
check(MOCK.executed == 1, "game script executed once", MOCK.executed)
check(MOCK.env.ZonKaitunRunning == true, "running flag set")
check(anyNotification("Memuat Anime Pixel Legends"), "loading notification shown", lastNotification())
check(anyNotification("Anime Pixel Legends aktif"), "loaded notification shown", lastNotification())

print("\n== Anime Pixel Legends by CreatorId (FairsGames) ==")
reset(0, 52278791)
stdHttp()
runHub()
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/apl.lua", "creatorId maps to scripts/apl.lua", MOCK.fetched[1])
check(MOCK.executed == 1, "game script executed", MOCK.executed)

print("\n== unsupported game ==")
reset(1, 2)
stdHttp()
check(runHub(), "hub run completes")
check(#MOCK.fetched == 0, "nothing fetched", #MOCK.fetched)
check(#MOCK.compiled == 0, "nothing compiled", #MOCK.compiled)
check(MOCK.executed == 0, "nothing executed", MOCK.executed)
check(MOCK.env.ZonKaitunRunning ~= true, "running flag cleared")
check(anyNotification("belum didukung"), "unsupported notification shown", lastNotification())
check(anyNotification("Meme Sea"), "notification lists supported games", lastNotification())

print("\n== ZonKaitunForce override ==")
reset(1, 2)
stdHttp()
MOCK.env.ZonKaitunForce = "memesea"
runHub()
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/memesea.lua", "forced id loads its script", MOCK.fetched[1])
check(MOCK.executed == 1, "forced script executed", MOCK.executed)

print("\n== fetch failure retries then succeeds ==")
reset(0, 10611639)
stdHttp()
local tries = 0
MOCK.failFetch = function(url)
    tries = tries + 1
    return tries == 1
end
check(runHub(), "hub run completes")
check(#MOCK.fetched == 2, "fetched twice (1 fail + 1 ok)", #MOCK.fetched)
check(MOCK.fetched[1] ~= MOCK.fetched[2], "retry uses a fresh cache-buster", tostring(MOCK.fetched[1]) .. " vs " .. tostring(MOCK.fetched[2]))
check(MOCK.executed == 1, "script executed after retry", MOCK.executed)
check(MOCK.env.ZonKaitunRunning == true, "running flag set after retry")

print("\n== error page (too small) fails after retries ==")
reset(10260193230, 0)
MOCK.http[BASE .. "scripts/memesea.lua"] = "<html>404 not found</html>"
runHub()
check(#MOCK.fetched == 3, "3 attempts (maxRetries 2 + 1)", #MOCK.fetched)
check(#MOCK.compiled == 0, "error page never compiled", #MOCK.compiled)
check(MOCK.env.ZonKaitunRunning ~= true, "running flag cleared on failure")
check(anyNotification("response too small"), "failure notification reports cause", lastNotification())

print("\n== compile error fails after retries ==")
reset(0, 12229756)
stdHttp()
MOCK.compileError = "syntax error: mock"
runHub()
check(#MOCK.compiled == 3, "compiled 3 attempts", #MOCK.compiled)
check(MOCK.executed == 0, "nothing executed", MOCK.executed)
check(MOCK.env.ZonKaitunRunning ~= true, "running flag cleared")
check(anyNotification("compile error"), "failure notification reports compile error", lastNotification())

print("\n== double-run guard ==")
reset(10260193230, 0)
stdHttp()
runHub()
local firstFetches = #MOCK.fetched
runHub()
check(#MOCK.fetched == firstFetches, "second run does not fetch again", #MOCK.fetched)
check(MOCK.executed == 1, "script not executed twice", MOCK.executed)

print("\n== waits for game:IsLoaded ==")
reset(10260193230, 0)
stdHttp()
MOCK.gameLoaded = false
local chunk = MOCK.realLoadstring(ZON_SRC, "=zon_kaitun")
local state = { done = false }
MOCK.spawn(function()
    chunk()
    state.done = true
end)
MOCK.step(4) -- hub is in its wait loop while the game is still loading
check(#MOCK.fetched == 0, "no fetch while game is loading", #MOCK.fetched)
MOCK.gameLoaded = true
MOCK.step(10)
check(state.done, "hub finishes after IsLoaded turns true")
check(pathOf(MOCK.fetched[1]) == BASE .. "scripts/memesea.lua", "loads game script once loaded", MOCK.fetched[1])

print(string.format("\n%d passed, %d failed", pass, fail))
if fail > 0 then
    error("zon_kaitun tests failed: " .. tostring(fail))
end
