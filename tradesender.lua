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

local RECEIVER = tostring(cfg("Receiver Username", ""))
local JOB_ID = tostring(cfg("Job Id", ""))
local PLACE_ID = cfg("Place Id", 133151378618377)
local JOIN_RETRY = cfg("Join Retry", 5)
local ITEMS = cfg("Items", { "Essence", "GoldenSeal", "DemonicSyringe" })
for i, v in ipairs(ITEMS) do ITEMS[i] = (tostring(v):gsub("[%s_%-]", "")) end
local MAX = tonumber(cfg("Max Per Item", 0)) or 0
local WAIT = cfg("Accept Wait", 5)
local EXIT = cfg("Exit When Done", true)
local EXIT_DELAY = cfg("Exit Delay", 3)
local WEBHOOK = tostring(cfg("Webhook URL", ""))

if getgenv().TRADE_RUNNING == game.JobId then return end
getgenv().TRADE_RUNNING = game.JobId

if not game:IsLoaded() then game.Loaded:Wait() end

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

if RECEIVER == "" then log("Receiver Username belum diatur") return end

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

local function exitGame()
    if not EXIT then return end
    log(("Exit in %ds"):format(EXIT_DELAY))
    task.wait(EXIT_DELAY)
    game:Shutdown()
end

do
    local empty = true
    for _ = 1, 3 do
        if remaining() > 0 then empty = false break end
        task.wait(3)
    end
    if empty then
        log("Backpack empty")
        exitGame()
        return
    end
    local p = {}
    for _, id in ipairs(ITEMS) do p[#p + 1] = count(id) .. " " .. nice(id) end
    log("Backpack: " .. table.concat(p, ", "))
end

-- ===== Join JobId =====
if JOB_ID ~= "" and game.JobId ~= JOB_ID then
    log("Joining server...")
    TeleportService.TeleportInitFailed:Connect(function(p, result, msg)
        if p == player then log("Join failed: " .. tostring(result)) end
    end)
    while game.JobId ~= JOB_ID do
        pcall(function() TeleportService:TeleportToPlaceInstance(PLACE_ID, JOB_ID, player) end)
        task.wait(JOIN_RETRY)
    end
end

log("Joined server")

-- ===== Cari receiver (username) =====
local function findReceiver()
    local want = RECEIVER:lower()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player and (p.Name:lower() == want or p.DisplayName:lower() == want) then
            return p
        end
    end
end

local rec
local tw = os.clock()
log("Waiting for receiver...")
while not rec and os.clock() - tw < 180 do
    rec = findReceiver()
    if not rec then task.wait(1) end
end
if not rec then log("Receiver not found") return end
log("Receiver found: " .. rec.Name)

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

local failures = 0
while remaining() > 0 and failures < 30 do
    closed, reason = false, nil
    local before = {}
    for _, id in ipairs(ITEMS) do before[id] = count(id) end

    call("Request", rec.UserId)
    log("Trade request sent")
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
            if d > 0 then lines[#lines + 1] = d .. " " .. nice(id) end
        end
        log("Trade completed")
        post("AUTO TRADE",
            "-# Trade completed\n\nFrom : " .. "||" .. player.Name .. "||" .. "\nTo : " .. "||" .. rec.Name .. "||"
            .. "\n\n**Items Sent**\n" .. table.concat(lines, "\n"))
        log("Webhook sent")
        failures = 0
    else
        failures += 1
        log("Not completed: " .. tostring(reason or ser(lastErr)))
        call("Cancel")
        task.wait(3)
    end
end

if remaining() == 0 then
    log("Backpack empty")
    exitGame()
else
    log("Stopped, items left: " .. remaining())
end
