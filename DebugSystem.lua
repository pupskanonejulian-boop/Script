--[[
    SSaint Hub V2 - Murder vs Sheriff
    Advanced Modern Cheat with Modular Design
    For Xeno Executor
    FIXED VERSION - UI will now show up
]]

--[[
    CONFIGURATION
    Central settings for easy modification
]]
local CONFIG = {
    Colors = {
        Background = Color3.fromRGB(15, 15, 20),
        Surface = Color3.fromRGB(25, 25, 30),
        SurfaceHover = Color3.fromRGB(35, 35, 40),
        Primary = Color3.fromRGB(0, 150, 255),
        PrimaryDark = Color3.fromRGB(0, 100, 200),
        Success = Color3.fromRGB(0, 200, 100),
        Danger = Color3.fromRGB(255, 50, 50),
        Text = Color3.fromRGB(230, 230, 230),
        TextDim = Color3.fromRGB(150, 150, 160),
        Murder = Color3.fromRGB(255, 0, 0),
        Sheriff = Color3.fromRGB(0, 120, 255),
        Neutral = Color3.fromRGB(200, 200, 200)
    },
    UI = {
        Width = 420,
        Height = 580,
        CornerRadius = 12,
        AnimationSpeed = 0.15,
        SidebarWidth = 120
    },
    ESP = {
        MaxDistance = 500,
        UpdateInterval = 0.1,
        BoxColor = Color3.fromRGB(255, 255, 255),
        BoxThickness = 2
    },
    Aimbot = {
        FOVRadius = 150,
        Smoothness = 0.3,
        MaxDistance = 400
    }
}

-- Global settings storage
_G.SSaintsSettings = _G.SSaintsSettings or {}

--[[
    MODULE: Utilities
    Helper functions used across the cheat
]]
local Utilities = {}

function Utilities:Clamp(value, min, max)
    return math.max(min, math.min(max, value))
end

function Utilities:Lerp(a, b, t)
    return a + (b - a) * t
end

function Utilities:VectorLerp(a, b, t)
    return a + (b - a) * t
end

function Utilities:GetDistance(pos1, pos2)
    return (pos1 - pos2).Magnitude
end

function Utilities:IsOnScreen(position)
    local camera = workspace.CurrentCamera
    if not camera then return false end
    local viewportSize = camera.ViewportSize
    local screenPos, onScreen = camera:WorldToViewportPoint(position)
    return onScreen and screenPos.X > 0 and screenPos.X < viewportSize.X 
        and screenPos.Y > 0 and screenPos.Y < viewportSize.Y
end

function Utilities:CreateHighlight(character, color, transparency)
    local highlight = Instance.new("Highlight")
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = transparency or 0.4
    highlight.OutlineTransparency = 0.1
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = character
    return highlight
end

--[[
    MODULE: Team Detector
    Automatically detects teams/roles from the game
]]
local TeamDetector = {}
TeamDetector.Cache = {}
TeamDetector.Detected = false

function TeamDetector:DetectTeams()
    local teams = {}
    local players = game:GetService("Players"):GetPlayers()
    
    if #players == 0 then return teams end
    
    -- Try to detect via common patterns
    for _, player in pairs(players) do
        local character = player.Character
        if character then
            -- Check for team indicators in character
            for _, child in pairs(character:GetChildren()) do
                if child:IsA("BasePart") and child.Name:match("[Tt]eam") then
                    teams[child.Name] = true
                end
            end
            
            -- Check for attributes
            for _, attr in pairs(character:GetAttributes()) do
                if type(attr) == "string" and attr:match("[Tt]eam") then
                    teams[attr] = true
                end
            end
        end
        
        -- Check player data
        if player:FindFirstChild("PlayerData") then
            local data = player.PlayerData
            for _, child in pairs(data:GetChildren()) do
                if child.Name:match("[Tt]eam") or child.Name:match("[Rr]ole") then
                    if child:IsA("StringValue") or child:IsA("NumberValue") then
                        teams[tostring(child.Value)] = true
                    end
                end
            end
        end
    end
    
    self.Cache = teams
    self.Detected = #teams > 0
    return teams
