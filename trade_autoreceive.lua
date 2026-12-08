local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer

local CFG = getgenv().AutoReceiveConfig or {}
local function cfg(k, d)
    local v = CFG[k]
    if v == nil then return d end
    return v
end

local JOB_ID = tostring(cfg("Job Id", ""))
local PLACE_ID = cfg("Place Id", 133151378618377)
local JOIN_RETRY = cfg("Join Retry", 5)
local DELAY = cfg("Ready Delay", 5)
local EXIT = cfg("Exit When Done", true)
local EXIT_DELAY = cfg("Exit Delay", 3)
local TARGET = tonumber(cfg("Trades Before Exit", 1)) or 1

local ALLOW = {}
for _, v in ipairs(cfg("Allowed", {})) do ALLOW[tostring(v):lower()] = true end

if getgenv().AUTORECEIVE_RUNNING == game.JobId then return end
getgenv().AUTORECEIVE_RUNNING = game.JobId

if not game:IsLoaded() then game.Loaded:Wait() end

-- ===== GUI (console) =====
local BG, BAR, TXT, MUTED = Color3.fromRGB(23, 24, 27), Color3.fromRGB(31, 32, 36), Color3.fromRGB(242, 243, 245), Color3.fromRGB(181, 186, 193)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local sg = mk("ScreenGui", { Name = "AutoReceive", ResetOnSpawn = false }, (gethui and gethui()) or game:GetService("CoreGui"))
local win = mk("Frame", { Size = UDim2.new(0, 340, 0, 220), Position = UDim2.new(0.5, -170, 0.1, 0), BackgroundColor3 = BG, BorderSizePixel = 0 }, sg)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, win)
mk("UIScale", { Scale = tonumber(cfg("GUI Scale", 1.3)) or 1.3 }, win)
mk("UIStroke", { Color = Color3.fromRGB(44, 46, 51), Thickness = 1 }, win)
local bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BAR, BorderSizePixel = 0 }, win)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, bar)
mk("TextLabel", {
    Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 12, 0, 0), BackgroundTransparency = 1,
    Text = "AUTO RECEIVE BY LINZZX Z", TextColor3 = TXT, Font = Enum.Font.GothamBold, TextSize = 12,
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

local function exitGame()
    if not EXIT then return end
    log(("Exit in %ds"):format(EXIT_DELAY))
    task.wait(EXIT_DELAY)
    game:Shutdown()
end

-- ===== Join JobId =====
if JOB_ID ~= "" and game.JobId ~= JOB_ID then
    log("Joining server...")
    TeleportService.TeleportInitFailed:Connect(function(p, result)
        if p == player then log("Join failed: " .. tostring(result)) end
    end)
    while game.JobId ~= JOB_ID do
        pcall(function() TeleportService:TeleportToPlaceInstance(PLACE_ID, JOB_ID, player) end)
        task.wait(JOIN_RETRY)
    end
end

log("Joined server")

-- ===== Terima trade =====
local T = RS:WaitForChild("Remotes"):WaitForChild("Trade")
local cur
local trades = 0

T:WaitForChild("Closed").OnClientEvent:Connect(function(d)
    if cur then
        cur.closed = true
        cur.reason = type(d) == "table" and d.Reason or "?"
    end
end)

T:WaitForChild("Incoming").OnClientEvent:Connect(function(d)
    if type(d) ~= "table" then return end
    if next(ALLOW) and not (ALLOW[tostring(d.Name):lower()] or ALLOW[tostring(d.UserId)]) then return end
    if cur and not cur.closed then return end

    local s = { closed = false, sender = tostring(d.Name) }
    cur = s

    task.spawn(function()
        log("Trade from " .. s.sender)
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
            trades += 1
            log("Trade completed (" .. trades .. ")")
            if TARGET > 0 and trades >= TARGET then
                exitGame()
            end
        else
            log("Not completed: " .. tostring(s.reason or "timeout"))
        end
    end)
end)

log("Waiting for trade...")
