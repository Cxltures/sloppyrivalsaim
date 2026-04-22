local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local predictionVelocityMultiplier = 0
local smoothing = 0.7
local fovRadius = 150
local aiming = false
local currentTarget = nil
local aimMode = "mouse" -- "mouse", "camlock", or "lockon"

-- Toggles
local closestLimbTargetingEnabled = false
local keybindsEnabled = false
local unlockOnDeathEnabled = true
local teamCheckEnabled = false
local wallCheckEnabled = true
local stickToTargetEnabled = true
local allowOffscreenLock = true
local objectTargetingEnabled = false -- Toggle for targeting objects with a Head

-- ESP Data
local espData = {}

-- FOV Circle
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.NumSides = 100
fovCircle.Filled = false
fovCircle.Transparency = 1
fovCircle.Color = Color3.fromRGB(128, 0, 128)
fovCircle.Visible = true
fovCircle.Radius = fovRadius

-- Create ESP elements for a player
local function createESP(player)
    if espData[player] then return end

    local box = Drawing.new("Square")
    box.Color = Color3.fromRGB(128, 0, 128)
    box.Thickness = 2
    box.Filled = false
    box.Transparency = 1
    box.Visible = false

    local nameTag = Drawing.new("Text")
    nameTag.Size = 14
    nameTag.Color = Color3.new(1, 1, 1)
    nameTag.Center = true
    nameTag.Outline = true
    nameTag.Font = 2
    nameTag.Visible = false

    local healthText = Drawing.new("Text")
    healthText.Size = 14
    healthText.Color = Color3.new(128, 0, 128)
    healthText.Outline = true
    healthText.Font = 2
    healthText.Visible = false

    local distanceText = Drawing.new("Text")
    distanceText.Size = 14
    distanceText.Color = Color3.new(0, 0, 255)
    distanceText.Outline = true
    distanceText.Font = 2
    distanceText.Visible = false

    espData[player] = {
        Box = box,
        Name = nameTag,
        Health = healthText,
        Distance = distanceText
    }
end

-- Remove ESP elements for a player
local function removeESP(player)
    if espData[player] then
        for _, obj in pairs(espData[player]) do
            if obj.Remove then obj:Remove() end
        end
        espData[player] = nil
    end
end

-- Check if a part is visible (for wall checks)
local function isVisible(part)
    local origin = Camera.CFrame.Position
    local direction = (part.Position - origin)
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {LocalPlayer.Character, part.Parent}
    rayParams.FilterType = Enum.RaycastFilterType.Blacklist
    rayParams.IgnoreWater = true

    local result = workspace:Raycast(origin, direction, rayParams)
    return not result or result.Instance:IsDescendantOf(part.Parent)
end

-- Get the closest target for aiming
local function getClosestTarget()
    local closestDist = math.huge
    local bestTargetPart = nil
    local mousePos = UIS:GetMouseLocation()

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local char = player.Character
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                if teamCheckEnabled and player.Team == LocalPlayer.Team then continue end

                local partsToCheck = {char:FindFirstChild("Head")}
                if closestLimbTargetingEnabled then
                    partsToCheck = {}
                    for _, part in ipairs(char:GetChildren()) do
                        if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                            table.insert(partsToCheck, part)
                        end
                    end
                end

                for _, part in ipairs(partsToCheck) do
                    if part and (not wallCheckEnabled or isVisible(part)) then
                        local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                        if onScreen then
                            local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                            if dist < closestDist and dist <= fovRadius then
                                closestDist = dist
                                bestTargetPart = part
                            end
                        end
                    end
                end
            end
        end
    end

    return bestTargetPart
end

-- Move the aim to the target
local function moveToTarget(target)
    local character = target.Parent
    local hrp = character:FindFirstChild("HumanoidRootPart")
    local predictedPos = target.Position

    if hrp then
        local velocity = hrp.Velocity
        predictedPos = predictedPos + (velocity * predictionVelocityMultiplier)
    end

    if aimMode == "mouse" then
        local screenPos = Camera:WorldToViewportPoint(predictedPos)
        local mousePos = UIS:GetMouseLocation()
        local dx = (screenPos.X - mousePos.X) / smoothing
        local dy = (screenPos.Y - mousePos.Y) / smoothing
        mousemoverel(dx, dy)
    elseif aimMode == "camlock" then
        local camCF = CFrame.new(Camera.CFrame.Position, predictedPos)
        Camera.CFrame = camCF
    elseif aimMode == "lockon" then
        local targetPos = target.Position
        local lockCameraPos = Camera.CFrame.Position + (targetPos - Camera.CFrame.Position).Unit * 10 -- Adjust distance as needed
        Camera.CFrame = CFrame.new(lockCameraPos, targetPos)
    end
end