end

function TeamDetector:GetPlayerTeam(player)
    if not player or player == game:GetService("Players").LocalPlayer then 
        return nil 
    end
    
    -- Check cached teams first
    local character = player.Character
    if character then
        -- Check for team tags in character
        for _, child in pairs(character:GetChildren()) do
            if child:IsA("BasePart") and child.Name:match("[Tt]eam") then
                return child.Name
            end
        end
        
        -- Check attributes
        for name, value in pairs(character:GetAttributes()) do
            if type(value) == "string" and value:match("[Tt]eam") then
                return value
            end
        end
    end
    
    -- Check player data
    if player:FindFirstChild("PlayerData") then
        for _, child in pairs(player.PlayerData:GetChildren()) do
            if child.Name:match("[Tt]eam") or child.Name:match("[Rr]ole") then
                if child:IsA("StringValue") or child:IsA("NumberValue") then
                    return tostring(child.Value)
                end
            end
        end
    end
    
    return nil
end

function TeamDetector:GetTeamColor(team)
    local lowerTeam = string.lower(team or "")
    if lowerTeam:match("murder") then
        return CONFIG.Colors.Murder
    elseif lowerTeam:match("sheriff") or lowerTeam:match("detective") then
        return CONFIG.Colors.Sheriff
    elseif lowerTeam:match("innocent") or lowerTeam:match("civilian") then
        return CONFIG.Colors.Neutral
    end
    return CONFIG.Colors.Neutral
end

--[[
    MODULE: ESP System
    Handles all ESP rendering
]]
local ESP = {}
ESP.Active = false
ESP.Objects = {}
ESP.UpdateTimer = 0
ESP.TeamCache = {}
ESP.PlayerCache = {}

function ESP:Setup()
    self.Objects = {}
    self.TeamCache = {}
    self.PlayerCache = {}
end

function ESP:GetPlayerTeam(player)
    if not self.TeamCache[player] or tick() - self.TeamCache[player].Time > 1 then
        local team = TeamDetector:GetPlayerTeam(player)
        self.TeamCache[player] = {
            Team = team,
            Time = tick()
        }
    end
    return self.TeamCache[player].Team
end

function ESP:GetPlayerColor(player)
    local team = self:GetPlayerTeam(player)
    return TeamDetector:GetTeamColor(team)
end

function ESP:CreateESPObjects(player)
    if not player or player == game:GetService("Players").LocalPlayer then return end
    local character = player.Character
    if not character or not character.Parent then return end
    
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    
    local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso")
    if not rootPart then return end
    
    local camera = workspace.CurrentCamera
    if not camera then return end
    
    local color = self:GetPlayerColor(player)
    local team = self:GetPlayerTeam(player)
    local distance = Utilities:GetDistance(rootPart.Position, camera.CFrame.Position)
    
    -- Only render if within max distance
    if distance > CONFIG.ESP.MaxDistance then return end
    
    -- Remove existing objects for this player
    if self.Objects[player] then
        for _, obj in pairs(self.Objects[player]) do
            pcall(function() obj:Destroy() end)
        end
        self.Objects[player] = {}
    else
        self.Objects[player] = {}
    end
    
    -- Highlight
    local highlight = Utilities:CreateHighlight(character, color, 0.3)
    table.insert(self.Objects[player], highlight)
    
    -- Billboard for name, distance, team
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 250, 0, 80)
    billboard.Adornee = rootPart
    billboard.AlwaysOnTop = true
    billboard.Parent = character
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = color
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextStrokeTransparency = 0.3
    label.Font = Enum.Font.GothamBold
    label.TextSize = 14
    label.Text = string.format("%s\n%s | %.0fm", player.Name, team or "Unknown", distance)
    label.Parent = billboard
    table.insert(self.Objects[player], billboard)
    
    -- Box (2D) - create a box outline
    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 60, 0, 80)
    box.Position = UDim2.new(0, -30, 0, -40)
    box.BackgroundTransparency = 1
    box.BorderSizePixel = CONFIG.ESP.BoxThickness
    box.BorderColor3 = color
    box.Parent = billboard
    table.insert(self.Objects[player], box)
    
    -- Health bar
    local healthFrame = Instance.new("Frame")
    healthFrame.Size = UDim2.new(0, 60, 0, 4)
    healthFrame.Position = UDim2.new(0, -30, 0, 40)
    healthFrame.BackgroundColor3 = CONFIG.Colors.Surface
    healthFrame.BorderSizePixel = 0
    healthFrame.Parent = billboard
    
    local healthBar = Instance.new("Frame")
    healthBar.Size = UDim2.new(math.max(0, humanoid.Health / humanoid.MaxHealth), 0, 1, 0)
    healthBar.BackgroundColor3 = CONFIG.Colors.Success
    healthBar.BorderSizePixel = 0
    healthBar.Parent = healthFrame
    table.insert(self.Objects[player], healthFrame)
    
    -- Store health bar reference for updates
    self.Objects[player].HealthBar = healthBar
    self.Objects[player].Humanoid = humanoid
    
    -- Store in player cache
    self.PlayerCache[player] = {
        Character = character,
        RootPart = rootPart,
        Distance = distance
    }
