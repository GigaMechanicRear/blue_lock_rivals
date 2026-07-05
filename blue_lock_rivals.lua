--[[
    Blue Lock: Rivals Hub | Rayfield UI
    Auto Dribble & Score / Auto Win / Player ESP / Ball ESP / Speed Boost
]]

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local Window = Rayfield:CreateWindow({
    Name = "Blue Lock Rivals Hub",
    LoadingTitle = "NightmareHub",
    LoadingSubtitle = "Enjoy!",
    Theme = "Default",
    ConfigurationSaving = { Enabled = false }
})

local State = {
    AutoScore = false,
    AutoWin = false,
    PlayerESP = false,
    BallESP = false,
    SpeedBoost = false,
    WalkSpeed = 16,
    TweenSpeed = 60, -- studs/sec toward goal
}

-- ================= Helpers =================
local function getRoot()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hrp and hum and hum.Health > 0 then return hrp, hum end
    return nil
end

local function findBall()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower():find("ball") and not obj:IsDescendantOf(LocalPlayer.Character or nil) then
            return obj
        end
    end
    return nil
end

-- enemy goal = the Goal model furthest from our spawn side / not our team's
local function findEnemyGoal()
    local hrp = getRoot()
    if not hrp then return nil end
    local goals = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name:lower():find("goal") and (obj:IsA("Model") or obj:IsA("BasePart")) then
            local part = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")) or obj
            if part then table.insert(goals, part) end
        end
    end
    if #goals == 0 then return nil end
    -- enemy goal is the one farther away from us at kickoff position
    table.sort(goals, function(a, b)
        return (a.Position - hrp.Position).Magnitude > (b.Position - hrp.Position).Magnitude
    end)
    return goals[1]
end

local function hasBall()
    local ball = findBall()
    local hrp = getRoot()
    if not ball or not hrp then return false, ball end
    -- ball is "ours" if welded/close to our character
    if ball:FindFirstAncestorWhichIsA("Model") == LocalPlayer.Character then return true, ball end
    return (ball.Position - hrp.Position).Magnitude < 8, ball
end

-- find and fire the shoot remote (names vary: Shoot, Kick, Shot)
local function fireShoot(goalPos)
    local fired = false
    pcall(function()
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            local n = obj.Name:lower()
            if (n:find("shoot") or n:find("kick") or n:find("shot")) then
                if obj:IsA("RemoteEvent") then
                    obj:FireServer(goalPos)
                    fired = true
                elseif obj:IsA("RemoteFunction") then
                    obj:InvokeServer(goalPos)
                    fired = true
                end
            end
        end
    end)
    if not fired then
        -- fallback: simulate a click (most soccer games shoot on M1)
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2, 0, true, game, 1)
            VirtualInputManager:SendMouseButtonEvent(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2, 0, false, game, 1)
        end)
    end
end

local function tweenTo(pos)
    local hrp = getRoot()
    if not hrp then return end
    local dist = (pos - hrp.Position).Magnitude
    local tween = TweenService:Create(hrp, TweenInfo.new(dist / State.TweenSpeed, Enum.EasingStyle.Linear), {
        CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    })
    tween:Play()
    tween.Completed:Wait()
end

-- ================= Auto Dribble / Score =================
task.spawn(function()
    while true do
        if State.AutoScore then
            pcall(function()
                local owned, ball = hasBall()
                if owned and ball then
                    local goal = findEnemyGoal()
                    if goal then
                        tweenTo(goal.Position - (goal.Position - ball.Position).Unit * 12)
                        fireShoot(goal.Position)
                    end
                end
            end)
        end
        task.wait(0.4)
    end
end)

-- ================= Auto Win (steal -> carry -> score) =================
task.spawn(function()
    while true do
        if State.AutoWin then
            pcall(function()
                local hrp = getRoot()
                local ball = findBall()
                if hrp and ball then
                    local owned = select(1, hasBall())
                    if not owned then
                        -- intercept: teleport onto the ball
                        hrp.CFrame = CFrame.new(ball.Position + Vector3.new(0, 2, 0))
                        task.wait(0.25)
                    else
                        local goal = findEnemyGoal()
                        if goal then
                            hrp.CFrame = CFrame.new(goal.Position - (goal.Position - hrp.Position).Unit * 10 + Vector3.new(0, 3, 0))
                            task.wait(0.1)
                            fireShoot(goal.Position)
                        end
                    end
                end
            end)
        end
        task.wait(0.6)
    end
end)

