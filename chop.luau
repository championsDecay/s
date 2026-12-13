local Players = game:GetService("Players")
local function getPlayerGui()
    local player = Players.LocalPlayer
    while not player do
        Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
        player = Players.LocalPlayer
    end
    return player:WaitForChild("PlayerGui")
end

-- The launcher marker appears as soon as Roblox loads, independently of the panel.
local function startMarker()
    local playerGui = getPlayerGui()
    if not game:IsLoaded() then game.Loaded:Wait() end
    local name = "LauncherReadinessMarkerV1"
    local old = playerGui:FindFirstChild(name)
    if old and old:IsA("ScreenGui") then old:Destroy() end

    local overlay = Instance.new("ScreenGui")
    overlay.Name = name
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.DisplayOrder = 2147483647
    overlay.ZIndexBehavior = Enum.ZIndexBehavior.Global
    pcall(function()
        overlay.ScreenInsets = Enum.ScreenInsets.None
        overlay.ClipToDeviceSafeArea = false
    end)

    local function frame(parent, id, z)
        local item = Instance.new("Frame")
        item.Name = id
        item.BorderSizePixel = 0
        item.Active, item.Selectable = false, false
        item.ZIndex = z
        item.Parent = parent
        return item
    end
    local canvas = frame(overlay, "Canvas", 2147483645)
    canvas.Size = UDim2.fromScale(1, 1)
    canvas.BackgroundTransparency = 1
    local marker = frame(canvas, "Marker", 2147483646)
    marker.AnchorPoint = Vector2.new(0, 1)
    marker.BackgroundColor3 = Color3.fromRGB(17, 23, 35)
    local cells = {}
    for index, color in ipairs({
        Color3.fromRGB(235, 19, 215), Color3.fromRGB(19, 231, 215),
        Color3.fromRGB(245, 221, 35), Color3.fromRGB(41, 231, 83),
    }) do
        local cell = frame(marker, "Cell" .. index, 2147483647)
        cell.BackgroundColor3 = color
        cells[index] = cell
    end

    local function layout()
        local size = canvas.AbsoluteSize
        local short = math.min(size.X, size.Y)
        local edge = math.clamp(math.floor(short * 0.045 + 0.5), 12, 32)
        edge -= edge % 2
        local margin = math.clamp(math.floor(short * 0.015 + 0.5), 3, 12)
        local half = (edge - 2) / 2
        marker.Size = UDim2.fromOffset(edge, edge)
        marker.Position = UDim2.new(0, margin, 1, -margin)
        for index, cell in ipairs(cells) do
            cell.Size = UDim2.fromOffset(half, half)
            cell.Position = UDim2.fromOffset(1 + (index - 1) % 2 * half, 1 + math.floor((index - 1) / 2) * half)
        end
    end
    canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
    local teleport = Players.LocalPlayer.OnTeleport:Connect(function(status)
        overlay.Enabled = status == Enum.TeleportState.Failed
    end)
    local pending = false
    local added = playerGui.ChildAdded:Connect(function(child)
        if pending or child == overlay or not child:IsA("ScreenGui") or child.DisplayOrder < overlay.DisplayOrder then return end
        pending = true
        task.defer(function()
            pending = false
            if overlay.Parent == playerGui then
                overlay.Parent = nil
                overlay.Parent = playerGui
            end
        end)
    end)
    overlay.Destroying:Connect(function()
        teleport:Disconnect()
        added:Disconnect()
    end)
    overlay.Parent = playerGui
    layout()
end
task.spawn(startMarker)

-- Subscribe first so the ready message cannot slip past the history check.
do
    local logs = game:GetService("LogService")
    local ready = false
    local function checkReady(message)
        if type(message) == "string" and message:find("[HatchOrSell] client ready", 1, true) then
            ready = true
        end
    end
    local connection = logs.MessageOut:Connect(checkReady)
    local ok, history = pcall(function() return logs:GetLogHistory() end)
    if ok then
        for _, entry in ipairs(history) do
            checkReady(entry.message)
            if ready then break end
        end
    end
    while not ready do task.wait(0.1) end
    connection:Disconnect()
end

-- Wait for the game and a readable Force value before mounting the UI.
if not game:IsLoaded() then game.Loaded:Wait() end
local plr = game:GetService("Players").LocalPlayer
if not plr then
    warn("LocalPlayer is unavailable; tutorial did not start.")
    return
end

local FORCE_GOAL = 2000
local units = {K = 1e3, M = 1e6, B = 1e9, T = 1e12}
local function parseForce(value)
    if type(value) == "number" then
        if value >= 0 and value < math.huge then return value end
        return nil
    end
    if type(value) ~= "string" then return nil end
    local text = value:upper():match("^%s*(.-)%s*$")
    local digits, suffix = text:match("^([%d,]+%.?%d*)%s*([KMBT]?)$")
    if not digits then return nil end
    if digits:find(",") then
        local integer = digits:match("^[%d,]+")
        local rest = integer:match("^%d%d?%d?(,.*)$")
        if not rest or rest:gsub(",%d%d%d", "") ~= "" then return nil end
    end
    local n = tonumber((digits:gsub(",", "")))
    if n and n < math.huge then return n * (units[suffix] or 1) end
    return nil