end

function ESP:Update()
    if not self.Active then
        self:Clear()
        return
    end
    
    local players = game:GetService("Players"):GetPlayers()
    local currentPlayers = {}
    
    -- Update existing or create new ESP
    for _, player in pairs(players) do
        if player ~= game:GetService("Players").LocalPlayer then
            currentPlayers[player] = true
            self:CreateESPObjects(player)
        end
    end
    
    -- Remove ESP for players that left
    for player in pairs(self.Objects) do
        if not currentPlayers[player] or not player.Parent then
            self:RemovePlayerESP(player)
        end
    end
    
    -- Update health bars
    for player, data in pairs(self.Objects) do
        if data.HealthBar and data.Humanoid then
            local healthPercent = math.max(0, data.Humanoid.Health / data.Humanoid.MaxHealth)
            data.HealthBar.Size = UDim2.new(healthPercent, 0, 1, 0)
            data.HealthBar.BackgroundColor3 = healthPercent > 0.5 and CONFIG.Colors.Success or 
                                             healthPercent > 0.2 and CONFIG.Colors.Primary or 
                                             CONFIG.Colors.Danger
        end
    end
end

function ESP:RemovePlayerESP(player)
    if self.Objects[player] then
        for _, obj in pairs(self.Objects[player]) do
            pcall(function() obj:Destroy() end)
        end
        self.Objects[player] = nil
    end
    self.PlayerCache[player] = nil
end

function ESP:Clear()
    for player in pairs(self.Objects) do
        self:RemovePlayerESP(player)
    end
    self.Objects = {}
    self.PlayerCache = {}
end

--[[
    MODULE: Aimbot System
    Handles aim assist functionality
]]
local Aimbot = {}
Aimbot.Active = false
Aimbot.Target = nil
Aimbot.FOVCircle = nil

function Aimbot:Setup()
    self.Target = nil
    self:CreateFOVCircle()
end

function Aimbot:CreateFOVCircle()
    if self.FOVCircle then
        pcall(function() self.FOVCircle:Destroy() end)
        self.FOVCircle = nil
    end
    
    if not self.Active then return end
    
    local camera = workspace.CurrentCamera
    if not camera then return end
    
    local viewportSize = camera.ViewportSize
    
    self.FOVCircle = Drawing.new("Circle")
    self.FOVCircle.Thickness = 2
    self.FOVCircle.Color = Color3.fromRGB(0, 200, 255)
    self.FOVCircle.Transparency = 0.5
    self.FOVCircle.Filled = false
    self.FOVCircle.Visible = true
    self.FOVCircle.Radius = CONFIG.Aimbot.FOVRadius
    self.FOVCircle.Position = Vector2.new(viewportSize.X / 2, viewportSize.Y / 2)
end

