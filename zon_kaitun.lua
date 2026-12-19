--[[
    Zon Kaitun - keyless kaitun hub
    Single-file Luau script. No key, no external dependencies.

    Use in Delta / Xeno / Wave / Solara and similar executors:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/zon-kaitun/main/zon_kaitun.lua"))()

    The hub reads the current game (PlaceId / CreatorId), looks up the matching
    entry in GAMES below, fetches the game's kaitun script from scripts/ on the
    same repo and runs it.

    Add a game:   add an entry to GAMES (id, name, script, placeIds, creatorIds).
    Update a game: replace the file under scripts/ - no hub release needed.
    Force a game: getgenv().ZonKaitunForce = "memesea" (useful on test places).
]]

local VERSION = "v1"

local CONFIG = {
    -- raw GitHub base (trailing slash required); script paths are relative to it.
    baseUrl = "https://raw.githubusercontent.com/Zonteru/zon-kaitun/main/",
    waitForGame = true,   -- wait until game:IsLoaded() before reading PlaceId
    loadTimeout = 120,    -- seconds to wait for the game to load
    maxRetries = 2,       -- extra attempts after the first when fetch/run fails
    retryDelay = 1.5,     -- seconds between attempts
    minScriptBytes = 200, -- fetches smaller than this are treated as an error page
}

-- Game table.
--   placeIds   -> matched against game.PlaceId
--   creatorIds -> matched against game.CreatorId (group id or user id)
--   script     -> path under CONFIG.baseUrl
local GAMES = {
    {
        id = "memesea",
        name = "Meme Sea",
        script = "scripts/memesea.lua",
        placeIds = { 10260193230 },
        creatorIds = { 15403828 }, -- group "Meme Sea Group"
    },
    {
        id = "anime_adventures",
        name = "Anime Adventures",
        script = "scripts/aa.lua",
        placeIds = { 8304191830 },
        creatorIds = { 10611639 }, -- group "Gomu"
    },
    {
        id = "anime_last_stand",
        name = "Anime Last Stand",
        script = "scripts/hecker.lua",
        placeIds = { 12886143095 },
        creatorIds = { 12229756 }, -- group "[B:S] ALS Team"
    },
    {
        id = "anime_eternal",
        name = "Anime Eternal",
        script = "scripts/hecker.lua",
        placeIds = { 90462358603255 },
        creatorIds = { 34873522 }, -- group "New ProjectR"
    },
    {
        id = "anime_pixel_legends",
        name = "Anime Pixel Legends",
        script = "scripts/apl.lua",
        placeIds = { 127888232241302 },
        creatorIds = { 52278791 }, -- group "FairsGames"
    },
}

-- ---------------------------------------------------------------- environment

local env = _G
pcall(function()
    local g = getgenv()
    if type(g) == "table" then
        env = g
    end
end)

local function log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    print("[Zon Kaitun] " .. (ok and msg or tostring(fmt)))
end

local function notify(text)
    pcall(function()
        local starterGui = game:GetService("StarterGui")
        if starterGui and starterGui.SetCore then
            starterGui:SetCore("SendNotification", {
                Title = "Zon Kaitun",
                Text = text,
                Duration = 5,
            })
        end
    end)
end

local function supportedNames()
    local names = {}
    for _, g in ipairs(GAMES) do
        names[#names + 1] = g.name
    end
    return table.concat(names, ", ")
end

-- ---------------------------------------------------------------- detection

local function gameLoaded()
    if type(game.IsLoaded) ~= "function" then
        return true
    end
    local ok, loaded = pcall(function()
        return game:IsLoaded()
    end)
    return ok and loaded == true
end

local function waitForGameLoaded()
    if not CONFIG.waitForGame or gameLoaded() then
        return true
    end
    local waited = 0
    while waited < CONFIG.loadTimeout do
        task.wait(0.25)
        waited = waited + 0.25
        if gameLoaded() then
            return true
        end
    end
    return false
end

local function findGame()
    local forced = env.ZonKaitunForce
    if type(forced) == "string" then
        for _, g in ipairs(GAMES) do
            if g.id == forced then
                return g, "force"
            end
        end
        log("ZonKaitunForce=%s is not a known game id", forced)
    end

    local placeId = game.PlaceId
    local creatorId = game.CreatorId
    for _, g in ipairs(GAMES) do
        for _, id in ipairs(g.placeIds) do
            if id == placeId then
                return g, "placeId " .. tostring(placeId)
            end
        end
        for _, id in ipairs(g.creatorIds) do
            if id == creatorId then
                return g, "creatorId " .. tostring(creatorId)
            end
        end
    end
    return nil
end

-- ---------------------------------------------------------------- loader

local function fetchScript(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if not ok then
        return nil, "HttpGet error: " .. tostring(body)
    end
    if type(body) ~= "string" then
        return nil, "HttpGet returned " .. type(body)
    end
    if #body < CONFIG.minScriptBytes then
        return nil, "response too small (" .. tostring(#body) .. " bytes)"
    end
    return body
end

-- raw.githubusercontent.com caches responses for ~5 minutes (max-age=300), and
-- executors may cache HttpGet by URL too. A changing query string makes every
-- attempt miss the cache so a freshly pushed script is never masked by an old one.
local function cacheBust(url, attempt)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url .. sep .. "v=" .. tostring(os.time()) .. "-" .. tostring(attempt or 1)
end

local function runGameScript(g)
    local url = CONFIG.baseUrl .. g.script
    local attempts = CONFIG.maxRetries + 1
    local lastErr = "unknown error"

    for attempt = 1, attempts do
        if attempt > 1 then
            task.wait(CONFIG.retryDelay)
        end
        log("fetch %s (%d/%d)", url, attempt, attempts)

        local src, ferr = fetchScript(cacheBust(url, attempt))
        if src then
            local fn, cerr = loadstring(src, "=ZonKaitun_" .. g.id)
            if fn then
                local ok, rerr = xpcall(fn, function(e)
                    return tostring(e) .. "\n" .. debug.traceback()
                end)
                if ok then
                    return true
                end
                lastErr = "runtime error: " .. tostring(rerr)
            else
                lastErr = "compile error: " .. tostring(cerr)
            end
        else
            lastErr = ferr
        end
        log("attempt %d failed: %s", attempt, lastErr)
    end
    return false, lastErr
end

-- ---------------------------------------------------------------- main

if env.ZonKaitunRunning == true then
    log("already running (%s) - skipping", tostring(env.ZonKaitunVersion or "?"))
    return
end

env.ZonKaitunRunning = true
env.ZonKaitunVersion = VERSION

if not waitForGameLoaded() then
    env.ZonKaitunRunning = false
    log("game did not finish loading in %ds - abort", CONFIG.loadTimeout)
    notify("Game masih loading - coba lagi sebentar lagi.")
    return
end

local g, how = findGame()
if not g then
    env.ZonKaitunRunning = false
    log("unsupported game: PlaceId=%s CreatorId=%s", tostring(game.PlaceId), tostring(game.CreatorId))
    log("supported: %s", supportedNames())
    notify("Game ini belum didukung. Didukung: " .. supportedNames())
    return
end

log("%s detected (%s)", g.name, how)
log("loading %s%s", CONFIG.baseUrl, g.script)
notify("Memuat " .. g.name .. " ...")

local ok, err = runGameScript(g)
if ok then
    log("%s script running", g.name)
    notify(g.name .. " aktif")
else
    env.ZonKaitunRunning = false
    log("failed to load %s: %s", g.name, tostring(err))
    notify("Gagal memuat " .. g.name .. ": " .. tostring(err))
end
