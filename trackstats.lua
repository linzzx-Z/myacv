local HttpService = game:GetService("HttpService")
local player = game:GetService("Players").LocalPlayer

local URL = getgenv().TRACKSTATS_URL
local KEY = getgenv().TRACKSTATS_KEY
local INTERVAL = 30

local ITEMS = { "Essence", "Golden Seal", "Demonic Syringe" }

local req = request or http_request or (syn and syn.request)
if not req then warn("[Trackstats] HTTP request tidak tersedia") return end
if not URL or URL == "" then warn("[Trackstats] URL belum diatur") return end
if not KEY or KEY == "" then warn("[Trackstats] KEY belum diatur") return end

if getgenv().TRACKSTATS_RUNNING == game.JobId then return end
getgenv().TRACKSTATS_RUNNING = game.JobId

local function norm(s)
    return (tostring(s):lower():gsub("[%s_%-]", ""))
end

local function items()
    local t = {}
    local attrs = player:GetAttributes()
    for _, n in ipairs(ITEMS) do
        local key = norm(n) .. "count"
        t[n] = 0
        for a, v in pairs(attrs) do
            if norm(a) == key and type(v) == "number" then
                t[n] = v
                break
            end
        end
    end
    return t
end

for _ = 1, 20 do
    if next(player:GetAttributes()) ~= nil then break end
    task.wait(0.5)
end

local function enc(s) return HttpService:UrlEncode(tostring(s)) end

local function send()
    local it = items()
    local url = ("%s?key=%s&accountId=%s&username=%s&e=%d&g=%d&d=%d"):format(
        URL, enc(KEY), enc(player.UserId), enc(player.Name),
        math.floor(it["Essence"]), math.floor(it["Golden Seal"]), math.floor(it["Demonic Syringe"])
    )

    local ok, res = pcall(req, { Url = url, Method = "GET" })
    if not ok or not res then
        warn("[Trackstats] Request gagal:", tostring(res))
        return
    end

    local status = tonumber(res.StatusCode or res.Status)
    local decoded
    pcall(function() decoded = HttpService:JSONDecode(res.Body or "") end)

    if not (status == 200 and decoded and decoded.success == true) then
        warn("[Trackstats] Gagal. HTTP:", status, (res.Body or ""):sub(1, 200))
    end
end

print("[Trackstats] Aktif untuk:", player.Name)

while true do
    send()
    task.wait(INTERVAL)
end