function Aimbot:FindTarget()
    if not self.Active then return nil end
    
    local localPlayer = game:GetService("Players").LocalPlayer
    local camera = workspace.CurrentCamera
    if not camera then return nil end
    
    local viewportSize = camera.ViewportSize
    local center = Vector2.new(viewportSize.X / 2, viewportSize.Y / 2)
    local fovRadius = CONFIG.Aimbot.FOVRadius
    
    local bestTarget = nil
    local bestScore = math.huge
    local localTeam = TeamDetector:GetPlayerTeam(localPlayer)
    
    for _, player in pairs(game:GetService("Players"):GetPlayers()) do
        if player ~= localPlayer and player.Character then
            local character = player.Character
            local humanoid = character:FindFirstChild("Humanoid")
            local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso")
            
            if humanoid and humanoid.Health > 0 and rootPart then
                -- Team check
                local playerTeam = TeamDetector:GetPlayerTeam(player)
                if localTeam and playerTeam == localTeam then
                    continue -- Skip same team
                end
                
                local headPos = character:FindFirstChild("Head") and character.Head.Position or rootPart.Position
                local screenPos, onScreen = camera:WorldToViewportPoint(headPos + Vector3.new(0, 1.5, 0))
                
                if onScreen then
                    local distance = Utilities:GetDistance(Vector2.new(screenPos.X, screenPos.Y), center)
                    
                    if distance < fovRadius and distance < bestScore then
                        -- Line of sight check
                        local raycastParams = RaycastParams.new()
                        raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
                        raycastParams.FilterDescendantsInstances = {localPlayer.Character}
                        
                        local origin = camera.CFrame.Position
                        local direction = (headPos - origin).Unit * CONFIG.Aimbot.MaxDistance
                        local rayResult = workspace:Raycast(origin, direction, raycastParams)
                        
                        if not rayResult or rayResult.Instance:IsDescendantOf(character) then
                            bestTarget = player
                            bestScore = distance
                        end
                    end
                end
            end
        end
    end
    
    return bestTarget
end

function Aimbot:Update()
    if not self.Active then
        if self.FOVCircle then
            self.FOVCircle.Visible = false
        end
        return
    end
    
    -- Update FOV circle position
    if self.FOVCircle then
        local camera = workspace.CurrentCamera
        if camera then
            local viewportSize = camera.ViewportSize
            self.FOVCircle.Position = Vector2.new(viewportSize.X / 2, viewportSize.Y / 2)
            self.FOVCircle.Radius = CONFIG.Aimbot.FOVRadius
            self.FOVCircle.Visible = true
        end
    end
    
    self.Target = self:FindTarget()
    
    if self.Target and self.Target.Character then
        local targetPart = self.Target.Character:FindFirstChild("Head") or 
                          self.Target.Character:FindFirstChild("HumanoidRootPart")
        if targetPart then
            local camera = workspace.CurrentCamera
            if camera then
                local targetPos = targetPart.Position + Vector3.new(0, 0.5, 0)
                local currentPos = camera.CFrame.Position
                
                -- Smooth aim
                local newCFrame = CFrame.lookAt(currentPos, targetPos)
                camera.CFrame = camera.CFrame:Lerp(newCFrame, CONFIG.Aimbot.Smoothness)
            end
        end
    end
end

function Aimbot:Cleanup()
    self.Target = nil
    if self.FOVCircle then
        pcall(function() self.FOVCircle:Destroy() end)
        self.FOVCircle = nil
    end
end

--[[
    MODULE: UI System
    Modern UI with sidebar navigation
]]
local UI = {}
UI.Frame = nil
UI.Dragging = false
UI.DragStart = nil
UI.DragStartPos = nil
UI.CurrentPage = "Combat"
UI.Elements = {}
UI.IsVisible = true

