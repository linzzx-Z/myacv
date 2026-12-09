local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local CFG = getgenv().ReceiverConfig or {}
local function cfg(k, d)
    local v = CFG[k]
    if v == nil then return d end
    return v
end

local WEBHOOK = tostring(cfg("Webhook URL", ""))
local ITEMS = cfg("Items", { "BaryonFragment", "Essence", "GoldenSeal", "DemonicSyringe" })
local DELAY = cfg("Ready Delay", 8)
local HOP_MIN = tonumber(cfg("Hop Min Players", 2)) or 2
local HOP_FLAG = "autotrade_hop.json"
local autoOn = cfg("Auto Accept", true)

local ALLOW = {}
for _, v in ipairs(cfg("Allowed", {})) do ALLOW[tostring(v):lower()] = true end

if getgenv().RECEIVER_RUNNING == game.JobId then return end
getgenv().RECEIVER_RUNNING = game.JobId

if not game:IsLoaded() then game.Loaded:Wait() end

-- ===== Helper =====
local function nice(id)
    return (tostring(id):gsub("(%l)(%u)", "%1 %2"))
end

local function fmt(x)
    local s = tostring(math.floor(x)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", ""))
end

local function count(id)
    local v = player:GetAttribute(id .. "Count")
    return type(v) == "number" and math.floor(v) or 0
end

local function counts()
    local t = {}
    for _, id in ipairs(ITEMS) do t[id] = count(id) end
    return t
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

-- ===== GUI =====
local BG, BAR, TXT, MUTED, PANEL, STROKE =
    Color3.fromRGB(23, 24, 27), Color3.fromRGB(31, 32, 36), Color3.fromRGB(242, 243, 245),
    Color3.fromRGB(138, 141, 147), Color3.fromRGB(29, 30, 34), Color3.fromRGB(44, 46, 51)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local sg = mk("ScreenGui", { Name = "AutoTradeReceiver", ResetOnSpawn = false }, (gethui and gethui()) or game:GetService("CoreGui"))
local win = mk("Frame", {
    Size = UDim2.new(0, 340, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    Position = UDim2.new(0.5, -170, 0.08, 0), BackgroundColor3 = BG, BorderSizePixel = 0,
}, sg)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, win)
mk("UIScale", { Scale = tonumber(cfg("GUI Scale", 1.3)) or 1.3 }, win)
mk("UIStroke", { Color = STROKE, Thickness = 1 }, win)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, win)

local bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BAR, BorderSizePixel = 0, LayoutOrder = 1 }, win)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, bar)
mk("TextLabel", {
    Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
    Text = "AUTO TRADE BY LINZZX Z", TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
}, bar)