end

local function readForce()
    local stats = plr:FindFirstChild("leaderstats")
    local force = stats and stats:FindFirstChild("Force")
    if force and force:IsA("ValueBase") then return parseForce(force.Value) end
    return nil
end

local function waitForForce()
    local value = readForce()
    while value == nil do
        task.wait(1)
        value = readForce()
    end
    return value
end
waitForForce()

local CONFIG = {
    Title = "Chop a Tree",
    GuiName = "ChopTreeTutorialUI",
    StartMinimized = true,
    UI = {
        Width = 620, Height = 620,
        ExpandedScale = 0.9,
        MinimizedWidth = 342, MinimizedHeight = 96,
        Colors = {
            bg = Color3.fromRGB(22, 25, 34), surface = Color3.fromRGB(31, 35, 47),
            muted = Color3.fromRGB(164, 174, 196), text = Color3.fromRGB(235, 240, 250),
            accent = Color3.fromRGB(99, 122, 246), success = Color3.fromRGB(148, 224, 175),
            idle = Color3.fromRGB(65, 70, 88),
        },
    },
}

local statusText = "Starting"
local toggle
local Tabs = {{
    Id = "tutorial", Name = "Auto Tutorial",
    Description = "Stay beside the TrainingLog until Force reaches 2K. At 2K or higher, cleanup runs on startup or after the tutorial. It keeps Plate, Ground, TrainingLog and essential objects.",
    OnChange = function(enabled) toggle(enabled) end,
}}
local UserInputService = game:GetService("UserInputService")
local playerGui = plr:WaitForChild("PlayerGui")
local previous = playerGui:FindFirstChild(CONFIG.GuiName)
if previous and previous:IsA("ScreenGui") then previous:Destroy() end

local colors = CONFIG.UI.Colors
local connections, alive = {}, true
local dragging, touchPointer, dragStart, panelStart = false, nil, nil, nil
local function connect(signal, callback)
    table.insert(connections, signal:Connect(callback))
end

local gui = Instance.new("ScreenGui")
gui.Name = CONFIG.GuiName
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2147483647
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local function cleanup(destroyGui)
    if not alive then return end
    alive, dragging = false, false
    if toggle then toggle(false) end
    for _, connection in ipairs(connections) do connection:Disconnect() end
    table.clear(connections)
    if destroyGui then gui:Destroy() end
end
connect(gui.Destroying, function() cleanup(false) end)

-- Shared components, scaling and window controls.
local function make(className, parent, properties)
    local object = Instance.new(className)
    for key, value in pairs(properties) do object[key] = value end
    object.Parent = parent
    return object
end
local function corner(object, radius)
    make("UICorner", object, {CornerRadius = UDim.new(0, radius or 8)})
end
local function label(parent, text, position, size, textSize)
    return make("TextLabel", parent, {
        BackgroundTransparency = 1, Text = text, Position = position, Size = size,
        Font = Enum.Font.Gotham, TextSize = textSize or 13, TextColor3 = colors.muted,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
    })
end
local function button(parent, text, position, size)
    local object = make("TextButton", parent, {
        Text = text, Position = position, Size = size, BackgroundColor3 = colors.accent,
        BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = colors.text,
    })
    corner(object)
    return object
end

local panel = make("Frame", gui, {
    Name = "Browser", Size = UDim2.fromOffset(CONFIG.UI.Width, CONFIG.UI.Height), Position = UDim2.fromOffset(16, 64),
    AnchorPoint = Vector2.new(0, 0),
    BackgroundColor3 = colors.bg, BorderSizePixel = 0, Active = true,
})
-- Block input behind the panel, including blank areas, in both UI sizes.
-- Active above also supports clients without the newer InputSink property.
pcall(function() panel.InputSink = Enum.InputSink.All end)
corner(panel, 12)
local minimized = false
local scale = make("UIScale", panel, {Scale = 1})
local function resize()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return end
    scale.Scale = math.max(0.01, math.min(1, (screen.X - 24) / panel.Size.X.Offset, (screen.Y - 48) / panel.Size.Y.Offset))
        * (minimized and 1 or CONFIG.UI.ExpandedScale)
    local width, height = panel.Size.X.Offset * scale.Scale, panel.Size.Y.Offset * scale.Scale
    local x = panel.Position.X.Scale * screen.X + panel.Position.X.Offset
    local top = panel.Position.Y.Scale * screen.Y + panel.Position.Y.Offset
    x = math.clamp(x, 0, math.max(0, screen.X - width))
    top = math.clamp(top, 0, math.max(0, screen.Y - height))
    panel.Position = UDim2.fromOffset(x, top)
end
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), resize)
connect(UserInputService.WindowFocused, resize)

