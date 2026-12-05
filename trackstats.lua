
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- CONFIG
local URL = "https://script.google.com/macros/s/AKfycbwXjGtHHRcSj1B2jfUOT9eDXn3prrsHVJRpsJpRH4Jpo7boFcqr6juEvXY8vjzfYUDJxQ/exec"
local KEY = getgenv().TRACKSTATS_KEY

local ITEMS = {
    "Essence",
    "Golden Seal",
    "Demonic Syringe"
}

local INTERVAL = 30

-- ANTI DUPLIKASI PER SERVER
if getgenv().TRACKSTATS_RUNNING == game.JobId then
    return
end

getgenv().TRACKSTATS_RUNNING = game.JobId

-- HTTP REQUEST
local req = request or http_request or (syn and syn.request)

if not req then
    warn("[Trackstats] HTTP request tidak tersedia")
    return
end

if not KEY or KEY == "" then
    warn("[Trackstats] TRACKSTATS_KEY belum diatur")
    return
end

-- NORMALISASI
local function norm(s)
    return tostring(s):lower():gsub("[%s_%-]", "")
end

-- BACA INVENTORY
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

-- TUNGGU DATA PLAYER
print("[Trackstats] Menunggu data player...")

for _ = 1, 20 do
    if next(player:GetAttributes()) ~= nil then
        break
    end
    task.wait(0.5)
end

-- KIRIM DATA
local webhookConnected = false

local function send()
    local payload = {
        key = KEY,
        username = player.Name,
        accountId = player.UserId,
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

    if not success then
        warn("[Trackstats] Request gagal:", response)
        return
    end

    local status = response.StatusCode or response.Status
    local body = response.Body or ""

    local decoded
    local valid, decodeError = pcall(function()
        decoded = HttpService:JSONDecode(body)
    end)

    if status == 200 and valid and decoded.success == true then
        if not webhookConnected then
            print("[Trackstats] Webhook Connected")
            webhookConnected = true
        end

        print("[Trackstats] Data Updated:", player.Name)
        print("[Trackstats] Active Accounts:", decoded.accounts)

    else
        warn("[Trackstats] Webhook Update Failed")
        warn("[Trackstats] HTTP:", status)
        warn("[Trackstats] Response:", body)
    end
end

-- MAIN LOOP
print("[Trackstats] Aktif untuk:", player.Name)
print("[Trackstats] Account ID:", player.UserId)

while true do
    send()
    task.wait(INTERVAL)
end
