local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local CFG = getgenv().TradeConfig or {}
local function cfg(k, d)
    local v = CFG[k]
    if v == nil then return d end
    return v
end

-- "Receiver Username" bisa 1 nama (string) atau beberapa nama (table); kosong = receiver mana saja
local WANT = {}
do
    local r = cfg("Receiver Username", {})
    if type(r) == "string" then r = { r } end
    for _, v in ipairs(r) do
        if tostring(v) ~= "" then WANT[tostring(v):lower()] = true end
    end
end

local TRADE_URL = tostring(cfg("Trade URL", ""))
local TRADE_KEY = tostring(cfg("Trade Key", ""))
local PLACE_ID = cfg("Place Id", 133151378618377)
local JOIN_RETRY = cfg("Join Retry", 5)
local POLL = tonumber(cfg("Poll Delay", 30)) or 30
local MAX_FAIL = tonumber(cfg("Max Failures", 40)) or 40
local ITEMS = cfg("Items", { "Essence", "GoldenSeal", "DemonicSyringe", "PermafrostSyringe", "MutateMachine" })
for i, v in ipairs(ITEMS) do ITEMS[i] = (tostring(v):gsub("[%s_%-]", "")) end
local MAX = tonumber(cfg("Max Per Item", 0)) or 0
local WAIT = cfg("Accept Wait", 5)
local FINISH = cfg("Finish When Done", true)
local SHUTDOWN = cfg("Shutdown When Done", false)
local EXIT_DELAY = cfg("Exit Delay", 3)
local WEBHOOK = tostring(cfg("Webhook URL", ""))

if getgenv().TRADE_RUNNING == game.JobId then return end
getgenv().TRADE_RUNNING = game.JobId

if not game:IsLoaded() then game.Loaded:Wait() end

local function track(t)
    if WService and WService.track then pcall(WService.track, t) end
end

-- ===== GUI (console) =====
local BG, BAR, TXT, MUTED = Color3.fromRGB(23, 24, 27), Color3.fromRGB(31, 32, 36), Color3.fromRGB(242, 243, 245), Color3.fromRGB(181, 186, 193)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local sg = mk("ScreenGui", { Name = "AutoTrade", ResetOnSpawn = false }, (gethui and gethui()) or game:GetService("CoreGui"))
local win = mk("Frame", { Size = UDim2.new(0, 340, 0, 240), Position = UDim2.new(0.5, -170, 0.1, 0), BackgroundColor3 = BG, BorderSizePixel = 0 }, sg)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, win)
mk("UIScale", { Scale = tonumber(cfg("GUI Scale", 1.3)) or 1.3 }, win)
mk("UIStroke", { Color = Color3.fromRGB(44, 46, 51), Thickness = 1 }, win)
local bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BAR, BorderSizePixel = 0 }, win)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, bar)
mk("TextLabel", {
    Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
    Text = "AUTO TRADE BY LINZZX Z", TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
}, bar)

local box = mk("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -48), Position = UDim2.new(0, 10, 0, 40),
    BackgroundColor3 = Color3.fromRGB(15, 16, 18), BorderSizePixel = 0, ScrollBarThickness = 3,
    CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, win)
