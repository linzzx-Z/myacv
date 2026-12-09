local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer

local URL = getgenv().TRACKSTATS_URL
local KEY = getgenv().TRACKSTATS_KEY
local INTERVAL = tonumber(getgenv().TRACKSTATS_INTERVAL) or 300
local req = request or http_request or (syn and syn.request)

if not (URL and KEY and req) then return end
if getgenv().TRACKSTATS_RUNNING == game.JobId then return end
getgenv().TRACKSTATS_RUNNING = game.JobId

if not game:IsLoaded() then game.Loaded:Wait() end

local function norm(s)
    return (tostring(s):lower():gsub("[^%w]", ""))
end

local function count(id)
    local want = norm(id .. "Count")
    for k, v in pairs(player:GetAttributes()) do
        if norm(k) == want and type(v) == "number" then
            return math.floor(v)
        end
    end
    return 0
end

-- tunggu data akun termuat (hindari lapor 0 palsu)
local t0 = os.clock()
while player:GetAttribute("Rebirths") == nil and os.clock() - t0 < 40 do
    task.wait(1)
end

task.wait(math.random(5, 45))

local function report()
    local q = {
        key = KEY,
        accountId = tostring(player.UserId),
        username = player.Name,
        e = count("Essence"),
        g = count("GoldenSeal"),
        d = count("DemonicSyringe"),
        p = count("PermafrostSyringe"),
        m = count("MutateMachine"),
    }
    local parts = {}
    for k, v in pairs(q) do
        parts[#parts + 1] = k .. "=" .. HttpService:UrlEncode(tostring(v))
    end
    local url = URL .. (URL:find("?", 1, true) and "&" or "?") .. table.concat(parts, "&")

    local ok, res = pcall(req, { Url = url, Method = "GET" })
    if not ok then
        warn("[Trackstats] Gagal. " .. tostring(res))
    elseif not (res.Body and res.Body:find('"success":true', 1, true)) then
        warn("[Trackstats] Gagal. HTTP: " .. tostring(res.StatusCode) .. " " .. tostring(res.Body))
    end
end

print("[Trackstats] Aktif untuk:", player.Name)

while true do
    report()
    task.wait(INTERVAL + math.random(0, 20))
end