function UI:Setup()
    -- Wait for player
    while not game:GetService("Players").LocalPlayer do
        wait()
    end
    
    local localPlayer = game:GetService("Players").LocalPlayer
    
    -- Create ScreenGui
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "SSaintHub"
    screenGui.ResetOnSpawn = false
    screenGui.Parent = localPlayer.PlayerGui
    
    -- Main container with glassmorphism
    local mainFrame = Instance.new("Frame")
    mainFrame.Size = UDim2.new(0, CONFIG.UI.Width, 0, CONFIG.UI.Height)
    mainFrame.Position = UDim2.new(0.5, -CONFIG.UI.Width/2, 0.5, -CONFIG.UI.Height/2)
    mainFrame.BackgroundColor3 = CONFIG.Colors.Background
    mainFrame.BackgroundTransparency = 0.1
    mainFrame.BorderSizePixel = 0
    mainFrame.ClipsDescendants = true
    mainFrame.Parent = screenGui
    self.Frame = mainFrame
    
    -- Corner rounding
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, CONFIG.UI.CornerRadius)
    corner.Parent = mainFrame
    
    -- Title bar
    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 40)
    titleBar.BackgroundColor3 = CONFIG.Colors.Surface
    titleBar.BackgroundTransparency = 0.1
    titleBar.BorderSizePixel = 0
    titleBar.Parent = mainFrame
    
    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, CONFIG.UI.CornerRadius)
    titleCorner.Parent = titleBar
    
    -- Title
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(0.8, 0, 1, 0)
    title.Position = UDim2.new(0, 15, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "SSAINT HUB v2"
    title.TextColor3 = CONFIG.Colors.Text
    title.TextSize = 18
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = titleBar
    
    -- Minimize button
    local minButton = Instance.new("TextButton")
    minButton.Size = UDim2.new(0, 30, 0, 30)
    minButton.Position = UDim2.new(1, -70, 0, 5)
    minButton.BackgroundColor3 = CONFIG.Colors.Surface
    minButton.BackgroundTransparency = 0.5
    minButton.Text = "−"
    minButton.TextColor3 = CONFIG.Colors.Text
    minButton.TextSize = 20
    minButton.Font = Enum.Font.GothamBold
    minButton.BorderSizePixel = 0
    minButton.Parent = titleBar
    
    local minCorner = Instance.new("UICorner")
    minCorner.CornerRadius = UDim.new(0, 6)
    minCorner.Parent = minButton
    
    -- Close button
    local closeButton = Instance.new("TextButton")
    closeButton.Size = UDim2.new(0, 30, 0, 30)
    closeButton.Position = UDim2.new(1, -35, 0, 5)
    closeButton.BackgroundColor3 = CONFIG.Colors.Surface
    closeButton.BackgroundTransparency = 0.5
    closeButton.Text = "✕"
    closeButton.TextColor3 = CONFIG.Colors.Danger
    closeButton.TextSize = 18
    closeButton.Font = Enum.Font.GothamBold
    closeButton.BorderSizePixel = 0
    closeButton.Parent = titleBar
    
    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 6)
    closeCorner.Parent = closeButton
    
    -- Sidebar
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, CONFIG.UI.SidebarWidth, 1, -40)
    sidebar.Position = UDim2.new(0, 0, 0, 40)
    sidebar.BackgroundColor3 = CONFIG.Colors.Surface
    sidebar.BackgroundTransparency = 0.1
    sidebar.BorderSizePixel = 0
    sidebar.Parent = mainFrame
    
    local sidebarCorner = Instance.new("UICorner")
    sidebarCorner.CornerRadius = UDim.new(0, CONFIG.UI.CornerRadius)
    sidebarCorner.Parent = sidebar
    
    -- Sidebar buttons
    local pages = {"Combat", "Visuals", "Players", "Settings"}
    for i, page in pairs(pages) do
        local button = Instance.new("TextButton")
        button.Size = UDim2.new(1, -20, 0, 40)
        button.Position = UDim2.new(0, 10, 0, 10 + (i-1) * 50)
        button.BackgroundColor3 = CONFIG.Colors.Surface
        button.BackgroundTransparency = 0.5
        button.Text = page
        button.TextColor3 = CONFIG.Colors.Text
        button.TextSize = 14
        button.Font = Enum.Font.Gotham
        button.BorderSizePixel = 0
        button.Parent = sidebar
        
        local buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(0, 6)
        buttonCorner.Parent = button
        
        button.MouseButton1Click:Connect(function()
            UI:SwitchPage(page)
        end)
        
        UI.Elements[page] = {Button = button}
    end
    
    -- Content area
    local content = Instance.new("ScrollingFrame")
    content.Size = UDim2.new(1, -CONFIG.UI.SidebarWidth - 10, 1, -50)
    content.Position = UDim2.new(0, CONFIG.UI.SidebarWidth + 5, 0, 45)
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ScrollBarThickness = 3
    content.ScrollBarImageColor3 = CONFIG.Colors.Primary
    content.Parent = mainFrame
    UI.Elements.Content = content
    
    -- Create content for each page
    UI:CreateCombatPage(content)
    UI:CreateVisualsPage(content)
    UI:CreatePlayersPage(content)
    UI:CreateSettingsPage(content)
    
    -- Show initial page
    UI:SwitchPage("Combat")
    
    -- Drag system with smooth following
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            UI.Dragging = true
            UI.DragStart = input.Position
            UI.DragStartPos = mainFrame.Position
        end
    end)
    
    titleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            UI.Dragging = false
        end
    end)
    
    game:GetService("UserInputService").InputChanged:Connect(function(input)
        if UI.Dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - UI.DragStart
            mainFrame.Position = UDim2.new(
                UI.DragStartPos.X.Scale,
                UI.DragStartPos.X.Offset + delta.X,
                UI.DragStartPos.Y.Scale,
                UI.DragStartPos.Y.Offset + delta.Y
            )
        end
    end)
    
    -- Button events
    minButton.MouseButton1Click:Connect(function()
        UI.IsVisible = not UI.IsVisible
        mainFrame.Visible = UI.IsVisible
    end)
    
    closeButton.MouseButton1Click:Connect(function()
        mainFrame.Visible = false
        UI.IsVisible = false
    end)
    
    -- Toggle with left control
    game:GetService("UserInputService").InputBegan:Connect(function(input)
        if input.KeyCode == Enum.KeyCode.LeftControl and input.UserInputType == Enum.UserInputType.Keyboard then
            UI.IsVisible = not UI.IsVisible
            mainFrame.Visible = UI.IsVisible
        end
    end)
    
    print("SSaint Hub V2 loaded successfully!")
    print("Press Left Control to toggle menu")