mk("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, box)
mk("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4) }, box)

local dragging, dragStart, startPos
bar.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        dragging, dragStart, startPos = true, i.Position, win.Position
        i.Changed:Connect(function()
            if i.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UIS.InputChanged:Connect(function(i)
    if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local d = i.Position - dragStart
        win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

local n = 0
local function log(msg)
    n += 1
    mk("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        Text = ("[%s] %s"):format(os.date("%H:%M:%S"), msg), TextColor3 = MUTED, Font = Enum.Font.Code,
        TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = n,
    }, box)
    if n > 50 then
        local first = box:FindFirstChildWhichIsA("TextLabel")
        if first then first:Destroy() end
    end
    task.defer(function() box.CanvasPosition = Vector2.new(0, 1e6) end)
end

-- ===== Helper =====
local function nice(id)
    return (tostring(id):gsub("(%l)(%u)", "%1 %2"))
end

local function ser(v)
    if type(v) ~= "table" then return tostring(v) end
    local o = {}
    for k, x in pairs(v) do o[#o + 1] = tostring(k) .. "=" .. tostring(x) end
    return "{" .. table.concat(o, ",") .. "}"
end

local req = request or http_request or (syn and syn.request)

local function post(title, desc)
    if WEBHOOK == "" or not req then return end
    pcall(req, {
        Url = WEBHOOK,
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode({
            embeds = {{
                title = title,
                description = desc,
                color = 0x2B2D31,
                footer = { text = "AUTO TRADE  |  @Linzzx Z" },
                timestamp = DateTime.now():ToIsoDate(),
            }}
        }),
    })
end

if TRADE_URL == "" or TRADE_KEY == "" then
    log("Trade URL / Trade Key belum diatur")
    return
end

-- ===== Apps Script =====
local function api(q)
    if not req then return nil end
    q.key = TRADE_KEY
    local parts = {}
    for k, v in pairs(q) do
        parts[#parts + 1] = k .. "=" .. HttpService:UrlEncode(tostring(v))
    end
    local sep = TRADE_URL:find("?", 1, true) and "&" or "?"
    local ok, res = pcall(req, { Url = TRADE_URL .. sep .. table.concat(parts, "&"), Method = "GET" })
    if not ok or not res or not res.Body then return nil end
    local ok2, d = pcall(function() return HttpService:JSONDecode(res.Body) end)
    if ok2 and type(d) == "table" and d.ok ~= false then return d end
end

-- daftarkan nama sender (receiver tidak menghitung nama ini saat memutuskan hop)
api({ a = "get", n = player.Name })

-- tunggu data akun benar-benar termuat (hindari "Backpack empty" palsu)
do
    local t0 = os.clock()
    while player:GetAttribute("Rebirths") == nil and os.clock() - t0 < 40 do
        task.wait(0.5)
    end
    task.wait(3)
end

local function count(id)
    local want = (tostring(id) .. "Count"):lower():gsub("[^%w]", "")
    for k, v in pairs(player:GetAttributes()) do
        if (tostring(k):lower():gsub("[^%w]", "")) == want and type(v) == "number" then
            return math.floor(v)
        end
    end
    return 0
end

local function remaining()
    local t = 0
    for _, id in ipairs(ITEMS) do t += count(id) end
    return t
end

local sentTotal = 0

local function finishUp()
    log("Backpack empty")
    track({ Status = "Done", Sent = sentTotal })
    if FINISH and WService and WService.finish then
        log("Finish: account moved to pool")
        pcall(WService.finish, "items sent")
        task.wait(10)
    elseif SHUTDOWN then
        log(("Exit in %ds"):format(EXIT_DELAY))
        task.wait(EXIT_DELAY)
        game:Shutdown()
    else
        log("Done, idle")
    end
end

do
    local empty = true
    for _ = 1, 3 do
        if remaining() > 0 then empty = false break end
        task.wait(3)
    end
    if empty then
        finishUp()
        return
    end
    local p = {}
    for _, id in ipairs(ITEMS) do p[#p + 1] = count(id) .. " " .. nice(id) end
    log("Backpack: " .. table.concat(p, ", "))
end

-- ===== Pilih receiver dan join servernya =====
local joinJob = nil
local flagged = {}

TeleportService.TeleportInitFailed:Connect(function(p, result)
    if p ~= player then return end
    log("Join failed: " .. tostring(result))
    -- server penuh: tandai supaya receiver berhenti menerima sender baru lalu pindah server
    if result == Enum.TeleportResult.GameFull and joinJob then
        flagged[joinJob] = true
        api({ a = "full", j = joinJob })
        log("Server full, receiver notified")
    end
end)

local function allowed(name)
    if not next(WANT) then return true end
    return WANT[tostring(name):lower()] == true
end

local function hash(s)
    local h = 0
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
    return h
end

-- return data receiver {n, job, s} atau nil + alasan
local function target()
    local d = api({ a = "get", n = player.Name })
    if not d or type(d.receivers) ~= "table" then return nil, "Apps Script unreachable" end

    local ready, any = {}, false
    for _, r in ipairs(d.receivers) do
        if allowed(r.n) then
            any = true
            -- sudah di server receiver yang masih melayani: tetap di sini
            if r.job == game.JobId and (r.s == "ready" or r.s == "draining") then return r end
            if r.s == "ready" and not flagged[r.job] then ready[#ready + 1] = r end
        end
    end
    if #ready == 0 then
        return nil, any and "Receiver finding server" or "Receiver offline"
    end
    table.sort(ready, function(a, b) return tostring(a.n) < tostring(b.n) end)
    return ready[hash(player.Name) % #ready + 1]
end

local lastMsg, waitN = nil, 0
local function waitServer()
    while true do
        local r, why = target()
        if r and r.job == game.JobId then
            lastMsg, waitN = nil, 0
            return r
        end
        if r then
            joinJob = r.job
            log("Joining " .. tostring(r.n) .. "...")
            track({ Status = "Joining " .. tostring(r.n) })
            pcall(function() TeleportService:TeleportToPlaceInstance(PLACE_ID, r.job, player) end)
            -- teleport berhasil = script ini berhenti; sampai sini berarti gagal
            task.wait(JOIN_RETRY)
        else
            if why ~= lastMsg then
                log(why)
                track({ Status = why })
                lastMsg, waitN = why, 0
            end
            waitN += 1
            -- makin lama menunggu, makin jarang cek (maks 2x)
            local mul = waitN > 6 and 2 or 1
            task.wait(POLL * mul * (0.8 + math.random() * 0.4))
        end
    end
end

local function findReceiver(name)
    local want = tostring(name):lower()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and p.Name:lower() == want then
            return p
        end
    end
end

-- ===== Trade =====
local T = RS:WaitForChild("Remotes"):WaitForChild("Trade")
local closed, reason = false, nil
T:WaitForChild("Closed").OnClientEvent:Connect(function(d)
    closed = true
    reason = type(d) == "table" and d.Reason or "?"
end)

local function call(name, ...)
    local a = table.pack(...)
    return pcall(function() return T[name]:InvokeServer(unpack(a, 1, a.n)) end)
end

local function good(ok, r)
    return ok and r ~= false and not (type(r) == "table" and r.Success == false)
end

local cap = MAX > 0 and MAX or math.huge

local function offerList()
    local l = {}
    for _, id in ipairs(ITEMS) do
        for i = 1, math.min(count(id), cap) do
            l[#l + 1] = ("Cosmetic:%s:%d"):format(id, i)
        end
    end
    return l
end

local function describe()
    local p = {}
    for _, id in ipairs(ITEMS) do
        local c = math.min(count(id), cap)
        if c > 0 then p[#p + 1] = c .. " " .. nice(id) end
    end
    return table.concat(p, ", ")
end

local function tradeWith(rec)
    local failures = 0
    while remaining() > 0 and failures < MAX_FAIL and rec.Parent == Players do
        closed, reason = false, nil
        local before = {}
        for _, id in ipairs(ITEMS) do before[id] = count(id) end

        call("Request", rec.UserId)
        log("Trade request sent")
        track({ Status = "Trading" })
        task.wait(WAIT)

        local list = offerList()
        local sent, lastErr = false, nil
        local t0 = os.clock()
        while os.clock() - t0 < 20 and not closed do
            local ok, r = call("Offer", list)
            if good(ok, r) then sent = true break end
            lastErr = r
            task.wait(1.5)
        end

        if sent then
            log("Offer sent: " .. describe())
            call("Ready", true)
            log("Ready")
            local t1 = os.clock()
            while not closed and os.clock() - t1 < 60 do
                call("Accept", nil)
                task.wait(1.5)
            end
        end

        if closed and reason == "Completed" then
            task.wait(3)
            local lines = {}
            for _, id in ipairs(ITEMS) do
                local d = before[id] - count(id)
                if d > 0 then
                    lines[#lines + 1] = d .. " " .. nice(id)
                    sentTotal += d
                end
            end
            log("Trade completed")
            post("AUTO TRADE",
                "-# Trade completed\n\nFrom : " .. player.Name .. "\nTo : " .. rec.Name
                .. "\n\n**Items Sent**\n" .. table.concat(lines, "\n"))
            log("Webhook sent")
            track({ Sent = sentTotal })
            failures = 0
        else
            failures += 1
            log("Not completed (queue): " .. tostring(reason or ser(lastErr)))
            call("Cancel")
            task.wait(3)
        end
    end
    return failures
end

-- ===== Loop utama =====
while remaining() > 0 do
    local info = waitServer()
    log("Joined server of " .. tostring(info.n))

    local rec
    local tw = os.clock()
    log("Waiting for receiver...")
    while not rec and os.clock() - tw < 45 do
        rec = findReceiver(info.n)
        if not rec then task.wait(1) end
    end

    if rec then
        log("Receiver found: " .. rec.Name)
        local failures = tradeWith(rec)
        if remaining() > 0 and failures >= MAX_FAIL then
            log("Trade failed, retry in 30s")
            task.wait(30)
        end
    else
        log("Receiver not in server")
        task.wait(POLL)
    end
end

finishUp()