-- Input Handling
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end

    -- Always allow aim key
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        aiming = true
        if stickToTargetEnabled and not currentTarget then
            currentTarget = getClosestTarget()
        end
        return
    end

    -- Always allow toggling keybinds
    if input.KeyCode == Enum.KeyCode.K then
        keybindsEnabled = not keybindsEnabled
        print("Keybinds Enabled:", keybindsEnabled)
        return
    end

    if not keybindsEnabled then return end

    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        aiming = true
        if stickToTargetEnabled and not currentTarget then
            currentTarget = getClosestTarget()
        end
    elseif input.KeyCode == Enum.KeyCode.T then
        teamCheckEnabled = not teamCheckEnabled
        print("Team Check:", teamCheckEnabled)
    elseif input.KeyCode == Enum.KeyCode.Y then
        wallCheckEnabled = not wallCheckEnabled
        print("Wall Check:", wallCheckEnabled)
    elseif input.KeyCode == Enum.KeyCode.U then
        stickToTargetEnabled = not stickToTargetEnabled
        print("Target Lock:", stickToTargetEnabled)
        if not stickToTargetEnabled then currentTarget = nil end
    elseif input.KeyCode == Enum.KeyCode.I then
        allowOffscreenLock = not allowOffscreenLock
        print("Allow Offscreen Lock:", allowOffscreenLock)
    elseif input.KeyCode == Enum.KeyCode.M then
        aimMode = aimMode == "mouse" and "camlock" or (aimMode == "camlock" and "lockon" or "mouse")
        print("Aim Mode:", aimMode)
    elseif input.KeyCode == Enum.KeyCode.P then
        objectTargetingEnabled = not objectTargetingEnabled
        print("Object Targeting Enabled:", objectTargetingEnabled)
    elseif input.KeyCode == Enum.KeyCode.O then
        unlockOnDeathEnabled = not unlockOnDeathEnabled
        print("Unlock on Death Enabled:", unlockOnDeathEnabled)
    elseif input.KeyCode == Enum.KeyCode.L then
    closestLimbTargetingEnabled = not closestLimbTargetingEnabled
    print("Closest Limb Targeting Enabled:", closestLimbTargetingEnabled)
    end
end)

UIS.InputEnded:Connect(function(input, gp)
    if not gp and input.UserInputType == Enum.UserInputType.MouseButton2 then
        aiming = false
        currentTarget = nil
    end
end)

-- Main loop
RunService.RenderStepped:Connect(function()
    local mousePos = UIS:GetMouseLocation()
    fovCircle.Position = mousePos

    -- ESP
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character:FindFirstChild("Head") then
            local hrp = player.Character.HumanoidRootPart
            local head = player.Character.Head
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                createESP(player)
                local data = espData[player]
                local screenPos, onScreen = Camera:WorldToViewportPoint(hrp.Position)
                if onScreen then
                    -- Calculate box dimensions based on the actual size of the Head and HumanoidRootPart
                    local scale = (Camera.CFrame.Position - hrp.Position).Magnitude / 25
                    local boxWidth = (head.Size.X + hrp.Size.X) / scale  -- Width based on the size of the Head and HumanoidRootPart
                    local boxHeight = (head.Size.Y + hrp.Size.Y) / scale  -- Height based on the sum of parts Y size
                    data.Box.Size = Vector2.new(boxWidth, boxHeight)
                    data.Box.Position = Vector2.new(screenPos.X - boxWidth / 2, screenPos.Y - boxHeight / 2)
                    data.Box.Visible = true

                    data.Name.Text = player.Name
                    data.Name.Position = Vector2.new(screenPos.X, screenPos.Y - boxHeight / 2 - 15)
                    data.Name.Visible = true

                    data.Health.Text = "HP: " .. math.floor(hum.Health)
                    data.Health.Position = Vector2.new(screenPos.X + boxWidth / 2 + 15, screenPos.Y) -- Moved further right
                    data.Health.Visible = true

                    local dist = (Camera.CFrame.Position - hrp.Position).Magnitude
                    data.Distance.Text = "Dist: " .. math.floor(dist)
                    data.Distance.Position = Vector2.new(screenPos.X - boxWidth / 2 - 70, screenPos.Y) -- Moved further left
                    data.Distance.Visible = true
                else
                    data.Box.Visible = false
                    data.Name.Visible = false
                    data.Health.Visible = false
                    data.Distance.Visible = false
                end
            else
                removeESP(player)
            end
        else
            removeESP(player)
        end
    end

    -- Target lock functionality
    if aiming then
if stickToTargetEnabled then
    -- Check if target is dead or local player is dead
    if currentTarget and unlockOnDeathEnabled then
        local targetHumanoid = currentTarget.Parent:FindFirstChildOfClass("Humanoid")
        local localHumanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if not targetHumanoid or targetHumanoid.Health <= 0 or not localHumanoid or localHumanoid.Health <= 0 then
            currentTarget = nil
        end
    end

    -- Acquire new target if necessary
    if not currentTarget or (not allowOffscreenLock and not Camera:WorldToViewportPoint(currentTarget.Position)) then
        currentTarget = getClosestTarget()
    end

    if currentTarget then
        moveToTarget(currentTarget)
    end
else
    local target = getClosestTarget()
    if target then moveToTarget(target) end
end

    end
end)

-- Cleanup when players leave
Players.PlayerRemoving:Connect(function(player)
    removeESP(player)
end)
