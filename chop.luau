-- ==============================================================
-- === MASTER TUTORIAL AUTO-COMPLETE SCRIPT (FINAL WORKING) ===
-- ==============================================================
-- Tutorial order:
--  1. Chop the player's tree until the qualifying golden apple appears.
--  2. Pick up the apple.
--  3. Teleport to the tutorial's specified position.
--  4. Go to the player's base.
--  5. Find the incubator.
--  6. Put the apple in the incubator.
--  7. Take the egg.
--  8. Place the egg.
--  9. Hatch the egg.
-- 10. Place the pet.
-- 11. Buy the upgrade.
-- 12. Teleport to TrainingLog after the Upgrade step is confirmed.
-- Wait for the client, tutorial state, remotes, and owned plot before starting.
if not game:IsLoaded() then game.Loaded:Wait() end
local plr = game:GetService("Players").LocalPlayer
if not plr then
    warn("LocalPlayer is unavailable; tutorial did not start.")
    return
end
local startupDeadline = os.clock() + 60
local function startupReady()
    if plr:GetAttribute("ClientLoaded") ~= true then return false end
    if plr:GetAttribute("TutorialStep") == nil then return false end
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
    return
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

-- Helper: Press E Virtually
local function pressE(holdDuration)
    -- Emulator input and proximity prompts need time to register after moving.
    wait(2)
    local emulatorHold = math.max((holdDuration or 0) + 1.5, 5)
    hrp.Anchored = true
    VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
    wait(emulatorHold)
    VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    wait(2.5)
    hrp.Anchored = false
end

-- Trigger a specific proximity prompt directly. Hold extra long on emulators.
local function holdPrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") or not prompt.Enabled then
        return false
    end
    local part = prompt.Parent
    while part and not part:IsA("BasePart") do part = part.Parent end
    if part and (hrp.Position - part.Position).Magnitude > math.max(prompt.MaxActivationDistance - 1, 2) then
        hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 2, 0))
    end
    wait(2)
    prompt:InputHoldBegin()
    wait(math.max(prompt.HoldDuration + 2, 5))
    prompt:InputHoldEnd()
    wait(2)
    return true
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
    
    VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
    wait(0.2)
    VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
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

local function collectMarkedApple()
    local apple = getMarkedApple()
    if not apple then return false end
    local pos = apple:IsA("BasePart") and apple.Position or apple:GetBoundingBox().Position
    print("Marked tutorial apple:", apple:GetFullName())
    if (hrp.Position - pos).Magnitude > 8 then
        tp(pos)
        wait(1.5) -- Let the pickup prompt appear after teleporting.
    end

    local stepBefore = getStep()
    local prompt = apple:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not prompt then
        warn("Marked apple has no ProximityPrompt.")
        return false
    end
    local deadline = os.clock() + 60
    local attempt = 0
    while os.clock() < deadline do
        attempt += 1
        print("  Collecting apple... (" .. attempt .. ")")
        if not holdPrompt(prompt) then break end
        if getStep() ~= stepBefore or not apple:IsDescendantOf(workspace) then
            print("✅ Apple pickup confirmed")
            local nextPosition = Vector3.new(85.427315, 3.096320, -7.482294)
            tp(nextPosition)
            if (hrp.Position - nextPosition).Magnitude > 8 then
                warn("Step 3 teleport was not confirmed.")
                return false
            end
            print("✅ Arrived at step 3 position")
            return true
        end
        -- Remain near the apple for another attempt; do not teleport again.
    end
    warn("Apple pickup was not confirmed within 60 seconds.")
    return false
end

local function goToTrainingLog()
    travel("Base")
    local trainingLog = myPlot:FindFirstChild("TrainingLog", true)
    if not trainingLog then
        warn("TrainingLog not found on the player's plot.")
        return false
    end
    local pos = trainingLog:IsA("BasePart") and trainingLog.Position or trainingLog:GetBoundingBox().Position
    tp(pos + Vector3.new(0, -2, 3))
    if (hrp.Position - pos).Magnitude > 12 then
        warn("TrainingLog teleport was not confirmed.")
        return false
    end
    print("✅ Arrived at TrainingLog")
    return true
end

local lastStep
local attempts = {}
while true do
    local step = getStep()
    if not step then
        if lastStep == "Upgrade" then
            if goToTrainingLog() then print("=== TUTORIAL COMPLETE ===") end
        else
            warn("TutorialStep is nil; cannot verify tutorial progress.")
        end
        break
    end
    if not knownSteps[step] then
        if lastStep == "Upgrade" then
            if goToTrainingLog() then
                print("=== TUTORIAL COMPLETE ===")
                print("Final Step:", step)
            end
        else
            warn("Unknown tutorial step: " .. tostring(step))
        end
        break
    end

    attempts[step] = (attempts[step] or 0) + 1
    print("Tutorial step:", step, "attempt", attempts[step])

-- ==========================================
-- 1. CHOP
-- ==========================================
if step == "Chop" then
    print("\n=== STEP: Chop / Collect Marked Apple ===")
    travel("Farm")
    if getMarkedApple() then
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
            tp(tPart.Position)
            local axe = plr.Backpack:FindFirstChild("Axe")
            if axe then axe.Parent = char; wait(0.5) end
            local hits = 0
            while tree:GetAttribute("State") == "Standing" and hits < 15 and getStep() == "Chop" do
                if getMarkedApple() then
                    collectMarkedApple()
                    break
                end
                hits += 1
                print("  Swinging Axe... (" .. hits .. ")")
                if char:FindFirstChild("Axe") then char.Axe:Activate() end
                wait(1.2)
            end
            if getMarkedApple() then collectMarkedApple() end
        else
            warn("No standing tutorial tree or marked apple found.")
        end
    end
    wait(1)

-- ==========================================
-- 2. APPLE
-- ==========================================
elseif step == "Apple" or step == "CollectApple" then
    print("\n=== STEP: Collect Apple ===")
    travel("Farm")
    if not collectMarkedApple() then warn("Marked tutorial apple not found.") end
    wait(1)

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
        if not holdPrompt(feedPrompt) then pressE() end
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
        if not holdPrompt(eggPrompt) then pressE() end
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
        local part = hatchPrompt.Parent
        if not part:IsA("BasePart") then
            part = readyEgg.PrimaryPart or readyEgg:FindFirstChildWhichIsA("BasePart", true)
        end
        if part then
            print("  Ready egg:", readyEgg:GetFullName())
            if (hrp.Position - part.Position).Magnitude > hatchPrompt.MaxActivationDistance then
                tp(part.Position)
                wait(1)
            end
            holdPrompt(hatchPrompt)
        end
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
