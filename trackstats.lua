
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- CONFIG
local URL = "https://script.google.com/macros/s/AKfycbxqR4g12uiVTmLFbFuFpm57tzpCVEVSX4oENru7H6Vu2QfiLUwzW0UldKFCPzTsDy0N/exec"
local KEY = getgenv().TRACKSTATS_KEY

local ITEMS = {
    "Essence",
    "Golden Seal",
    "Demonic Syringe"
}

local INTERVAL = 30

local req = request or http_request or (syn and syn.request)

if not req then
    warn("[Trackstats] HTTP request tidak tersedia")
    return
end

if not KEY or KEY == "" then
    warn("[Trackstats] KEY belum diatur")
    return
end

-- ANTI DUPLIKASI
if getgenv().TRACKSTATS_RUNNING == game.JobId then
    return
end

getgenv().TRACKSTATS_RUNNING = game.JobId

local function norm(s)
    return tostring(s):lower():gsub("[%s_%-]", "")
end

-- BACA ATTRIBUTE SAMA DENGAN MAIN SCRIPT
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

-- TUNGGU ATTRIBUTE SIAP
for _ = 1, 20 do
    if next(player:GetAttributes()) ~= nil then
        break
    end
    task.wait(0.5)
end

local function getHeader(headers, wanted)
    if type(headers) ~= "table" then
        return nil
    end

    for name, value in pairs(headers) do
        if tostring(name):lower() == wanted:lower() then
            return value
        end
    end

    return nil
end

local function requestCall(options)
    local ok, response = pcall(function()
        return req(options)
    end)

    if not ok then
        return nil, tostring(response)
    end

    return response
end

local function send()
    local payload = {
        key = KEY,
        username = player.Name,
        accountId = player.UserId,
        items = items()
    }

    local body = HttpService:JSONEncode(payload)

    -- Minta respons redirect asli dari Google
    local response, err = requestCall({
        Url = URL,
        Method = "POST",
        Headers = {
            ["Content-Type"] = "text/plain"
        },
        Body = body,
        FollowRedirects = false
    })

    if not response then
        warn("[Trackstats] Request gagal:", err)
        return
    end

    local status = tonumber(
        response.StatusCode or response.Status
    )

    -- Tangani redirect ContentService secara manual
    if status == 301 or status == 302 or
       status == 303 or status == 307 or
       status == 308 then

        local location = getHeader(
            response.Headers or response.headers,
            "Location"
        )

        if not location then
            warn("[Trackstats] Redirect tanpa Location")
            return
        end

        response, err = requestCall({
            Url = location,
            Method = "GET",
            Headers = {
                ["Accept"] = "application/json"
            }
        })

        if not response then
            warn("[Trackstats] Gagal mengikuti redirect:", err)
            return
        end

        status = tonumber(
            response.StatusCode or response.Status
        )
    end

    local responseBody = response.Body or ""
    local decoded

    local valid = pcall(function()
        decoded = HttpService:JSONDecode(responseBody)
    end)

    if status == 200 and valid and decoded.success == true then
        print("[Trackstats] Server OK")
        print("[Trackstats] Active Accounts:", decoded.accounts)
    elseif status == 405 then
        warn("[Trackstats] HTTP 405: redirect belum berhasil ditangani")
        warn("[Trackstats] Periksa halaman diagnostic Web App")
    else
        warn("[Trackstats] Server belum mengonfirmasi data")
        warn("[Trackstats] HTTP:", status)
        warn("[Trackstats] Response:", responseBody)
    end
end

print("[Trackstats] Aktif untuk:", player.Name)

while true do
    send()
    task.wait(INTERVAL)
end
