
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- CONFIG
local URL = "https://script.google.com/macros/s/AKfycbwXjGtHHRcSj1B2jfUOT9eDXn3prrsHVJRpsJpRH4Jpo7boFcqr6juEvXY8vjzfYUDJxQ/exec"
local KEY = "Trackstats_2026_Sap_X9KM"

local ITEMS = {
    "Essence",
    "Golden Seal",
    "Demonic Syringe"
}

local INTERVAL = 30

-- ANTI DUPLIKASI
if getgenv().TRACKSTATS_RUNNING then
    return
end
getgenv().TRACKSTATS_RUNNING = true

local req = request or http_request or (syn and syn.request)

if not req then
    warn("[Trackstats] HTTP request tidak tersedia")
    getgenv().TRACKSTATS_RUNNING = nil
    return
end

-- NORMALISASI SAMA DENGAN MAIN SCRIPT
local function norm(s)
    return tostring(s):lower():gsub("[%s_%-]", "")
end

-- BACA INVENTORY DARI PLAYER ATTRIBUTES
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

-- TUNGGU DATA PLAYER SIAP
for _ = 1, 20 do
    if next(player:GetAttributes()) ~= nil then
        break
    end
    task.wait(0.5)
end

local function send()
    local payload = {
        key = KEY,
        username = player.Name,
        userId = player.UserId,
        items = items()
    }

    local success, response = pcall(function()
        return req({
            Url = URL,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json"
            },
            Body = HttpService:JSONEncode(payload)
        })
    end)

    if success then
        print("[Trackstats] Data terkirim:", player.Name)
    else
        warn("[Trackstats] Gagal mengirim:", response)
    end
end

print("[Trackstats] Aktif untuk", player.Name)

while true do
    send()
    task.wait(INTERVAL)
end