end

function UI:SwitchPage(page)
    UI.CurrentPage = page
    
    -- Update button states
    for name, data in pairs(UI.Elements) do
        if data.Button then
            if name == page then
                data.Button.BackgroundTransparency = 0.3
                data.Button.BackgroundColor3 = CONFIG.Colors.Primary
            else
                data.Button.BackgroundTransparency = 0.5
                data.Button.BackgroundColor3 = CONFIG.Colors.Surface
            end
        end
    end
    
    -- Show/hide content panels
    local content = UI.Elements.Content
    if content then
        for _, child in pairs(content:GetChildren()) do
            if child:IsA("Frame") then
                child.Visible = (child.Name == page)
            end
        end
    end
end

function UI:CreateToggle(parent, label, settingKey, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, -20, 0, 35)
    frame.BackgroundTransparency = 1
    frame.Parent = parent
    
    local labelText = Instance.new("TextLabel")
    labelText.Size = UDim2.new(0.7, 0, 1, 0)
    labelText.BackgroundTransparency = 1
    labelText.Text = label
    labelText.TextColor3 = CONFIG.Colors.Text
    labelText.TextSize = 14
    labelText.Font = Enum.Font.Gotham
    labelText.TextXAlignment = Enum.TextXAlignment.Left
    labelText.Parent = frame
    
    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.new(0, 50, 0, 28)
    toggle.Position = UDim2.new(1, -55, 0, 3.5)
    toggle.BackgroundColor3 = CONFIG.Colors.Surface
    toggle.BackgroundTransparency = 0.5
    toggle.Text = "OFF"
    toggle.TextColor3 = CONFIG.Colors.Text
    toggle.TextSize = 12
    toggle.Font = Enum.Font.GothamBold
    toggle.BorderSizePixel = 0
    toggle.Parent = frame
    
    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 4)
    toggleCorner.Parent = toggle
    
    local state = false
    
    toggle.MouseButton1Click:Connect(function()
        state = not state
        if state then
            toggle.BackgroundColor3 = CONFIG.Colors.Primary
            toggle.Text = "ON"
        else
            toggle.BackgroundColor3 = CONFIG.Colors.Surface
            toggle.Text = "OFF"
        end
        
        if settingKey then
            _G.SSaintsSettings[settingKey] = state
        end
        
        if callback then
            callback(state)
        end
    end)
    
    return toggle