local title = button(panel, "  " .. CONFIG.Title, UDim2.fromOffset(10, 8), UDim2.new(1, -128, 0, 36))
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.AutoButtonColor = false
title.TextSize = 17
local close = button(panel, "X", UDim2.new(1, -48, 0, 8), UDim2.fromOffset(36, 32))
close.BackgroundColor3 = colors.surface
connect(close.Activated, function() cleanup(true) end)
local minimize = button(panel, "-", UDim2.new(1, -88, 0, 8), UDim2.fromOffset(32, 32))
minimize.Name = "Minimize"
minimize.BackgroundTransparency = 1
minimize.TextSize = 20
local minimizedControls = make("Frame", panel, {
    Name = "MinimizedControls", Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -42),
    BackgroundTransparency = 1, Visible = false,
})
local quickToggle = button(minimizedControls, "", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 32))
quickToggle.Name = "QuickToggle"
local quickStatus = label(minimizedControls, "", UDim2.fromOffset(4, 37), UDim2.new(1, -8, 0, 16), 11)
quickStatus.Name = "MinimizedUpdateStatus"

-- Drag the title bar with the mouse or a single touch.
connect(title.InputBegan, function(input)
    if not alive or dragging then return end
    local kind = input.UserInputType
    if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
    dragging = true
    touchPointer = kind == Enum.UserInputType.Touch and input or nil
    dragStart, panelStart = input.Position, panel.Position
end)
connect(UserInputService.InputChanged, function(input)
    if not alive or not dragging then return end
    if touchPointer then
        if input ~= touchPointer then return end
    elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local delta = input.Position - dragStart
    panel.Position = UDim2.new(panelStart.X.Scale, panelStart.X.Offset + delta.X,
        panelStart.Y.Scale, panelStart.Y.Offset + delta.Y)
    resize()
end)
local function endDrag()
    dragging, touchPointer, dragStart, panelStart = false, nil, nil, nil
end
connect(UserInputService.InputEnded, function(input)
    if dragging and (input == touchPointer or (not touchPointer and input.UserInputType == Enum.UserInputType.MouseButton1)) then endDrag() end
end)
connect(UserInputService.WindowFocusReleased, endDrag)

local tabBar = make("Frame", panel, {
    Name = "TabBar", Size = UDim2.new(1, -24, 0, 38), Position = UDim2.fromOffset(12, 50),
    BackgroundTransparency = 1,
})
local address = label(panel, "", UDim2.fromOffset(22, 98), UDim2.new(1, -44, 0, 22), 12)
local content = make("Frame", panel, {
    Position = UDim2.fromOffset(12, 126), Size = UDim2.new(1, -24, 1, -182),
    BackgroundColor3 = colors.surface, BorderSizePixel = 0,
})
corner(content)
local footer = label(panel, "", UDim2.new(0, 18, 1, -39), UDim2.new(1, -136, 0, 30), 12)
local stop = button(panel, "Stop", UDim2.new(1, -106, 1, -44), UDim2.fromOffset(90, 32))
stop.BackgroundColor3 = colors.idle

do
    local function setMinimized(value)
        if not alive then return end
        endDrag()
        minimized = value
        local width = minimized and CONFIG.UI.MinimizedWidth or CONFIG.UI.Width
        local height = minimized and CONFIG.UI.MinimizedHeight or CONFIG.UI.Height
        panel.Size = UDim2.fromOffset(width, height)
        minimize.Text = minimized and "+" or "-"
        minimizedControls.Visible = minimized
        title.Position = UDim2.fromOffset(minimized and 6 or 10, minimized and 4 or 8)
        title.Size = minimized and UDim2.new(1, -68, 0, 24) or UDim2.new(1, -128, 0, 36)
        title.TextSize = minimized and 14 or 17
        close.Position = minimized and UDim2.new(1, -30, 0, 4) or UDim2.new(1, -48, 0, 8)
        close.Size = UDim2.fromOffset(minimized and 24 or 36, minimized and 24 or 32)
        minimize.Position = minimized and UDim2.new(1, -58, 0, 4) or UDim2.new(1, -88, 0, 8)
        minimize.Size = UDim2.fromOffset(minimized and 24 or 32, minimized and 24 or 32)
        for _, object in ipairs({tabBar, address, content, footer, stop}) do
            object.Visible = not minimized
        end
        resize()
    end
    connect(minimize.Activated, function() setMinimized(not minimized) end)
    setMinimized(CONFIG.StartMinimized)
end

-- The selected page and its toggle state survive minimizing and restoring.
local pages = {}
local selected
local stopColor = Color3.fromRGB(165, 67, 79)
local function render()
    for _, page in pairs(pages) do
        local active = page == selected
        page.frame.Visible = active
        page.tab.BackgroundColor3 = active and colors.surface or colors.bg
        page.tab.TextColor3 = active and colors.text or colors.muted
    end
    local name, enabled = selected.spec.Name, selected.enabled
    local status = statusText
    address.Text = "automation://" .. selected.spec.Id
    selected.run.Text = (enabled and "Stop " or "Start ") .. name
    selected.run.BackgroundColor3 = enabled and stopColor or colors.accent
    selected.status.Text = status
    selected.status.TextColor3 = enabled and colors.success or colors.muted
    quickToggle.Text = name .. (enabled and ": ON" or ": OFF")
    quickToggle.BackgroundColor3 = selected.run.BackgroundColor3
    quickStatus.Text = status
    quickStatus.TextColor3 = selected.status.TextColor3
    footer.Text = name .. " • " .. status
    stop.BackgroundColor3 = enabled and stopColor or colors.idle
    stop.Active, stop.AutoButtonColor = enabled, enabled