local body = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 }, win)
mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
mk("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }, body)

local order = 0
local function nextOrder() order += 1 return order end

local function label(text, size, color, font)
    return mk("TextLabel", {
        Size = UDim2.new(1, 0, 0, size + 6), BackgroundTransparency = 1, Text = text, TextColor3 = color or TXT,
        Font = font or Enum.Font.Gotham, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(),
    }, body)
end

local status = label("Receiver  |  Waiting for trade", 12, Color3.fromRGB(181, 186, 193))

local btnRow = mk("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, body)
local function button(text, x, y, w)
    local b = mk("TextButton", {
        Size = UDim2.new(0, w or 102, 0, 30), Position = UDim2.new(0, x, 0, y or 0), BackgroundColor3 = Color3.fromRGB(38, 40, 45),
        Text = text, TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = true,
    }, btnRow)
    mk("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    mk("UIStroke", { Color = Color3.fromRGB(51, 54, 60), Thickness = 1 }, b)
    return b
end

local bCopy = button("Copy JobId", 0)
local bAuto = button("", 108)
local bEnd = button("End Cycle", 216)
local bHop = button("Hop Server", 0, 36, 318)
bEnd.BackgroundColor3 = Color3.fromRGB(42, 51, 80)
bEnd.TextColor3 = Color3.fromRGB(169, 187, 255)

local function paintAuto()
    bAuto.Text = "Auto Accept: " .. (autoOn and "ON" or "OFF")
    bAuto.BackgroundColor3 = autoOn and Color3.fromRGB(31, 58, 42) or Color3.fromRGB(38, 40, 45)
    bAuto.TextColor3 = autoOn and Color3.fromRGB(127, 224, 160) or TXT
end
paintAuto()

label("BACKPACK", 10, MUTED)
local rows = {}
for _, id in ipairs(ITEMS) do
    local r = mk("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = PANEL, BorderSizePixel = 0, LayoutOrder = nextOrder() }, body)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, r)
    mk("TextLabel", {
        Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1, Text = nice(id),
        TextColor3 = MUTED, Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, r)
    rows[id] = mk("TextLabel", {
        Size = UDim2.new(0.4, -10, 1, 0), Position = UDim2.new(0.6, 0, 0, 0), BackgroundTransparency = 1, Text = "0",
        TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
    }, r)
end

label("THIS CYCLE", 10, MUTED)
local cycleLbl = label("0 trades  |  0 senders", 12, TXT)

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

local function setStatus(t) status.Text = "Receiver  |  " .. t end

-- ===== Cycle =====
local cycle
local function newCycle()
    cycle = { trades = 0, senders = {}, total = {}, started = os.time() }
end
newCycle()

local function senderCount()
    local c = 0
    for _ in pairs(cycle.senders) do c += 1 end
    return c
end

local function refresh()
    for _, id in ipairs(ITEMS) do rows[id].Text = fmt(count(id)) end
    cycleLbl.Text = ("%d trades  |  %d senders"):format(cycle.trades, senderCount())
end

task.spawn(function()
    while true do
        refresh()
        task.wait(1)
    end
end)

-- ===== Tombol =====
bCopy.Activated:Connect(function()
    if setclipboard then pcall(setclipboard, game.JobId) end
    print("[AUTO TRADE] JobId: " .. game.JobId)
    bCopy.Text = "Copied"
    task.delay(1.5, function() bCopy.Text = "Copy JobId" end)
end)

bAuto.Activated:Connect(function()
    autoOn = not autoOn
    paintAuto()
end)

bEnd.Activated:Connect(function()
    if cycle.trades == 0 then
        setStatus("No trades in this cycle")
        task.delay(2, function() setStatus("Waiting for trade") end)
        return
    end

    local dur = os.time() - cycle.started
    local totals = {}
    for _, id in ipairs(ITEMS) do
        local v = cycle.total[id] or 0
        if v > 0 then totals[#totals + 1] = nice(id) .. " " .. v end
    end

    local names = {}
    for name in pairs(cycle.senders) do names[#names + 1] = name end
    table.sort(names)

    local parts = {}
    for _, name in ipairs(names) do
        local it = {}
        for _, id in ipairs(ITEMS) do
            local v = cycle.senders[name][id] or 0
            if v > 0 then it[#it + 1] = nice(id) .. " " .. v end
        end
        parts[#parts + 1] = "||" .. name .. "||" .. "\n-# " .. table.concat(it, "  |  ")
    end

    post("TOTAL ITEM IN THIS CYCLE",
        ("-# %d trades  |  %d senders  |  %dm %ds\n\n"):format(cycle.trades, #names, math.floor(dur / 60), dur % 60)
        .. table.concat(totals, "\n")
        .. "\n\n**By Sender**\n" .. table.concat(parts, "\n"))

    newCycle()
    refresh()
    setStatus("Cycle sent")
    task.delay(2, function() setStatus("Waiting for trade") end)
end)

-- ===== Hop Server =====
local cur
local hopping = false

local function fetchServers(cursor)
    local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s")
        :format(game.PlaceId, cursor and ("&cursor=" .. cursor) or "")
    local body
    local r = request or http_request or (syn and syn.request)
    if r then
        local ok, res = pcall(r, { Url = url, Method = "GET" })
        if ok and res and res.Body then body = res.Body end
    end
    if not body then
        local ok, res = pcall(function() return game:HttpGet(url) end)
        if ok then body = res end
    end
    if not body then return nil end
    local ok, d = pcall(function() return HttpService:JSONDecode(body) end)
    if ok and type(d) == "table" then return d end
end

bHop.Activated:Connect(function()
    if hopping then return end
    if cur and not cur.closed then
        setStatus("Trade in progress")
        task.delay(2, function() setStatus("Waiting for trade") end)
        return
    end
    hopping = true
    setStatus("Finding server...")

    task.spawn(function()
        local best, cursor = nil, nil
        for _ = 1, 3 do
            local d = fetchServers(cursor)
            if not d or type(d.data) ~= "table" then break end
            for _, sv in ipairs(d.data) do
                local pl, mx = tonumber(sv.playing) or 0, tonumber(sv.maxPlayers) or 0
                if sv.id ~= game.JobId and pl >= HOP_MIN and pl < mx - 1 then
                    if not best or pl < best.playing then best = sv end
                end
            end
            if best or not d.nextPageCursor then break end
            cursor = d.nextPageCursor
        end

        if not best then
            setStatus("No server found")
            hopping = false
            task.delay(3, function() setStatus("Waiting for trade") end)
            return
        end

        setStatus(("Hopping (%d players)"):format(best.playing))
        if writefile then pcall(writefile, HOP_FLAG, "1") end
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, player) end)
        -- kalau teleport berhasil, script ini berhenti; sampai sini berarti gagal
        task.wait(15)
        if isfile and delfile and isfile(HOP_FLAG) then pcall(delfile, HOP_FLAG) end
        setStatus("Hop failed")
        hopping = false
        task.delay(3, function() setStatus("Waiting for trade") end)
    end)
end)

-- JobId server ini ke console; kirim ke webhook kalau baru pindah server
print("[AUTO TRADE] JobId: " .. game.JobId)
if isfile and isfile(HOP_FLAG) then
    if delfile then pcall(delfile, HOP_FLAG) end
    post("AUTO TRADE", "-# New server\n\nJobId : " .. game.JobId)
end

-- ===== Trade =====
local T = RS:WaitForChild("Remotes"):WaitForChild("Trade")

T:WaitForChild("Closed").OnClientEvent:Connect(function(d)
    if cur then
        cur.closed = true
        cur.reason = type(d) == "table" and d.Reason or "?"
    end
end)

T:WaitForChild("Incoming").OnClientEvent:Connect(function(d)
    if not autoOn or type(d) ~= "table" then return end
    if next(ALLOW) and not (ALLOW[tostring(d.Name):lower()] or ALLOW[tostring(d.UserId)]) then return end
    if cur and not cur.closed then return end

    local s = { sender = tostring(d.Name), before = counts(), closed = false }
    cur = s

    task.spawn(function()
        setStatus("Trade from " .. s.sender)
        pcall(function() T.Respond:InvokeServer({ Accept = true, From = d.UserId }) end)
        task.wait(DELAY)

        local t0 = os.clock()
        while not s.closed and os.clock() - t0 < 90 do
            pcall(function() T.Ready:InvokeServer(true) end)
            task.wait(0.4)
            pcall(function() T.Accept:InvokeServer(nil) end)
            task.wait(1.1)
        end

        if s.closed and s.reason == "Completed" then
            task.wait(2)
            local after = counts()
            local lines, got = {}, false
            local rec = cycle.senders[s.sender] or {}
            for _, id in ipairs(ITEMS) do
                local delta = after[id] - s.before[id]
                if delta > 0 then
                    got = true
                    lines[#lines + 1] = delta .. " " .. nice(id)
                    rec[id] = (rec[id] or 0) + delta
                    cycle.total[id] = (cycle.total[id] or 0) + delta
                end
            end
            if got then
                cycle.senders[s.sender] = rec
                cycle.trades += 1
                post("AUTO TRADE", "-# Items received\n\nFrom : " .. "||" .. s.sender .. "||" .. "\n\n" .. table.concat(lines, "\n"))
            end
            refresh()
        end

        setStatus("Waiting for trade")
    end)
end)