end

function UI:CreateSlider(parent, label, settingKey, min, max, default, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, -20, 0, 40)
    frame.BackgroundTransparency = 1
    frame.Parent = parent
    
    local labelText = Instance.new("TextLabel")
    labelText.Size = UDim2.new(0.6, 0, 1, 0)
    labelText.BackgroundTransparency = 1
    labelText.Text = label
    labelText.TextColor3 = CONFIG.Colors.Text
    labelText.TextSize = 14
    labelText.Font = Enum.Font.Gotham
    labelText.TextXAlignment = Enum.TextXAlignment.Left
    labelText.Parent = frame
    
    local valueText = Instance.new("TextLabel")
    valueText.Size = UDim2.new(0.3, 0, 1, 0)
    valueText.Position = UDim2.new(0.7, 0, 0, 0)
    valueText.BackgroundTransparency = 1
    valueText.Text = tostring(default)
    valueText.TextColor3 = CONFIG.Colors.Primary
    valueText.TextSize = 14
    valueText.Font = Enum.Font.GothamBold
    valueText.TextXAlignment = Enum.TextXAlignment.Right
    valueText.Parent = frame
    
    local slider = Instance.new("Frame")
    slider.Size = UDim2.new(1, -20, 0, 4)
    slider.Position = UDim2.new(0, 10, 0, 30)
    slider.BackgroundColor3 = CONFIG.Colors.Surface
    slider.BackgroundTransparency = 0.5
    slider.BorderSizePixel = 0
    slider.Parent = frame
    
    local sliderCorner = Instance.new("UICorner")
    sliderCorner.CornerRadius = UDim.new(0, 2)
    sliderCorner.Parent = slider
    
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = CONFIG.Colors.Primary
    fill.BorderSizePixel = 0
    fill.Parent = slider
    
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(0, 2)
    fillCorner.Parent = fill
    
    local dragging = false
    local value = default
    
    slider.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            -- Update value on click
            local absPos = slider.AbsolutePosition
            local absSize = slider.AbsoluteSize
            local relativeX = Utilities:Clamp((input.Position.X - absPos.X) / absSize.X, 0, 1)
            value = min + (max - min) * relativeX
            value = math.round(value * 10) / 10
            
            fill.Size = UDim2.new(relativeX, 0, 1, 0)
            valueText.Text = tostring(value)
            
            if settingKey then
                _G.SSaintsSettings[settingKey] = value
            end
            
            if callback then
                callback(value)
            end
        end
    end)
    
    slider.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    
    game:GetService("UserInputService").InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local absPos = slider.AbsolutePosition
            local absSize = slider.AbsoluteSize
            local relativeX = Utilities:Clamp((input.Position.X - absPos.X) / absSize.X, 0, 1)
            value = min + (max - min) * relativeX
            value = math.round(value * 10) / 10
            
            fill.Size = UDim2.new(relativeX, 0, 1, 0)
            valueText.Text = tostring(value)
            
            if settingKey then
                _G.SSaintsSettings[settingKey] = value
            end
            
            if callback then
                callback(value)
            end
        end
    end)
    
    return slider
end

function UI:CreateCombatPage(parent)
    local page = Instance.new("Frame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Name = "Combat"
    page.Parent = parent
    
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 30)
    title.BackgroundTransparency = 1
    title.Text = "⚔️ Combat Settings"
    title.TextColor3 = CONFIG.Colors.Text
    title.TextSize = 18
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = page
    
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, 0, 1, -35)
    container.Position = UDim2.new(0, 0, 0, 35)
    container.BackgroundTransparency = 1
    container.Parent = page
    
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = container
    
    -- Aimbot toggle
    UI:CreateToggle(container, "Aimbot Test", "AimbotActive", function(state)
        Aimbot.Active = state
        if state then
            Aimbot:CreateFOVCircle()
        else
            Aimbot:Cleanup()
        end
    end)
    
    -- FOV