end

local function setEnabled(page, enabled)
    if page.enabled == enabled then return end
    page.enabled = enabled
    statusText = enabled and "Starting" or "Stopped"
    render()
    if page.spec.OnChange then page.spec.OnChange(enabled) end
end

assert(#Tabs > 0, "Add at least one tab")
local tabWidth = math.min(126, (CONFIG.UI.Width - 24) / #Tabs)
for index, spec in ipairs(Tabs) do
    assert(not pages[spec.Id], "Duplicate tab ID: " .. spec.Id)
    local tab = button(tabBar, spec.Name, UDim2.fromOffset((index - 1) * tabWidth + 2, 0),
        UDim2.new(0, tabWidth - 4, 1, 0))
    tab.Name, tab.TextSize, tab.TextWrapped = spec.Id .. "Tab", 13, true
    local frame = make("Frame", content, {
        Name = spec.Id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
    })
    local heading = label(frame, spec.Name, UDim2.fromOffset(18, 16), UDim2.new(1, -36, 0, 24), 19)
    heading.Font, heading.TextColor3 = Enum.Font.GothamBold, colors.text
    label(frame, spec.Description or "", UDim2.fromOffset(18, 48), UDim2.new(1, -36, 0, 84), 13)
    local run = button(frame, "", UDim2.fromOffset(18, 140), UDim2.new(1, -36, 0, 38))
    local status = label(frame, "", UDim2.fromOffset(18, 188), UDim2.new(1, -36, 0, 58), 12)
    local page = {spec = spec, tab = tab, frame = frame, run = run, status = status, enabled = false}
    pages[spec.Id] = page
    if index == 1 then selected = page end
    connect(tab.Activated, function()
        selected = page
        render()
    end)
    connect(run.Activated, function() setEnabled(page, not page.enabled) end)
end

connect(quickToggle.Activated, function() setEnabled(selected, not selected.enabled) end)
connect(stop.Activated, function() setEnabled(selected, false) end)
render()
gui.Parent = playerGui
resize()


local function showStatus(text)
    if alive and text ~= statusText then
        statusText = text
        render()
    end
end

-- Start at most once per script run, even if cleanup runs again.
local antiAfkStarted = false
local function startAntiAfk()
    if antiAfkStarted then return end
    antiAfkStarted = true
    task.defer(function()
        local ok, err = pcall(function()
            local source = game:HttpGet("https://raw.githubusercontent.com/hassanxzayn-lua/Anti-afk/main/antiafkbyhassanxzyn")
            local chunk, compileError = loadstring(source)
            assert(chunk, compileError)
            chunk()
        end)
        if not ok then
            antiAfkStarted = false
            warn("Anti-AFK loader failed:", err)
        end
    end)
end

-- Keep the entire protected subtree and the ancestors needed to reach it.
local function clearScene()
    local keep, ancestors = {}, {}
    local function protect(obj)
        if not obj then return end
        keep[obj] = true
        local parent = obj.Parent
        while parent and parent ~= workspace and not ancestors[parent] do
            ancestors[parent] = true
            parent = parent.Parent
        end
    end
    protect(workspace.CurrentCamera)
    protect(workspace.Terrain)
    for _, player in ipairs(game:GetService("Players"):GetPlayers()) do protect(player.Character) end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "Plate" or obj.Name == "Ground" or obj.Name == "TrainingLog" or obj:IsA("Camera") then protect(obj) end
    end
    local function prune(parent)
        for _, obj in ipairs(parent:GetChildren()) do
            if keep[obj] then continue end
            if ancestors[obj] then
                prune(obj)
            else
                pcall(function() obj.Parent = nil end)
            end
        end
    end
    prune(workspace)
    startAntiAfk()
end

local worker, releaseInput
local function releaseHeld()
    if releaseInput then
        local release = releaseInput
        releaseInput = nil
        pcall(release)
    end
end

local function runTutorial()
    showStatus("Waiting for Force")
    local initial = waitForForce()
    if initial >= FORCE_GOAL then
        clearScene()
        return "2K+ • Scene cleared", true
    end
    showStatus("Loading tutorial")
    local startupDeadline = os.clock() + 60
    local function startupReady()
        if plr:GetAttribute("ClientLoaded") ~= true then return false end
        local eggGame = game:GetService("ReplicatedStorage"):FindFirstChild("EggGame")
        if not eggGame or not eggGame:FindFirstChild("Remotes") then return false end
        local plots = workspace:FindFirstChild("Plots")
        if not plots then return false end
        for _, plot in ipairs(plots:GetChildren()) do
            if tostring(plot:GetAttribute("OwnerUserId")) == tostring(plr.UserId) then
                return true
            end
        end
        return false
    end
    while not startupReady() and os.clock() < startupDeadline do task.wait(0.25) end
    if not startupReady() then
        warn("Tutorial startup timed out waiting for client, step, remotes, or owned plot.")
        return "Startup timed out"
    end
    -- Apply these once per script run, after the game client is ready.
    local settingsRemote = game:GetService("ReplicatedStorage").EggGame.Remotes:WaitForChild("Settings")
    local startupSettings = {
        {"LowGraphics", true},
        {"Music", false},
        {"Sounds", false},
        {"HideOthersPets", true},
        {"SmallPets", true},
    }
    for _, setting in ipairs(startupSettings) do
        settingsRemote:FireServer(setting[1], setting[2])
        task.wait(0.2)
    end
    print("Startup settings sent once.")
    local char = plr.Character or plr.CharacterAdded:Wait()
    local hrp = char:WaitForChild("HumanoidRootPart")
    local Remotes = game:GetService("ReplicatedStorage").EggGame.Remotes
    local VIM = game:GetService("VirtualInputManager")
    local camera = workspace.CurrentCamera

    local function getStep() return plr:GetAttribute("TutorialStep") end
    local function wait(sec) task.wait(sec) end

    -- Helper: Auto-detect your plot
    local function getMyPlot()
        for _, p in ipairs(workspace.Plots:GetChildren()) do
            if tostring(p:GetAttribute("OwnerUserId")) == tostring(plr.UserId) then
                return p
            end
        end
        return nil
    end

    -- Helper: Teleport
    local function tp(pos)
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
        wait(0.5)
    end

    -- Helper: Travel to zone
    local function travel(zone)
        Remotes.Travel:FireServer(zone)
        wait(2)
    end

    -- Each hold gets its own deadline. The tutorial loop reselects replaced prompts.
    local function promptPosition(prompt)
        local parent = prompt.Parent
        if parent:IsA("Attachment") then return parent.WorldPosition end
        if parent:IsA("BasePart") then return parent.Position end
        if parent:IsA("Model") then return parent:GetPivot().Position end
        return nil
    end

    local function holdPrompt(prompt, expectedStep)
        if not prompt or not prompt:IsA("ProximityPrompt") then return end
        local path = prompt:GetFullName()
        local parent = prompt.Parent
        local function active()
            return getStep() == expectedStep and prompt.Enabled
                and prompt.Parent == parent and prompt:IsDescendantOf(workspace)
                and prompt:GetFullName() == path and plr.Character == char
                and hrp:IsDescendantOf(workspace)
        end
        local function inRange()
            local pos = promptPosition(prompt)
            return pos and (hrp.Position - pos).Magnitude <= prompt.MaxActivationDistance
        end

        while active() do
            local pos = promptPosition(prompt)
            if not pos then return end
            if not inRange() then
                local offset = math.min(2, prompt.MaxActivationDistance * 0.5)
                hrp.CFrame = CFrame.new(pos + Vector3.new(0, offset, 0))
                hrp.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.3)
            else
                local key = prompt.KeyboardKeyCode
                local function setHeld(down)
                    if key ~= Enum.KeyCode.Unknown then
                        VIM:SendKeyEvent(down, key, false, game)
                    elseif down then
                        prompt:InputHoldBegin()
                    else
                        prompt:InputHoldEnd()
                    end
                end
                local ok, err = pcall(function()
                    local deadline = os.clock() + 10
                    releaseInput = function() setHeld(false) end
                    setHeld(true)
                    while active() and prompt.KeyboardKeyCode == key and inRange() do
                        local remaining = deadline - os.clock()
                        if remaining <= 0 then break end
                        task.wait(math.min(0.2, remaining))
                    end
                end)
                -- Always release before moving, retrying, or returning to the tutorial.
                local released, releaseError = pcall(setHeld, false)
                releaseInput = nil
                if not released then warn("Prompt release failed:", releaseError) end
                if not ok then warn("Prompt hold failed:", err) end
                if not released or not ok or not active() then return end
                if inRange() then task.wait(0.2) end
            end
        end
    end

    -- Helper: Center Screen Click
    local function centerClick(targetPos, approachOffset)
        -- Teleport backwards to look at the target
        hrp.CFrame = CFrame.new(targetPos + (approachOffset or Vector3.new(0, 10, 15)))
        wait(0.5)

        -- Point camera at target
        camera.CFrame = CFrame.new(hrp.Position, targetPos)
        wait(0.5)

        -- Click center
        local viewport = camera.ViewportSize
        local cx, cy = viewport.X / 2, viewport.Y / 2

        releaseInput = function() VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1) end
        VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        wait(0.2)
        releaseHeld()
        wait(2)
    end

    print("=== STARTING MASTER AUTO-COMPLETE ===")
    print("Current Step:", getStep() or "nil")

    local myPlot = getMyPlot()
    if not myPlot then print("❌ Plot not found") return end
    print("✅ Plot:", myPlot.Name)

    local knownSteps = {
        Chop = true, Apple = true, CollectApple = true, Home = true, Feed = true,
        Take = true, TakeEgg = true, PlaceEgg = true, Hatch = true,
        PlacePet = true, Upgrade = true,
    }

    local function waitForStepChange(previous, timeout)
        local deadline = os.clock() + timeout
        repeat
            local current = getStep()
            if current ~= previous then return current, true end
            task.wait(0.25)
        until os.clock() >= deadline
        return getStep(), false
    end

    -- The guide target is specific to this player's tutorial. A spawned apple can
    -- already be waiting even while TutorialStep still reports "Chop".
    local function getMarkedApple()
        local mark = workspace:FindFirstChild("GuideMark", true)
        local target = mark and mark.Adornee
        if target and target:IsDescendantOf(workspace.GroundFruits)
            and target.Name:lower():find("apple") then
            return target
        end
        return nil
    end

    local function isAppleStep(step)
        return step == "Chop" or step == "Apple" or step == "CollectApple"
    end

    -- Stay at the drop until the marker replicates, then follow the moving fruit.
    local function collectMarkedApple(dropPosition)
        local markerDeadline = os.clock() + 10
        local nextMove = 0
        local lastApple
        while isAppleStep(getStep()) and plr.Character == char and hrp:IsDescendantOf(workspace) do
            local apple = getMarkedApple()
            if apple ~= lastApple then
                lastApple = apple
                nextMove = 0
            end
            local prompt = apple and apple:FindFirstChildWhichIsA("ProximityPrompt", true)
            if prompt and prompt.Enabled then
                local before = getStep()
                if not isAppleStep(before) then return false end
                holdPrompt(prompt, before)
                local after = getStep()
                -- Chop can advance to Apple before pickup has actually completed.
                if (after and not isAppleStep(after))
                    or (after == before and not apple:IsDescendantOf(workspace)) then
                    break
                end
            else
                local target = dropPosition
                if apple then
                    target = apple:IsA("BasePart") and apple.Position or apple:GetBoundingBox().Position
                    markerDeadline = os.clock() + 10
                elseif getStep() == "Chop" and os.clock() >= markerDeadline then
                    return false -- Recheck for a standing tree if this one gave no tutorial drop.
                end
                if target and (hrp.Position - target).Magnitude > 3 and os.clock() >= nextMove then
                    hrp.CFrame = CFrame.new(target + Vector3.new(0, 2, 0))
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    nextMove = os.clock() + 0.6
                end
            end
            task.wait(0.2)
        end
        if plr.Character ~= char or not hrp:IsDescendantOf(workspace) or not getStep() then return false end
        print("Apple pickup confirmed")
        local nextPosition = Vector3.new(85.427315, 3.096320, -7.482294)
        tp(nextPosition)
        if (hrp.Position - nextPosition).Magnitude > 8 then
            warn("Step 3 teleport was not confirmed.")
            return false
        end
        print("Arrived at step 3 position")
        return true
    end

    local function finishTutorial(force)
        clearScene()
        print("=== TUTORIAL COMPLETE ===", force)
        return "Complete • Scene cleared"
    end

    local function stayAtLog()
        local current = readForce()
        if current and current >= FORCE_GOAL then return finishTutorial(current) end
        showStatus("Finding TrainingLog")
        travel("Base")
        local nextMove = 0
        local lastLog
        while true do
            local force = readForce()
            if force and force >= FORCE_GOAL then
                return finishTutorial(force)
            end
            local log = myPlot:FindFirstChild("TrainingLog", true)
            local character = plr.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if log and root and (log:IsA("Model") or log:IsA("BasePart")) then
                local cf, size
                if log:IsA("Model") then
                    cf, size = log:GetBoundingBox()
                else
                    cf, size = log.CFrame, log.Size
                end
                local side = cf.RightVector
                side = Vector3.new(side.X, 0, side.Z)
                side = side.Magnitude > 0.01 and side.Unit or Vector3.new(1, 0, 0)
                local center = cf.Position + Vector3.new(0, 3 - size.Y / 2, 0)
                local target = center + side * (size.X / 2 + 2.5)
                if log ~= lastLog or ((root.Position - target).Magnitude > 4 and os.clock() >= nextMove) then
                    root.CFrame = CFrame.lookAt(target, center)
                    root.AssemblyLinearVelocity = Vector3.zero
                    lastLog = log
                    nextMove = os.clock() + 0.8
                end
                showStatus(force and ("Force %g / 2K"):format(force) or "Waiting for Force")
            else
                showStatus("Finding TrainingLog")
            end
            task.wait(0.2)
        end
    end

    local farmVisited = false
    local lastStep
    local attempts = {}
    -- Allow the initial tutorial attribute to replicate before resuming at the log.
    if getStep() == nil then waitForStepChange(nil, 8) end
    while true do
        local step = getStep()
        if not step or not knownSteps[step] then
            if lastStep == "Upgrade" or not step or step == "Done" or step == "Complete" or step == "Completed" then
                return stayAtLog()
            end
            warn("Unknown tutorial step:", step)
            return "Unknown tutorial step"
        end
        showStatus("Tutorial • " .. step)

        attempts[step] = (attempts[step] or 0) + 1
        print("Tutorial step:", step, "attempt", attempts[step])

    -- ==========================================
    -- 1. CHOP
    -- ==========================================
    if step == "Chop" then
        print("\n=== STEP: Chop / Collect Marked Apple ===")
        if not farmVisited and not getMarkedApple() then travel("Farm") end
        farmVisited = true
        if getMarkedApple() or getStep() ~= "Chop" then
            collectMarkedApple()
        else
            local trees = workspace.Lobby.TreeZones.Zone1.Trees
            local tutorialTree = plr:GetAttribute("TutorialTree")
            local tree, closest = nil, math.huge
            for _, candidate in ipairs(trees:GetChildren()) do
                local part = candidate.PrimaryPart or candidate:FindFirstChildWhichIsA("BasePart")
                if candidate:GetAttribute("State") == "Standing" and part then
                    local distance = typeof(tutorialTree) == "Vector3"
                        and (part.Position - tutorialTree).Magnitude or 0
                    if distance < closest then tree, closest = candidate, distance end
                end
            end
            if tree then
                local tPart = tree.PrimaryPart or tree:FindFirstChildWhichIsA("BasePart")
                local dropPosition = tPart.Position
                local TREE_RANGE = 10 -- studs from the selected tree part
                local nextClick = 0
                local nextTeleport = 0
                local function inRange()
                    return (hrp.Position - tPart.Position).Magnitude <= TREE_RANGE
                end
                local function chopping()
                    return tree.Parent == trees and tPart:IsDescendantOf(tree)
                        and plr.Character == char and hrp:IsDescendantOf(workspace)
                        and tree:GetAttribute("State") == "Standing"
                        and getStep() == "Chop" and not getMarkedApple()
                end
                while chopping() do
                    dropPosition = tPart.Position
                    local now = os.clock()
                    if nextTeleport == 0 or not inRange() then
                        if now >= nextTeleport then
                            local target = tPart.Position
                            hrp.CFrame = CFrame.lookAt(target + Vector3.new(0, 3, 5), target + Vector3.new(0, 3, 0))
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            nextTeleport = now + 0.75
                            nextClick = math.max(nextClick, now + 0.5)
                        end
                    elseif not char:FindFirstChild("Axe") then
                        local backpack = plr:FindFirstChild("Backpack")
                        local axe = backpack and backpack:FindFirstChild("Axe")
                        if axe then
                            axe.Parent = char
                            nextClick = math.max(nextClick, now + 0.5)
                        end
                    elseif now >= nextClick and workspace.CurrentCamera then
                        local cam = workspace.CurrentCamera
                        local target = tPart.Position
                        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, target)
                        local point, visible = cam:WorldToViewportPoint(target)
                        if visible and chopping() and inRange() then
                            releaseInput = function() VIM:SendMouseButtonEvent(point.X, point.Y, 0, false, game, 1) end
                            VIM:SendMouseButtonEvent(point.X, point.Y, 0, true, game, 1)
                            task.wait(0.08)
                            releaseHeld()
                            nextClick = now + 1.2
                        end
                    end
                    task.wait(0.1)
                end
                collectMarkedApple(dropPosition)
            else
                warn("No standing tutorial tree or marked apple found.")
            end
        end
        if isAppleStep(getStep()) then
            task.wait(0.2)
            continue
        end

    -- ==========================================
    -- 2. APPLE
    -- ==========================================
    elseif step == "Apple" or step == "CollectApple" then
        print("\n=== STEP: Collect Apple ===")
        if not farmVisited and not getMarkedApple() then travel("Farm") end
        farmVisited = true
        collectMarkedApple()
        if isAppleStep(getStep()) then
            task.wait(0.2)
            continue
        end

    -- ==========================================
    -- 3. HOME: enter the base on this player's plot
    -- ==========================================
    elseif step == "Home" then
        print("\n=== STEP: Go Home ===")
        travel("Base")
        local base = myPlot:FindFirstChild("Base")
        if base then
            local basePosition = base:IsA("BasePart") and base.Position or base:GetPivot().Position
            tp(basePosition)
            print("  Arrived at owned base:", base:GetFullName())
        else
            warn("Base not found on owned plot " .. myPlot.Name)
        end

    -- ==========================================
    -- 4. FEED
    -- ==========================================
    elseif step == "Feed" then
        print("\n=== STEP: Feed Incubator ===")
        travel("Base")

        local incubator = myPlot:FindFirstChild("Incubator1", true)
        if incubator then
            local primary = incubator.PrimaryPart or incubator:FindFirstChildWhichIsA("BasePart")
            tp(primary.Position)
            local feedPrompt
            for _, item in ipairs(incubator:GetDescendants()) do
                if item:IsA("ProximityPrompt") and item.Enabled
                    and item.ActionText:lower():find("feed") then
                    feedPrompt = item
                    break
                end
            end
            print("  Feeding incubator...")
            holdPrompt(feedPrompt, step)
        end
        wait(1)

    -- ==========================================
    -- 4. TAKE
    -- ==========================================
    elseif step == "Take" or step == "TakeEgg" then
        print("\n=== STEP: Take Egg ===")
        travel("Base")

        local incubator = myPlot:FindFirstChild("Incubator1", true)
        if incubator then
            local primary = incubator.PrimaryPart or incubator:FindFirstChildWhichIsA("BasePart")
            tp(primary.Position)
            local eggPrompt = incubator:FindFirstChild("EggPrompt", true)
            print("  Taking egg...")
            holdPrompt(eggPrompt, step)
        end
        wait(1)

    -- ==========================================
    -- 5. PLACE EGG
    -- ==========================================
    elseif step == "PlaceEgg" then
        print("\n=== STEP: Place Egg ===")
        travel("Base")

        local plate = myPlot:FindFirstChild("Plate")
        if plate then
            local plateCFrame = plate.CFrame
            local plateSize = plate.Size

            -- Put egg in hotbar
            Remotes.Inventory:FireServer("layout", {
                Slots = {"tool|Axe", "egg|Orchard|Normal|0", "", "", ""},
                Sort = {}
            })
            wait(0.5)

            -- Use the actual Plate surface. A raycast that excludes myPlot can
            -- hit the ground below the plate and place outside the egg row.
            for col = 1, 4 do
                if getStep() ~= "PlaceEgg" then break end
                local localX = (col - 0.5) * (plateSize.X / 4) - (plateSize.X / 2)
                local localZ = (2 - 0.5) * (plateSize.Z / 3) - (plateSize.Z / 2)
                local target = (plateCFrame * CFrame.new(localX, plateSize.Y/2 + 0.1, localZ)).Position
                print("  Trying egg cell R2-C" .. col)
                centerClick(target, plateCFrame:VectorToWorldSpace(Vector3.new(0, 4, 5)))
                local nextStep, advanced = waitForStepChange("PlaceEgg", 3)
                if advanced then
                    print("✅ Egg placement confirmed:", tostring(nextStep))
                    break
                end
            end
        end
        wait(1)

    -- ==========================================
    -- 6. HATCH / PLACE PET
    -- ==========================================
    elseif step == "Hatch" then
        print("\n=== STEP: Hatch Egg ===")
        travel("Base")
        local eggs = myPlot:FindFirstChild("Eggs")
        local readyEgg, hatchPrompt
        if eggs then
            for _, egg in ipairs(eggs:GetChildren()) do
                local owner = egg:GetAttribute("OwnerUserId")
                local prompt = egg:FindFirstChild("HatchPrompt", true)
                if tostring(owner) == tostring(plr.UserId)
                    and egg:GetAttribute("Ready") == true
                    and prompt and prompt.Enabled then
                    readyEgg, hatchPrompt = egg, prompt
                    break
                end
            end
        end
        if readyEgg then
            print("  Ready egg:", readyEgg:GetFullName())
            holdPrompt(hatchPrompt, step)
        else
            warn("No ready, enabled HatchPrompt found on an egg owned by this player.")
        end

    elseif step == "PlacePet" then
        print("\n=== STEP: Place Pet ===")
        travel("Base")

        local plate = myPlot:FindFirstChild("Plate")
        if plate then
            local plateCFrame = plate.CFrame
            local plateSize = plate.Size

            -- R3-C1
            local localX = (1 - 0.5) * (plateSize.X / 4) - (plateSize.X / 2)
            local localZ = (3 - 0.5) * (plateSize.Z / 3) - (plateSize.Z / 2)
            local worldPos = plateCFrame * CFrame.new(localX, plateSize.Y/2 + 20, localZ)

            local rayParams = RaycastParams.new()
            rayParams.FilterDescendantsInstances = {myPlot, char}
            rayParams.FilterType = Enum.RaycastFilterType.Exclude
            local result = workspace:Raycast(worldPos.Position, Vector3.new(0, -50, 0), rayParams)
            local groundPos = result and result.Position or worldPos.Position

            -- Equip pet
            print("  Firing EquipBestPets...")
            Remotes.EquipBestPets:FireServer()
            wait(1)

            print("  Clicking center screen to place pet...")
            centerClick(groundPos)
        end
        wait(1)

    -- ==========================================
    -- 7. UPGRADE & FINISH
    -- ==========================================
    elseif step == "Upgrade" then
        print("\n=== STEP: Upgrade ===")
        travel("Base")

        print("  Firing TrainUpgrade...")
        Remotes.TrainUpgrade:FireServer()
        wait(2)
    end

        local nextStep, advanced = waitForStepChange(step, 8)
        if advanced then
            print("✅ Step confirmed:", step, "->", tostring(nextStep))
            lastStep = step
        else
            warn("Step still " .. step .. "; retrying after no progress was confirmed.")
            wait(5)
        end
    end
end

toggle = function(enabled)
    if worker and coroutine.status(worker) ~= "dead" then task.cancel(worker) end
    worker = nil
    releaseHeld()
    if not enabled then return end
    worker = task.defer(function()
        local ok, result, cleared = pcall(runTutorial)
        worker = nil
        releaseHeld()
        if not ok then
            warn("Tutorial stopped:", result)
            result = "Error • See console"
        end
        if not cleared then selected.enabled = false end
        showStatus(result or "Stopped")
        render()
    end)
end
setEnabled(selected, true)