-- ================= Player ESP =================
local espFolder = Instance.new("Folder")
espFolder.Name = "BLRivalsESP"
espFolder.Parent = game:GetService("CoreGui")

local espObjects = {}

local function removeESP(plr)
    if espObjects[plr] then
        espObjects[plr]:Destroy()
        espObjects[plr] = nil
    end
end

RunService.Heartbeat:Connect(function()
    for _, plr in ipairs(Players:GetPlayers()) do
        local char = plr.Character
        if State.PlayerESP and plr ~= LocalPlayer and char and char:FindFirstChild("HumanoidRootPart") then
            if not espObjects[plr] then
                local hl = Instance.new("Highlight")
                hl.FillTransparency = 0.55
                hl.OutlineColor = Color3.new(1, 1, 1)
                hl.Parent = espFolder
                espObjects[plr] = hl
            end
            local hl = espObjects[plr]
            hl.Adornee = char
            -- team color: teammates green-ish via TeamColor, enemies red
            if plr.Team and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
                hl.FillColor = plr.TeamColor and plr.TeamColor.Color or Color3.fromRGB(60, 160, 255)
            else
                hl.FillColor = Color3.fromRGB(255, 45, 45)
            end
        else
            removeESP(plr)
        end
    end
end)
Players.PlayerRemoving:Connect(removeESP)

-- ================= Ball ESP =================
local ballGui = Instance.new("BillboardGui")
ballGui.Size = UDim2.new(0, 120, 0, 34)
ballGui.StudsOffset = Vector3.new(0, 3, 0)
ballGui.AlwaysOnTop = true
ballGui.Enabled = false
ballGui.Parent = espFolder
local ballLabel = Instance.new("TextLabel")
ballLabel.Size = UDim2.new(1, 0, 1, 0)
ballLabel.BackgroundTransparency = 1
ballLabel.TextColor3 = Color3.fromRGB(255, 230, 60)
ballLabel.TextStrokeTransparency = 0
ballLabel.TextScaled = true
ballLabel.Parent = ballGui

RunService.Heartbeat:Connect(function()
    if State.BallESP then
        local ball = findBall()
        local hrp = getRoot()
        if ball and hrp then
            ballGui.Adornee = ball
            ballGui.Enabled = true
            ballLabel.Text = string.format("BALL [%dm]", math.floor((ball.Position - hrp.Position).Magnitude))
            return
        end
    end
    ballGui.Enabled = false
end)

-- ================= Speed Boost =================
RunService.Heartbeat:Connect(function()
    if State.SpeedBoost then
        local _, hum = getRoot()
        if hum and hum.WalkSpeed ~= State.WalkSpeed then
            hum.WalkSpeed = State.WalkSpeed
        end
    end
end)

-- ================= UI =================
local MainTab = Window:CreateTab("Main", 4483362458)

MainTab:CreateToggle({
    Name = "Auto Dribble & Score",
    CurrentValue = false,
    Callback = function(Value) State.AutoScore = Value end
})

MainTab:CreateToggle({
    Name = "Auto Win (steal + score loop)",
    CurrentValue = false,
    Callback = function(Value) State.AutoWin = Value end
})

MainTab:CreateSlider({
    Name = "Dribble Tween Speed",
    Range = {20, 150},
    Increment = 5,
    CurrentValue = 60,
    Callback = function(Value) State.TweenSpeed = Value end
})

local VisualTab = Window:CreateTab("Visuals", 4483362458)

VisualTab:CreateToggle({
    Name = "Player ESP (team colors)",
    CurrentValue = false,
    Callback = function(Value)
        State.PlayerESP = Value
        if not Value then
            for plr in pairs(espObjects) do removeESP(plr) end
        end
    end
})

VisualTab:CreateToggle({
    Name = "Ball ESP (distance)",
    CurrentValue = false,
    Callback = function(Value) State.BallESP = Value end
})

local PlayerTab = Window:CreateTab("Player", 4483362458)

PlayerTab:CreateToggle({
    Name = "Speed Boost",
    CurrentValue = false,
    Callback = function(Value)
        State.SpeedBoost = Value
        if not Value then
            local _, hum = getRoot()
            if hum then hum.WalkSpeed = 16 end
        end
    end
})

PlayerTab:CreateSlider({
    Name = "Walk Speed",
    Range = {16, 80},
    Increment = 1,
    CurrentValue = 16,
    Callback = function(Value) State.WalkSpeed = Value end
})

-- Anti AFK
LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

Rayfield:Notify({Title = "Blue Lock Rivals Hub", Content = "Loaded successfully!", Duration = 4})
